import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Schritt 105 (#542): Videobearbeitung, automatische Masken und deren
/// Vorgaben. Bestehende Schnitte, Masken und Vorgaben bleiben, was sie
/// waren: nur geschnitten, gezeichnet, ohne Masken.
void main() {
  late Directory temp;
  late File datei;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_schema105_');
    datei = File('${temp.path}/library.sqlite');
  });
  tearDown(() => temp.delete(recursive: true));

  test('104 auf 105: drei Spalten kommen dazu, Bestehendes bleibt', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    await vorher
        .into(vorher.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'v',
            originalFileName: 'v.mov',
            relativePath: 'originals/v.mov',
            checksum: 'c-v',
            type: 'VIDEO',
            fileCreatedAt: DateTime(2026, 1, 1),
            importedAt: DateTime(2026, 1, 1),
          ),
        );
    await vorher.saveVideoTrim(
      'v',
      startSeconds: 1,
      endSeconds: 4,
      trimmedRelativePath: 'trimmed/v-1.mp4',
    );
    await vorher.createDevelopMask(
      DevelopMasksCompanion.insert(
        assetId: 'f',
        maskRelativePath: 'masks/m.png',
        label: 'Maske 1',
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    await vorher.upsertDevelopPreset(
      DevelopPresetsCompanion.insert(
        name: 'Warm',
        exposure: const Value(0.3),
        erstelltAm: DateTime(2026, 1, 1),
      ),
    );
    await vorher.close();

    // Zurück auf 104: ohne die neuen Spalten.
    final roh = sqlite.sqlite3.open(datei.path);
    roh.execute('ALTER TABLE video_trims DROP COLUMN bearbeitung_json');
    roh.execute('ALTER TABLE develop_masks DROP COLUMN automatik');
    roh.execute('ALTER TABLE develop_presets DROP COLUMN automasken_json');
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
    final schnitt = (await db.videoTrimForAsset('v'))!;
    expect(schnitt.bearbeitungJson, isNull);
    expect(schnitt.endSeconds, 4);
    final maske = (await db.masksForAsset('f')).single;
    expect(maske.automatik, isNull);
    final vorgabe = (await db.alleDevelopPresets()).single;
    expect(vorgabe.automaskenJson, isNull);
    expect(vorgabe.exposure, 0.3);

    // Die neuen Felder lassen sich setzen.
    await db.saveVideoTrim(
      'v',
      startSeconds: 1,
      endSeconds: 4,
      trimmedRelativePath: 'trimmed/v-2.mp4',
      bearbeitungJson: '{"drehung":1}',
    );
    expect((await db.videoTrimForAsset('v'))!.bearbeitungJson, '{"drehung":1}');
    await db.updateDevelopMaskAdjustments(
      maske.id,
      const DevelopMasksCompanion(automatik: Value('himmel')),
    );
    expect((await db.masksForAsset('f')).single.automatik, 'himmel');
  });
}
