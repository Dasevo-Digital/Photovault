import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:drift/drift.dart' show Value;
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/asset_display_path.dart' show lesbarerPfad;
import 'package:kern/services/automasken.dart';
import 'package:kern/services/bild_lesen.dart' show decodeImageBytes;
import 'package:kern/services/entwicklungswerte.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:uuid/uuid.dart';

import 'segmentation_service.dart';

export 'package:kern/services/automasken.dart';

/// **Automatische Masken suchen (#542)** – mit dem Segmentierungsmodell,
/// wo eines gebraucht wird (siehe `package:kern/services/automasken.dart`
/// für das, was ohne geht).
///
/// Gesucht wird immer auf der lesbaren Fassung des Fotos, unbeschnitten
/// und aufrecht ([ladeMaskenbild]) – im selben Rahmen, in dem alle Masken
/// liegen. So findet das Übertragen auf ein anderes Foto dieselbe Art
/// genauso wie der Knopf im Entwickeln, und der Zuschnitt eines Fotos
/// spielt keine Rolle. Das Ergebnis ist eine Graumaske wie die einer
/// KI-Auswahl; gerendert wird sie auf jedem System von denselben Wegen.

/// Antwortet auf Punkte mit einer Graumaske in der Grösse des Bildes, für
/// das sie vorbereitet wurde ([Segmentierer.bereite]).
typedef Maskenfrage = Future<img.Image> Function(Maskenpunkte punkte);

/// Das Modell hinter den automatischen Masken – im Betrieb SAM
/// ([SamSegmentierer]), in Prüfungen ein Ersatz.
abstract interface class Segmentierer {
  /// Rechnet die Einbettung von [bild] (der teure Teil) und gibt zurück,
  /// womit sich danach beliebig oft fragen lässt.
  Future<Maskenfrage> bereite(img.Image bild);
}

class SamSegmentierer implements Segmentierer {
  const SamSegmentierer(this.sam);

  final SegmentationService sam;

  @override
  Future<Maskenfrage> bereite(img.Image bild) async {
    final einbettung = await sam.encodeImage(bild);
    Offset punkt((double, double) p) =>
        Offset(p.$1 * bild.width, p.$2 * bild.height);
    return (punkte) async => maskToOriginalResolution(
      await sam.decodeMask(
        einbettung,
        foregroundPoints: [for (final p in punkte.vorne) punkt(p)],
        backgroundPoints: [for (final p in punkte.hinten) punkt(p)],
      ),
    );
  }
}

/// Wie die Suche ausging.
enum Automaskenausgang {
  gefunden,

  /// Die Art braucht das Segmentierungsmodell, und es ist nicht da.
  keinModell,

  /// Für „Personen“: Auf dem Foto ist kein Gesicht erkannt.
  keineGesichter,

  /// Gesucht, aber nichts gefunden (kein Himmel, eine leere Maske).
  nichtsGefunden,
}

typedef Automaskenergebnis = ({Automaskenausgang ausgang, img.Image? maske});

/// Unter so viel Fläche gilt eine Maske als leer.
const _leer = 0.002;

/// Sucht [art] auf [bild]. [gesichter] sind die erkannten Gesichter im
/// selben Rahmen; [frage] liefert das vorbereitete Modell erst, wenn es
/// gebraucht wird – der Himmel kommt ohne aus, und wer mehrere Arten auf
/// demselben Bild sucht, bereitet es nur einmal vor.
Future<Automaskenergebnis> erkenneAutomaske(
  Automaske art,
  img.Image bild, {
  List<Gesichtsrahmen> gesichter = const [],
  Future<Maskenfrage?> Function()? frage,
}) async {
  ({Automaskenausgang ausgang, img.Image? maske}) aus(
    Automaskenausgang a, [
    img.Image? m,
  ]) => (ausgang: a, maske: m);

  switch (art) {
    case Automaske.himmel:
      final m = await _imIsolat(himmelsmaske, bild);
      return m == null
          ? aus(Automaskenausgang.nichtsGefunden)
          : aus(Automaskenausgang.gefunden, m);
    case Automaske.motiv:
    case Automaske.hintergrund:
      final f = await frage?.call();
      if (f == null) return aus(Automaskenausgang.keinModell);
      final punkte = await _imIsolat(_motivpunkte, (bild, gesichter));
      final m = await f(punkte);
      if (maskenanteil(m) < _leer) return aus(Automaskenausgang.nichtsGefunden);
      return aus(
        Automaskenausgang.gefunden,
        art == Automaske.hintergrund ? umgekehrt(m) : m,
      );
    case Automaske.personen:
      final fragen = personenpunkte(gesichter);
      if (fragen.isEmpty) return aus(Automaskenausgang.keineGesichter);
      final f = await frage?.call();
      if (f == null) return aus(Automaskenausgang.keinModell);
      final m = vereinigt([for (final p in fragen) await f(p)]);
      if (maskenanteil(m) < _leer) return aus(Automaskenausgang.nichtsGefunden);
      return aus(Automaskenausgang.gefunden, m);
  }
}

/// Die lesbare Fassung von [asset], höchstens [kante] Punkte lang – das
/// Bild, auf dem automatische Masken gesucht werden. `null`, wenn sie
/// sich nicht lesen lässt.
///
/// Begrenzt, weil die Lesefassung eines JPEG das Original ist, auch mit
/// 48 MP: Das Modell rechnet ohnehin auf 1024 Punkten, und eine Maske
/// wird beim Rendern auf das Bild gezogen.
Future<img.Image?> ladeMaskenbild(
  StoragePaths paths,
  AssetData asset, {
  int kante = 2048,
}) async {
  final bytes = await (await paths.bereit(lesbarerPfad(asset))).readAsBytes();
  return _imIsolat(_verkleinert, (bytes, kante));
}

/// [arbeit] mit [wert] in einem eigenen Isolat. Eine eigene Funktion, damit
/// der Abschluss nichts mitnimmt als diese beiden: Ein Abschluss, der im
/// Rumpf einer grösseren Funktion entsteht, trägt deren ganzen Kontext –
/// mit Modell und Futures, die sich nicht in ein Isolat schicken lassen.
Future<R> _imIsolat<A, R>(R Function(A) arbeit, A wert) =>
    Isolate.run(() => arbeit(wert));

Uint8List _png(img.Image maske) => Uint8List.fromList(img.encodePng(maske));

Maskenpunkte _motivpunkte((img.Image, List<Gesichtsrahmen>) werte) =>
    motivpunkte(werte.$1, gesichter: werte.$2);

img.Image? _verkleinert((Uint8List, int) werte) {
  final (bytes, kante) = werte;
  final bild = decodeImageBytes(bytes);
  if (bild == null) return null;
  if (math.max(bild.width, bild.height) <= kante) return bild;
  return img.copyResize(
    bild,
    width: bild.width >= bild.height ? kante : null,
    height: bild.height > bild.width ? kante : null,
    interpolation: img.Interpolation.average,
  );
}

/// Die Gesichter von [assetId] als Rahmen für [erkenneAutomaske].
Future<List<Gesichtsrahmen>> gesichtsrahmen(
  AppDatabase db,
  String assetId,
) async => [
  for (final f in await db.facesForAsset(assetId))
    (x: f.boxX, y: f.boxY, b: f.boxW, h: f.boxH),
];

/// Die Regler einer Maske, wie sie eine [Automaskenvorgabe] trägt.
Map<String, double> maskenreglerVon(DevelopMaskData m) => {
  if (m.exposure != 0) 'exposure': m.exposure,
  'temperature': ?m.temperature,
  'tint': ?m.tint,
  if (m.contrast != 0) 'contrast': m.contrast,
  if (m.shadows != 0) 'shadows': m.shadows,
  if (m.highlights != 0) 'highlights': m.highlights,
  if (m.sharpness != 0) 'sharpness': m.sharpness,
  if (m.noiseReduction != 0) 'noiseReduction': m.noiseReduction,
  if (m.dehaze != 0) 'dehaze': m.dehaze,
  if (m.structure != 0) 'structure': m.structure,
  if (m.saturation != 0) 'saturation': m.saturation,
};

/// Die Regler aus einer [Automaskenvorgabe] zum Rendern.
DevelopAdjustments maskenregler(Map<String, double> r) => DevelopAdjustments(
  exposure: r['exposure'] ?? 0,
  temperature: r['temperature'],
  tint: r['tint'],
  contrast: r['contrast'] ?? 0,
  shadows: r['shadows'] ?? 0,
  highlights: r['highlights'] ?? 0,
  sharpness: r['sharpness'] ?? 0,
  noiseReduction: r['noiseReduction'] ?? 0,
  dehaze: r['dehaze'] ?? 0,
  structure: r['structure'] ?? 0,
  colorMixer: maskenmischer(r['saturation'] ?? 0),
);

/// Die Regler des Color Key (#616): eine Maske über dem Hintergrund, die
/// ihm die Farbe nimmt – das Motiv bleibt farbig.
const colorKeyRegler = {'saturation': -1.0};

/// Regler und Art für den Befehl [MaskeneinstellungAendern].
DevelopMasksCompanion maskenwerte(Map<String, double> r, Automaske art) =>
    DevelopMasksCompanion(
      exposure: Value(r['exposure'] ?? 0),
      temperature: Value(r['temperature']),
      tint: Value(r['tint']),
      contrast: Value(r['contrast'] ?? 0),
      shadows: Value(r['shadows'] ?? 0),
      highlights: Value(r['highlights'] ?? 0),
      sharpness: Value(r['sharpness'] ?? 0),
      noiseReduction: Value(r['noiseReduction'] ?? 0),
      dehaze: Value(r['dehaze'] ?? 0),
      structure: Value(r['structure'] ?? 0),
      saturation: Value(r['saturation'] ?? 0),
      automatik: Value(art.name),
    );

/// Die automatischen Masken von [assetId] als Vorgaben – zum Kopieren
/// einer Entwicklung.
Future<List<Automaskenvorgabe>> automaskenvorgabenVon(
  AppDatabase db,
  String assetId,
) async => [
  for (final m in await db.masksForAsset(assetId))
    if (Automaske.aus(m.automatik) case final art?)
      Automaskenvorgabe(art: art, name: m.label, regler: maskenreglerVon(m)),
];

/// Eine gefundene automatische Maske, deren Datei schon liegt, von der die
/// Datenbank aber noch nichts weiss ([uebernimmAutomasken]).
class Automaskenfund {
  const Automaskenfund(this.vorgabe, this.pfad);

  final Automaskenvorgabe vorgabe;
  final String pfad;
}

/// Sucht die automatischen Masken [vorgaben] auf [asset] und schreibt
/// ihre Dateien. Was sich nicht finden lässt (kein Himmel, keine Person,
/// kein Modell), fällt weg. Das Modell wird nur vorbereitet, wenn eine
/// Vorgabe es braucht, und dann einmal für alle.
Future<List<Automaskenfund>> findeAutomasken({
  required AppDatabase db,
  required StoragePaths paths,
  required AssetData asset,
  required List<Automaskenvorgabe> vorgaben,
  Segmentierer? segmentierer,
}) async {
  if (vorgaben.isEmpty) return const [];
  final bild = await ladeMaskenbild(paths, asset);
  if (bild == null) return const [];
  final gesichter = await gesichtsrahmen(db, asset.id);
  Future<Maskenfrage?>? bereit;
  Future<Maskenfrage?> frage() => bereit ??= () async {
    final s = segmentierer;
    return s == null ? null : await s.bereite(bild);
  }();
  final funde = <Automaskenfund>[];
  for (final v in vorgaben) {
    final e = await erkenneAutomaske(
      v.art,
      bild,
      gesichter: gesichter,
      frage: frage,
    );
    final maske = e.maske;
    if (maske == null) continue;
    final pfad = paths.maskRelativePath(const Uuid().v4());
    final datei = paths.absolute(pfad);
    await datei.parent.create(recursive: true);
    await datei.writeAsBytes(await _imIsolat(_png, maske));
    funde.add(Automaskenfund(v, pfad));
  }
  return funde;
}

/// Die Maskenebenen, mit denen [asset] nach dem Übertragen gerendert wird:
/// seine eigenen Masken, ausser den automatischen, die [funde] ersetzen,
/// und die Funde selbst.
Future<List<MaskAdjustmentLayer>> maskenebenenMit(
  AppDatabase db,
  StoragePaths paths,
  AssetData asset,
  List<Automaskenfund> funde,
) async {
  final ersetzt = {for (final f in funde) f.vorgabe.art};
  return [
    for (final m in await db.masksForAsset(asset.id))
      if (!ersetzt.contains(Automaske.aus(m.automatik)))
        MaskAdjustmentLayer(
          maskFilePath: (await paths.bereit(m.maskRelativePath)).path,
          adjustments: reglerAusMaske(m),
        ),
    for (final f in funde)
      MaskAdjustmentLayer(
        maskFilePath: paths.absolute(f.pfad).path,
        adjustments: maskenregler(f.vorgabe.regler),
      ),
  ];
}

/// Übernimmt [funde] für [asset]: legt die Dateien ab (verbunden zum
/// Server), löscht die bisherigen automatischen Masken derselben Arten
/// samt Datei und legt die neuen an – über Befehle, wie im Entwickeln.
///
/// **Ersetzt, nicht dazugelegt:** Wer eine Entwicklung mit Himmelsmaske
/// zweimal auf dasselbe Foto überträgt, hat danach eine Himmelsmaske, nicht
/// zwei übereinander. Gezeichnete Masken bleiben, wie sie sind.
Future<void> uebernimmAutomasken({
  required AppDatabase db,
  required StoragePaths paths,
  required AssetData asset,
  required List<Automaskenfund> funde,
  Future<bool> Function(String pfad)? dateiNochGebraucht,
}) async {
  if (funde.isEmpty) return;
  for (final f in funde) {
    await paths.abgelegt(f.pfad);
  }
  final ersetzt = {for (final f in funde) f.vorgabe.art};
  for (final m in await db.masksForAsset(asset.id)) {
    if (!ersetzt.contains(Automaske.aus(m.automatik))) continue;
    await db.fuehreAus(MaskeLoeschen(m.id));
    if (await (dateiNochGebraucht ?? db.varianteVerwendetDatei)(
      m.maskRelativePath,
    )) {
      continue;
    }
    final alt = paths.absolute(m.maskRelativePath);
    if (await alt.exists()) await alt.delete();
  }
  // Je eine Sekunde später angelegt: Die Zeit wird sekundengenau
  // gespeichert, und nach ihr liegen die Ebenen übereinander – in der
  // Reihenfolge der Vorgaben, nicht nach der zufälligen Kennung.
  final jetzt = DateTime.now();
  for (final (i, f) in funde.indexed) {
    final anlegen = MaskeAnlegen(
      asset.id,
      f.pfad,
      f.vorgabe.name,
      angelegt: jetzt.add(Duration(seconds: i)),
    );
    await db.fuehreAus(anlegen);
    await db.fuehreAus(
      MaskeneinstellungAendern(
        anlegen.id,
        maskenwerte(f.vorgabe.regler, f.vorgabe.art),
      ),
    );
  }
}
