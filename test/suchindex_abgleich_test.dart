import 'dart:convert';

import 'package:drift/drift.dart' show Value, Variable, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/abgleich/protokoll.dart';
import 'package:kern/db/database.dart';

/// **Verbunden fand die Suche geänderte und gelöschte Texte weiter (#673).**
///
/// Der Abgleich schrieb jede Zeile vom Server mit `INSERT OR REPLACE`.
/// SQLite löscht dabei die alte Zeile, ohne ihren Lösch-Auslöser zu rufen
/// (nur mit `recursive_triggers`); der Einfüge-Auslöser läuft trotzdem. Zu
/// jeder Änderung kam so eine Indexzeile dazu, die alte blieb: Die Suche
/// fand den alten Wortlaut, und gelöschter Text stand weiter lesbar in der
/// Datei.
void main() {
  // Zwei Datenbanken je Prüfung sind hier die Absicht.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase server, geraet;
  late Protokoll ps, pg;
  var stand = 0;

  setUp(() async {
    server = AppDatabase(NativeDatabase.memory());
    geraet = AppDatabase(NativeDatabase.memory());
    ps = Protokoll(server);
    pg = Protokoll(geraet);
    await ps.richteEin(mitschreiben: -1);
    await pg.richteEin(mitschreiben: 0);
    stand = 0;
  });
  tearDown(() async {
    await server.close();
    await geraet.close();
  });

  Future<void> aufnahme(String id, {String? beschreibung}) => server
      .into(server.assets)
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

  /// Holt alles Neue über JSON und wendet es auf dem Gerät an – wie
  /// `Abgleich.empfange`, mit dem Sicherheitsnetz des Geräts.
  Future<void> gleicheAb() async {
    while (true) {
      final s = await ps.seit(stand, anzahl: 500);
      final ueberDasNetz = [
        for (final z in s.zeilen)
          Zeilenstand.ausJson(
            (jsonDecode(jsonEncode(z.alsJson())) as Map)
                .cast<String, Object?>(),
          ),
      ];
      await geraet.transaction(() => pg.frei(() => pg.wendeAn(ueberDasNetz)));
      stand = s.bis;
      if (!s.mehr) return;
    }
  }

  Future<int> zahl(AppDatabase db, String sql) async =>
      (await db.customSelect(sql).getSingle()).data.values.single as int;

  /// Was der Index des Geräts zu [wort] findet – ohne Umweg über die
  /// Aufnahmen, also auch verwaiste Zeilen.
  Future<List<String>> imIndex(String wort) async => [
    for (final z
        in await geraet
            .customSelect(
              'SELECT asset_id FROM asset_search_fts WHERE asset_search_fts '
              'MATCH ?',
              variables: [Variable<String>('"$wort"*')],
            )
            .get())
      z.read<String>('asset_id'),
  ];

  test('eine geänderte und eine gelöschte Beschreibung sind danach nicht mehr '
      'zu finden', () async {
    await aufnahme('a1', beschreibung: 'Leuchtturm');
    await gleicheAb();
    expect(await geraet.textfundstellen('Leuchtturm'), ['a1']);

    await server.fuehreAus(const BeschreibungSetzen(['a1'], 'Windrad'));
    await gleicheAb();
    expect(
      await zahl(geraet, 'SELECT count(*) FROM asset_search_fts'),
      1,
      reason: 'eine Aufnahme, eine Indexzeile',
    );
    expect(await imIndex('Leuchtturm'), isEmpty);
    expect(await geraet.textfundstellen('Leuchtturm'), isEmpty);
    expect(await geraet.textfundstellen('Windrad'), ['a1']);

    // Gelöscht: Der Text darf auch nicht mehr in der Datei stehen.
    await server.fuehreAus(const BeschreibungSetzen(['a1'], ''));
    await gleicheAb();
    expect(await zahl(geraet, 'SELECT count(*) FROM asset_search_fts'), 1);
    expect(await imIndex('Windrad'), isEmpty);
    expect(await geraet.textfundstellen('Windrad'), isEmpty);
    expect(await geraet.textfundstellen('a1'), ['a1'], reason: 'Dateiname');
  });

  test('eine Änderung ohne neuen Text lässt den Index in Ruhe', () async {
    await aufnahme('a1', beschreibung: 'Leuchtturm');
    await gleicheAb();
    // Den Index verstimmen: Was ihn danach wieder füllt, war ein Auslöser.
    await geraet.customStatement('DELETE FROM asset_search_fts');

    await server.fuehreAus(const BewertungSetzen(['a1'], 4));
    await gleicheAb();

    expect((await geraet.assetsByIds(['a1'])).single.rating, 4);
    expect(
      await zahl(geraet, 'SELECT count(*) FROM asset_search_fts'),
      0,
      reason: 'nur die Bewertung kam – ein UPSERT schreibt den Index nicht',
    );
  });

  // Eine Seite bringt jede Zeile an der Stelle ihrer letzten Änderung. Gibt
  // der Server die Prüfsumme von B an A und löscht B danach, kommt A vor
  // der Löschung von B. `REPLACE` räumte B beim Einfügen von A still weg –
  // ohne Lösch-Auslöser –, und die Löschung danach fand keine Zeile mehr.
  test('eine Aufnahme, die eine Prüfsumme freigibt und dann geht, lässt '
      'keinen Text zurück', () async {
    await aufnahme('a', beschreibung: 'Hafen');
    await aufnahme('b', beschreibung: 'Bergkapelle');
    await gleicheAb();

    await server.customStatement(
      "UPDATE assets SET checksum = 'frei' WHERE id = 'b'",
    );
    await server.customStatement(
      "UPDATE assets SET checksum = 'pruef-b' WHERE id = 'a'",
    );
    await server.deleteAssetRows(['b']);
    await gleicheAb();

    expect(
      [
        for (final a in await geraet.assetsByIds(['a', 'b'])) a.id,
      ],
      ['a'],
    );
    expect((await geraet.assetsByIds(['a'])).single.checksum, 'pruef-b');
    expect(await imIndex('Bergkapelle'), isEmpty);
    expect(await zahl(geraet, 'SELECT count(*) FROM asset_search_fts'), 1);
    expect(await zahl(geraet, 'SELECT count(*) FROM asset_search_fts_nr'), 1);
  });

  test('eine Aufnahme, die eine Prüfsumme freigibt und sich danach ändert, '
      'kommt vollständig wieder', () async {
    await aufnahme('a', beschreibung: 'Hafen');
    await aufnahme('b', beschreibung: 'Bergkapelle');
    await gleicheAb();

    await server.customStatement(
      "UPDATE assets SET checksum = 'frei' WHERE id = 'b'",
    );
    await server.customStatement(
      "UPDATE assets SET checksum = 'pruef-b' WHERE id = 'a'",
    );
    await server.fuehreAus(const BeschreibungSetzen(['b'], 'Waldkapelle'));
    await gleicheAb();

    final hier = {
      for (final a in await geraet.assetsByIds(['a', 'b']))
        a.id: (a.checksum, a.description),
    };
    expect(hier, {'a': ('pruef-b', 'Hafen'), 'b': ('frei', 'Waldkapelle')});
    expect(await imIndex('Bergkapelle'), isEmpty);
    expect(await imIndex('Waldkapelle'), ['b']);
    expect(await zahl(geraet, 'SELECT count(*) FROM asset_search_fts'), 2);
  });

  test('ein Schlagwortname, der den Besitzer wechselt, hält den Abgleich '
      'nicht auf', () async {
    await server.customStatement(
      "INSERT INTO tags (id, name) VALUES ('t1', 'Hafen')",
    );
    await gleicheAb();

    await server.customStatement(
      "UPDATE tags SET name = 'Meer' WHERE id = 't1'",
    );
    await server.customStatement(
      "INSERT INTO tags (id, name) VALUES ('t2', 'Hafen')",
    );
    await server.customStatement(
      "UPDATE tags SET name = 'Ozean' WHERE id = 't1'",
    );
    await gleicheAb();

    expect(
      {
        for (final z
            in await geraet.customSelect('SELECT id, name FROM tags').get())
          z.read<String>('id'): z.read<String>('name'),
      },
      {'t1': 'Ozean', 't2': 'Hafen'},
    );
  });
}
