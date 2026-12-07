import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/urheberangaben.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Schritt 105 (#542): Urheber und Rechte an Aufnahmen, die Vorlage der
/// Bibliothek und je Kameravorgabe. Bestehende Zeilen bekommen nichts
/// davon – wer was gemacht hat, weiss die Migration nicht.
void main() {
  late Directory temp;
  late File datei;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_schema105_');
    datei = File('${temp.path}/library.sqlite');
  });
  tearDown(() => temp.delete(recursive: true));

  test('104 auf 105: die sechs Spalten kommen dazu, bestehende Zeilen '
      'bleiben, wie sie waren', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    await vorher
        .into(vorher.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'a1',
            originalFileName: 'a1.jpg',
            relativePath: 'originals/a1.jpg',
            checksum: 'pruef-a1',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2024, 5, 4),
            importedAt: DateTime(2026),
            description: const Value('Hafen'),
          ),
        );
    await vorher.upsertCameraPreset(
      CameraPresetsCompanion.insert(
        id: 'k1',
        cameraMake: 'Canon',
        cameraModel: 'EOS R10',
        autoFavorite: const Value(true),
      ),
    );
    await vorher.setThemeMode('dark');
    await vorher.close();

    // Zurück auf 104: ohne die neuen Spalten.
    final roh = sqlite.sqlite3.open(datei.path);
    for (final (tabelle, spalte) in [
      ('assets', 'urheber'),
      ('assets', 'rechte'),
      ('app_settings', 'urheber_vorlage'),
      ('app_settings', 'rechte_vorlage'),
      ('camera_presets', 'urheber'),
      ('camera_presets', 'rechte'),
    ]) {
      roh.execute('ALTER TABLE $tabelle DROP COLUMN $spalte');
    }
    roh.execute('PRAGMA user_version = 104');
    roh.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    final a1 = (await db.assetsByIds(['a1'])).single;
    expect((a1.urheber, a1.rechte), (null, null));
    expect(a1.description, 'Hafen');
    final k1 = (await db.select(db.cameraPresets).get()).single;
    expect((k1.urheber, k1.rechte, k1.autoFavorite), (null, null, true));
    expect(await db.urhebervorlage(), Urheberangaben.keine);
    expect(
      (await db.select(db.appSettings).getSingle()).themeMode,
      'dark',
      reason: 'die Einstellungen davor bleiben',
    );
    expect(
      (await db.customSelect('PRAGMA user_version').getSingle())
          .data
          .values
          .single,
      db.schemaVersion,
    );

    // Die Spalten lassen sich beschreiben.
    await db.fuehreAus(
      UrhebervorlageSetzen(
        const Urheberangaben(urheber: 'Max', rechte: '© {jahr} Max'),
      ),
    );
    await db.fuehreAus(
      UrheberangabenSetzen(['a1'], const Urheberangaben(urheber: 'Anna')),
    );
    expect((await db.urhebervorlage()).rechte, '© {jahr} Max');
    expect((await db.assetsByIds(['a1'])).single.urheber, 'Anna');
  });
}
