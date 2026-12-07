import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/live_effekte.dart';
import 'package:path/path.dart' as p;

import '../state/library_state.dart';
import 'flugvideo.dart';
import 'hochskalieren_ablegen.dart';
import 'native_image_converter.dart';

export 'package:kern/services/live_effekte.dart' show LiveEffekt;

/// **Live-Effekte (#542): aus dem Video eines Live Photos eine neue
/// Aufnahme.**
///
/// Die Langzeitbelichtung mittelt die Bilder des Videos zu einem Foto
/// ([langzeitbelichtungAusJpegs]), der Abpraller spielt sie vorwärts und
/// rückwärts als kurzes Video ([abprallerFolge]). Das Ergebnis kommt als
/// Variante in den Stapel des Live Photos, das Hauptbild bleibt; Datum,
/// Ort, Beschreibung, Schlagwörter und Bewertung übernimmt es wie eine
/// Vergrösserung ([ordneHochskaliertEin]). Gerechnet wird hier, abgelegt
/// über den Import bzw. – mit Server – über das Hochladen.
///
/// **Nur so gross wie das Video.** Die Bilder kommen aus dem Video, nicht
/// aus dem Foto; ein Live Photo eines Telefons hat dort meist 1920 × 1440
/// Punkte, gegen 12 MP und mehr im Foto.

/// Unter diesem Schlüssel steht ein Live-Effekt in der Aufgabenleiste.
/// Fest, damit immer nur einer rechnet: Der Videoschreiber unter macOS
/// kann nur ein Video zugleich.
const liveEffektSchluessel = 'live-effekt';

/// Wie viele Bilder für [effekt] aus einem Video von [dauer] Sekunden
/// geholt werden, und wie gross.
///
/// Für die Langzeitbelichtung zwölf je Sekunde, höchstens 36: Mehr glättet
/// kaum sichtbar mehr, kostet aber je Bild gut eine Fünftelsekunde. Der
/// Abpraller braucht jedes Bild (30 je Sekunde), dafür kleiner – er wird
/// ohnehin eher angesehen als gedruckt.
({int anzahl, int maxKante}) liveBilder(LiveEffekt effekt, double? dauer) {
  final d = dauer == null || dauer <= 0 ? 3.0 : dauer.clamp(0.5, 10.0);
  return switch (effekt) {
    LiveEffekt.langzeitbelichtung => (
      anzahl: (d * 12).round().clamp(8, 36),
      maxKante: 1920,
    ),
    LiveEffekt.abpraller => (
      anzahl: (d * 30).round().clamp(8, 90),
      maxKante: 1280,
    ),
  };
}

/// Der Dateiname des Ergebnisses: der Name des Fotos mit [zusatz] in
/// Klammern – „IMG_1234 (Langzeitbelichtung).jpg“.
String liveEffektName(String fotoName, LiveEffekt effekt, String zusatz) {
  final stamm = p
      .basenameWithoutExtension(fotoName.replaceAll(RegExp(r'[/\\]'), '_'))
      .trim();
  final endung = effekt == LiveEffekt.abpraller ? '.mp4' : '.jpg';
  return '${stamm.isEmpty ? 'IMG' : stamm} ($zusatz)$endung';
}

/// Warum ein Live-Effekt nicht zustande kam – für die Meldung.
enum Livegrund {
  /// Zum Foto gibt es kein Video (mehr).
  ohneVideo,

  /// Das Video liess sich nicht lesen.
  unlesbar,

  /// Weder der Videoschreiber des Systems noch ffmpeg.
  keinVideoschreiber,

  /// Das Rechnen oder Schreiben ging schief.
  fehler,
}

class Livefehler implements Exception {
  const Livefehler(this.grund, [this.ursache]);

  final Livegrund grund;
  final Object? ursache;

  @override
  String toString() =>
      'pv_live_${grund.name}${ursache == null ? '' : ': $ursache'}';
}

/// Rechnet [effekt] aus den JPEG-Bildern [bilder] eines Live Photos und
/// schreibt das Ergebnis nach [ordner]. `null` nach einem Abbruch.
///
/// Die Langzeitbelichtung trägt danach Zeit, Zeitzone und Ort von [foto]
/// im EXIF, aber keine Kamera ([mitHochskalierangaben]): Die
/// Kameravorgabe, die der Import auf jedes Foto ihrer Kamera legt, käme
/// sonst ein zweites Mal auf schon entwickelte Bildpunkte.
Future<File?> rechneLiveEffekt(
  LiveEffekt effekt,
  List<Uint8List> bilder,
  Directory ordner, {
  required AssetData foto,
  bool Function()? abgebrochen,
  void Function(double anteil)? fortschritt,
  String? ffmpeg,
}) async {
  switch (effekt) {
    case LiveEffekt.langzeitbelichtung:
      final jpeg = await Isolate.run(() => langzeitbelichtungAusJpegs(bilder));
      if (jpeg == null) throw const Livefehler(Livegrund.unlesbar);
      if (abgebrochen?.call() ?? false) return null;
      fortschritt?.call(1);
      final datei = File(p.join(ordner.path, 'langzeitbelichtung.jpg'));
      await datei.writeAsBytes(mitHochskalierangaben(jpeg, foto), flush: true);
      return datei;
    case LiveEffekt.abpraller:
      final datei = File(p.join(ordner.path, 'abpraller.mp4'));
      final e = await schreibeAbpraller(
        bilder,
        datei,
        abbruch: abgebrochen,
        fortschritt: fortschritt,
        ffmpeg: ffmpeg,
      );
      return switch (e.ausgang) {
        Videoausgang.fertig => datei,
        Videoausgang.abgebrochen => null,
        Videoausgang.keinWerkzeug => throw const Livefehler(
          Livegrund.keinVideoschreiber,
        ),
        Videoausgang.fehler => throw Livefehler(Livegrund.fehler, e.meldung),
      };
  }
}

/// Schreibt [bilder] als Abpraller nach [ziel]: vorwärts, rückwärts, so
/// oft, dass es etwa sechs Sekunden werden (mindestens eine Runde).
///
/// Die Bilder werden erst für das Bild dekodiert, in dem sie stehen, und
/// danach wieder freigegeben: 90 Bilder zu 1280 × 960 hielten dekodiert
/// über 400 MB. Ohne Ton – rückwärts gespielt klänge er nach nichts.
Future<Videoergebnis> schreibeAbpraller(
  List<Uint8List> bilder,
  File ziel, {
  int bilderJeSekunde = 30,
  int? runden,
  bool Function()? abbruch,
  void Function(double anteil)? fortschritt,
  String? ffmpeg,
}) async {
  if (bilder.isEmpty) {
    return (ausgang: Videoausgang.fehler, meldung: 'frames=0');
  }
  final rundenzahl =
      runden ?? (6 * bilderJeSekunde / (2 * bilder.length)).round().clamp(1, 4);
  final folge = abprallerFolge(bilder.length, runden: rundenzahl);
  final erstes = await _dekodiere(bilder.first);
  final breite = erstes.width, hoehe = erstes.height;
  ui.Image? aktuell = erstes;
  var aktuellStelle = 0;
  try {
    return await schreibeFlugvideo(
      ziel: ziel,
      breite: breite,
      hoehe: hoehe,
      // So, dass genau ein Bild je Eintrag der Folge entsteht.
      dauer: Duration(
        microseconds: (folge.length * 1000000 / bilderJeSekunde).round(),
      ),
      bilderJeSekunde: bilderJeSekunde,
      vorBild: (t) async {
        final stelle = folge[(t * (folge.length - 1)).round()];
        if (stelle == aktuellStelle && aktuell != null) return;
        aktuell?.dispose();
        aktuell = null;
        aktuell = await _dekodiere(bilder[stelle]);
        aktuellStelle = stelle;
      },
      maleBild: (leinwand, flaeche, t) {
        final bild = aktuell;
        if (bild == null) return;
        paintImage(
          canvas: leinwand,
          rect: Offset.zero & flaeche,
          image: bild,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.medium,
        );
      },
      fortschritt: fortschritt,
      abbruch: abbruch,
      ffmpeg: ffmpeg,
    );
  } finally {
    aktuell?.dispose();
  }
}

Future<ui.Image> _dekodiere(Uint8List jpeg) async {
  final codec = await ui.instantiateImageCodec(jpeg);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

/// Rechnet [effekt] für das Live Photo [foto] und legt das Ergebnis als
/// Variante neben es – als Strom für die Aufgabenleiste (0 bis 100).
/// [zusatz] ist der Name des Effekts für den Dateinamen
/// ([liveEffektName]), [fertig] bekommt die Kennung der neuen Aufnahme.
///
/// Abbrechen wirkt vor dem Ablegen; was schon abgelegt wird, kommt zu
/// Ende (siehe [Hochskalierablage.abgebrochen]).
Stream<ImportProgress> liveEffektLauf(
  LibraryState library,
  AssetData foto,
  LiveEffekt effekt, {
  required String zusatz,
  void Function(String assetId)? fertig,
}) {
  final abbruch = Completer<void>();
  late final StreamController<ImportProgress> aus;
  Future<void>? lauf;
  aus = StreamController<ImportProgress>(
    onListen: () {
      lauf =
          _rechneUndLegeAb(
                library,
                foto,
                effekt,
                zusatz: zusatz,
                melde: (s) {
                  if (!abbruch.isCompleted) aus.add(s);
                },
                abgebrochen: () => abbruch.isCompleted,
                fertig: fertig,
              )
              .then<void>(
                (_) {},
                onError: (Object e, StackTrace s) {
                  if (!abbruch.isCompleted) aus.addError(e, s);
                },
              )
              // Nicht abwarten: Nach dem Kündigen wird `close` erst
              // erfüllt, wenn [lauf] es ist.
              .whenComplete(() => unawaited(aus.close()));
    },
    onCancel: () {
      if (!abbruch.isCompleted) abbruch.complete();
      return lauf;
    },
  );
  return aus.stream;
}

Future<void> _rechneUndLegeAb(
  LibraryState library,
  AssetData foto,
  LiveEffekt effekt, {
  required String zusatz,
  required void Function(ImportProgress stand) melde,
  required bool Function() abgebrochen,
  void Function(String assetId)? fertig,
}) async {
  const gesamt = 100;
  melde(ImportProgress(0, gesamt, currentFile: foto.originalFileName));
  final videoId = foto.linkedAssetId;
  final video = videoId == null ? null : await library.db.assetById(videoId);
  if (video == null || video.isTrashed) {
    throw const Livefehler(Livegrund.ohneVideo);
  }
  final datei = await library.paths.bereit(video.relativePath);
  final (:anzahl, :maxKante) = liveBilder(effekt, video.durationSeconds);
  final bilder = await NativeImageConverter.videobilder(
    datei,
    anzahl: anzahl,
    maxKante: maxKante,
  );
  if (bilder == null || bilder.isEmpty) {
    throw const Livefehler(Livegrund.unlesbar);
  }
  if (abgebrochen()) return;
  melde(ImportProgress(30, gesamt, currentFile: foto.originalFileName));
  final arbeit = await Directory.systemTemp.createTemp('pv_live_');
  try {
    final ergebnis = await rechneLiveEffekt(
      effekt,
      bilder,
      arbeit,
      foto: foto,
      abgebrochen: abgebrochen,
      fortschritt: (a) => melde(
        ImportProgress(
          30 + (a * 60).round(),
          gesamt,
          currentFile: foto.originalFileName,
        ),
      ),
    );
    if (ergebnis == null || abgebrochen()) return;
    final id = await library.legeAbgeleitetAb(
      Hochskalierablage.datei(
        originalId: foto.id,
        datei: ergebnis,
        name: liveEffektName(foto.originalFileName, effekt, zusatz),
        abgebrochen: abgebrochen,
      ),
    );
    if (id == null) return;
    fertig?.call(id);
    melde(ImportProgress(gesamt, gesamt, assetId: id, getan: 1));
  } finally {
    try {
      await arbeit.delete(recursive: true);
    } on FileSystemException {
      // Liegt im Temp-Ordner und wird dort ohnehin geräumt.
    }
  }
}
