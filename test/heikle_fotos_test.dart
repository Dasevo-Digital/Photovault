import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/abgleich/abgleichsplan.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/embedding_codec.dart';
import 'package:kern/services/heikle_fotos.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Heikle Fotos vor dem Teilen (#727): welche Aufnahmen genannt werden,
/// was „trotzdem“ sich merkt und was weggelassen ist – mit erfundenen
/// Vektoren, ohne Modell und ohne echte Bilder.
void main() {
  late AppDatabase db;

  /// Zwei Sätze, zwei Achsen: heikel gegen neutral.
  final pruefung = Heikelpruefung([
    (
      heikel: [
        Float32List.fromList([1, 0, 0]),
      ],
      neutral: [
        Float32List.fromList([0, 1, 0]),
      ],
    ),
  ]);
  final heikel = Float32List.fromList([0.35, 0.25, 0.9]);
  final harmlos = Float32List.fromList([0.25, 0.35, 0.9]);

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> aufnahme(
    String id, {
    String art = 'IMAGE',
    bool gesperrt = false,
    bool papierkorb = false,
    Float32List? vektor,
  }) async {
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: 'originals/$id.jpg',
            checksum: 'pruef-$id',
            type: art,
            fileCreatedAt: DateTime(2025, 7, 1),
            importedAt: DateTime(2026),
            isLocked: Value(gesperrt),
            isTrashed: Value(papierkorb),
          ),
        );
    if (vektor != null) await db.saveEmbedding(id, vektor);
  }

  test(
    'genannt wird nur, was heikel wirkt – in der Reihenfolge der Anfrage',
    () async {
      await aufnahme('a', vektor: harmlos);
      await aufnahme('b', vektor: heikel);
      await aufnahme('c', vektor: heikel);
      await aufnahme('ohne'); // noch keine Einbettung: nichts zu sagen
      expect(
        await heikleUnter(db, ['c', 'a', 'ohne', 'b', 'unbekannt'], pruefung),
        ['c', 'b'],
      );
    },
  );

  test(
    'gesperrt und Papierkorb gehen nie hinaus und werden nicht genannt',
    () async {
      await aufnahme('g', gesperrt: true, vektor: heikel);
      await aufnahme('p', papierkorb: true, vektor: heikel);
      expect(await heikleUnter(db, ['g', 'p'], pruefung), isEmpty);
    },
  );

  test('bei Videos zählt das heikelste Standbild', () async {
    await aufnahme('v', art: 'VIDEO', vektor: harmlos);
    await db.setzeVideoeinbettungen('v', [
      (stelle: 0.5, vector: blobFromEmbeddingFloats(heikel)),
    ]);
    expect(await heikleUnter(db, ['v'], pruefung), ['v']);
  });

  test('„trotzdem“ gilt je Foto und fragt danach nicht mehr', () async {
    await aufnahme('b', vektor: heikel);
    await aufnahme('c', vektor: heikel);
    final erst = DateTime.utc(2026, 12, 28, 9);
    await db.fuehreAus(TrotzdemTeilen(const ['b'], erst));
    expect(await heikleUnter(db, ['b', 'c'], pruefung), ['c']);
    // Noch einmal gefragt: Der erste Tag bleibt.
    await db.fuehreAus(TrotzdemTeilen(const ['b', 'c'], DateTime.utc(2027)));
    expect(await heikleUnter(db, ['b', 'c'], pruefung), isEmpty);
    final zeilen = await db.select(db.trotzdemGeteilt).get();
    expect(
      {for (final z in zeilen) z.assetId: z.am.toUtc()},
      {'b': erst, 'c': DateTime.utc(2027)},
    );
  });

  test('der Befehl trägt nur Kennungen und Zeitpunkt, in UTC', () {
    final b = TrotzdemTeilen(const ['b'], DateTime.utc(2026, 12, 28, 9));
    final json = b.alsJson();
    expect(json, {
      'art': 'trotzdemTeilen',
      'werte': {
        'ids': ['b'],
        'am': '2026-12-28T09:00:00.000Z',
      },
    });
    final zurueck = Befehl.ausJson(json) as TrotzdemTeilen;
    expect(zurueck.ids, ['b']);
    expect(zurueck.am, DateTime.utc(2026, 12, 28, 9));
  });

  test('Ausnahmen eines Links: je Link, und sie gehen mit dem Link', () async {
    await db.lasseAusFreigabeWeg('f1', ['a', 'b', 'a']);
    await db.lasseAusFreigabeWeg('f2', ['c']);
    expect(await db.freigabeAusnahmenVon('f1'), {'a', 'b'});
    await db.vergissFreigabeAusnahmen('f1');
    expect(await db.freigabeAusnahmenVon('f1'), isEmpty);
    expect(await db.freigabeAusnahmenVon('f2'), {'c'});
  });

  test('endgültig gelöscht: Entscheidung und Ausnahme gehen mit', () async {
    await aufnahme('b', vektor: heikel);
    await db.fuehreAus(TrotzdemTeilen(const ['b'], DateTime.utc(2026)));
    await db.lasseAusFreigabeWeg('f1', ['b']);
    await db.deleteAssetRows(['b']);
    expect(await db.select(db.trotzdemGeteilt).get(), isEmpty);
    expect(await db.freigabeAusnahmenVon('f1'), isEmpty);
  });

  test(
    'Ausnahmen bleiben auf dem Server, die Entscheidung gleicht sich ab',
    () {
      expect(Abgleichsplan.abgeglichen('freigabe_ausnahmen'), isFalse);
      expect(Abgleichsplan.abgeglichen('trotzdem_geteilt'), isTrue);
    },
  );

  group('Schritt 108', () {
    late Directory temp;
    setUp(() async {
      temp = await Directory.systemTemp.createTemp('pv_schema108_');
    });
    tearDown(() => temp.delete(recursive: true));

    test('legt beide Tabellen leer an, bestehende Zeilen bleiben', () async {
      final datei = File('${temp.path}/library.sqlite');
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
            ),
          );
      await vorher.close();

      // Zurück auf 106: ohne die neuen Tabellen.
      final roh = sqlite.sqlite3.open(datei.path);
      roh.execute('DROP TABLE trotzdem_geteilt');
      roh.execute('DROP TABLE freigabe_ausnahmen');
      roh.execute('PRAGMA user_version = 106');
      roh.close();

      final nachher = AppDatabase(NativeDatabase(datei));
      addTearDown(nachher.close);
      expect((await nachher.assetsByIds(['a1'])).single.id, 'a1');
      expect(await nachher.select(nachher.trotzdemGeteilt).get(), isEmpty);
      expect(await nachher.freigabeAusnahmenVon('f1'), isEmpty);
      await nachher.fuehreAus(TrotzdemTeilen(const ['a1'], DateTime.utc(2026)));
      expect(await nachher.trotzdemGeteilteUnter(['a1']), {'a1'});
    });

    test('läuft noch einmal durch, wenn die Tabellen schon da sind', () async {
      final datei = File('${temp.path}/library.sqlite');
      final vorher = AppDatabase(NativeDatabase(datei));
      await vorher.fuehreAus(TrotzdemTeilen(const ['a1'], DateTime.utc(2026)));
      await vorher.close();
      final roh = sqlite.sqlite3.open(datei.path);
      roh.execute('PRAGMA user_version = 106');
      roh.close();
      final nachher = AppDatabase(NativeDatabase(datei));
      addTearDown(nachher.close);
      expect(await nachher.trotzdemGeteilteUnter(['a1']), {'a1'});
    });
  });
}
