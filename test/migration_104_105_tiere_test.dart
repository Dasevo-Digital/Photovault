import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Schritt 105 (#542): zwei neue Tabellen für Tiere und ihre Funde. Keine
/// bestehende Spalte ändert sich.
void main() {
  late Directory temp;
  late File datei;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_schema105_tiere_');
    datei = File('${temp.path}/library.sqlite');
  });
  tearDown(() => temp.delete(recursive: true));

  /// Die Spalten einer Tabelle im abgelegten Stand 105.
  Set<String> spaltenImStand(String tabelle) {
    final stand = jsonDecode(
      File('packages/kern/drift_schemas/default/drift_schema_v105.json')
          .readAsStringSync(),
    ) as Map<String, Object?>;
    for (final e in (stand['entities']! as List).cast<Map>()) {
      final daten = (e['data'] as Map).cast<String, Object?>();
      if (daten['name'] != tabelle) continue;
      return {
        for (final s in (daten['columns']! as List).cast<Map>())
          s['name'] as String,
      };
    }
    fail('$tabelle fehlt im Stand 105');
  }

  test('104 auf 105: Tiere und Tierfunde kommen dazu, mit ihren Indizes '
      'und genau den Spalten des abgelegten Standes', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    await vorher
        .into(vorher.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'a1',
            originalFileName: 'hund.jpg',
            relativePath: 'originals/a1.jpg',
            checksum: 'a1',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2026, 12, 1),
            importedAt: DateTime(2026, 12, 1),
          ),
        );
    await vorher.close();

    // Zurück auf 104: ohne die beiden Tabellen.
    final roh = sqlite.sqlite3.open(datei.path);
    roh.execute('DROP TABLE tierfunde');
    roh.execute('DROP TABLE tiere');
    roh.execute('PRAGMA user_version = 104');
    roh.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    expect(
      (await db.customSelect('PRAGMA user_version').getSingle())
          .data
          .values
          .single,
      db.schemaVersion,
    );
    expect((await db.assetById('a1'))?.originalFileName, 'hund.jpg');

    for (final tabelle in ['tiere', 'tierfunde']) {
      final spalten = {
        for (final z
            in await db.customSelect('PRAGMA table_info($tabelle)').get())
          z.read<String>('name'),
      };
      expect(spalten, spaltenImStand(tabelle), reason: tabelle);
    }
    final indizes = {
      for (final z
          in await db
              .customSelect(
                "SELECT name FROM sqlite_master WHERE type='index' "
                "AND tbl_name='tierfunde'",
              )
              .get())
        z.read<String>('name'),
    };
    expect(
      indizes,
      containsAll(['idx_tierfunde_asset', 'idx_tierfunde_tier_asset']),
    );

    // Die neuen Tabellen tragen.
    await db.tierAnlegen('t1', 'Bello', art: 'hund');
    await db.legeTierfundeAn([
      TierfundeCompanion.insert(
        id: 'f1',
        assetId: 'a1',
        art: 'hund',
        sicherheit: 0.9,
        boxX: 0.1,
        boxY: 0.1,
        boxW: 0.5,
        boxH: 0.5,
      ),
    ]);
    await db.tierfundeZuordnen(['f1'], 't1');
    expect(
      [for (final t in await db.tiereAufAufnahme('a1')) t.name],
      ['Bello'],
    );
    final fund = (await db.tierfundeAufAufnahme('a1')).single;
    expect(fund.beiseite, isFalse, reason: 'Vorgabe der Spalte');
    expect(fund.einbettung, isNull);
  });
}
