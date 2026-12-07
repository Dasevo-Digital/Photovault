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
/// Ohne [nur] beim Öffnen und nach dem Einschalten: für alles, was seit
/// dem Beginn des letzten solchen Laufs dazukam oder eine neue
/// Bildeinbettung bekam ([Kopienstapel.neuFuerKopien]). Über die ganze
/// Bibliothek nur, wenn es diesen Stand nicht gibt – beim ersten Mal und
/// nach dem Umlegen des Schalters ([FormateStapelnSetzen]). Bis #536 lief
/// bei jedem Öffnen der volle Vergleich, an 6000 möglichen Kopien und
/// 40 000 Originalen 34,5 s Rechenzeit, auch wenn nichts dazugekommen war.
///
/// Mit [nur] für die Aufnahmen, die gerade eine Bildeinbettung bekommen
/// haben ([EinbettungsAbfragen.nimmNeueEinbettungen]). Diese Liste lebt
/// nur im Speicher; was mit dem Beenden verloren geht, holt der nächste
/// Lauf ohne [nur] nach.
///
/// Neues prüft in beide Richtungen, denn die Kopie kann vor ihrem Original
/// ankommen: Eine neue Kopie sucht unter allen Originalen, ein neues
/// Original unter allen Kopien.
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
  if (nur != null) return _staple(db, pfade, nur);
  final beginn = DateTime.now();
  final lauf = await db.beginneKopienlauf();
  final stand = lauf.stand;
  // Ein Stand in der Zukunft heisst, die Uhr ging zurück: dann alles.
  final neu = stand == null || stand.isAfter(beginn)
      ? null
      : await db.neuFuerKopien(stand);
  final n = await _staple(db, pfade, neu);
  await db.beendeKopienlauf(lauf.marke, beginn);
  return n;
}

/// [stapleMessengerKopien] für [nur] oder, ohne, für die ganze Bibliothek.
Future<int> _staple(
  AppDatabase db,
  StoragePaths pfade,
  Set<String>? nur,
) async {
  if (nur != null && nur.isEmpty) return 0;
  final kandidaten = await db.kopiekandidaten();
  if (kandidaten.isEmpty) return 0;
  final originale = await db.kopieoriginale();
  if (originale.isEmpty) return 0;
  final neueKopien = nur == null
      ? kandidaten
      : [
          for (final k in kandidaten)
            if (nur.contains(k.id)) k,
        ];
  final neueOriginale = [
    if (nur != null)
      for (final o in originale)
        if (nur.contains(o.id)) o,
  ];
  // Erst jetzt alle Einbettungen: Ist nichts Neues darunter, braucht es
  // sie nicht.
  if (neueKopien.isEmpty && neueOriginale.isEmpty) return 0;
  final einbettungen = await db.einbettungenImSpeicher();

  List<Kopiebild> mitVektor(
    Iterable<({String id, int breite, int hoehe})> bilder,
  ) => [
    for (final b in bilder)
      if (einbettungen[b.id] case final v?)
        (id: b.id, breite: b.breite, hoehe: b.hoehe, vektor: v),
  ];

  final suchen = <Kopiesuche>[];
  if (neueKopien.isNotEmpty) {
    suchen.add(Kopiesuche(mitVektor(neueKopien), mitVektor(originale)));
  }
  if (neueOriginale.isNotEmpty) {
    // Die neuen Kopien haben eben alle Originale gesehen. Sind auch alle
    // Originale neu, etwa nach dem Neuberechnen der Einbettungen, brächte
    // ein zweiter Blick nur dieselben Paare noch einmal.
    final kopien = neueOriginale.length < originale.length
        ? kandidaten
        : [
            for (final k in kandidaten)
              if (!nur!.contains(k.id)) k,
          ];
    suchen.add(Kopiesuche(mitVektor(kopien), mitVektor(neueOriginale)));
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
