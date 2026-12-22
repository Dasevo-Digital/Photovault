import 'dart:io';

import 'package:drift/drift.dart' show Value, Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// **Texte schreiben und Papierkorb leeren wurden mit der Bibliothek immer
/// langsamer (#672).**
///
/// Die Auslöser des Volltextindex suchten die alte Indexzeile mit
/// `WHERE asset_id = old.id`. `asset_id` ist in FTS5 eine Spalte ohne Index
/// (`UNINDEXED`), also las jede Textänderung und jedes endgültige Löschen
/// den ganzen Index: gemessen 0,5 ms je Beschreibung und je gelöschtem Foto
/// bei 5.000 Fotos, 4 ms bei 50.000. Seither führt `asset_search_fts_nr` zu
/// jeder Aufnahme die rowid ihrer Indexzeile, und die Auslöser greifen über
/// Schlüssel zu: 0,1 ms je Beschreibung und 0,02 ms je gelöschtem Foto, bei
/// 5.000 wie bei 50.000.
///
/// Laufzeiten prüft hier nichts – sie schwanken mit der Maschine. Geprüft
/// wird, was sie bestimmt: dass kein Auslöser eine Tabelle oder den Index
/// ganz liest.
///
/// Neue Auslöser und Nummern kommen beim Öffnen, ohne Schemastufe (siehe
/// `suchindexOhneStufe`); der Index wird dabei einmal neu aufgebaut und
/// verliert die alten Zeilen, die der Abgleich bis 3.87 zurückliess (#673).
void main() {
  late Directory ordner;
  late File datei;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_suchindex_');
    datei = File('${ordner.path}/library.sqlite');
  });
  tearDown(() => ordner.deleteSync(recursive: true));

  Future<void> aufnahme(AppDatabase db, String id, String beschreibung) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2025),
          importedAt: DateTime(2026),
          description: Value(beschreibung),
        ),
      );

  Future<int> zahl(AppDatabase db, String sql) async =>
      (await db.customSelect(sql).getSingle()).data.values.single as int;

  Future<List<String>> imIndex(AppDatabase db, String wort) async => [
    for (final z
        in await db
            .customSelect(
              'SELECT asset_id FROM asset_search_fts WHERE asset_search_fts '
              'MATCH ?',
              variables: [Variable<String>('"$wort"*')],
            )
            .get())
      z.read<String>('asset_id'),
  ];

  test('die Auslöser lesen nie den ganzen Index', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final plaene = await _plaeneDerAusloeser(_ueberDrift(db));

    expect(plaene.where((p) => p.contains('asset_search_fts_nr')), isNotEmpty);
    for (final p in plaene) {
      expect(_ganzGelesen.hasMatch(p), isFalse, reason: p);
    }
  });

  test(
    'Ändern, Löschen und Ersetzen halten Index und Nummern gleich',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await aufnahme(db, 'a1', 'Leuchtturm');
      await aufnahme(db, 'a2', 'Hafen');

      await db.setDescription('a1', 'Windrad');
      expect(await imIndex(db, 'Leuchtturm'), isEmpty);
      expect(await imIndex(db, 'Windrad'), ['a1']);

      // Eine ältere Fassung gleicht noch mit `INSERT OR REPLACE` ab: Die alte
      // Zeile verschwindet ohne Lösch-Auslöser. Der Einfüge-Auslöser räumt
      // ihre Indexzeile trotzdem weg.
      await db.customStatement(
        "CREATE TEMP TABLE vom_server AS SELECT * FROM assets WHERE id = 'a2'",
      );
      await db.customStatement("UPDATE vom_server SET description = 'Strand'");
      await db.customStatement(
        'INSERT OR REPLACE INTO assets SELECT * FROM vom_server',
      );
      expect(await zahl(db, 'SELECT count(*) FROM asset_search_fts'), 2);
      expect(await zahl(db, 'SELECT count(*) FROM asset_search_fts_nr'), 2);
      expect(await imIndex(db, 'Hafen'), isEmpty);
      expect(await imIndex(db, 'Strand'), ['a2']);

      // Eine neue Kennung nimmt ihre Indexzeile mit.
      await db.customStatement("UPDATE assets SET id = 'a3' WHERE id = 'a2'");
      expect(await imIndex(db, 'Strand'), ['a3']);

      await db.deleteAssetRows(['a1', 'a3']);
      expect(await zahl(db, 'SELECT count(*) FROM asset_search_fts'), 0);
      expect(await zahl(db, 'SELECT count(*) FROM asset_search_fts_nr'), 0);
    },
  );

  test('eine Bibliothek mit den Auslösern bis 3.87 bekommt beim Öffnen die '
      'neuen und einen sauberen Index – ohne neue Schemastufe', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    await aufnahme(vorher, 'a1', 'Leuchtturm');
    await aufnahme(vorher, 'a2', 'Hafen');
    await vorher.close();

    // Zurück auf den Stand von 3.87: Index ohne Nummern, die alten
    // Auslöser, und die Spuren des Abgleichs (#673) – ein REPLACE liess die
    // alte Zeile von a1 stehen, und von einer gelöschten Aufnahme steht
    // noch Text da.
    final alt = sqlite.sqlite3.open(datei.path);
    for (final t in [
      'assets_fts_insert',
      'assets_fts_update',
      'assets_fts_delete',
    ]) {
      alt.execute('DROP TRIGGER $t');
    }
    alt.execute('DROP TABLE asset_search_fts_nr');
    alt.execute('DROP TABLE asset_search_fts');
    alt.execute(_index387);
    alt.execute(_fuellen387);
    for (final sql in _ausloeser387) {
      alt.execute(sql);
    }
    alt.execute(
      "CREATE TEMP TABLE vom_server AS SELECT * FROM assets WHERE id = 'a1'",
    );
    alt.execute("UPDATE vom_server SET description = 'Windrad'");
    alt.execute('INSERT OR REPLACE INTO assets SELECT * FROM vom_server');
    alt.execute(
      'INSERT INTO asset_search_fts (asset_id, original_file_name, '
      "description) VALUES ('weg', 'weg.jpg', 'Geheimnis')",
    );
    expect(
      (await _plaeneDerAusloeser(_direkt(alt))).where(_ganzGelesen.hasMatch),
      isNotEmpty,
      reason: 'bis 3.87 las jeder Auslöser den ganzen Index',
    );
    final stufe = alt.select('PRAGMA user_version').single.values.single;
    expect(
      alt.select('SELECT count(*) AS n FROM asset_search_fts').single['n'],
      greaterThan(2),
      reason: 'so sah eine verbundene Kopie bis 3.87 aus',
    );
    alt.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    expect(await zahl(db, 'PRAGMA user_version'), stufe);
    expect(stufe, AppDatabase.aktuelleSchemaVersion);

    expect(await zahl(db, 'SELECT count(*) FROM asset_search_fts'), 2);
    expect(await zahl(db, 'SELECT count(*) FROM asset_search_fts_nr'), 2);
    expect(await imIndex(db, 'Leuchtturm'), isEmpty);
    expect(await imIndex(db, 'Geheimnis'), isEmpty);
    expect(await imIndex(db, 'Windrad'), ['a1']);
    expect(await imIndex(db, 'Hafen'), ['a2']);
    expect(
      (await _plaeneDerAusloeser(_ueberDrift(db))).where(_ganzGelesen.hasMatch),
      isEmpty,
    );

    // Weiter wie gewohnt.
    await db.setDescription('a2', 'Strand');
    expect(await imIndex(db, 'Hafen'), isEmpty);
    expect(await imIndex(db, 'Strand'), ['a2']);
  });

  test('ein weiteres Öffnen baut nichts neu', () async {
    final erst = AppDatabase(NativeDatabase(datei));
    await aufnahme(erst, 'a1', 'Leuchtturm');
    // Eine Nummer, die ein Neubau nicht übernähme.
    await erst.customStatement(
      "INSERT INTO asset_search_fts_nr (nr, asset_id) VALUES (999, 'marke')",
    );
    await erst.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    await db.suchindexOhneStufe();
    expect(
      await zahl(
        db,
        "SELECT count(*) FROM asset_search_fts_nr WHERE asset_id = 'marke'",
      ),
      1,
    );
  });
}

/// Fragt mit SQL – über drift oder direkt mit sqlite3.
typedef _Frage = Future<List<Map<String, Object?>>> Function(String sql);

_Frage _ueberDrift(AppDatabase db) =>
    (sql) async => [for (final z in await db.customSelect(sql).get()) z.data];

_Frage _direkt(sqlite.Database db) =>
    (sql) async => [
      for (final z in db.select(sql)) {...z},
    ];

/// Ein Plan, der eine Tabelle oder den Index ganz liest. Ein FTS5-Index
/// wird immer „gescannt“; mit `INDEX 0:=` aber über die rowid, mit leerem
/// `INDEX 0:` ganz.
final _ganzGelesen = RegExp(
  r'SCAN (?!asset_search_fts VIRTUAL TABLE)'
  r'|SCAN asset_search_fts VIRTUAL TABLE INDEX \d+:$',
);

/// Die Abfragepläne jeder Anweisung in den Auslösern des Index – mit einem
/// festen Wert anstelle von `new.…` und `old.…`. `EXPLAIN QUERY PLAN` einer
/// Anweisung auf `assets` zeigt die Auslöser nicht mit.
Future<List<String>> _plaeneDerAusloeser(_Frage frage) async {
  final plaene = <String>[];
  for (final z in await frage(
    "SELECT name, sql FROM sqlite_master WHERE type = 'trigger' "
    "AND tbl_name = 'assets' AND name LIKE 'assets_fts_%'",
  )) {
    final sql = z['sql']! as String;
    final rumpf = sql.substring(
      sql.indexOf('BEGIN') + 'BEGIN'.length,
      sql.lastIndexOf('END'),
    );
    for (final anweisung in rumpf.split(';')) {
      if (anweisung.trim().isEmpty) continue;
      final fest = anweisung.replaceAll(RegExp(r'\b(new|old)\.\w+'), "'x'");
      for (final p in await frage('EXPLAIN QUERY PLAN $fest')) {
        plaene.add('${z['name']}: ${p['detail']}');
      }
    }
  }
  return plaene;
}

/// Index, Füllung und Auslöser, wie 3.87 sie anlegte.
const _index387 = '''
  CREATE VIRTUAL TABLE asset_search_fts USING fts5(
    asset_id UNINDEXED, original_file_name, description, ocr_text,
    ai_caption, ai_caption_de, transkript,
    tokenize = 'unicode61 remove_diacritics 2')
''';

const _fuellen387 = '''
  INSERT INTO asset_search_fts
    (asset_id, original_file_name, description, ocr_text, ai_caption,
     ai_caption_de, transkript)
  SELECT id, original_file_name, coalesce(description, ''),
         coalesce(ocr_text, ''), coalesce(ai_caption, ''),
         coalesce(ai_caption_de, ''), coalesce(transkript, '')
  FROM assets
''';

const _zeile387 = '''
  INSERT INTO asset_search_fts
    (asset_id, original_file_name, description, ocr_text, ai_caption,
     ai_caption_de, transkript)
  VALUES (new.id, new.original_file_name, coalesce(new.description, ''),
          coalesce(new.ocr_text, ''), coalesce(new.ai_caption, ''),
          coalesce(new.ai_caption_de, ''), coalesce(new.transkript, ''));
''';

const _ausloeser387 = [
  'CREATE TRIGGER assets_fts_insert AFTER INSERT ON assets BEGIN '
      '$_zeile387 END',
  '''
  CREATE TRIGGER assets_fts_update
  AFTER UPDATE OF original_file_name, description, ocr_text, ai_caption,
    ai_caption_de, transkript
  ON assets
  WHEN new.original_file_name IS NOT old.original_file_name
    OR new.description IS NOT old.description
    OR new.ocr_text IS NOT old.ocr_text
    OR new.ai_caption IS NOT old.ai_caption
    OR new.ai_caption_de IS NOT old.ai_caption_de
    OR new.transkript IS NOT old.transkript
  BEGIN
    DELETE FROM asset_search_fts WHERE asset_id = old.id;
    $_zeile387
  END''',
  'CREATE TRIGGER assets_fts_delete AFTER DELETE ON assets BEGIN '
      'DELETE FROM asset_search_fts WHERE asset_id = old.id; END',
];
