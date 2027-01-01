import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

import 'package:image/image.dart' as img;

import '../services/geometry_edits.dart';
import '../services/inpainting_service.dart';
import '../services/kolorieren.dart';

import 'package:kern/services/kratzermodell.dart';
import 'package:kern/services/kratzersuche.dart';
import 'package:path/path.dart' as p;

import 'package:kern/db/database.dart';
import 'package:kern/services/bearbeitung_speichern.dart';

import '../services/bilddekodierung.dart';
import '../services/serversperre.dart';

import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';

import '../theme/app_spacing.dart';
import '../widgets/seitenverhaeltnis.dart';
import '../services/meldungsdienst.dart';
import 'negativ_werkzeug.dart';
import 'rote_augen_werkzeug.dart';

/// Ergebnis einer Bildbearbeitungs-Operation in einem Hintergrund-Isolate
/// (siehe [_ImageEditorScreenState]): die neu encodierten JPEG-Bytes plus
/// die resultierenden Abmessungen (werden für Anzeige-Skalierung und
/// Zuschnitt-Koordinaten gebraucht, ohne dafür das dekodierte [img.Image]
/// selbst über die Isolate-Grenze schicken zu müssen).
typedef _ImageEditResult = ({Uint8List bytes, int width, int height});

// Zwischenschritte in höchster Qualität: Jedes Werkzeug kodiert neu, und
// mit 90 verlor ein Foto nach fünf Handgriffen fünfmal (#248). Erst das
// Speichern kodiert einmal mit der endgültigen Qualität.
_ImageEditResult? _encodeResult(img.Image image) => (
  bytes: Uint8List.fromList(img.encodeJpg(image, quality: 100)),
  width: image.width,
  height: image.height,
);

/// Läuft über `compute()` in einem Hintergrund-Isolate (siehe
/// [ImageEditorScreen]) – Dekodieren + Transformieren + JPEG-Encodieren
/// einer vollauflösenden Fotodatei kostet bei jedem Werkzeug-Klick leicht
/// hunderte Millisekunden bis niedrige Sekunden und würde sonst die UI bei
/// jedem einzelnen Dreh-/Spiegel-/Zuschneide-Tastendruck kurz einfrieren.
_ImageEditResult? _rotateImageLeftIsolate(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  return decoded == null
      ? null
      : _encodeResult(img.copyRotate(decoded, angle: -90));
}

_ImageEditResult? _rotateImageRightIsolate(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  return decoded == null
      ? null
      : _encodeResult(img.copyRotate(decoded, angle: 90));
}

_ImageEditResult? _flipImageHorizontalIsolate(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  return decoded == null ? null : _encodeResult(img.flipHorizontal(decoded));
}

_ImageEditResult? _flipImageVerticalIsolate(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  return decoded == null ? null : _encodeResult(img.flipVertical(decoded));
}

typedef _StraightenArgs = ({Uint8List bytes, double grad});

_ImageEditResult? _straightenImageIsolate(_StraightenArgs args) {
  final decoded = img.decodeImage(args.bytes);
  return decoded == null
      ? null
      : _encodeResult(geradeziehen(decoded, args.grad));
}

typedef _PerspectiveArgs = ({Uint8List bytes, List<Offset> ecken});

_ImageEditResult? _perspectiveImageIsolate(_PerspectiveArgs args) {
  final decoded = img.decodeImage(args.bytes);
  if (decoded == null) return null;
  // Die Zielgrösse aus dem Viereck ableiten: die längere der beiden
  // gegenüberliegenden Seiten. Fest auf die Bildgrösse zu gehen streckte
  // ein hochkant stehendes Motiv in die Breite.
  double laenge(Offset a, Offset b) => (a - b).distance;
  final breite = math.max(
    laenge(args.ecken[0], args.ecken[1]),
    laenge(args.ecken[3], args.ecken[2]),
  );
  final hoehe = math.max(
    laenge(args.ecken[0], args.ecken[3]),
    laenge(args.ecken[1], args.ecken[2]),
  );
  final entzerrt = perspektivischEntzerren(
    decoded,
    args.ecken,
    breite.round().clamp(1, 20000),
    hoehe.round().clamp(1, 20000),
  );
  return entzerrt == null ? null : _encodeResult(entzerrt);
}

typedef _CropArgs = ({Uint8List bytes, int x, int y, int width, int height});

_ImageEditResult? _cropImageIsolate(_CropArgs args) {
  final decoded = img.decodeImage(args.bytes);
  if (decoded == null) return null;
  final cropped = img.copyCrop(
    decoded,
    x: args.x,
    y: args.y,
    width: args.width,
    height: args.height,
  );
  return _encodeResult(cropped);
}

/// Was die Objektentfernung zum Rechnen braucht, siehe
/// [retuscheVorbereiten].
@visibleForTesting
typedef Retuscheauftrag = ({
  Uint8List bytes,
  int breite,
  int hoehe,
  img.Image? automaske,
  List<List<Offset>> striche,
  List<List<Offset>> radiert,
  double massstab,
  int radius,
});

/// Dekodiert das Bild und baut die Maske der Retusche in Bildauflösung –
/// über `compute()` in einem Hintergrund-Isolat.
///
/// Vorher lief beides im Isolat der Oberfläche: Das volle Original kann
/// 48 MP haben, und die Maske entstand Punkt für Punkt. Das Fenster fror
/// für Sekunden ein, und die Warteanzeige stand still (#434). Im
/// Hauptisolat bleibt nur, was es braucht: die Rechnung des Modells über
/// den Plattformkanal. Die beiden Bilder kommen ohne Kopie zurück.
@visibleForTesting
({img.Image bild, img.Image maske})? retuscheVorbereiten(Retuscheauftrag a) {
  final bild = img.decodeImage(a.bytes);
  if (bild == null) return null;
  // Die Striche als Graustufenmaske in Bildauflösung – auf dem Vorschlag
  // der Kratzersuche, falls es einen gibt.
  final maske = img.Image(width: a.breite, height: a.hoehe);
  final auto = a.automaske;
  if (auto != null) {
    final passend = auto.width == a.breite && auto.height == a.hoehe
        ? auto
        : img.copyResize(
            auto,
            width: a.breite,
            height: a.hoehe,
            interpolation: img.Interpolation.nearest,
          );
    for (final p in passend) {
      if (p.r > 0) maske.setPixelRgb(p.x, p.y, 255, 255, 255);
    }
  }
  void male(List<List<Offset>> striche, img.Color farbe) {
    for (final strich in striche) {
      for (final punkt in strich) {
        img.fillCircle(
          maske,
          x: (punkt.dx / a.massstab).round(),
          y: (punkt.dy / a.massstab).round(),
          radius: a.radius,
          color: farbe,
        );
      }
    }
  }

  male(a.striche, img.ColorRgb8(255, 255, 255));
  male(a.radiert, img.ColorRgb8(0, 0, 0));
  return (bild: bild, maske: maske);
}

/// Die Maske als halbdurchsichtiges Rot in RGBA, in der Farbe der
/// Pinselstriche – im Hintergrund, aus demselben Grund wie
/// [retuscheVorbereiten].
@visibleForTesting
Uint8List rotePunkte(img.Image maske) {
  final punkte = Uint8List(maske.width * maske.height * 4);
  var i = 0;
  for (final p in maske) {
    if (p.r > 0) {
      punkte[i] = 0xFF;
      punkte[i + 1] = 0x52;
      punkte[i + 2] = 0x52;
      punkte[i + 3] = 0x99;
    }
    i += 4;
  }
  return punkte;
}

Kratzerfund _kratzerIsolate(Uint8List bytes) {
  final bild = img.decodeImage(bytes);
  if (bild == null) throw StateError('nicht dekodierbar');
  return sucheKratzer(bild);
}

/// Die endgültige JPEG-Kodierung beim Speichern (siehe
/// [_ImageEditorScreenState._save]).
Uint8List? _finalizeImageIsolate(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  return Uint8List.fromList(img.encodeJpg(decoded, quality: 95));
}

/// Grundlegende Bildbearbeitung (Zuschneiden, Spiegeln, Drehen, Retusche)
/// auf dem Original in voller Auflösung. Gespeichert wird über
/// [speichereBearbeitung]: Die Aufnahme trägt danach die bearbeitete
/// Fassung, das bisherige Original bleibt als Variante im Stapel (#248).
/// Nur für Fotos, nicht für gesperrte (verschlüsselte) Assets, um die
/// Wiederverschlüsselung nach dem Speichern nicht mit abdecken zu müssen.
class ImageEditorScreen extends StatefulWidget {
  final AssetData asset;
  final AppDatabase db;
  final StoragePaths paths;

  /// Wo die KI-Modelle liegen – nur für die Objektentfernung. `null`
  /// heisst „nicht verfügbar"; das Werkzeug steht dann abgeschaltet da
  /// und sagt im Hinweistext, was fehlt (siehe `_retuscheMoeglich`).
  final String? modelsDir;

  /// Wandelt HEIC, RAW und Co. in voller Grösse; ohne Angabe der Weg der
  /// App ([Bildwerkzeuge.standard]).
  final Bildwerkzeuge? bildwerkzeuge;

  /// Wie das Ergebnis gespeichert wird; ohne Angabe direkt in der
  /// Bibliothek. Mit Server übernimmt das [LibraryState] (#302).
  final Future<void> Function(Uint8List jpeg)? speichern;

  const ImageEditorScreen({
    super.key,
    required this.asset,
    required this.db,
    required this.paths,
    this.modelsDir,
    this.bildwerkzeuge,
    this.speichern,
  });

  @override
  State<ImageEditorScreen> createState() => _ImageEditorScreenState();
}

class _ImageEditorScreenState extends State<ImageEditorScreen> {
  // _currentBytes ist bereits das, was angezeigt wird (Image.memory erkennt
  // das Format selbst – vor der ersten Bearbeitung können das auch die
  // unveränderten Original-Bytes in einem anderen Format als JPEG sein).
  Uint8List? _currentBytes;
  int? _currentWidth;
  int? _currentHeight;
  bool _loading = true;
  bool _processing =
      false; // Dreh-/Spiegel-/Zuschneide-Operation läuft im Hintergrund-Isolate.
  bool _saving = false;
  String? _error;

  /// Ob schon ein Werkzeug etwas verändert hat. Vorher gibt es nichts zu
  /// speichern – ein Speichern hätte nur das Original neu kodiert und als
  /// Variante daneben gelegt.
  bool _geaendert = false;

  bool _cropping = false;

  /// Geradeziehen: der Winkel, solange der Regler gezogen wird. `null`
  /// heisst „Werkzeug nicht offen".
  double? _straightenGrad;

  /// Perspektive: die vier Ecken in Anzeigekoordinaten, im Uhrzeigersinn ab
  /// oben links. `null` heisst „Werkzeug nicht offen".
  List<Offset>? _perspektiveEcken;
  int? _gezogeneEcke;

  /// Objektentfernung: die gemalten Striche in Anzeigekoordinaten. `null`
  /// heisst „Werkzeug nicht offen".
  List<List<Offset>>? _retuscheStriche;
  double _pinselbreite = 24;

  /// Der Vorschlag der Kratzersuche (siehe `services/kratzersuche.dart`)
  /// in Bildauflösung – und dasselbe als rote Fläche zum Darüberlegen.
  img.Image? _automaske;
  ui.Image? _automaskeBild;

  /// Was aus dem Vorschlag wieder herausgenommen wird, gemalt wie die
  /// Striche. Ein Vorschlag ohne Radierer hiesse: alles oder nichts – und
  /// ein einziger übermalter Ast verdürbe das ganze Foto.
  List<List<Offset>> _radierStriche = [];
  bool _radieren = false;
  Rect? _cropRect; // In lokalen Koordinaten des angezeigten (skalierten) Bilds.

  /// Festes Seitenverhältnis beim Zuschneiden (#616).
  Seitenverhaeltnis _cropVerhaeltnis = Seitenverhaeltnis.frei;
  bool _cropGetauscht = false;

  /// Breite durch Höhe für den Zuschnitt, `null` für frei.
  double? get _cropWert {
    final b = _currentWidth, h = _currentHeight;
    if (b == null || h == null || h == 0) return null;
    return _cropVerhaeltnis.wert(b / h, getauscht: _cropGetauscht);
  }

  void _cropVerhaeltnisWaehlen(Seitenverhaeltnis v, bool getauscht) {
    setState(() {
      _cropVerhaeltnis = v;
      _cropGetauscht = getauscht;
      final w = _cropWert, scale = _displayScale;
      if (w != null && scale != null) {
        _cropRect = mittigMitVerhaeltnis(
          w,
          Size(_currentWidth! * scale, _currentHeight! * scale),
        );
      }
    });
  }

  /// Ob das Werkzeug „Negativ“ offen ist (#667). Es bringt Bild und Leiste
  /// selbst mit, siehe [NegativWerkzeug].
  bool _negativ = false;

  /// Ob das Werkzeug „Rote Augen“ offen ist (#616); wie [_negativ] mit
  /// eigenem Bild und eigener Leiste, siehe [RoteAugenWerkzeug].
  bool _roteAugen = false;
  double? _displayScale; // Bild-Pixel * _displayScale = angezeigte Koordinaten.

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Das Original in voller Auflösung – nie die Vorschau.
  ///
  /// Die Vorschau hat höchstens 3000 Pixel (`vorschauKante`) und gibt es
  /// für HEIC, RAW, PSD und alle Dateien über 32 MB. Bis 3.49.6 las der
  /// Editor sie statt des Originals, und das Speichern machte aus einem
  /// 48-MP-DNG ein 3-MP-JPEG (#248). HEIC und RAW wandelt jetzt das System
  /// in voller Grösse; was `package:image` selbst liest, kommt unverändert.
  Future<Uint8List?> _vollesBild() async {
    // Mit Server liegt das Original erst nach dem Holen hier.
    final datei = await widget.paths.bereit(widget.asset.relativePath);
    final endung = p.extension(datei.path).toLowerCase();
    final inhalt = await ImportService.inhaltskennung(datei, null);
    bool gewandelt(String? e) =>
        e != null &&
        (heicAndRawExtensions.contains(e) || nurMitVorschau.contains(e));
    if (gewandelt(endung) || gewandelt(inhalt)) {
      final werkzeuge = widget.bildwerkzeuge ?? Bildwerkzeuge.standard;
      final voll = await werkzeuge.convertToJpegBytes(
        datei,
        maxDimension: null,
        quality: 1.0,
      );
      if (voll != null) return voll;
      // PSD liest `package:image` auch selbst; HEIC und RAW nicht – dann
      // bleibt es bei „nicht lesbar“ statt bei der Vorschau.
    }
    return datei.readAsBytes();
  }

  Future<void> _load() async {
    if (widget.paths.istReferenziert(widget.asset.relativePath)) {
      setState(() {
        _loading = false;
        _error = AppTexte.of(context).katalogGrenzen;
      });
      return;
    }
    try {
      final bytes = await _vollesBild();
      // Nur zum Ermitteln der Abmessungen, einmal beim Öffnen – im
      // Hintergrund, denn das volle Original kann 48 MP haben.
      final decoded = bytes == null
          ? null
          : await compute(img.decodeImage, bytes);
      if (!mounted) return;
      if (bytes == null || decoded == null) {
        setState(() {
          _loading = false;
          _error = AppTexte.of(context).bearbBildNichtLesbar;
        });
        return;
      }
      setState(() {
        _currentBytes = bytes;
        _currentWidth = decoded.width;
        _currentHeight = decoded.height;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = AppTexte.of(context).bearbBildNichtLesbarFehler('$e');
        });
      }
    }
  }

  Future<void> _runEdit(Future<_ImageEditResult?> Function() operation) async {
    if (_processing) return;
    setState(() => _processing = true);
    final result = await operation();
    if (!mounted) return;
    setState(() {
      if (result != null) {
        _currentBytes = result.bytes;
        _currentWidth = result.width;
        _currentHeight = result.height;
        _geaendert = true;
      }
      _cropping = false;
      _cropRect = null;
      _straightenGrad = null;
      _perspektiveEcken = null;
      _gezogeneEcke = null;
      _retuscheBeenden();
      _processing = false;
    });
  }

  void _rotateLeft() =>
      _runEdit(() => compute(_rotateImageLeftIsolate, _currentBytes!));
  void _rotateRight() =>
      _runEdit(() => compute(_rotateImageRightIsolate, _currentBytes!));
  void _flipHorizontal() =>
      _runEdit(() => compute(_flipImageHorizontalIsolate, _currentBytes!));
  void _flipVertical() =>
      _runEdit(() => compute(_flipImageVerticalIsolate, _currentBytes!));

  void _startCrop() => setState(() => _cropping = true);

  void _startStraighten() => setState(() => _straightenGrad = 0);

  void _applyStraighten() {
    final grad = _straightenGrad;
    final bytes = _currentBytes;
    if (grad == null || bytes == null) return;
    if (grad == 0) {
      setState(() => _straightenGrad = null);
      return;
    }
    _runEdit(
      () => compute(_straightenImageIsolate, (bytes: bytes, grad: grad)),
    );
  }

  /// Öffnet die Perspektivkorrektur mit vier Ecken leicht innerhalb des
  /// Bildrands.
  ///
  /// Nicht genau in den Ecken: Dort liessen sie sich mit dem Zeiger kaum
  /// fassen, und der erste Griff ginge daneben.
  void _startPerspektive() {
    final scale = _displayScale;
    final w = _currentWidth, h = _currentHeight;
    if (scale == null || w == null || h == null) return;
    final bw = w * scale, bh = h * scale;
    const rand = 0.12;
    setState(
      () => _perspektiveEcken = [
        Offset(bw * rand, bh * rand),
        Offset(bw * (1 - rand), bh * rand),
        Offset(bw * (1 - rand), bh * (1 - rand)),
        Offset(bw * rand, bh * (1 - rand)),
      ],
    );
  }

  void _startRetusche() => setState(() => _retuscheStriche = []);

  /// Schliesst das Werkzeug „Objekt entfernen“ samt Vorschlag. Nur
  /// innerhalb von `setState` aufrufen.
  void _retuscheBeenden() {
    _retuscheStriche = null;
    _automaske = null;
    _automaskeBild?.dispose();
    _automaskeBild = null;
    _radierStriche = [];
    _radieren = false;
  }

  @override
  void dispose() {
    _automaskeBild?.dispose();
    super.dispose();
  }

  /// Sucht Kratzer und Staub und legt das Ergebnis als Vorschlag über das
  /// Bild – gefüllt wird erst mit „Anwenden“.
  Future<void> _sucheKratzer() async {
    final bytes = _currentBytes;
    if (bytes == null) return;
    final t = AppTexte.of(context);
    setState(() => _processing = true);
    final modelle = widget.modelsDir;
    final mitModell =
        modelle != null && KratzerModellService.isAvailable(modelle);
    try {
      final Kratzerfund fund;
      if (mitModell) {
        // Das Netz läuft über den Plattformkanal und damit nicht in einem
        // Isolat; dekodiert wird trotzdem dort.
        final bild = await compute(img.decodeImage, bytes);
        if (bild == null) throw StateError('nicht dekodierbar');
        final dienst = await KratzerModellService.load(modelle);
        try {
          fund = await dienst.suche(bild);
        } finally {
          await dienst.dispose();
        }
      } else {
        fund = await compute(_kratzerIsolate, bytes);
      }
      if (!mounted) return;
      if (fund.kratzer + fund.staub == 0) {
        setState(() => _processing = false);
        melde.hinweis(t.bearbKratzerKeine);
        return;
      }
      final rot = await _alsRoteFlaeche(fund.maske);
      if (!mounted) {
        rot.dispose();
        return;
      }
      setState(() {
        _automaske = fund.maske;
        _automaskeBild?.dispose();
        _automaskeBild = rot;
        _radierStriche = [];
        _processing = false;
      });
      melde.hinweis(
        mitModell
            ? t.bearbKratzerModellGefunden(fund.kratzer)
            : t.bearbKratzerGefunden(fund.kratzer, fund.staub),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      melde.fehler(t.bearbRetuscheFehler('$e'));
    }
  }

  /// Die Maske als halbdurchsichtiges Rot, in der Farbe der Pinselstriche.
  Future<ui.Image> _alsRoteFlaeche(img.Image maske) async {
    final punkte = await compute(rotePunkte, maske);
    final fertig = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      punkte,
      maske.width,
      maske.height,
      ui.PixelFormat.rgba8888,
      fertig.complete,
    );
    return fertig.future;
  }

  /// Führt die Objektentfernung aus.
  ///
  /// Läuft NICHT über `compute()`: Die ONNX-Anbindung geht über einen
  /// Plattformkanal und ist in einem Hintergrund-Isolat nicht erreichbar –
  /// dasselbe gilt für alle Modelle dieser App. Der Durchgang dauert
  /// gemessen rund 1,3 Sekunden; solange zeigt die Fläche ihren
  /// Warte-Schleier.
  Future<void> _applyRetusche() async {
    final striche = _retuscheStriche;
    final scale = _displayScale;
    final bytes = _currentBytes;
    final w = _currentWidth, h = _currentHeight;
    final modelle = widget.modelsDir;
    final auto = _automaske;
    if (striche == null ||
        (striche.isEmpty && auto == null) ||
        scale == null ||
        bytes == null ||
        w == null ||
        h == null ||
        modelle == null) {
      return;
    }

    setState(() => _processing = true);
    InpaintingService? dienst;
    try {
      final vorlage = await compute(retuscheVorbereiten, (
        bytes: bytes,
        breite: w,
        hoehe: h,
        automaske: auto,
        striche: striche,
        radiert: _radierStriche,
        massstab: scale,
        radius: (_pinselbreite / 2 / scale).clamp(1.0, 400.0).round(),
      ));
      if (vorlage == null) throw StateError('nicht dekodierbar');
      if (!mounted) return;

      dienst = await InpaintingService.load(modelle);
      final ergebnis = await dienst.entferne(vorlage.bild, vorlage.maske);
      if (ergebnis == null) {
        // Leere Maske. Frueher endete der Weg hier wortlos - und wortlos
        // nichts tun ist die Auskunft, die am teuersten zu deuten ist.
        if (mounted) {
          setState(() => _processing = false);
          melde.hinweis(AppTexte.of(context).bearbRetuscheNichtsMarkiert);
        }
        return;
      }
      final kodiert = (await compute(_encodeResult, ergebnis))!;
      if (!mounted) return;
      setState(() {
        _currentBytes = kodiert.bytes;
        _currentWidth = kodiert.width;
        _currentHeight = kodiert.height;
        _geaendert = true;
        _retuscheBeenden();
        _processing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      melde.fehler(AppTexte.of(context).bearbRetuscheFehler('$e'));
    } finally {
      await dienst?.dispose();
    }
  }

  void _applyPerspektive() {
    final ecken = _perspektiveEcken;
    final scale = _displayScale;
    final bytes = _currentBytes;
    if (ecken == null || scale == null || bytes == null) return;
    // Von Anzeige- in Bildkoordinaten.
    final inBild = [for (final e in ecken) Offset(e.dx / scale, e.dy / scale)];
    _runEdit(
      () => compute(_perspectiveImageIsolate, (bytes: bytes, ecken: inBild)),
    );
  }

  void _cancelCrop() => setState(() {
    _cropping = false;
    _cropRect = null;
  });

  void _applyCrop() {
    final rect = _cropRect;
    final scale = _displayScale;
    final bytes = _currentBytes;
    final width = _currentWidth;
    final height = _currentHeight;
    if (rect == null ||
        scale == null ||
        bytes == null ||
        width == null ||
        height == null) {
      return;
    }
    final x = (rect.left / scale).round().clamp(0, width - 1);
    final y = (rect.top / scale).round().clamp(0, height - 1);
    final w = (rect.width / scale).round().clamp(1, width - x);
    final h = (rect.height / scale).round().clamp(1, height - y);
    _runEdit(
      () => compute(_cropImageIsolate, (
        bytes: bytes,
        x: x,
        y: y,
        width: w,
        height: h,
      )),
    );
  }

  Future<void> _save() async {
    final currentBytes = _currentBytes;
    if (currentBytes == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppTexte.of(context).bearbSpeichernTitel),
        content: Text(AppTexte.of(context).bearbSpeichernText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppTexte.of(context).allgAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(AppTexte.of(context).allgSpeichern),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Vor dem await auflösen – danach ist der Kontext nicht mehr sicher.
    final nichtFinalisiert = AppTexte.of(context).bearbNichtFinalisiert;
    setState(() => _saving = true);
    try {
      final jpegBytes = await compute(_finalizeImageIsolate, currentBytes);
      if (jpegBytes == null) throw Exception(nichtFinalisiert);
      final speichern = widget.speichern;
      if (speichern != null) {
        await speichern(jpegBytes);
      } else {
        await speichereBearbeitung(
          db: widget.db,
          paths: widget.paths,
          asset: widget.asset,
          jpeg: jpegBytes,
          importe: ImportService(
            widget.db,
            widget.paths,
            bildwerkzeuge: widget.bildwerkzeuge,
          ),
        );
      }

      // Die Datei ist neu, und Flutter merkt sich dekodierte Bilder nach
      // dem Pfad. Seit #771 hat sie einen neuen Namen; Ansichten, die noch
      // den alten halten, zeigten ohne dieses Vergessen trotzdem das
      // ungedrehte Bild.
      vergissAlleBilder();

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        // Verbunden lehnt die Kopie das Speichern ab (#250); gesagt wird
        // dann, was es heisst, nicht die rohe Datenbankmeldung.
        melde.fehler(
          istServersperre(e)
              ? AppTexte.of(context).nurOhneServer
              : AppTexte.of(context).bearbSpeichernFehler('$e'),
        );
      }
    }
  }

  Widget _buildEditorArea() {
    final bytes = _currentBytes;
    final width = _currentWidth;
    final height = _currentHeight;
    if (bytes == null || width == null || height == null) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final imgW = width.toDouble();
        final imgH = height.toDouble();
        final scale =
            (constraints.maxWidth / imgW < constraints.maxHeight / imgH)
            ? constraints.maxWidth / imgW
            : constraints.maxHeight / imgH;
        final displayW = imgW * scale;
        final displayH = imgH * scale;
        _displayScale = scale;

        if (_cropping) {
          final v = _cropWert;
          _cropRect ??= v == null
              ? Rect.fromLTWH(
                  displayW * 0.1,
                  displayH * 0.1,
                  displayW * 0.8,
                  displayH * 0.8,
                )
              : mittigMitVerhaeltnis(v, Size(displayW, displayH));
        }

        return Center(
          child: SizedBox(
            width: displayW,
            height: displayH,
            child: Stack(
              children: [
                Image.memory(
                  bytes,
                  width: displayW,
                  height: displayH,
                  // In Anzeigegrösse dekodiert: Das volle Original eines
                  // 48-MP-Fotos wären knapp 200 MB Bildspeicher.
                  cacheWidth:
                      (displayW * MediaQuery.devicePixelRatioOf(context))
                          .ceil()
                          .clamp(1, width),
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                ),
                if (_cropping && _cropRect != null)
                  _CropOverlay(
                    imageSize: Size(displayW, displayH),
                    rect: _cropRect!,
                    verhaeltnis: _cropWert,
                    onChanged: (r) => setState(() => _cropRect = r),
                  ),
                // Beim Geradeziehen ein Gitter: Ein schiefer Horizont lässt
                // sich nur gegen eine Bezugslinie ausrichten, nach Gefühl
                // trifft man ihn nicht.
                if (_straightenGrad != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _AusrichtGitter(winkelGrad: _straightenGrad!),
                      ),
                    ),
                  ),
                if (_retuscheStriche != null)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (d) => setState(() {
                        if (_radieren) {
                          _radierStriche = [
                            ..._radierStriche,
                            [d.localPosition],
                          ];
                        } else {
                          _retuscheStriche = [
                            ..._retuscheStriche!,
                            [d.localPosition],
                          ];
                        }
                      }),
                      onPanUpdate: (d) => setState(() {
                        final alle = [
                          ...(_radieren ? _radierStriche : _retuscheStriche!),
                        ];
                        if (alle.isEmpty) return;
                        alle[alle.length - 1] = [...alle.last, d.localPosition];
                        if (_radieren) {
                          _radierStriche = alle;
                        } else {
                          _retuscheStriche = alle;
                        }
                      }),
                      child: CustomPaint(
                        painter: _RetuscheMaler(
                          _retuscheStriche!,
                          _pinselbreite,
                          vorschlag: _automaskeBild,
                          radiert: _radierStriche,
                        ),
                      ),
                    ),
                  ),
                if (_perspektiveEcken != null)
                  _EckenUeberlagerung(
                    ecken: _perspektiveEcken!,
                    groesse: Size(displayW, displayH),
                    gezogen: _gezogeneEcke,
                    onGriff: (i) => setState(() => _gezogeneEcke = i),
                    onZieht: (i, punkt) => setState(() {
                      final neu = [..._perspektiveEcken!];
                      neu[i] = Offset(
                        punkt.dx.clamp(0.0, displayW),
                        punkt.dy.clamp(0.0, displayH),
                      );
                      _perspektiveEcken = neu;
                    }),
                    onLoslassen: () => setState(() => _gezogeneEcke = null),
                  ),
                if (_processing)
                  const Positioned.fill(
                    child: ColoredBox(
                      color: Colors.black45,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildToolbar() {
    final tt = AppTexte.of(context);
    if (_straightenGrad != null) {
      return Row(
        children: [
          TextButton(
            onPressed: _processing
                ? null
                : () => setState(() => _straightenGrad = null),
            child: Text(
              tt.allgAbbrechen,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
          Expanded(
            child: Slider(
              value: _straightenGrad!,
              min: -15,
              max: 15,
              divisions: 300,
              label: '${_straightenGrad!.toStringAsFixed(1)}°',
              onChanged: _processing
                  ? null
                  : (v) => setState(() => _straightenGrad = v),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              '${_straightenGrad!.toStringAsFixed(1)}°',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          FilledButton(
            onPressed: _processing ? null : _applyStraighten,
            child: Text(tt.allgUebernehmen),
          ),
        ],
      );
    }
    if (_retuscheStriche != null) {
      return Row(
        children: [
          TextButton(
            onPressed: _processing ? null : () => setState(_retuscheBeenden),
            child: Text(
              tt.allgAbbrechen,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
          IconButton(
            tooltip: tt.bearbKratzerSuchen,
            color: Colors.white70,
            icon: const Icon(Icons.healing_outlined),
            onPressed: _processing ? null : _sucheKratzer,
          ),
          IconButton(
            tooltip: tt.bearbRadieren,
            color: Colors.white70,
            isSelected: _radieren,
            icon: const Icon(Icons.brush_outlined),
            selectedIcon: const Icon(Icons.auto_fix_off),
            onPressed: _processing
                ? null
                : () => setState(() => _radieren = !_radieren),
          ),
          IconButton(
            tooltip: tt.bearbRetuscheZurueck,
            color: Colors.white70,
            icon: const Icon(Icons.undo),
            onPressed:
                _processing ||
                    (_radieren ? _radierStriche : _retuscheStriche!).isEmpty
                ? null
                : () => setState(() {
                    if (_radieren) {
                      _radierStriche = _radierStriche.sublist(
                        0,
                        _radierStriche.length - 1,
                      );
                    } else {
                      _retuscheStriche = _retuscheStriche!.sublist(
                        0,
                        _retuscheStriche!.length - 1,
                      );
                    }
                  }),
          ),
          Expanded(
            child: Slider(
              value: _pinselbreite,
              min: 6,
              max: 120,
              label: tt.bearbPinselbreite,
              onChanged: _processing
                  ? null
                  : (v) => setState(() => _pinselbreite = v),
            ),
          ),
          FilledButton.icon(
            onPressed:
                _processing || (_retuscheStriche!.isEmpty && _automaske == null)
                ? null
                : _applyRetusche,
            icon: const Icon(Icons.auto_fix_high),
            label: Text(tt.bearbRetuscheAnwenden),
          ),
        ],
      );
    }
    if (_perspektiveEcken != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextButton.icon(
            onPressed: _processing
                ? null
                : () => setState(() => _perspektiveEcken = null),
            icon: const Icon(Icons.close, color: Colors.white70),
            label: Text(
              tt.allgAbbrechen,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
          const SizedBox(width: 24),
          FilledButton.icon(
            onPressed: _processing ? null : _applyPerspektive,
            icon: const Icon(Icons.check),
            label: Text(tt.bearbPerspektiveAnwenden),
          ),
        ],
      );
    }
    if (_cropping) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: SeitenverhaeltnisAuswahl(
              wert: _cropVerhaeltnis,
              getauscht: _cropGetauscht,
              beiWahl: _cropVerhaeltnisWaehlen,
              dunkel: true,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                onPressed: _processing ? null : _cancelCrop,
                icon: const Icon(Icons.close, color: Colors.white70),
                label: Text(
                  AppTexte.of(context).allgAbbrechen,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
              const SizedBox(width: 24),
              FilledButton.icon(
                onPressed: _processing ? null : _applyCrop,
                icon: const Icon(Icons.check),
                label: Text(AppTexte.of(context).bearbZuschneidenAnwenden),
              ),
            ],
          ),
        ],
      );
    }
    final t = AppTexte.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _toolButton(Icons.crop_outlined, t.bearbZuschneiden, _startCrop),
        _toolButton(Icons.straighten, t.bearbGeradeziehen, _startStraighten),
        _toolButton(Icons.transform, t.bearbPerspektive, _startPerspektive),
        // **Sichtbar, auch ohne Modell – aber abgeschaltet und mit
        // Begründung.** Vorher fiel der Knopf ganz weg, mit dem Argument,
        // ein Werkzeug, das beim Antippen nur „geht nicht" meldet, sei
        // schlechter als keines. Das Ergebnis war schlechter als beides:
        // In den Einstellungen steht ein Modell namens
        // „Objektentfernung (LaMa)", in der Bearbeitung gab es dazu
        // nichts zu sehen, und nirgends stand ein Zusammenhang. Wer das
        // Werkzeug suchte, fand eine leere Stelle. Dieselbe Regel wie
        // beim leeren Gesichter-Tab und bei der KI-Maske im Entwickeln:
        // sagen, was fehlt und wo es herkommt.
        _toolButton(
          Icons.auto_fix_high,
          _retuscheMoeglich
              ? t.bearbRetusche
              : '${t.bearbRetusche} – '
                    '${t.aufgModellNoetig(t.aufgLamaModell, t.aufgWoModelle)}',
          _startRetusche,
          aus: !_retuscheMoeglich,
        ),
        _toolButton(
          Icons.palette_outlined,
          _kolorierenMoeglich
              ? t.bearbKolorieren
              : '${t.bearbKolorieren} – '
                    '${t.aufgModellNoetig(t.aufgDdcolorModell, t.aufgWoModelle)}',
          _kolorieren,
          aus: !_kolorierenMoeglich,
        ),
        _toolButton(
          Icons.invert_colors,
          t.bearbNegativ,
          () => setState(() => _negativ = true),
        ),
        _toolButton(
          Icons.remove_red_eye_outlined,
          t.bearbRoteAugen,
          () => setState(() => _roteAugen = true),
        ),
        _toolButton(Icons.rotate_left, t.bearbLinksDrehen, _rotateLeft),
        _toolButton(Icons.rotate_right, t.bearbRechtsDrehen, _rotateRight),
        _toolButton(Icons.flip, t.bearbHorizontalSpiegeln, _flipHorizontal),
        _toolButton(
          Icons.flip,
          t.bearbVertikalSpiegeln,
          _flipVertical,
          quarterTurns: 1,
        ),
      ],
    );
  }

  /// Ob das Einfärben rechnen kann.
  bool get _kolorierenMoeglich =>
      widget.modelsDir != null &&
      KolorierService.isAvailable(widget.modelsDir!);

  /// Färbt das aktuelle Bild ein, siehe [KolorierService]. Wie jede andere
  /// Bearbeitung hier erst beim Speichern endgültig.
  Future<void> _kolorieren() async {
    final bytes = _currentBytes;
    final modelle = widget.modelsDir;
    if (bytes == null || modelle == null) return;
    setState(() => _processing = true);
    KolorierService? dienst;
    try {
      // Dekodieren und Kodieren im Hintergrund, wie bei der Retusche
      // (#434): Nur das Modell muss im Hauptisolat rechnen.
      final decoded = await compute(img.decodeImage, bytes);
      if (decoded == null) throw StateError('nicht dekodierbar');
      dienst = await KolorierService.load(modelle);
      final ergebnis = await dienst.faerbe(decoded);
      final kodiert = (await compute(_encodeResult, ergebnis))!;
      if (!mounted) return;
      setState(() {
        _currentBytes = kodiert.bytes;
        _currentWidth = kodiert.width;
        _currentHeight = kodiert.height;
        _geaendert = true;
        _processing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      melde.fehler(AppTexte.of(context).bearbKolorierenFehler('$e'));
    } finally {
      await dienst?.dispose();
    }
  }

  /// Ob die Objektentfernung ueberhaupt rechnen kann.
  bool get _retuscheMoeglich =>
      widget.modelsDir != null &&
      InpaintingService.isAvailable(widget.modelsDir!);

  Widget _toolButton(
    IconData icon,
    String tooltip,
    VoidCallback onPressed, {
    int quarterTurns = 0,
    bool aus = false,
  }) {
    return IconButton(
      tooltip: tooltip,
      color: Colors.white,
      // Ein abgeschalteter Knopf behaelt seinen Hinweistext: Genau dort
      // steht, warum er abgeschaltet ist.
      disabledColor: Colors.white24,
      icon: RotatedBox(quarterTurns: quarterTurns, child: Icon(icon)),
      onPressed: _processing || aus ? null : onPressed,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(AppTexte.of(context).bearbTitel),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.check),
              tooltip: AppTexte.of(context).allgSpeichern,
              onPressed:
                  _currentBytes == null ||
                      _processing ||
                      _negativ ||
                      _roteAugen ||
                      !_geaendert
                  ? null
                  : _save,
            ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.white70),
                ),
              )
            : _negativ
            ? NegativWerkzeug(
                bytes: _currentBytes!,
                fertig: (r) => setState(() {
                  _currentBytes = r.bytes;
                  _currentWidth = r.width;
                  _currentHeight = r.height;
                  _geaendert = true;
                  _negativ = false;
                }),
                abbrechen: () => setState(() => _negativ = false),
              )
            : _roteAugen
            ? RoteAugenWerkzeug(
                bytes: _currentBytes!,
                gesichterFinden: gesichtssuche(widget.modelsDir),
                fertig: (r) => setState(() {
                  _currentBytes = r.bytes;
                  _currentWidth = r.width;
                  _currentHeight = r.height;
                  _geaendert = true;
                  _roteAugen = false;
                }),
                abbrechen: () => setState(() => _roteAugen = false),
              )
            : Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: _buildEditorArea(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                    ),
                    child: _buildToolbar(),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Interaktives Zuschneide-Rechteck über einem Bild: vier Eck-Anfasser zum
/// Ändern der Größe, Ziehen innerhalb des Rechtecks zum Verschieben. Alle
/// Koordinaten sind lokal zum angezeigten (bereits skalierten) Bild.
class _CropOverlay extends StatelessWidget {
  final Size imageSize;
  final Rect rect;
  final ValueChanged<Rect> onChanged;

  /// Festes Seitenverhältnis (Breite durch Höhe) oder `null` für frei
  /// (#616). Mit Verhältnis bleibt beim Ziehen einer Ecke die
  /// gegenüberliegende stehen, und der Rahmen behält seine Form.
  final double? verhaeltnis;
  const _CropOverlay({
    required this.imageSize,
    required this.rect,
    required this.onChanged,
    this.verhaeltnis,
  });

  static const _handleSize = 24.0;
  static const _minSize = 40.0;

  Rect _clamp(Rect r) {
    final left = r.left.clamp(0.0, imageSize.width - _minSize);
    final top = r.top.clamp(0.0, imageSize.height - _minSize);
    final right = r.right.clamp(left + _minSize, imageSize.width);
    final bottom = r.bottom.clamp(top + _minSize, imageSize.height);
    return Rect.fromLTRB(left, top, right, bottom);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _CropMaskPainter(rect)),
          ),
        ),
        Positioned.fromRect(
          rect: rect,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanUpdate: (details) {
              var moved = rect.shift(details.delta);
              if (moved.left < 0) moved = moved.shift(Offset(-moved.left, 0));
              if (moved.top < 0) moved = moved.shift(Offset(0, -moved.top));
              if (moved.right > imageSize.width) {
                moved = moved.shift(Offset(imageSize.width - moved.right, 0));
              }
              if (moved.bottom > imageSize.height) {
                moved = moved.shift(Offset(0, imageSize.height - moved.bottom));
              }
              onChanged(moved);
            },
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
        ),
        _cornerHandle(
          Offset(rect.left, rect.top),
          (delta) => _clamp(
            Rect.fromLTRB(
              rect.left + delta.dx,
              rect.top + delta.dy,
              rect.right,
              rect.bottom,
            ),
          ),
        ),
        _cornerHandle(
          Offset(rect.right, rect.top),
          (delta) => _clamp(
            Rect.fromLTRB(
              rect.left,
              rect.top + delta.dy,
              rect.right + delta.dx,
              rect.bottom,
            ),
          ),
        ),
        _cornerHandle(
          Offset(rect.left, rect.bottom),
          (delta) => _clamp(
            Rect.fromLTRB(
              rect.left + delta.dx,
              rect.top,
              rect.right,
              rect.bottom + delta.dy,
            ),
          ),
        ),
        _cornerHandle(
          Offset(rect.right, rect.bottom),
          (delta) => _clamp(
            Rect.fromLTRB(
              rect.left,
              rect.top,
              rect.right + delta.dx,
              rect.bottom + delta.dy,
            ),
          ),
        ),
      ],
    );
  }

  Widget _cornerHandle(Offset at, Rect Function(Offset delta) resize) {
    final v = verhaeltnis;
    // Mit festem Verhältnis: die gegenüberliegende Ecke bleibt stehen.
    final rechts = at.dx > rect.center.dx, unten = at.dy > rect.center.dy;
    final fest = Offset(
      rechts ? rect.left : rect.right,
      unten ? rect.top : rect.bottom,
    );
    return Positioned(
      left: at.dx - _handleSize / 2,
      top: at.dy - _handleSize / 2,
      width: _handleSize,
      height: _handleSize,
      child: GestureDetector(
        onPanUpdate: (details) => onChanged(
          v == null
              ? resize(details.delta)
              : rahmenMitVerhaeltnis(
                  fest,
                  at + details.delta,
                  v,
                  imageSize,
                  mindest: _minSize,
                  rechts: rechts,
                  unten: unten,
                ),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.black26),
          ),
        ),
      ),
    );
  }
}

class _CropMaskPainter extends CustomPainter {
  final Rect hole;
  _CropMaskPainter(this.hole);

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final inner = Path()..addRect(hole);
    final mask = Path.combine(PathOperation.difference, outer, inner);
    canvas.drawPath(mask, Paint()..color = Colors.black54);
    canvas.drawRect(
      hole,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _CropMaskPainter oldDelegate) =>
      oldDelegate.hole != hole;
}

/// Ein mitgedrehtes Gitter über dem Bild.
///
/// Ohne Bezugslinie trifft man einen schiefen Horizont nicht: Das Auge
/// gleicht die Neigung des ganzen Bildes aus. Erst gegen ein Gitter sieht
/// man, wann eine Kante wirklich waagerecht steht.
class _AusrichtGitter extends CustomPainter {
  final double winkelGrad;
  const _AusrichtGitter({required this.winkelGrad});

  @override
  void paint(Canvas canvas, Size size) {
    final stift = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(winkelGrad * math.pi / 180);
    // Über die Diagonale hinaus zeichnen, damit die Linien beim Drehen
    // nicht vor dem Bildrand enden.
    final reichweite = math.sqrt(
      size.width * size.width + size.height * size.height,
    );
    const linien = 9;
    for (var i = 1; i < linien; i++) {
      final anteil = i / linien - 0.5;
      canvas.drawLine(
        Offset(-reichweite / 2, anteil * reichweite),
        Offset(reichweite / 2, anteil * reichweite),
        stift,
      );
      canvas.drawLine(
        Offset(anteil * reichweite, -reichweite / 2),
        Offset(anteil * reichweite, reichweite / 2),
        stift,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AusrichtGitter old) =>
      old.winkelGrad != winkelGrad;
}

/// Die vier ziehbaren Ecken der Perspektivkorrektur.
class _EckenUeberlagerung extends StatelessWidget {
  final List<Offset> ecken;
  final Size groesse;
  final int? gezogen;
  final void Function(int index) onGriff;
  final void Function(int index, Offset punkt) onZieht;
  final VoidCallback onLoslassen;

  const _EckenUeberlagerung({
    required this.ecken,
    required this.groesse,
    required this.gezogen,
    required this.onGriff,
    required this.onZieht,
    required this.onLoslassen,
  });

  /// Wie nah man an eine Ecke muss, um sie zu fassen.
  static const _fangradius = 28.0;

  int? _naechsteEcke(Offset punkt) {
    var beste = -1;
    var abstand = _fangradius;
    for (var i = 0; i < ecken.length; i++) {
      final d = (ecken[i] - punkt).distance;
      if (d < abstand) {
        abstand = d;
        beste = i;
      }
    }
    return beste < 0 ? null : beste;
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (d) {
          final i = _naechsteEcke(d.localPosition);
          if (i != null) onGriff(i);
        },
        onPanUpdate: (d) {
          final i = gezogen;
          if (i != null) onZieht(i, d.localPosition);
        },
        onPanEnd: (_) => onLoslassen(),
        child: CustomPaint(painter: _EckenMaler(ecken)),
      ),
    );
  }
}

class _EckenMaler extends CustomPainter {
  final List<Offset> ecken;
  const _EckenMaler(this.ecken);

  @override
  void paint(Canvas canvas, Size size) {
    final pfad = Path()..addPolygon(ecken, true);
    canvas.drawPath(
      pfad,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // Der Bereich ausserhalb des Vierecks wird abgedunkelt – so sieht man,
    // was nach dem Entzerren übrig bleibt.
    final aussen = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      pfad,
    );
    canvas.drawPath(aussen, Paint()..color = Colors.black54);

    for (final ecke in ecken) {
      canvas.drawCircle(ecke, 8, Paint()..color = Colors.white);
      canvas.drawCircle(
        ecke,
        8,
        Paint()
          ..color = Colors.black54
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EckenMaler old) => old.ecken != ecken;
}

/// Zeichnet die gemalten Retusche-Striche über dem Bild.
class _RetuscheMaler extends CustomPainter {
  final List<List<Offset>> striche;
  final double breite;

  /// Der Vorschlag der Kratzersuche, schon rot eingefärbt.
  final ui.Image? vorschlag;

  /// Herausgenommenes – wird aus Vorschlag und Strichen ausgespart.
  final List<List<Offset>> radiert;
  const _RetuscheMaler(
    this.striche,
    this.breite, {
    this.vorschlag,
    this.radiert = const [],
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Eine eigene Ebene, damit der Radierer wirklich ausspart: Mit
    // `BlendMode.clear` direkt auf der Leinwand fräße er das Foto mit.
    canvas.saveLayer(Offset.zero & size, Paint());
    if (vorschlag case final bild?) {
      canvas.drawImageRect(
        bild,
        Rect.fromLTWH(0, 0, bild.width.toDouble(), bild.height.toDouble()),
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.none,
      );
    }
    final stift = Paint()
      // Halbdurchsichtig, damit man sieht, was darunter liegt – man muss
      // beim Malen erkennen können, ob man das Objekt schon ganz erwischt
      // hat.
      ..color = const Color(0x99FF5252)
      ..style = PaintingStyle.stroke
      ..strokeWidth = breite
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final strich in striche) {
      if (strich.isEmpty) continue;
      if (strich.length == 1) {
        canvas.drawCircle(
          strich.first,
          breite / 2,
          Paint()..color = const Color(0x99FF5252),
        );
        continue;
      }
      final pfad = Path()..moveTo(strich.first.dx, strich.first.dy);
      for (final p in strich.skip(1)) {
        pfad.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(pfad, stift);
    }
    final radierer = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeWidth = breite
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final strich in radiert) {
      if (strich.isEmpty) continue;
      final pfad = Path()..moveTo(strich.first.dx, strich.first.dy);
      for (final p in strich.skip(1)) {
        pfad.lineTo(p.dx, p.dy);
      }
      if (strich.length == 1) {
        canvas.drawCircle(
          strich.first,
          breite / 2,
          Paint()..blendMode = BlendMode.clear,
        );
      } else {
        canvas.drawPath(pfad, radierer);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RetuscheMaler old) =>
      old.striche != striche ||
      old.breite != breite ||
      old.vorschlag != vorschlag ||
      old.radiert != radiert;
}
