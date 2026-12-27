import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Schritt 105 (#542): Albenordner, Albumbeschreibung, eigene Reihenfolge
/// und eigene Orte. Bestehende Alben bleiben, wie sie waren – ohne Ordner,
/// ohne Beschreibung, Fotos nach Aufnahmedatum, das neueste Album zuerst.
void main() {
  late Directory temp;
  late File datei;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_schema105_');
    datei = File('${temp.path}/library.sqlite');
  });
  tearDown(() => temp.delete(recursive: true));

  test('104 auf 105: Spalten und Tabellen kommen dazu, Alben bleiben, '
      'wie sie waren', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    for (final (id, tag) in [('a1', 1), ('a2', 3), ('a3', 2)]) {
      await vorher
          .into(vorher.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: 'pruef-$id',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2025, 1, tag),
              importedAt: DateTime(2026),
            ),
          );
    }
    await vorher.createAlbum(
      AlbumsCompanion.insert(
        id: 'alt',
        name: 'Älteres',
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    await vorher.createAlbum(
      AlbumsCompanion.insert(
        id: 'neu',
        name: 'Neueres',
        createdAt: DateTime(2026, 6, 1),
      ),
    );
    await vorher.addAssetsToAlbum('alt', ['a1', 'a2', 'a3']);
    await vorher.close();

    // Zurück auf 104: ohne die neuen Spalten und Tabellen.
    final roh = sqlite.sqlite3.open(datei.path);
    for (final spalte in [
      'beschreibung',
      'ordner_id',
      'position',
      'sortierung',
    ]) {
      roh.execute('ALTER TABLE albums DROP COLUMN $spalte');
    }
    roh.execute('ALTER TABLE album_assets DROP COLUMN position');
    roh.execute('DROP TABLE album_ordner');
    roh.execute('DROP TABLE eigene_orte');
    roh.execute('PRAGMA user_version = 104');
    roh.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    expect(
      (await db.customSelect('PRAGMA user_version').getSingle())
          .data
          .values
          .single,
      // Der neueste Stand: Die Migration läuft bis zum Ende durch.
      db.schemaVersion,
    );
    Future<Set<String>> spalten(String tabelle) async => {
      for (final z
          in await db.customSelect('PRAGMA table_info($tabelle)').get())
        z.read<String>('name'),
    };
    expect(
      await spalten('albums'),
      containsAll(['beschreibung', 'ordner_id', 'position', 'sortierung']),
    );
    expect(await spalten('album_assets'), contains('position'));
    expect(await spalten('album_ordner'), {
      'id',
      'name',
      'position',
      'angelegt_am',
    });
    expect(await spalten('eigene_orte'), {
      'id',
      'name',
      'breite',
      'laenge',
      'radius_m',
      'privatzone',
      'zuhause',
      'angelegt_am',
    });

    // Die Alben wie vorher: das neueste zuerst, ohne Ordner und Text.
    final alben = await db.alleAlben();
    expect([for (final a in alben) a.id], ['neu', 'alt']);
    for (final a in alben) {
      expect(a.ordnerId, isNull);
      expect(a.beschreibung, isNull);
      expect(a.sortierung, isNull);
      expect(a.position, isNull);
    }
    // Die Fotos wie vorher: nach Aufnahmedatum, neueste zuerst.
    expect(
      [for (final a in await db.albumAufnahmen('alt')) a.id],
      ['a2', 'a3', 'a1'],
    );
    expect(await db.alleAlbumOrdner(), isEmpty);
    expect(await db.alleEigenenOrte(), isEmpty);
    expect((await db.privatzonen()).leer, isTrue);

    // Die neuen Felder lassen sich danach schreiben.
    await db.fuehreAus(
      AlbumOrdnerAnlegen('o1', 'Urlaube', DateTime(2026, 12, 7)),
    );
    await db.fuehreAus(
      const AlbenEinordnen({'alt': (ordnerId: 'o1', position: 1024)}),
    );
    await db.fuehreAus(const AlbumSortierungSetzen('alt', 'eigene'));
    await db.fuehreAus(
      const AlbumReihenfolgeSetzen('alt', {'a1': 1, 'a3': 2, 'a2': 3}),
    );
    expect(
      [for (final a in await db.albumAufnahmen('alt')) a.id],
      ['a1', 'a3', 'a2'],
    );
  });

  test('der Schemastand 105 liegt ab', () {
    // Wie bei den früheren Stufen: der Stand für drift_dev, aus dem die
    // nächste Migration geprüft werden kann.
    final stand = File(
      'packages/kern/drift_schemas/default/drift_schema_v105.json',
    );
    expect(stand.existsSync(), isTrue, reason: 'aus dem Projektordner starten');
    final text = stand.readAsStringSync();
    for (final name in ['album_ordner', 'eigene_orte', 'sortierung']) {
      expect(text, contains('"$name"'), reason: name);
    }
  });
}
