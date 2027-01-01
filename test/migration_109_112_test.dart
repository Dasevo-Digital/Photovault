import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Schritt 112 (#669): Ob ein Foto eine Gain Map trägt. Bestehende
/// Aufnahmen bekommen „noch nicht nachgesehen“ (`NULL`) – der Nachlauf
/// trägt es nach –, und ein zweiter Lauf des Schritts stört nicht.
///
/// Der alte Stand entsteht aus einer echten Datei von heute, aus der die
/// Spalte wieder entfernt wird (wie beim Test zu Schritt 109).
void main() {
  late Directory temp;
  late File datei;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_schema112_');
    datei = File('${temp.path}/library.sqlite');
  });
  tearDown(() => temp.delete(recursive: true));

  Future<void> legeAn(AppDatabase db, {bool? gainMap}) => db.insertAsset(
    AssetsCompanion.insert(
      id: 'a1',
      originalFileName: 'IMG_0001.HEIC',
      relativePath: 'originals/2026/07/a1.heic',
      checksum: 'pruef-a1',
      type: 'IMAGE',
      fileCreatedAt: DateTime(2026, 7, 1),
      importedAt: DateTime(2026, 7, 2),
      description: const Value('Hafen'),
      hatGainMap: Value(gainMap),
    ),
  );

  Future<int> stufe(AppDatabase db) async =>
      (await db.customSelect('PRAGMA user_version').getSingle())
              .data
              .values
              .single
          as int;

  test('auf 112: die Spalte kommt dazu, bestehende Aufnahmen gelten als '
      'noch nicht nachgesehen', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    await legeAn(vorher);
    await vorher.close();

    final roh = sqlite.sqlite3.open(datei.path);
    roh.execute('ALTER TABLE assets DROP COLUMN hat_gain_map');
    roh.execute('PRAGMA user_version = 109');
    roh.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    final a = (await db.assetById('a1'))!;
    expect(a.hatGainMap, isNull);
    expect(a.description, 'Hafen');
    expect(await stufe(db), db.schemaVersion);
    expect(await db.fotosOhneGainMapAngabe(), [
      ('a1', 'originals/2026/07/a1.heic', null),
    ]);

    // Die Spalte lässt sich beschreiben, und das Raster liest sie.
    await db.setzeGainMap(['a1'], true);
    expect((await db.assetById('a1'))!.hatGainMap, isTrue);
    final zeile = await db
        .customSelect('SELECT $rasterSpalten FROM assets')
        .getSingle();
    expect(Rasterzeile.ausZeile(zeile).hdr, isTrue);
  });

  test('ist die Spalte schon da, läuft der Schritt trotzdem durch', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    await legeAn(vorher, gainMap: true);
    await vorher.close();

    // Auf 109 gestempelt, die Spalte aber noch da (ein abgebrochener Lauf,
    // eine Bibliothek aus einem Zweig mit anderer Zählung).
    final roh = sqlite.sqlite3.open(datei.path);
    roh.execute('PRAGMA user_version = 109');
    roh.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    expect((await db.assetById('a1'))!.hatGainMap, isTrue);
    expect(await stufe(db), db.schemaVersion);
  });

  test('eine Entwicklung oder Restaurierung zeigt kein HDR', () async {
    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    await legeAn(db, gainMap: true);
    Future<bool> hdr() async => Rasterzeile.ausZeile(
      await db.customSelect('SELECT $rasterSpalten FROM assets').getSingle(),
    ).hdr;
    expect(await hdr(), isTrue);
    expect(hdrFassung((await db.assetById('a1'))!), isTrue);
    await db.customStatement(
      "UPDATE assets SET developed_relative_path = 'developed/a1.jpg'",
    );
    expect(await hdr(), isFalse);
    expect(hdrFassung((await db.assetById('a1'))!), isFalse);
    expect(Rasterzeile.aus((await db.assetById('a1'))!).hdr, isFalse);
  });
}
