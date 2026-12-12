/// **„Haben wir das schon?“** – mit einem fremden Bild suchen (#610).
///
/// Ein Foto aus einem Familien-Chat, einem Download-Ordner oder vom
/// Bildschirm eines anderen: Liegt es schon in der Bibliothek? Zwei
/// Antworten, verschieden sicher. **Gleich** ist dieselbe Datei, Byte für
/// Byte (die Prüfsumme des Imports). **Fast gleich** ist dasselbe Bild in
/// anderer Grösse oder neu gespeichert – Messenger tun das mit jedem Foto;
/// erkannt am Bildvektor. Darunter stehen die ähnlichen.
library;

import 'dart:typed_data';

import 'package:drift/drift.dart';

import '../db/database.dart';
import 'clip_service.dart';

/// Ab welcher Ähnlichkeit zweier Bildvektoren ein Treffer wohl dasselbe
/// Bild ist. Dieselbe Aufnahme, verkleinert und neu als JPEG gespeichert,
/// liegt bei CLIP über 0,97; zwei Fotos derselben Serie meist unter 0,95.
const fastGleichAb = 0.95;

/// Wie viele ähnliche gezeigt werden.
const fremdesBildTreffer = 60;

typedef FremdesBildFund = ({
  List<AssetData> gleich,
  List<({AssetData asset, double aehnlichkeit})> fastGleich,
  List<({AssetData asset, double aehnlichkeit})> aehnlich,
});

/// Sucht zu einem fremden Bild: [pruefsumme] wie beim Import gerechnet,
/// [vektor] sein CLIP-Bildvektor (`null`, wenn die Bildsuche fehlt –
/// dann gibt es nur die genaue Antwort).
Future<FremdesBildFund> sucheFremdesBild(
  AppDatabase db, {
  required String pruefsumme,
  Float32List? vektor,
  Map<String, Float32List>? vektoren,
}) async {
  final gleich =
      await (db.select(db.assets)..where(
            (t) =>
                t.checksum.equals(pruefsumme) &
                t.isTrashed.equals(false) &
                t.isLocked.equals(false),
          ))
          .get();
  if (vektor == null) {
    return (
      gleich: gleich,
      fastGleich: const <({AssetData asset, double aehnlichkeit})>[],
      aehnlich: const <({AssetData asset, double aehnlichkeit})>[],
    );
  }
  final kandidaten = vektoren ?? await db.einbettungenImSpeicher();
  final schonGleich = {for (final a in gleich) a.id};
  final rang = ClipService.rankBySimilarity(
    vektor,
    kandidaten,
    topK: fremdesBildTreffer + schonGleich.length,
  ).where((e) => !schonGleich.contains(e.key)).toList();
  // Nur Sichtbares: Die Vektoren kennen auch Papierkorb und Gesperrtes.
  final zeilen = {
    for (final a in await db.assetsByIds([for (final e in rang) e.key]))
      if (!a.isTrashed && !a.isLocked) a.id: a,
  };
  final fastGleich = <({AssetData asset, double aehnlichkeit})>[];
  final aehnlich = <({AssetData asset, double aehnlichkeit})>[];
  for (final e in rang) {
    final a = zeilen[e.key];
    if (a == null) continue;
    (e.value >= fastGleichAb ? fastGleich : aehnlich).add((
      asset: a,
      aehnlichkeit: e.value,
    ));
  }
  return (gleich: gleich, fastGleich: fastGleich, aehnlich: aehnlich);
}
