// **Was Karte und Erkunden-Tab beim Öffnen an Zeilen holen (#536).**
//
// Künstliche Bibliothek mit 40 000 Aufnahmen, davon 30 000 verortet und mit
// Stadt (rund 400 Orte), in einer Datei-Datenbank wie die echte. Verglichen
// wird je der alte Weg (volle Zeilen, gruppiert in Dart) mit dem neuen
// (nur Kennung, Ort und Zeitpunkt bzw. in SQL gruppiert).
//
//   flutter test tool/messe_karte_laden_test.dart
//
// Läuft nicht in der normalen Testreihe mit (liegt nicht unter test/).
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:path/path.dart' as p;

Future<double> _ms(Future<Object?> Function() lauf, {int runden = 5}) async {
  await lauf(); // aufwärmen
  final zeiten = <int>[];
  for (var i = 0; i < runden; i++) {
    final uhr = Stopwatch()..start();
    await lauf();
    zeiten.add(uhr.elapsedMicroseconds);
  }
  zeiten.sort();
  return zeiten[zeiten.length ~/ 2] / 1000;
}

void main() {
  test('Karte und Orte: volle Zeilen gegen schmale Abfragen', () async {
    final ordner = Directory.systemTemp.createTempSync('pv_messe_karte_');
    final db = AppDatabase(
      NativeDatabase(File(p.join(ordner.path, 'library.db'))),
    );
    addTearDown(() async {
      await db.close();
      ordner.deleteSync(recursive: true);
    });
    final zufall = math.Random(7);
    await db.batch((b) {
      b.insertAll(db.assets, [
        for (var i = 0; i < 40000; i++)
          AssetsCompanion.insert(
            id: 'a$i',
            originalFileName: 'IMG_$i.jpg',
            relativePath: 'originals/2024/IMG_$i.jpg',
            checksum: 'c$i',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2015).add(Duration(hours: i * 2)),
            importedAt: DateTime(2025),
            thumbnailRelativePath: Value('thumbs/a$i.jpg'),
            widthPx: const Value(4032),
            heightPx: const Value(3024),
            cameraMake: const Value('Apple'),
            cameraModel: const Value('iPhone 15'),
            description: Value(i % 5 == 0 ? 'Ein Ausflug am See $i' : null),
            aiCaption: Value('a photo of something number $i'),
            latitude: Value(i % 4 == 0 ? null : 45 + zufall.nextDouble() * 10),
            longitude: Value(i % 4 == 0 ? null : 5 + zufall.nextDouble() * 15),
            locationCity: Value(i % 4 == 0 ? null : 'Ort ${i % 400}'),
            locationCountry: Value(i % 4 == 0 ? null : 'Germany'),
          ),
      ]);
    });

    final voll = await _ms(() => db.assetsWithLocation());
    final kurz = await _ms(() => db.orteKurz());
    print('Karte laden:   volle Zeilen $voll ms, orteKurz $kurz ms');

    final alt = await _ms(() async {
      final zeilen = await db.assetsWithResolvedLocation();
      final gruppen = <String, int>{};
      for (final a in zeilen) {
        final k = '${a.locationCity}|${a.locationCountry ?? ''}';
        gruppen[k] = (gruppen[k] ?? 0) + 1;
      }
      return gruppen.length;
    });
    final neu = await _ms(() => db.ortsgruppen(grenze: 20));
    print('Orte-Streifen: volle Zeilen + Dart $alt ms, ortsgruppen $neu ms');

    final einige = [for (var i = 1; i < 400; i += 4) 'a$i'];
    final nachsehen = await _ms(() => db.orteKurz(nur: einige));
    print('Nach der Vollansicht, 100 Fotos nachsehen: $nachsehen ms');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
