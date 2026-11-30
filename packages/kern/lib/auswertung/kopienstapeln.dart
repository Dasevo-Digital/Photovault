import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../berechne.dart';
import '../db/database.dart';
import '../protokoll.dart';
import '../services/asset_display_path.dart';
import '../services/messengerkopien.dart';
import '../services/storage_paths.dart';

/// Sucht Messenger-Kopien und legt sie unter ihr Original (#513). Gibt
/// zurück, wie viele Kopien dazukamen.
///
/// Ohne [nur] über die ganze Bibliothek: beim Einschalten und beim Öffnen.
/// Mit [nur] für die Aufnahmen, die gerade eine Bildeinbettung bekommen
/// haben ([EinbettungsAbfragen.nimmNeueEinbettungen]) – in beide
/// Richtungen, denn die Kopie kann vor ihrem Original ankommen: Eine neue
/// Kopie sucht unter allen Originalen, ein neues Original unter allen
/// Kopien.
///
/// Nur wer die Bilddateien hat, stapelt: Im verbundenen Betrieb tut es der
/// Server, und die Kopie des Geräts erfährt es über den Abgleich.
/// Gestapelt wird nur, solange der Schalter für die Formatstapel an ist.
Future<int> stapleMessengerKopien(
  AppDatabase db,
  StoragePaths pfade, {
  Set<String>? nur,
}) async {
  if (db.umleitung != null || !await db.formateStapeln()) return 0;
  if (nur != null && nur.isEmpty) return 0;
  final kandidaten = await db.kopiekandidaten();
  if (kandidaten.isEmpty) return 0;
  final originale = await db.kopieoriginale();
  if (originale.isEmpty) return 0;
  final einbettungen = await db.einbettungenImSpeicher();

  List<Kopiebild> mitVektor(
    Iterable<({String id, int breite, int hoehe})> bilder,
  ) => [
    for (final b in bilder)
      if (einbettungen[b.id] case final v?)
        (id: b.id, breite: b.breite, hoehe: b.hoehe, vektor: v),
  ];

  final suchen = <Kopiesuche>[];
  if (nur == null) {
    suchen.add(Kopiesuche(mitVektor(kandidaten), mitVektor(originale)));
  } else {
    final neueKopien = mitVektor(kandidaten.where((k) => nur.contains(k.id)));
    final neueOriginale = mitVektor(originale.where((o) => nur.contains(o.id)));
    if (neueKopien.isNotEmpty) {
      suchen.add(Kopiesuche(neueKopien, mitVektor(originale)));
    }
    if (neueOriginale.isNotEmpty) {
      suchen.add(Kopiesuche(mitVektor(kandidaten), neueOriginale));
    }
  }
  final vorschlaege =
      <String, List<({String original, double aehnlichkeit})>>{};
  for (final suche in suchen) {
    if (suche.kopien.isEmpty || suche.originale.isEmpty) continue;
    for (final p in await berechne(kopiepaare, suche)) {
      (vorschlaege[p.kopie] ??= []).add((
        original: p.original,
        aehnlichkeit: p.aehnlichkeit,
      ));
    }
  }
  if (vorschlaege.isEmpty) return 0;

  final abdruecke = <String, _Abdruck?>{};
  Future<_Abdruck?> abdruck(String id) async {
    if (abdruecke.containsKey(id)) return abdruecke[id];
    final a = await db.assetById(id);
    final ergebnis = a == null ? null : await _abdruckVon(a, pfade);
    abdruecke[id] = ergebnis;
    return ergebnis;
  }

  final paare = <({String kopie, String original})>[];
  for (final MapEntry(key: kopie, value: liste) in vorschlaege.entries) {
    final eigener = await abdruck(kopie);
    if (eigener == null) continue;
    final gesehen = <String>{};
    String? bestes;
    var bestePixel = kopiePixelSchwelle;
    for (final v
        in liste..sort((a, b) => b.aehnlichkeit.compareTo(a.aehnlichkeit))) {
      if (!gesehen.add(v.original)) continue;
      final anderer = await abdruck(v.original);
      if (anderer == null ||
          !kopieFarbeErhalten(eigener.farbigkeit, anderer.farbigkeit)) {
        continue;
      }
      final pixel = pixelaehnlichkeit(eigener.werte, anderer.werte);
      if (pixel >= bestePixel) {
        bestePixel = pixel;
        bestes = v.original;
      }
    }
    if (bestes != null) paare.add((kopie: kopie, original: bestes));
  }
  if (paare.isEmpty) return 0;
  final n = await db.stapleKopien(paare);
  if (n > 0) protokoll('Messenger-Kopien gestapelt: $n');
  return n;
}

typedef _Abdruck = ({Float64List werte, double farbigkeit});

/// Pixelabdruck und Farbigkeit einer Aufnahme aus ihrer Miniatur, sonst
/// aus der lesbaren Fassung. Beide zeigen das Bild aufrecht, wie es im
/// Raster steht.
Future<_Abdruck?> _abdruckVon(AssetData a, StoragePaths pfade) async {
  for (final pfad in [?a.thumbnailRelativePath, lesbarerPfad(a)]) {
    final datei = pfade.absolute(pfad);
    if (!await datei.exists()) continue;
    try {
      final abdruck = await berechne(_abdruckAusDatei, datei.path);
      if (abdruck != null) return abdruck;
    } on Object catch (e) {
      protokoll('Pixelabdruck für ${a.originalFileName} gescheitert: $e');
    }
  }
  return null;
}

Future<_Abdruck?> _abdruckAusDatei(String pfad) async {
  final bild = await img.decodeImageFile(pfad);
  if (bild == null) return null;
  final werte = pixelabdruck(bild);
  if (werte == null) return null;
  return (werte: werte, farbigkeit: farbigkeit(bild));
}
