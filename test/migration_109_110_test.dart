import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Schritt 110 (#663, #616, #670): neue Regler des Entwickelns als Spalten der
/// Einstellungen, des Verlaufs, der Vorgaben und der Masken. Bestehende
/// Zeilen bekommen den neutralen Wert 0 – den Regler gab es damals
/// nicht –, und ein zweiter Lauf des Schritts stört nicht.
void main() {
  late Directory temp;
  late File datei;

  /// Die Spalten, die Schritt 110 bringt, je Tabelle.
  const beide = ['dehaze', 'structure'];
  const saum = ['defringe_purple', 'defringe_green'];
  const neu = {
    'develop_settings': [...beide, 'grain', ...saum],
    'develop_history': [...beide, 'grain', ...saum],
    'develop_presets': [...beide, 'grain', ...saum],
    'develop_masks': [...beide, 'saturation'],
  };

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_schema110_');
    datei = File('${temp.path}/library.sqlite');
  });
  tearDown(() => temp.delete(recursive: true));

  TableInfo tabelle(AppDatabase db, String name) =>
      db.allTables.firstWhere((t) => t.actualTableName == name);

  /// Eine Zeile je Tabelle, nur mit den Pflichtspalten.
  Future<void> legeZeilenAn(AppDatabase db) async {
    for (final name in neu.keys) {
      final spalten = [
        for (final c in tabelle(db, name).$columns)
          if (c.requiredDuringInsert) c,
      ];
      final werte = [
        for (final c in spalten)
          switch (c.type) {
            DriftSqlType.string => "'x'",
            _ => '0',
          },
      ];
      await db.customStatement(
        'INSERT INTO $name (${spalten.map((c) => c.name).join(', ')}) '
        'VALUES (${werte.join(', ')})',
      );
    }
  }

  Future<Set<String>> spaltenVon(AppDatabase db, String name) async => {
    for (final z in await db.customSelect('PRAGMA table_info($name)').get())
      z.read<String>('name'),
  };

  test(
    'auf 110: die Spalten kommen dazu, bestehende Zeilen stehen auf 0',
    () async {
      final vorher = AppDatabase(NativeDatabase(datei));
      await legeZeilenAn(vorher);
      await vorher.close();

      final roh = sqlite.sqlite3.open(datei.path);
      for (final MapEntry(key: name, value: spalten) in neu.entries) {
        for (final s in spalten) {
          roh.execute('ALTER TABLE $name DROP COLUMN $s');
        }
      }
      roh.execute('PRAGMA user_version = 109');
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
      for (final MapEntry(key: name, value: spalten) in neu.entries) {
        expect(await spaltenVon(db, name), containsAll(spalten), reason: name);
        final zeile = await db.customSelect('SELECT * FROM $name').getSingle();
        for (final s in spalten) {
          expect(zeile.read<double>(s), 0, reason: '$name.$s');
        }
      }
      // Und die Zeilen lesen sich über die erzeugten Klassen wie zuvor.
      expect((await db.select(db.developSettings).getSingle()).dehaze, 0);
      expect((await db.select(db.developMasks).getSingle()).structure, 0);
      expect((await db.select(db.developMasks).getSingle()).saturation, 0);
      expect((await db.select(db.developPresets).getSingle()).grain, 0);
    },
  );

  test('sind die Spalten schon da, läuft der Schritt trotzdem durch', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    await legeZeilenAn(vorher);
    await vorher.customStatement(
      'UPDATE develop_settings SET dehaze = 0.4, structure = -0.3',
    );
    await vorher.close();

    // Auf 109 gestempelt, die Spalten aber noch da (ein abgebrochener
    // Lauf, eine Bibliothek aus einem Zweig mit anderer Zählung).
    final roh = sqlite.sqlite3.open(datei.path);
    roh.execute('PRAGMA user_version = 109');
    roh.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    final e = await db.select(db.developSettings).getSingle();
    expect((e.dehaze, e.structure), (0.4, -0.3));
  });
}
