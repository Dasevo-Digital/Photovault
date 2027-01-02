import 'dart:async';
import 'dart:math' as math;
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:image/image.dart' as img;

import 'hochskalieren.dart';
import 'tile_processor.dart';
import 'package:kern/services/jpeg_icc.dart';
import 'package:kern/services/model_catalog.dart';
import 'package:kern/services/modellthreads.dart';

/// Kapselt On-Device-Inferenz mit Real-ESRGAN x4 (siehe model_catalog.dart:
/// `neuralRestore`) für KI-Restaurierung (Hochskalieren + Entrauschen in
/// einem Durchgang, siehe RestoreQueueService/RestoreJobs). Anders als bei
/// SAM/CLIP EIN einzelnes Modell mit dynamischer Eingabegröße `[1,3,h,w]`,
/// Ausgabe `[1,3,4h,4w]` – siehe [restore] für die Kachel-Verarbeitung
/// (das Modell selbst kennt keine ganzen Fotos, nur einzelne Kacheln).
///
/// Real per Python `onnxruntime`-Benchmark auf diesem Gerät gemessen: eine
/// 512×512-Kachel dauert ~20,1s auf der CPU, ~4,8s mit dem CoreML Execution
/// Provider (2 von 1024 Graph-Knoten sind nicht CoreML-fähig und fallen auf
/// CPU zurück) – [load] fordert CoreML deshalb explizit an, mit CPU als
/// Fallback, falls CoreML auf dem jeweiligen Gerät nicht verfügbar ist.
/// Womit Real-ESRGAN rechnet: auf macOS mit CoreML, sonst auf der CPU.
///
/// **CoreML nur auf macOS.** Die Liste galt früher für alle Plattformen;
/// unter Linux und Windows lehnt das Plugin einen unbekannten Anbieter
/// aber ab, statt ihn zu überspringen („Provider is not supported:
/// CORE_ML“). Die KI-Restaurierung scheiterte dort schon beim Laden des
/// Modells – aufgefallen bei der Probe zu Issue #14 unter Linux.
List<OrtProvider> restaurierungsAnbieter({bool? macos}) => [
  if (macos ?? Platform.isMacOS) OrtProvider.CORE_ML,
  OrtProvider.CPU,
];

class RestoreService {
  RestoreService._(this._session);

  final OrtSession _session;

  /// Kantenlänge einer Kachel. Mit CoreML (macOS) 512, auf der CPU 256:
  /// Das Netz rechnet intern in vierfacher Grösse, und auf der CPU hält
  /// ONNX Runtime die Zwischenergebnisse einer 512er-Kachel gleichzeitig –
  /// gemessen bis 5,8 GB, worauf Linux die App auf einem Rechner mit 8 GB
  /// beendete.
  static int kachelGroesse({bool? macos}) =>
      (macos ?? Platform.isMacOS) ? 512 : 256;
  static const overlap = 16;
  static const scaleFactor = 4;

  static bool isAvailable(String modelsDir) =>
      ModelCatalog.dateiVollstaendig(modelsDir, 'real_esrgan_x4.onnx');

  static Future<RestoreService> load(String modelsDir) async {
    final ort = OnnxRuntime();
    final session = await ort.createSession(
      '$modelsDir/real_esrgan_x4.onnx',
      options: modelloptionen(providers: restaurierungsAnbieter()),
    );
    return RestoreService._(session);
  }

  /// Hochskaliert+entrauscht [source] um Faktor [scaleFactor] – läuft
  /// kachelweise (siehe [processInTiles]), typischerweise mehrere Minuten
  /// für ein reales Foto. [onProgress] meldet nach jeder Kachel
  /// `done`/`total` (für RestoreJobs.tilesDone/tilesTotal), [isCancelled]
  /// wird zwischen Kacheln geprüft.
  Future<img.Image> restore(
    img.Image source, {
    void Function(int done, int total)? onProgress,
    bool Function()? isCancelled,
  }) {
    return processInTiles(
      source,
      tileSize: kachelGroesse(),
      overlap: overlap,
      scaleFactor: scaleFactor,
      infer: (kachel) => _rechneKachel(_session, kachel),
      onProgress: onProgress,
      isCancelled: isCancelled,
    );
  }

  /// Startet die Restaurierung des JPEG [quelle] **in einem eigenen
  /// Isolat** und gibt den laufenden [Restaurierungslauf] zurück.
  ///
  /// **Warum ein eigenes Isolat** (Issue #14). Das Modell selbst rechnet
  /// nicht in Dart, aber alles darum herum: das Foto dekodieren, je Kachel
  /// 4,2 Millionen Bildpunkte auspacken und überblenden, am Ende ein Bild
  /// von 49 Megapixeln zusammensetzen und als JPEG schreiben. Auf dem
  /// Faden der Oberfläche stand die App dabei jedes Mal sekundenlang. Hier
  /// bekommt die Oberfläche nur noch den Fortschritt zu sehen; das Modell
  /// ruft das Isolat selbst über den Plattformkanal auf (seit Flutter 3.7
  /// aus Hintergrund-Isolaten erlaubt).
  Restaurierungslauf starteJpeg(
    Uint8List quelle, {
    int quality = 92,
    void Function(int done, int total)? onProgress,
  }) {
    return _starte(
      _session,
      quelle,
      quality: quality,
      onProgress: onProgress,
      art: (
        kachel: kachelGroesse(),
        overlap: overlap,
        massstab: scaleFactor,
        ziel: scaleFactor,
        vielfaches: 1,
        mindestkante: 0,
        staerke: 1.0,
      ),
    );
  }

  /// Rechnet das JPEG [quelle] auf das [faktor]-fache hoch – das Werkzeug
  /// „Hochskalieren“ (#500). Derselbe Lauf wie [starteJpeg], im selben
  /// Isolat und mit demselben Anhalten und Abbrechen; das Netz rechnet
  /// weiterhin vierfach, bei 2× und 3× wird jede Kachel gleich danach
  /// verkleinert (siehe [hochskaliereInKacheln], dort auch, warum nicht
  /// vorher).
  Restaurierungslauf starteHochskalieren(
    Uint8List quelle, {
    required int faktor,
    int quality = 92,
    void Function(int done, int total)? onProgress,
  }) {
    if (!hochskalierFaktoren.contains(faktor)) {
      throw ArgumentError.value(faktor, 'faktor');
    }
    return _starte(
      _session,
      quelle,
      quality: quality,
      onProgress: onProgress,
      art: (
        kachel: kachelGroesse(),
        overlap: overlap,
        massstab: scaleFactor,
        ziel: faktor,
        vielfaches: 1,
        mindestkante: 0,
        staerke: 1.0,
      ),
    );
  }

  Future<void> dispose() async {
    await _session.close();
  }
}

/// Was den einen Lauf vom anderen unterscheidet: Kachelgrösse und
/// Überlappung, wie stark das Netz vergrössert ([massstab]) und wie gross
/// das Ergebnis werden soll ([ziel], beim Hochskalieren auch kleiner als
/// das Netz, #500), auf welches Vielfache und welche Mindestkante eine
/// Kachel aufzufüllen ist, und wie viel vom Ergebnis über das Original
/// kommt (1 = alles).
typedef _Laufart = ({
  int kachel,
  int overlap,
  int massstab,
  int ziel,
  int vielfaches,
  int mindestkante,
  double staerke,
});

/// **KI-Entrauschen** mit NAFNet (siehe model_catalog.dart: `entrauschen`,
/// #275) – derselbe Weg wie [RestoreService]: kachelweise in einem eigenen
/// Isolat, nur ohne Vergrösserung. Die Kanten jeder Kachel werden auf ein
/// Vielfaches von 16 aufgefüllt (das verlangt der Export), danach wieder
/// abgeschnitten.
///
/// **Stärke.** NAFNet ist auf das Rauschen von fünf Telefonen trainiert und
/// glättet feine Strukturen mit – an einem rauschfreien Testbild kamen nur
/// 28 dB zurück. Das Ergebnis wird deshalb mit dem Original gemischt; der
/// Regler steht anfangs auf 70 %.
///
/// **Nur auf der CPU.** Mit CoreML und dynamischer Eingabe dauerte eine
/// Kachel von 512 Pixeln 42 bis 52 s statt 0,5 s.
class Entrauschdienst {
  Entrauschdienst._(this._session);

  final OrtSession _session;

  static const datei = 'denoise_nafnet_sidd_w32.onnx';
  static const kachelGroesse = 512;
  static const overlap = 32;

  static bool isAvailable(String modelsDir) =>
      ModelCatalog.dateiVollstaendig(modelsDir, datei);

  static Future<Entrauschdienst> load(String modelsDir) async {
    final session = await OnnxRuntime().createSession(
      '$modelsDir/$datei',
      options: modelloptionen(providers: [OrtProvider.CPU]),
    );
    return Entrauschdienst._(session);
  }

  /// Entrauscht das JPEG [quelle] in einem eigenen Isolat; [staerke] von 0
  /// bis 1 mischt das Ergebnis über das Original.
  Restaurierungslauf starteJpeg(
    Uint8List quelle, {
    double staerke = 0.7,
    int quality = 92,
    void Function(int done, int total)? onProgress,
  }) => _starte(
    _session,
    quelle,
    quality: quality,
    onProgress: onProgress,
    art: (
      kachel: kachelGroesse,
      overlap: overlap,
      massstab: 1,
      ziel: 1,
      vielfaches: 16,
      mindestkante: 0,
      staerke: staerke.clamp(0.0, 1.0),
    ),
  );

  Future<void> dispose() async {
    await _session.close();
  }
}

/// **KI-Schärfen** mit NAFNet gegen Bewegungsunschärfe (siehe
/// model_catalog.dart: `schaerfen`, #616) – derselbe Lauf wie beim
/// Entrauschen: kachelweise im eigenen Isolat, ohne Vergrösserung, die
/// Kacheln auf ein Vielfaches von 16 aufgefüllt, und wie dort nur auf der
/// CPU. Anders als beim Entrauschen wird nicht gemischt: Das Ergebnis ist
/// eine eigene Variante, das Original bleibt daneben.
///
/// Der Export aus dem OpenCV Model Zoo nennt die Namen seiner Ein- und
/// Ausgabe nicht; [_rechneKachel] nimmt die, die die Sitzung meldet.
class Schaerfdienst {
  Schaerfdienst._(this._session);

  final OrtSession _session;

  static const datei = 'deblur_nafnet_2025may.onnx';
  static const kachelGroesse = 512;
  static const overlap = 32;

  /// So lang muss jede Kante einer Kachel mindestens sein. Der Export
  /// mittelt in seiner Kanal-Aufmerksamkeit über ein festes Fenster von
  /// 384 Pixeln (die „lokale“ Fassung von NAFNet für Bilder grösser als
  /// das Training); eine schmalere Kachel bricht im Modell ab („Cannot use
  /// 'edge' mode to pad dimension with a value of 0“). So geschehen beim
  /// ersten Lauf mit dem echten Modell: Ein 1024 px breites Bild zerfiel
  /// in Kacheln von 368 px. Kleinere Kacheln werden deshalb wie beim
  /// Vielfachen von 16 mit den Randpixeln aufgefüllt.
  static const mindestkante = 384;

  static bool isAvailable(String modelsDir) =>
      ModelCatalog.dateiVollstaendig(modelsDir, datei);

  static Future<Schaerfdienst> load(String modelsDir) async {
    final session = await OnnxRuntime().createSession(
      '$modelsDir/$datei',
      options: modelloptionen(providers: [OrtProvider.CPU]),
    );
    return Schaerfdienst._(session);
  }

  /// Schärft das JPEG [quelle] in einem eigenen Isolat.
  Restaurierungslauf starteJpeg(
    Uint8List quelle, {
    int quality = 92,
    void Function(int done, int total)? onProgress,
  }) => _starte(
    _session,
    quelle,
    quality: quality,
    onProgress: onProgress,
    art: (
      kachel: kachelGroesse,
      overlap: overlap,
      massstab: 1,
      ziel: 1,
      vielfaches: 16,
      mindestkante: mindestkante,
      staerke: 1.0,
    ),
  );

  Future<void> dispose() async {
    await _session.close();
  }
}

Restaurierungslauf _starte(
  OrtSession session,
  Uint8List quelle, {
  required int quality,
  required _Laufart art,
  void Function(int done, int total)? onProgress,
}) {
  final post = ReceivePort();
  final lauf = Restaurierungslauf._();
  unawaited(
    Isolate.spawn(
      _restaurierungImIsolat,
      (
        token: RootIsolateToken.instance!,
        session: session,
        jpeg: TransferableTypedData.fromList([quelle]),
        qualitaet: quality,
        art: art,
        antwort: post.sendPort,
      ),
      onError: post.sendPort,
      onExit: post.sendPort,
      debugName: 'KI-Restaurierung',
    ).catchError((Object e) {
      post.close();
      lauf._fertig.completeError(e);
      return Isolate.current;
    }),
  );
  Uint8List? ergebnis;
  Object? fehler;
  post.listen((nachricht) {
    switch (nachricht) {
      case SendPort p:
        lauf._verbinde(p);
      case ('fortschritt', int fertig, int gesamt):
        onProgress?.call(fertig, gesamt);
      case ('fertig', Uint8List daten):
        ergebnis = daten;
        if (!lauf._fertig.isCompleted) lauf._fertig.complete(ergebnis);
      case ('fertig', null):
        if (!lauf._fertig.isCompleted) lauf._fertig.complete(null);
      case [final meldung, final stapel]:
        // Ein unbehandelter Fehler im Isolat kommt als Paar aus
        // Meldung und Stapel an (onError).
        fehler = StateError('$meldung\n$stapel');
      case null:
        // onExit: Das Isolat ist beendet – mit oder ohne Ergebnis.
        post.close();
        if (lauf._fertig.isCompleted) return;
        if (fehler != null) {
          lauf._fertig.completeError(fehler!);
        } else {
          lauf._fertig.complete(ergebnis);
        }
    }
  });
  return lauf;
}

/// EIN Forward-Pass für eine einzelne Kachel. try/finally analog zu
/// SegmentationService.encodeImage/decodeMask: stellt sicher, dass die
/// (bei 512×512 rund 3 MB großen) Ein-/Ausgabe-Tensoren auch bei einem
/// Fehler mitten im Aufruf disposed werden.
///
/// Frei stehend statt als Methode: Das Isolat aus
/// [RestoreService.restoreJpeg] hat nur die Sitzung, nicht den Dienst.
Future<img.Image> _rechneKachel(
  OrtSession session,
  img.Image kachel, {
  int massstab = RestoreService.scaleFactor,
  int vielfaches = 1,
  int mindestkante = 0,
}) async {
  final tile = fuelleAuf(kachel, vielfaches, mindestkante: mindestkante);
  final width = tile.width;
  final height = tile.height;
  final ebene = width * height;
  final chw = Float32List(3 * ebene);
  // Aus den Bytes statt über ein Pixel-Objekt je Punkt.
  final rgb = rgbBytes(tile);
  for (var i = 0; i < ebene; i++) {
    chw[i] = rgb[i * 3] / 255.0;
    chw[ebene + i] = rgb[i * 3 + 1] / 255.0;
    chw[2 * ebene + i] = rgb[i * 3 + 2] / 255.0;
  }

  final inputTensor = await OrtValue.fromList(chw, [1, 3, height, width]);
  final liveTensors = <OrtValue>{inputTensor};
  try {
    final outputs = await session.run({
      eingabename(session.inputNames): inputTensor,
    });
    liveTensors.addAll(outputs.values);
    final ausgabe = outputs[ausgabename(session.outputNames)];
    if (ausgabe == null) throw StateError('pv_modell_ausgabe');
    final outputRaw = await ausgabe.asFlattenedList();

    final outWidth = width * massstab;
    final outHeight = height * massstab;
    final channelSize = outWidth * outHeight;
    // Getypt lesen, wenn die Plattform getypt liefert (macOS, Linux):
    // Dann kostet jeder Wert keine Umwandlung über `num`.
    final werte = outputRaw is Float32List
        ? outputRaw
        : Float32List.fromList([
            for (final v in outputRaw) (v as num).toDouble(),
          ]);
    int kanal(double v) => (v * 255).round().clamp(0, 255);
    // Gleich in der Grösse der ungefüllten Kachel und direkt in die Bytes
    // des Bildes: kein setPixelRgb je Punkt, kein zweiter Zuschnitt.
    final breite = kachel.width * massstab;
    final hoehe = kachel.height * massstab;
    final aus = Uint8List(breite * hoehe * 3);
    for (var y = 0; y < hoehe; y++) {
      final rowBase = y * outWidth;
      final ziel = y * breite * 3;
      for (var x = 0; x < breite; x++) {
        final pixelIdx = rowBase + x;
        final o = ziel + x * 3;
        aus[o] = kanal(werte[pixelIdx]);
        aus[o + 1] = kanal(werte[channelSize + pixelIdx]);
        aus[o + 2] = kanal(werte[2 * channelSize + pixelIdx]);
      }
    }
    return img.Image.fromBytes(
      width: breite,
      height: hoehe,
      bytes: aus.buffer,
      numChannels: 3,
    );
  } finally {
    for (final v in liveTensors) {
      try {
        await v.dispose();
      } catch (_) {
        // Bereits disposed – bestmöglich.
      }
    }
  }
}

/// Der Name der Eingabe: `input` wie bei den Exporten von Real-ESRGAN und
/// dem Entrauschen, oder – hat das Modell genau eine anders benannte, wie
/// der Export des KI-Schärfens (#616) – deren Name.
@visibleForTesting
String eingabename(List<String> namen) =>
    namen.length == 1 ? namen.single : 'input';

/// Wie [eingabename] für die Ausgabe.
@visibleForTesting
String ausgabename(List<String> namen) =>
    namen.length == 1 ? namen.single : 'output';

/// Eine laufende Restaurierung im Hintergrund – siehe
/// [RestoreService.starteJpeg].
///
/// **Anhalten heisst warten, nicht verwerfen.** Die Warteschlange hält
/// den Lauf an, sobald jemand die App bedient, und lässt ihn nach einer
/// ruhigen Phase weiterlaufen. Vorher wurde ein Auftrag dabei verworfen
/// und von vorn eingereiht – bei rund 60 Kacheln je Foto und gut fünf
/// Minuten Rechenzeit wurde er so nie fertig, solange jemand mit der App
/// arbeitete. Jetzt endet die laufende Kachel, und das Isolat wartet mit
/// allem schon Gerechneten auf [fortsetzen].
class Restaurierungslauf {
  Restaurierungslauf._();

  final _fertig = Completer<Uint8List?>();
  SendPort? _isolat;
  final _vorher = <String>[];

  /// Das Ergebnis als JPEG – `null`, wenn sich die Quelle nicht dekodieren
  /// liess oder der Lauf abgebrochen wurde.
  Future<Uint8List?> get ergebnis => _fertig.future;

  void pausieren() => _sende('pause');
  void fortsetzen() => _sende('weiter');
  void abbrechen() => _sende('abbrechen');

  void _verbinde(SendPort p) {
    _isolat = p;
    for (final n in _vorher) {
      p.send(n);
    }
    _vorher.clear();
  }

  // Was vor dem Start des Isolats kommt, wird nachgereicht – ein „Pause“
  // in der ersten Millisekunde ginge sonst verloren.
  void _sende(String n) => _isolat == null ? _vorher.add(n) : _isolat!.send(n);
}

class _Abgebrochen implements Exception {}

/// Der Lauf im Isolat – siehe [RestoreService.starteJpeg],
/// [RestoreService.starteHochskalieren] und [Entrauschdienst.starteJpeg].
Future<void> _restaurierungImIsolat(
  ({
    RootIsolateToken token,
    OrtSession session,
    TransferableTypedData jpeg,
    int qualitaet,
    _Laufart art,
    SendPort antwort,
  })
  a,
) async {
  BackgroundIsolateBinaryMessenger.ensureInitialized(a.token);
  final eingang = ReceivePort();
  a.antwort.send(eingang.sendPort);
  var abgebrochen = false;
  var pausiert = false;
  Completer<void>? weiter;
  final abo = eingang.listen((m) {
    switch (m) {
      case 'pause':
        pausiert = true;
      case 'weiter' || 'abbrechen':
        pausiert = false;
        if (m == 'abbrechen') abgebrochen = true;
        weiter?.complete();
        weiter = null;
    }
  });
  try {
    final jpeg = await rechneLauf(
      a.jpeg.materialize().asUint8List(),
      kachel: a.art.kachel,
      overlap: a.art.overlap,
      massstab: a.art.massstab,
      ziel: a.art.ziel,
      vielfaches: a.art.vielfaches,
      staerke: a.art.staerke,
      qualitaet: a.qualitaet,
      netz: (kachel) async {
        // Vor jeder Kachel: angehalten wird zwischen zwei Kacheln, nie
        // mitten in einer.
        while (pausiert && !abgebrochen) {
          await (weiter ??= Completer<void>()).future;
        }
        if (abgebrochen) throw _Abgebrochen();
        return _rechneKachel(
          a.session,
          kachel,
          massstab: a.art.massstab,
          vielfaches: a.art.vielfaches,
          mindestkante: a.art.mindestkante,
        );
      },
      onProgress: (fertig, gesamt) =>
          a.antwort.send(('fortschritt', fertig, gesamt)),
      isCancelled: () => abgebrochen,
    );
    // Isolate.exit statt send: Der Kanal zur Plattform hält einen eigenen
    // Port offen, und ein Isolat mit offenem Port endet nie von selbst.
    // Mit `send` und `return` lief es weiter, und das Ergebnis kam nie an.
    // Das JPEG selbst, nicht in TransferableTypedData: Isolate.exit
    // übergibt es ohne Kopie, der Umweg kopierte es einmal mehr.
    Isolate.exit(a.antwort, ('fertig', abgebrochen ? null : jpeg));
  } on _Abgebrochen {
    Isolate.exit(a.antwort, ('fertig', null));
  } finally {
    await abo.cancel();
    eingang.close();
  }
}

/// Was im Isolat eines Laufs geschieht – ohne Isolat und ohne Modell, das
/// [netz] einsetzt: das JPEG [jpeg] dekodieren, kachelweise rechnen (siehe
/// [hochskaliereInKacheln]), beim Entrauschen nach [staerke] mischen und
/// wieder als JPEG schreiben. `null`, wenn sich [jpeg] nicht dekodieren
/// liess oder [isCancelled] den Lauf abbrach.
///
/// **Mit dem Farbprofil der Vorlage.** Die Vorlage kommt am Mac aus dem
/// Entwickeln in Display P3, mit eingebettetem Profil (siehe
/// `ImageConverter.swift`). Das Netz rechnet nur mit den Zahlen; das
/// Ergebnis wurde bis hierher ohne Profil geschrieben und damit als sRGB
/// gelesen – jede Restaurierung, jedes Entrauschen und jede Vergrösserung
/// eines P3-Fotos kam blasser heraus. Das Profil geht jetzt Teil für Teil
/// mit ([JpegIcc]), auch eines, das über mehrere Anhänge reicht.
@visibleForTesting
Future<Uint8List?> rechneLauf(
  Uint8List jpeg, {
  required int kachel,
  required int overlap,
  required int massstab,
  required int ziel,
  required Future<img.Image> Function(img.Image kachel) netz,
  int vielfaches = 1,
  double staerke = 1,
  int qualitaet = 92,
  void Function(int done, int total)? onProgress,
  bool Function()? isCancelled,
}) async {
  final quelle = img.decodeJpg(jpeg);
  if (quelle == null) return null;
  Uint8List? profil;
  try {
    profil = JpegIcc.lesen(jpeg);
  } on FormatException {
    // Ein kaputtes Profil hält das Ergebnis nicht auf; es kommt dann ohne.
    profil = null;
  }
  final ergebnis = await hochskaliereInKacheln(
    quelle,
    tileSize: kachel,
    overlap: overlap,
    modellfaktor: massstab,
    zielfaktor: ziel,
    vielfaches: vielfaches,
    infer: netz,
    onProgress: onProgress,
    isCancelled: isCancelled,
  );
  if (isCancelled?.call() ?? false) return null;
  if (staerke < 1 && massstab == 1) {
    mische(quelle, ergebnis, staerke);
  }
  ergebnis.iccProfile = null;
  final aus = img.encodeJpg(ergebnis, quality: qualitaet);
  return profil == null ? aus : JpegIcc.schreiben(aus, profil);
}

/// Legt [ergebnis] mit [staerke] über [original] – in [ergebnis]. Beide
/// gleich gross.
@visibleForTesting
void mische(img.Image original, img.Image ergebnis, double staerke) {
  final rest = 1 - staerke;
  for (final p in ergebnis) {
    final o = original.getPixel(p.x, p.y);
    p
      ..r = (p.r * staerke + o.r * rest).round()
      ..g = (p.g * staerke + o.g * rest).round()
      ..b = (p.b * staerke + o.b * rest).round();
  }
}

/// Füllt [kachel] rechts und unten auf ein Vielfaches von [vielfaches]
/// und mindestens auf [mindestkante] je Kante auf – mit den Randpixeln,
/// nicht mit Schwarz, sonst sähe das Netz eine Kante, die es nicht gibt.
/// Passt sie schon, kommt sie selbst zurück.
@visibleForTesting
img.Image fuelleAuf(img.Image kachel, int vielfaches, {int mindestkante = 0}) {
  int auf(int n) =>
      (math.max(n, mindestkante) + vielfaches - 1) ~/ vielfaches * vielfaches;
  final breite = auf(kachel.width);
  final hoehe = auf(kachel.height);
  if (breite == kachel.width && hoehe == kachel.height) return kachel;
  final aus = img.Image(width: breite, height: hoehe);
  for (var y = 0; y < hoehe; y++) {
    for (var x = 0; x < breite; x++) {
      aus.setPixel(
        x,
        y,
        kachel.getPixel(
          math.min(x, kachel.width - 1),
          math.min(y, kachel.height - 1),
        ),
      );
    }
  }
  return aus;
}
