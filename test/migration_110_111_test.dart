import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Schritt 111 (#788): Eine Exportvorgabe kann als 16-Bit-TIFF mit
/// Entwicklung hinausgehen. Bestehende Vorgaben bleiben JPEG (`NULL`), und
/// ein zweiter Lauf des Schritts stört nicht.
void main() {
  late Directory temp;
  late File datei;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_schema111_');
    datei = File('${temp.path}/library.sqlite');
  });
  tearDown(() => temp.delete(recursive: true));

  Future<void> vorgabeAnlegen(AppDatabase db, {String? format}) => db.fuehreAus(
    ExportvorgabeSpeichern(
      ExportPresetsCompanion.insert(
        name: 'Voll',
        nachJpeg: const Value(true),
        qualitaet: const Value(0.95),
        format: Value(format),
        erstelltAm: DateTime(2026, 12, 30),
      ),
    ),
  );

  Future<Object?> fassung(AppDatabase db) async =>
      (await db.customSelect('PRAGMA user_version').getSingle())
          .data
          .values
          .single;

  test(
    'auf 111: die Spalte kommt dazu, bestehende Vorgaben bleiben JPEG',
    () async {
      final vorher = AppDatabase(NativeDatabase(datei));
      await vorgabeAnlegen(vorher);
      await vorher.close();

      final roh = sqlite.sqlite3.open(datei.path);
      roh.execute('ALTER TABLE export_presets DROP COLUMN format');
      roh.execute('PRAGMA user_version = 110');
      roh.close();

      final db = AppDatabase(NativeDatabase(datei));
      addTearDown(db.close);
      final v = (await db.alleExportPresets()).single;
      expect(v.format, isNull);
      expect((v.name, v.nachJpeg, v.qualitaet), ('Voll', true, 0.95));
      expect(await fassung(db), db.schemaVersion);

      // Die Spalte lässt sich beschreiben und wiederfinden.
      await db.fuehreAus(
        ExportvorgabeSpeichern(
          ExportPresetsCompanion(
            id: Value(v.id),
            name: const Value('Voll'),
            nachJpeg: const Value(true),
            format: const Value('tiff16'),
            erstelltAm: Value(v.erstelltAm),
          ),
        ),
      );
      expect((await db.alleExportPresets()).single.format, 'tiff16');
    },
  );

  test('ist die Spalte schon da, läuft der Schritt trotzdem durch', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    await vorgabeAnlegen(vorher, format: 'tiff16');
    await vorher.close();

    // Auf 110 gestempelt, die Spalte aber noch da (ein abgebrochener
    // Lauf, eine Bibliothek aus einem Zweig mit anderer Zählung).
    final roh = sqlite.sqlite3.open(datei.path);
    roh.execute('PRAGMA user_version = 110');
    roh.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    expect((await db.alleExportPresets()).single.format, 'tiff16');
    expect(await fassung(db), db.schemaVersion);
  });
}
