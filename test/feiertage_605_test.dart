import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/feiertage.dart';
import 'package:kern/services/rueckblickseite.dart';

void main() {
  group('Feiertage (#605)', () {
    test('Ostersonntag', () {
      expect(ostersonntag(1985), DateTime(1985, 4, 7));
      expect(ostersonntag(2000), DateTime(2000, 4, 23));
      expect(ostersonntag(2024), DateTime(2024, 3, 31));
      expect(ostersonntag(2025), DateTime(2025, 4, 20));
      expect(ostersonntag(2026), DateTime(2026, 4, 5));
    });

    test('Tage eines Festes', () {
      expect(feiertagstage(Feiertag.ostern, 2026), (
        von: DateTime(2026, 4, 3),
        bis: DateTime(2026, 4, 6),
      ));
      expect(feiertagstage(Feiertag.pfingsten, 2026), (
        von: DateTime(2026, 5, 24),
        bis: DateTime(2026, 5, 25),
      ));
      expect(feiertagstage(Feiertag.silvester, 2026).bis, DateTime(2027));
    });

    test('welches Fest um einen Tag herum liegt', () {
      ({Feiertag feiertag, int jahr})? am(int j, int m, int t) =>
          anstehenderFeiertag(DateTime(j, m, t));
      expect(am(2026, 12, 12), isNull);
      expect(am(2026, 12, 14), (feiertag: Feiertag.weihnachten, jahr: 2026));
      expect(am(2026, 12, 24), (feiertag: Feiertag.weihnachten, jahr: 2026));
      expect(am(2026, 12, 27), (feiertag: Feiertag.weihnachten, jahr: 2026));
      expect(am(2026, 12, 29), (feiertag: Feiertag.silvester, jahr: 2026));
      expect(am(2027, 1, 3), (feiertag: Feiertag.silvester, jahr: 2026));
      expect(am(2027, 1, 5), isNull);
      expect(am(2026, 3, 25), (feiertag: Feiertag.ostern, jahr: 2026));
      expect(am(2026, 5, 20), (feiertag: Feiertag.pfingsten, jahr: 2026));
      expect(am(2026, 7, 1), isNull);
    });
  });

  group('Fest über die Jahre (#605)', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<void> foto(
      String id,
      DateTime wann, {
      bool geraten = false,
      bool liebling = false,
      bool archiviert = false,
    }) => db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: 'originals/$id.jpg',
            checksum: id,
            type: 'IMAGE',
            fileCreatedAt: wann,
            importedAt: DateTime(2026),
            datumGeschaetzt: Value(geraten),
            isFavorite: Value(liebling),
            isArchived: Value(archiviert),
          ),
        );

    test('Ostern wandert: je Jahr die eigenen Ostertage', () async {
      await foto('o2024', DateTime(2024, 3, 31, 11, 7));
      await foto('o2025', DateTime(2025, 4, 21, 15, 2));
      await foto('nicht2025', DateTime(2025, 3, 31, 11, 7)); // kein Ostern
      await foto('geraten', DateTime(2023, 4, 9, 12), geraten: true);
      final f = await feiertagUeberDieJahre(db, heute: DateTime(2026, 3, 30));
      expect(f!.feiertag, Feiertag.ostern);
      expect(f.diesesJahr, 2026);
      expect([for (final j in f.jahre) j.jahr], [2025, 2024]);
      expect(
        [
          for (final j in f.jahre)
            for (final a in j.dinge) a.id,
        ],
        ['o2025', 'o2024'],
      );
      expect(feiertagsKennung(f), 'feiertag-ostern-2026');
    });

    test('Archiviertes kommt nicht in die Erinnerung (#691)', () async {
      await foto('w2025', DateTime(2025, 12, 24, 18, 3));
      await foto('w2024', DateTime(2024, 12, 24, 18, 3), archiviert: true);
      expect(
        await feiertagUeberDieJahre(db, heute: DateTime(2026, 12, 20)),
        isNull,
        reason: 'ohne das archivierte bleibt nur ein Jahr',
      );
    });

    test('ein einziges Jahr ist kein „über die Jahre“', () async {
      await foto('w2025', DateTime(2025, 12, 24, 18, 3));
      expect(
        await feiertagUeberDieJahre(db, heute: DateTime(2026, 12, 20)),
        isNull,
      );
    });

    test('höchstens sechs je Jahr, Lieblinge zuerst gewählt', () async {
      for (var i = 0; i < 20; i++) {
        await foto(
          'w$i',
          DateTime(2024, 12, 24, 10, i * 2, 7),
          liebling: i == 19,
        );
      }
      await foto('w2023', DateTime(2023, 12, 25, 10, 3));
      final f = await feiertagUeberDieJahre(db, heute: DateTime(2026, 12, 20));
      final j2024 = f!.jahre.first;
      expect(j2024.jahr, 2024);
      expect(j2024.dinge, hasLength(feiertagFotosJeJahr));
      expect(j2024.dinge.map((a) => a.id), contains('w19'));
    });
  });
}
