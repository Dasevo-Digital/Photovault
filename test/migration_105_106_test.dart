import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/herkunft.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Schritt 106 (#700): Aufnahmen, die aus einer Freigabe übernommen sind,
/// tragen ihre Herkunft. Bestehende Zeilen bekommen keine – sie wurden
/// selbst importiert.
void main() {
  late Directory temp;
  late File datei;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_schema106_');
    datei = File('${temp.path}/library.sqlite');
  });
  tearDown(() => temp.delete(recursive: true));

  test('105 auf 106: die Spalte kommt dazu, bestehende Zeilen bleiben, '
      'wie sie waren', () async {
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
            urheber: const Value('Max'),
          ),
        );
    await vorher.close();

    // Zurück auf 105: ohne die neue Spalte.
    final roh = sqlite.sqlite3.open(datei.path);
    roh.execute('ALTER TABLE assets DROP COLUMN herkunft');
    roh.execute('PRAGMA user_version = 105');
    roh.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    final a1 = (await db.assetsByIds(['a1'])).single;
    expect(a1.herkunft, isNull);
    expect((a1.description, a1.urheber), ('Hafen', 'Max'));
    expect(
      (await db.customSelect('PRAGMA user_version').getSingle())
          .data
          .values
          .single,
      db.schemaVersion,
    );

    // Die Spalte lässt sich beschreiben und wiederfinden.
    final h = Herkunft(
      art: Herkunft.partner,
      konto: 'k-erika',
      name: 'Erika',
      aufnahme: 'quelle-1',
      am: DateTime.utc(2026, 12, 27, 10),
    );
    await (db.update(db.assets)..where((t) => t.id.equals('a1'))).write(
      AssetsCompanion(herkunft: Value(h.alsText())),
    );
    final gelesen = Herkunft.aus(
      (await db.assetsByIds(['a1'])).single.herkunft,
    )!;
    expect(
      (gelesen.art, gelesen.konto, gelesen.name),
      ('partner', 'k-erika', 'Erika'),
    );
    expect(gelesen.am, DateTime.utc(2026, 12, 27, 10));
    expect(
      await uebernommeneAufnahme(db, konto: 'k-erika', aufnahme: 'quelle-1'),
      'a1',
    );
    expect(await uebernommeneQuellen(db), {'k-erika:quelle-1'});
  });
}
