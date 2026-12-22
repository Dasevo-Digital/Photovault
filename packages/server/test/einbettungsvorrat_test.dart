import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:kern/abgleich/protokoll.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/bildsuche.dart';
import 'package:kern/services/embedding_codec.dart';
import 'package:kern/services/search_filters.dart';
import 'package:kern/services/suchlauf.dart';
import 'package:test/test.dart';

/// Der Vorrat der Einbettungen (Issue #184): einmal geladen, danach aus
/// dem Speicher – und neu geladen, sobald sich etwas geändert hat, auch
/// wenn die Änderung als fertige Zeile aus dem Abgleich kommt.
void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    for (final id in ['a1', 'a2']) {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: 'p$id',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2025),
              importedAt: DateTime(2026),
            ),
          );
    }
    await db.saveEmbedding('a1', Float32List.fromList([1, 0]));
  });
  tearDown(() => db.close());

  test('derselbe Vorrat, solange sich nichts ändert', () async {
    final erst = await db.einbettungenImSpeicher();
    expect(identical(await db.einbettungenImSpeicher(), erst), isTrue);
    await db.saveEmbedding('a2', Float32List.fromList([0, 1]));
    expect(
      (await db.einbettungenImSpeicher()).keys,
      unorderedEquals(['a1', 'a2']),
    );
  });

  test('eine Einbettung aus dem Abgleich ist danach zu finden', () async {
    expect((await db.einbettungenImSpeicher()).keys, ['a1']);
    // So kommt sie an einem verbundenen Gerät an: als Zeile, an den
    // Abfragen vorbei, die den Stand sonst hochzählen.
    await Protokoll(db).wendeAn([
      Zeilenstand(
        'image_embeddings',
        ['a2'],
        {
          'asset_id': 'a2',
          'vector': blobFromEmbeddingFloats(Float32List.fromList([0, 1])),
        },
      ),
    ]);
    expect(
      (await db.einbettungenImSpeicher()).keys,
      unorderedEquals(['a1', 'a2']),
      reason: 'vorher blieb der alte Vorrat stehen, solange er warm war',
    );
    final treffer = await suchlauf(
      db,
      text: 'x',
      art: Suchart.inhalt,
      vektor: Float32List.fromList([0, 1]),
    );
    expect(treffer.first.id, 'a2');
  });

  test('der Papierkorb eines anderen Geräts nimmt sie heraus', () async {
    await db.saveEmbedding('a2', Float32List.fromList([0, 1]));
    expect((await db.einbettungenImSpeicher()).keys, hasLength(2));
    final zeile = await (db.select(
      db.assets,
    )..where((t) => t.id.equals('a2'))).getSingle();
    final werte = zeile
        .toColumns(false)
        .map((k, v) => MapEntry(k, (v as dynamic).value));
    // Wie der Abgleich SQLite-Werte überträgt: Wahrheitswerte als Zahl,
    // Zeitpunkte als Sekunden.
    final roh = {
      for (final e in werte.entries)
        e.key: switch (e.value) {
          final bool b => b ? 1 : 0,
          final DateTime d => d.millisecondsSinceEpoch ~/ 1000,
          final v => v,
        },
    };
    await Protokoll(db).wendeAn([
      Zeilenstand('assets', ['a2'], {...roh, 'is_trashed': 1}),
    ]);
    expect((await db.einbettungenImSpeicher()).keys, ['a1']);
  });

  group('Ergänzen statt neu laden (#645)', () {
    // An den Abfragen vorbei geändert: Ein neues Laden fände diesen
    // Vektor, eine Ergänzung nicht – so sieht der Test, welches lief.
    Future<void> heimlich(String id, List<double> v) => db.customStatement(
      'UPDATE image_embeddings SET vector = ? WHERE asset_id = ?',
      [blobFromEmbeddingFloats(Float32List.fromList(v)), id],
    );

    test('eine neue Einbettung kommt dazu, ohne alles neu zu laden', () async {
      final erst = await db.einbettungenImSpeicher();
      await heimlich('a1', [9, 9]);
      await db.saveEmbedding('a2', Float32List.fromList([0, 1]));
      final dann = await db.einbettungenImSpeicher();
      expect(dann.keys, unorderedEquals(['a1', 'a2']));
      expect(dann['a1'], [1, 0], reason: 'nicht neu geladen');
      expect(dann['a2'], [0, 1]);
      // Die alte Karte gehört anderen Aufrufern: Sie bleibt, wie sie war.
      expect(erst.keys, ['a1']);
      expect(identical(await db.einbettungenImSpeicher(), dann), isTrue);
    });

    test('Papierkorb und Abgleich bauen ihn neu auf', () async {
      await db.saveEmbedding('a2', Float32List.fromList([0, 1]));
      await db.einbettungenImSpeicher();
      await heimlich('a1', [9, 9]);
      await db.moveToTrash(['a2']);
      final dann = await db.einbettungenImSpeicher();
      expect(dann.keys, ['a1']);
      expect(dann['a1'], [9, 9]);
      await heimlich('a1', [7, 7]);
      db.einbettungenVeraendert();
      expect((await db.einbettungenImSpeicher())['a1'], [7, 7]);
    });

    test('zwei Suchen zugleich sehen beide den Zugang', () async {
      await db.einbettungenImSpeicher();
      await db.saveEmbedding('a2', Float32List.fromList([0, 1]));
      final beide = await Future.wait([
        db.einbettungenImSpeicher(),
        db.einbettungenImSpeicher(),
      ]);
      for (final k in beide) {
        expect(k.keys, unorderedEquals(['a1', 'a2']));
      }
      await db.saveEmbedding('a1', Float32List.fromList([1, 1]));
      expect((await db.einbettungenImSpeicher())['a1'], [1, 1]);
    });

    test('ein neuer Lauf über ein Video ersetzt seine Standbilder', () async {
      Future<void> standbilder(String id, List<List<double>> bilder) =>
          db.setzeVideoeinbettungen(id, [
            for (var i = 0; i < bilder.length; i++)
              (
                stelle: i / bilder.length,
                vector: blobFromEmbeddingFloats(
                  Float32List.fromList(bilder[i]),
                ),
              ),
          ]);
      await standbilder('a1', [
        [1, 0],
        [0, 1],
      ]);
      final bilder = await db.einbettungenImSpeicher();
      expect((await db.videoeinbettungenImSpeicher())['a1'], hasLength(2));
      await standbilder('a2', [
        [1, 1],
      ]);
      await standbilder('a1', [
        [0.5, 0.5],
      ]);
      final videos = await db.videoeinbettungenImSpeicher();
      expect(videos['a1'], [
        [0.5, 0.5],
      ]);
      expect(videos['a2'], [
        [1, 1],
      ]);
      // Der Bildvorrat bleibt, wie er war.
      expect(identical(await db.einbettungenImSpeicher(), bilder), isTrue);
    });
  });

  test('die Inhaltssuche ohne Filter findet dasselbe wie mit allen '
      'sichtbaren Kennungen (#645)', () async {
    final zufall = math.Random(645);
    Float32List vektor() =>
        Float32List.fromList([for (var i = 0; i < 4; i++) zufall.nextDouble()]);
    Future<void> aufnahme(
      String id, {
      String typ = 'IMAGE',
      String? partner,
      String? stapel,
      bool titelbild = false,
      bool papierkorb = false,
      bool gesperrt = false,
      bool archiv = false,
    }) async {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: 'p$id',
              type: typ,
              fileCreatedAt: DateTime(2025),
              importedAt: DateTime(2026),
              linkedAssetId: Value(partner),
              stackId: Value(stapel),
              isStackCover: Value(titelbild),
              isTrashed: Value(papierkorb),
              isLocked: Value(gesperrt),
              isArchived: Value(archiv),
            ),
          );
      await db.saveEmbedding(id, vektor());
    }

    await db.saveEmbedding('a1', vektor());
    await db.saveEmbedding('a2', vektor());
    await aufnahme('weg', papierkorb: true);
    await aufnahme('zu', gesperrt: true);
    await aufnahme('archiv', archiv: true);
    await aufnahme('live', partner: 'live-film');
    await aufnahme('live-film', typ: 'VIDEO', partner: 'live');
    await aufnahme('oben', stapel: 's', titelbild: true);
    await aufnahme('unten', stapel: 's');
    await aufnahme('film', typ: 'VIDEO');
    await db.setzeVideoeinbettungen('film', [
      for (var i = 0; i < 3; i++)
        (stelle: i / 3, vector: blobFromEmbeddingFloats(vektor())),
    ]);
    await db.setzeVideoeinbettungen('live-film', [
      (stelle: 0, vector: blobFromEmbeddingFloats(vektor())),
    ]);

    for (var i = 0; i < 20; i++) {
      final suche = vektor();
      final bisher = rangfolgeDerBildsuche(
        suche,
        suchkandidatenAus(
          await db.allEmbeddings(),
          await db.alleVideoeinbettungen(),
        ),
        (await db.searchAssetIds(const SearchFilters())).toSet(),
      );
      expect(bisher, isNot(contains('unten')));
      expect(
        await suchlaufKennungen(
          db,
          text: 'x',
          art: Suchart.inhalt,
          vektor: suche,
        ),
        bisher,
      );
      // Mit Filter wie bisher über die erlaubten Kennungen.
      const nurVideos = Suchfilter(art: MediaTypeFilter.video);
      expect(
        await suchlaufKennungen(
          db,
          text: 'x',
          art: Suchart.inhalt,
          filter: nurVideos,
          vektor: suche,
        ),
        rangfolgeDerBildsuche(
          suche,
          suchkandidatenAus(
            await db.allEmbeddings(),
            await db.alleVideoeinbettungen(),
          ),
          (await db.searchAssetIds(nurVideos.alsFilter)).toSet(),
        ),
      );
    }
    expect(
      await db.ausserhalbDerSuche(),
      unorderedEquals(['weg', 'zu', 'live-film', 'unten']),
    );
  });
}
