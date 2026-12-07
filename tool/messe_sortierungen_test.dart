// **Was die Reihenfolgen der Kachelwand kosten – mit und ohne ihre
// Indizes (#536).**
//
// Legt eine erfundene Bibliothek an (PV_ANZAHL Aufnahmen, Vorgabe 50 000)
// und misst die Abfrage der Zeitleiste (`watchRasterzeilen`, Ladefenster
// 600) und die Seite des Servers in allen sechs Reihenfolgen – einmal so,
// wie die Bibliothek beim Öffnen ist, einmal ohne die Indizes der
// Reihenfolgen. Dazu, was die Indizes beim Einfügen und Ändern kosten.
// Keine echte Bibliothek: Alles entsteht in einem Ordner unter /tmp und
// wird danach gelöscht.
//
//   flutter test tool/messe_sortierungen_test.dart
//   PV_ANZAHL=100000 flutter test tool/messe_sortierungen_test.dart
//   PV_BEHALTEN=/pfad/kopie.sqlite flutter test tool/messe_sortierungen_test.dart
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show Value, Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/sortierung.dart';

const _sortierindizes = [
  'idx_assets_sortierung_import',
  'idx_assets_sortierung_name',
  'idx_assets_sortierung_bewertung',
  'idx_assets_sortierung_groesse',
];

Future<double> misst(
  String name,
  Future<void> Function() was, {
  int laeufe = 10,
}) async {
  for (var i = 0; i < 2; i++) {
    await was();
  }
  final uhr = Stopwatch()..start();
  for (var i = 0; i < laeufe; i++) {
    await was();
  }
  uhr.stop();
  final je = uhr.elapsedMicroseconds / laeufe / 1000;
  print('${name.padRight(44)} ${je.toStringAsFixed(2).padLeft(8)} ms');
  return je;
}

AssetsCompanion _aufnahme(int i, Random z) {
  final aufgenommen = DateTime(
    2005,
  ).add(Duration(minutes: z.nextInt(10500000)));
  return AssetsCompanion.insert(
    id: 'a$i',
    originalFileName:
        'IMG_${(z.nextInt(9999) + 1).toString().padLeft(4, '0')}.JPG',
    relativePath: 'originals/a$i.jpg',
    checksum: 'pruef$i',
    type: z.nextInt(20) == 0 ? 'VIDEO' : 'IMAGE',
    fileCreatedAt: aufgenommen,
    importedAt: DateTime(2020).add(Duration(seconds: z.nextInt(190000000))),
    // Wie in einer echten Bibliothek: die meisten unbewertet.
    rating: Value(z.nextInt(10) < 7 ? 0 : z.nextInt(5) + 1),
    fileSizeBytes: Value(500000 + z.nextInt(30000000)),
    isTrashed: Value(z.nextInt(100) == 0),
    isArchived: Value(z.nextInt(50) == 0),
    datumVon: z.nextInt(30) == 0 ? Value(aufgenommen) : const Value.absent(),
  );
}

void main() {
  test('Reihenfolgen der Kachelwand', () async {
    final anzahl =
        int.tryParse(Platform.environment['PV_ANZAHL'] ?? '') ?? 50000;
    final ordner = await Directory.systemTemp.createTemp('pv_sortierung');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final db = AppDatabase(
      NativeDatabase.createInBackground(File('${ordner.path}/lib.sqlite')),
    );
    addTearDown(db.close);

    final z = Random(536);
    for (var ab = 0; ab < anzahl; ab += 5000) {
      await db.batch(
        (b) => b.insertAll(db.assets, [
          for (var i = ab; i < min(ab + 5000, anzahl); i++) _aufnahme(i, z),
        ]),
      );
    }
    await db.customStatement('ANALYZE');
    print('$anzahl Aufnahmen\n');
    // Zum Nachsehen mit `sqlite3` (EXPLAIN QUERY PLAN): eine Kopie davon.
    final behalten = Platform.environment['PV_BEHALTEN'];
    if (behalten != null) {
      await db.customStatement('VACUUM INTO ?', [behalten]);
    }

    Future<void> zeitleiste(Rastersortierung s) =>
        db.watchRasterzeilen(limit: 600, sortierung: s).first;
    Future<void> server(Rastersortierung s, int ab) => db
        .customSelect(
          'SELECT $rasterSpalten FROM assets WHERE $zeitleisteSichtbar'
          ' ORDER BY ${sortierungSql(s)}, id DESC LIMIT ? OFFSET ?',
          variables: [const Variable<int>(300), Variable<int>(ab)],
        )
        .get();

    Future<Map<String, double>> runde() async => {
      for (final s in Rastersortierung.values) ...{
        'Zeitleiste ${s.name}': await misst(
          'Zeitleiste ${s.name}',
          () => zeitleiste(s),
        ),
        if (s != rastersortierungVorgabe)
          'Server ${s.name}, Seite 10': await misst(
            'Server ${s.name}, Seite 10',
            () => server(s, 3000),
          ),
      },
    };

    var n = anzahl + 1000000;
    Future<double> einfuegen() async {
      final z2 = Random(1);
      return misst('1000 Aufnahmen einfügen', () async {
        final uhr = Stopwatch()..start();
        await db.batch(
          (b) => b.insertAll(db.assets, [
            for (var i = 0; i < 1000; i++) _aufnahme(n++, z2),
          ]),
        );
        uhr.stop();
      }, laeufe: 3);
    }

    Future<double> bewerten() async {
      var r = 0;
      return misst('500 Bewertungen einzeln ändern', () async {
        r = (r + 1) % 6;
        for (var i = 0; i < 500; i++) {
          await db.customStatement(
            'UPDATE assets SET rating = ? WHERE id = ?',
            [r, 'a${i * 7}'],
          );
        }
      }, laeufe: 3);
    }

    print('--- mit den Indizes der Reihenfolgen');
    final mit = await runde();
    final einfuegenMit = await einfuegen();
    final bewertenMit = await bewerten();
    final groesseMit =
        (await db
                .customSelect(
                  'SELECT sum(pgsize) AS b FROM dbstat WHERE name IN '
                  "(${_sortierindizes.map((n) => "'$n'").join(',')})",
                )
                .getSingleOrNull())
            ?.read<int?>('b');

    for (final n in _sortierindizes) {
      await db.customStatement('DROP INDEX IF EXISTS $n');
    }
    await db.customStatement('ANALYZE');
    print('\n--- ohne die Indizes der Reihenfolgen');
    final ohne = await runde();
    final einfuegenOhne = await einfuegen();
    final bewertenOhne = await bewerten();

    print('\n${'Abfrage'.padRight(44)}  vorher   nachher');
    for (final k in mit.keys) {
      print(
        '${k.padRight(44)} ${ohne[k]!.toStringAsFixed(1).padLeft(7)} '
        '${mit[k]!.toStringAsFixed(1).padLeft(8)} ms',
      );
    }
    print(
      '${'1000 Aufnahmen einfügen'.padRight(44)} '
      '${einfuegenOhne.toStringAsFixed(1).padLeft(7)} '
      '${einfuegenMit.toStringAsFixed(1).padLeft(8)} ms',
    );
    print(
      '${'500 Bewertungen einzeln ändern'.padRight(44)} '
      '${bewertenOhne.toStringAsFixed(1).padLeft(7)} '
      '${bewertenMit.toStringAsFixed(1).padLeft(8)} ms',
    );
    if (groesseMit != null) {
      print(
        'Platz der vier Indizes: ${(groesseMit / 1048576).toStringAsFixed(1)} MB',
      );
    }
  }, timeout: const Timeout(Duration(minutes: 20)));
}
