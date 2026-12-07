import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/sortierung.dart';

/// Schreibt jede Abfrage mit, damit ihr Plan sich zeigen lässt.
class _Mitschnitt extends QueryInterceptor {
  QueryExecutor? _ausfuehrer;
  final abfragen = <(String, List<Object?>)>[];

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    _ausfuehrer = executor;
    abfragen.add((statement, args));
    return executor.runSelect(statement, args);
  }

  Future<String> plan(String sql, List<Object?> args) async => [
    for (final z in await _ausfuehrer!.runSelect(
      'EXPLAIN QUERY PLAN $sql',
      args,
    ))
      z['detail'],
  ].join(' | ');
}

/// #536: Die Reihenfolgen der Kachelwand ausser dem Aufnahmedatum hatten
/// keinen Index – jede Abfrage sortierte alle sichtbaren Zeilen im
/// Speicher, bei 50.000 Fotos 40 ms, bei jeder Änderung erneut. Und zwei
/// Indizes standen nur im Weg der Wanderung, eine neue Bibliothek bekam sie
/// nie.
void main() {
  late _Mitschnitt mitschnitt;
  late AppDatabase db;

  setUp(() async {
    mitschnitt = _Mitschnitt();
    db = AppDatabase(NativeDatabase.memory().interceptWith(mitschnitt));
    await db.batch(
      (b) => b.insertAll(db.assets, [
        for (var i = 0; i < 600; i++)
          AssetsCompanion.insert(
            id: 'a$i',
            originalFileName: 'IMG_${i % 97}.jpg',
            relativePath: 'originals/a$i.jpg',
            checksum: 'pruef$i',
            type: 'IMAGE',
            fileCreatedAt: DateTime(1990 + i % 30, 1 + i % 12, 3),
            importedAt: DateTime(2026, 1, 1, 0, i),
            rating: Value(i % 10 == 0 ? 1 + i % 5 : 0),
            fileSizeBytes: Value(1000 + i * 37 % 5000),
            isFavorite: Value(i % 3 == 0),
            isArchived: Value(i % 50 == 0),
          ),
      ]),
    );
    await db.statistikPflegen();
  });
  tearDown(() => db.close());

  Future<List<String>> indizes() async => [
    for (final z
        in await db
            .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
            .get())
      z.read<String>('name'),
  ];

  /// Die Pläne aller Abfragen auf `assets`, die [abfrage] stellt.
  Future<List<String>> plaene(Future<Object?> Function() abfrage) async {
    mitschnitt.abfragen.clear();
    await abfrage();
    return [
      for (final (sql, args) in [...mitschnitt.abfragen])
        if (sql.contains('"assets"') || sql.contains('FROM assets'))
          await mitschnitt.plan(sql, args),
    ];
  }

  const indexFuer = {
    Rastersortierung.aufnahmeNeu: 'idx_assets_kalender',
    Rastersortierung.aufnahmeAlt: 'idx_assets_kalender',
    Rastersortierung.importNeu: 'idx_assets_sortierung_import',
    Rastersortierung.name: 'idx_assets_sortierung_name',
    Rastersortierung.bewertung: 'idx_assets_sortierung_bewertung',
    Rastersortierung.groesse: 'idx_assets_sortierung_groesse',
  };

  test('eine neue Bibliothek hat alle Indizes, auch die beiden aus dem '
      'Weg der Wanderung', () async {
    expect(
      await indizes(),
      containsAll([
        'idx_beziehung_andere',
        'idx_ereignis_person',
        'idx_assets_sortierung_import',
        'idx_assets_sortierung_name',
        'idx_assets_sortierung_bewertung',
        'idx_assets_sortierung_groesse',
      ]),
    );
  });

  test('ein zweites Öffnen legt nichts doppelt an', () async {
    final vorher = await indizes();
    await db.indizesOhneStufe();
    expect(await indizes(), unorderedEquals(vorher));
  });

  test('jede Reihenfolge der Kachelwand liest ihren Index, statt alles '
      'im Speicher zu sortieren', () async {
    for (final s in Rastersortierung.values) {
      for (final abfrage in <Future<Object?> Function()>[
        // Zeitleiste, Favoriten und Archiv als schmale Rasterzeilen …
        () => db.watchRasterzeilen(limit: 600, sortierung: s).first,
        () => db
            .watchRasterzeilen(limit: 600, sortierung: s, favoritesOnly: true)
            .first,
        () =>
            db.watchRasterzeilen(limit: 600, sortierung: s, archiv: true).first,
        // … und über den Abfragebauer, mit gebundenen Parametern.
        () => db.watchTimeline(limit: 600, sortierung: s).first,
      ]) {
        final p = await plaene(abfrage);
        expect(p, hasLength(1), reason: s.name);
        expect(p.single, contains(indexFuer[s]), reason: '${s.name}: $p');
        expect(p.single, isNot(contains('TEMP B-TREE')), reason: s.name);
      }
    }
  });

  test('die Seiten des Servers sortieren höchstens innerhalb gleicher '
      'Werte nach', () async {
    // Dieselbe Abfrage wie `Api.aufnahmen` für alle Reihenfolgen ausser
    // der Vorgabe: zusätzlich nach der Kennung, damit nichts zwischen zwei
    // Seiten die Plätze tauscht.
    for (final s in Rastersortierung.values) {
      if (s == rastersortierungVorgabe) continue;
      final sql =
          'SELECT $rasterSpalten FROM assets WHERE $zeitleisteSichtbar'
          ' ORDER BY ${sortierungSql(s)}, id DESC LIMIT ? OFFSET ?';
      final p = await plaene(
        () => db
            .customSelect(
              sql,
              variables: const [Variable<int>(300), Variable<int>(300)],
            )
            .get(),
      );
      expect(p.single, contains(indexFuer[s]), reason: s.name);
      // „FOR LAST TERM OF ORDER BY“ ordnet nur Zeilen mit gleichem Wert
      // und Datum; ein „FOR ORDER BY“ hiesse, alles zu sortieren.
      expect(p.single, isNot(contains('TEMP B-TREE FOR ORDER BY')));
    }
  });

  test(
    'Verwandte und Ereignisse einer Person kommen aus einem Index',
    () async {
      // So fragt das Zusammenführen zweier Personen nach ihren Kanten.
      await db.customSelect('SELECT 1').get();
      final kanten = await mitschnitt.plan(
        'SELECT * FROM person_beziehungen WHERE person_id = ? OR andere_id = ?',
        ['p1', 'p1'],
      );
      expect(kanten, contains('idx_beziehung_andere'));
      expect(kanten, isNot(contains('SCAN person_beziehungen')));

      // Die Ereignisse für die Familienkarte.
      mitschnitt.abfragen.clear();
      await db.verorteteEreignisseFuerPersonen(['p1', 'p2']);
      final (sql, args) = mitschnitt.abfragen.single;
      final ereignisse = await mitschnitt.plan(sql, args);
      expect(ereignisse, contains('idx_ereignis_person'));
      expect(ereignisse, isNot(contains('SCAN lebensereignisse')));
    },
  );
}
