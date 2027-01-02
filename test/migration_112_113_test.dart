import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/entwicklungswerte.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Schritt 113 (#792): die Handregler der Objektivkorrektur als Spalten der
/// Einstellungen, des Verlaufs und der Vorgaben. Bestehende Zeilen bekommen
/// den neutralen Wert 0 – den Regler gab es damals nicht –, und ein zweiter
/// Lauf des Schritts stört nicht.
///
/// Der alte Stand entsteht aus einer echten Datei von heute, aus der die
/// Spalten wieder entfernt werden (wie beim Test zu Schritt 110).
void main() {
  late Directory temp;
  late File datei;

  const tabellen = ['develop_settings', 'develop_history', 'develop_presets'];

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_schema113_');
    datei = File('${temp.path}/library.sqlite');
  });
  tearDown(() => temp.delete(recursive: true));

  TableInfo tabelle(AppDatabase db, String name) =>
      db.allTables.firstWhere((t) => t.actualTableName == name);

  /// Eine Zeile je Tabelle, nur mit den Pflichtspalten; die Einstellungen
  /// mit einer Belichtung, die das Aufstufen überstehen muss.
  Future<void> legeZeilenAn(AppDatabase db) async {
    for (final name in tabellen) {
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
    await db.customStatement('UPDATE develop_settings SET exposure = 0.7');
  }

  Future<Set<String>> spaltenVon(AppDatabase db, String name) async => {
    for (final z in await db.customSelect('PRAGMA table_info($name)').get())
      z.read<String>('name'),
  };

  test(
    'auf 113: die Spalten kommen dazu, bestehende Zeilen stehen auf 0',
    () async {
      final vorher = AppDatabase(NativeDatabase(datei));
      await legeZeilenAn(vorher);
      await vorher.close();

      final roh = sqlite.sqlite3.open(datei.path);
      for (final name in tabellen) {
        for (final s in Migrationsschritte.neueEntwicklungsspalten113) {
          roh.execute('ALTER TABLE $name DROP COLUMN $s');
        }
      }
      roh.execute('PRAGMA user_version = 112');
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
      expect(db.schemaVersion, 113);
      for (final name in tabellen) {
        expect(
          await spaltenVon(db, name),
          containsAll(Migrationsschritte.neueEntwicklungsspalten113),
          reason: name,
        );
        final zeile = await db.customSelect('SELECT * FROM $name').getSingle();
        for (final s in Migrationsschritte.neueEntwicklungsspalten113) {
          expect(zeile.read<double>(s), 0, reason: '$name.$s');
        }
      }
      // Die Masken bekommen keine: Objektivkorrektur gilt dem ganzen Bild.
      expect(
        await spaltenVon(db, 'develop_masks'),
        isNot(contains('lens_distortion')),
      );
      // Und die Zeilen lesen sich über die erzeugten Klassen wie zuvor.
      final e = await db.select(db.developSettings).getSingle();
      expect(e.exposure, 0.7);
      expect(
        (e.lensDistortion, e.lensVignetting, e.lensTcaRed, e.lensTcaBlue),
        (0, 0, 0, 0),
      );
      expect(reglerAusEinstellungen(e).objektiv.istNeutral, isTrue);
      expect((await db.select(db.developPresets).getSingle()).lensTcaBlue, 0);
      expect(
        (await db.select(db.developHistory).getSingle()).lensVignetting,
        0,
      );
    },
  );

  test('sind die Spalten schon da, läuft der Schritt trotzdem durch', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    await legeZeilenAn(vorher);
    await vorher.customStatement(
      'UPDATE develop_settings SET lens_distortion = 0.4, lens_tca_red = -0.3',
    );
    await vorher.close();

    // Auf 112 gestempelt, die Spalten aber noch da (ein abgebrochener
    // Lauf, eine Bibliothek aus einem Zweig mit anderer Zählung).
    final roh = sqlite.sqlite3.open(datei.path);
    roh.execute('PRAGMA user_version = 112');
    roh.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    final e = await db.select(db.developSettings).getSingle();
    expect((e.lensDistortion, e.lensTcaRed), (0.4, -0.3));
    final a = reglerAusEinstellungen(e);
    expect((a.lensDistortion, a.lensTcaRed), (0.4, -0.3));
  });
}
