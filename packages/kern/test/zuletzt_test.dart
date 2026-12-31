// #764: „Zuletzt angesehen“, „Zuletzt bearbeitet“ und „Zuletzt geteilt“ –
// Reihenfolge, Grenze, gesperrte und gelöschte Fotos, Leeren und
// Abschalten.
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/zuletzt.dart';
import 'package:test/test.dart';

void main() {
  late AppDatabase db;
  late Directory ordner;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    ordner = await Directory.systemTemp.createTemp('pv_zuletzt_');
  });
  tearDown(() async {
    await db.close();
    await ordner.delete(recursive: true);
  });

  Future<void> aufnahme(String id, {String typ = 'IMAGE'}) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'p-$id',
          type: typ,
          fileCreatedAt: DateTime(2026, 6, 1, 12),
          importedAt: DateTime(2026, 6, 1),
        ),
      );

  Zuletztablage ablage() => Zuletztablage(File('${ordner.path}/zuletzt.json'));

  List<String> ids(Iterable<Object> l) => [
    for (final x in l) x is AssetData ? x.id : (x as Verlaufseintrag).id,
  ];

  group('Listen', () {
    test('vorn ankommen, nach vorn rücken, höchstens 200', () {
      final t0 = DateTime.utc(2026, 12, 1);
      var l = <Verlaufseintrag>[];
      l = vorneAnfuegen(l, ['a'], t0);
      l = vorneAnfuegen(l, ['b'], t0.add(const Duration(minutes: 1)));
      l = vorneAnfuegen(l, ['c'], t0.add(const Duration(minutes: 2)));
      expect(ids(l), ['c', 'b', 'a']);
      l = vorneAnfuegen(l, ['a'], t0.add(const Duration(minutes: 3)));
      expect(ids(l), ['a', 'c', 'b'], reason: 'kein zweiter Eintrag');
      for (var i = 0; i < 250; i++) {
        l = vorneAnfuegen(l, ['n$i'], t0.add(Duration(hours: i)));
      }
      expect(l, hasLength(zuletztGrenze));
      expect(l.first.id, 'n249');
      expect(l.last.id, 'n50');
    });

    test('mischen: neueste zuerst, jede einmal mit ihrem jüngsten Mal', () {
      final t = DateTime.utc(2026, 12, 1);
      final m = mischeVerlaeufe([
        [
          Verlaufseintrag('a', t.add(const Duration(hours: 1))),
          Verlaufseintrag('b', t),
        ],
        [
          Verlaufseintrag('b', t.add(const Duration(hours: 2))),
          Verlaufseintrag('c', t.add(const Duration(minutes: 30))),
        ],
      ]);
      expect(ids(m), ['b', 'a', 'c']);
      expect(m.first.wann, t.add(const Duration(hours: 2)));
    });
  });

  group('Ablage', () {
    test(
      'drei Fotos in der Reihenfolge des Ansehens, über einen Neustart',
      () async {
        for (final id in ['eins', 'zwei', 'drei']) {
          await aufnahme(id);
        }
        final a = ablage();
        final t = DateTime.utc(2026, 12, 31, 10);
        await a.merkeAngesehen('eins', jetzt: t);
        await a.merkeAngesehen(
          'zwei',
          jetzt: t.add(const Duration(seconds: 5)),
        );
        await a.merkeAngesehen(
          'drei',
          jetzt: t.add(const Duration(seconds: 9)),
        );
        await a.geschrieben();

        final wieder = ablage();
        final liste = await ladeZuletzt(
          db,
          Zuletztart.angesehen,
          ablage: wieder,
        );
        expect(ids(liste), ['drei', 'zwei', 'eins']);
      },
    );

    test('gesperrte und gelöschte Fotos stehen nie darin', () async {
      for (final id in ['offen', 'gesperrt', 'weg']) {
        await aufnahme(id);
      }
      final a = ablage();
      await a.merkeAngesehen('offen');
      await a.merkeAngesehen('gesperrt');
      await a.merkeAngesehen('weg');
      await a.merkeAngesehen('unbekannt');
      await (db.update(db.assets)..where((x) => x.id.equals('gesperrt'))).write(
        const AssetsCompanion(isLocked: Value(true)),
      );
      await db.fuehreAus(InDenPapierkorb(['weg']));
      expect(ids(await ladeZuletzt(db, Zuletztart.angesehen, ablage: a)), [
        'offen',
      ]);
      await a.merkeGeteilt(['gesperrt', 'offen']);
      expect(ids(await ladeZuletzt(db, Zuletztart.geteilt, ablage: a)), [
        'offen',
      ]);
    });

    test(
      '„Verlauf leeren“ leert beide Listen und das ältere vom Server',
      () async {
        for (final id in ['a', 'b', 'c']) {
          await aufnahme(id);
        }
        final a = ablage();
        final t = DateTime.utc(2026, 12, 31, 10);
        await a.merkeAngesehen('a', jetzt: t);
        await a.merkeGeteilt(['b'], jetzt: t);
        final server = [
          Verlaufseintrag('c', t.subtract(const Duration(days: 1))),
        ];
        expect(
          ids(
            await ladeZuletzt(
              db,
              Zuletztart.geteilt,
              ablage: a,
              vomServer: () async => server,
            ),
          ),
          ['b', 'c'],
        );
        await a.leere(jetzt: t.add(const Duration(minutes: 1)));
        await a.geschrieben();
        final wieder = ablage();
        expect(
          await ladeZuletzt(db, Zuletztart.angesehen, ablage: wieder),
          isEmpty,
        );
        expect(
          await ladeZuletzt(
            db,
            Zuletztart.geteilt,
            ablage: wieder,
            vomServer: () async => server,
          ),
          isEmpty,
        );
        // Was danach geteilt wird, steht wieder da.
        final spaeter = Verlaufseintrag('c', t.add(const Duration(hours: 1)));
        expect(
          ids(
            await ladeZuletzt(
              db,
              Zuletztart.geteilt,
              ablage: wieder,
              vomServer: () async => [spaeter],
            ),
          ),
          ['c'],
        );
      },
    );

    test(
      'abgeschaltet: nichts gemerkt, nichts gezeigt, das Alte fort',
      () async {
        await aufnahme('a');
        await aufnahme('b');
        final a = ablage();
        await a.merkeAngesehen('a');
        await a.setzeAn(false);
        await a.merkeAngesehen('b');
        await a.merkeGeteilt(['b']);
        expect(a.angesehen, isEmpty);
        expect(a.geteilt, isEmpty);
        expect(await ladeZuletzt(db, Zuletztart.angesehen, ablage: a), isEmpty);
        expect(
          await ladeZuletzt(
            db,
            Zuletztart.geteilt,
            ablage: a,
            vomServer: () async => [Verlaufseintrag('a', DateTime.now())],
          ),
          isEmpty,
        );
        await a.geschrieben();
        final wieder = ablage();
        await wieder.lade();
        expect(wieder.an, isFalse);
        await wieder.setzeAn(true);
        await wieder.merkeAngesehen('b');
        expect(ids(wieder.angesehen), ['b']);
      },
    );

    test('höchstens 200 Fotos, auch nach dem Neuladen', () async {
      final a = ablage();
      final t = DateTime.utc(2026, 12, 1);
      for (var i = 0; i < 230; i++) {
        await a.merkeAngesehen('f$i', jetzt: t.add(Duration(minutes: i)));
      }
      await a.geschrieben();
      final wieder = ablage();
      await wieder.lade();
      expect(wieder.angesehen, hasLength(200));
      expect(wieder.angesehen.first.id, 'f229');
      expect(wieder.angesehen.last.id, 'f30');
    });

    test('eine kaputte Datei ist ein leerer Verlauf', () async {
      await File('${ordner.path}/zuletzt.json').writeAsString('{kaputt');
      final a = ablage();
      await a.lade();
      expect(a.an, isTrue);
      expect(a.angesehen, isEmpty);
      await a.merkeAngesehen('x');
      expect(ids(a.angesehen), ['x']);
    });
  });

  group('Bearbeitet', () {
    test(
      'neueste Bearbeitung zuerst, aus allen Tabellen, ohne gesperrte',
      () async {
        for (final id in ['entw', 'video', 'rest', 'alt', 'gesperrt', 'weg']) {
          await aufnahme(id, typ: id == 'video' ? 'VIDEO' : 'IMAGE');
        }
        final t = DateTime.utc(2026, 12, 30, 8);
        Future<void> entwickelt(String id, DateTime wann) => db
            .into(db.developSettings)
            .insert(
              DevelopSettingsCompanion.insert(assetId: id, updatedAt: wann),
            );
        await entwickelt('alt', t);
        await entwickelt('entw', t.add(const Duration(hours: 3)));
        await entwickelt('gesperrt', t.add(const Duration(hours: 5)));
        await entwickelt('weg', t.add(const Duration(hours: 6)));
        await db
            .into(db.videoTrims)
            .insert(
              VideoTrimsCompanion.insert(
                assetId: 'video',
                startSeconds: 0,
                endSeconds: 3,
                updatedAt: t.add(const Duration(hours: 1)),
              ),
            );
        final rest = t.add(const Duration(hours: 4));
        await (db.update(db.assets)..where((x) => x.id.equals('rest'))).write(
          AssetsCompanion(
            restoredRelativePath: Value(
              'restored/rest-${rest.microsecondsSinceEpoch}.jpg',
            ),
          ),
        );
        // Ein Pfad von vor 3.52 trägt keinen Zeitpunkt – und zählt nicht.
        await (db.update(db.assets)..where((x) => x.id.equals('alt'))).write(
          const AssetsCompanion(
            restoredRelativePath: Value('restored/alt.jpg'),
          ),
        );
        await (db.update(db.assets)..where((x) => x.id.equals('gesperrt')))
            .write(const AssetsCompanion(isLocked: Value(true)));
        await db.fuehreAus(InDenPapierkorb(['weg']));

        final e = await db.zuletztBearbeitet();
        expect(ids(e), ['rest', 'entw', 'video', 'alt']);
        expect(e.first.wann.toUtc(), rest);
        expect(e[1].wann.toUtc(), t.add(const Duration(hours: 3)));
        expect(ids(await ladeZuletzt(db, Zuletztart.bearbeitet)), [
          'rest',
          'entw',
          'video',
          'alt',
        ]);
        expect(await db.zuletztBearbeitet(grenze: 2), hasLength(2));
      },
    );
  });

  test('Änderungen melden sich: gleich beim Abonnieren und danach', () async {
    final a = ablage();
    final meldungen = <void>[];
    final abo = db.zuletztAenderungen(a).listen(meldungen.add);
    await Future<void>.delayed(Duration.zero);
    expect(meldungen, hasLength(1));
    await a.merkeAngesehen('x');
    await Future<void>.delayed(Duration.zero);
    expect(meldungen, hasLength(2));
    await aufnahme('neu');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(meldungen.length, greaterThanOrEqualTo(3));
    await abo.cancel();
  });

  group('Serverteilungen', () {
    test(
      'eine Minute vorgehalten, ein Fehler behält den letzten Stand',
      () async {
        var jetzt = DateTime.utc(2026, 12, 31, 12);
        var anfragen = 0;
        Object? antwort = {
          'aufnahmen': [
            {'id': 'a', 'wann': '2026-12-31T11:00:00Z', 'name': 'x'},
            {'id': 'kaputt'},
          ],
        };
        final s = Serverteilungen(() async {
          anfragen++;
          final a = antwort;
          if (a is Exception) throw a;
          return a! as Map<String, Object?>;
        }, uhr: () => jetzt);
        expect(ids(await s.eintraege()), ['a']);
        expect(ids(await s.eintraege()), ['a']);
        expect(anfragen, 1);
        jetzt = jetzt.add(const Duration(minutes: 2));
        antwort = Exception('kein Netz');
        expect(ids(await s.eintraege()), ['a']);
        expect(anfragen, 2);
      },
    );

    test('ohne Server leer', () async {
      final s = Serverteilungen(() async => throw const SocketException('x'));
      expect(await s.eintraege(), isEmpty);
    });
  });

  test('Zeitpunkt aus dem Pfad einer Restaurierung', () {
    final t = DateTime.utc(2026, 12, 24, 18, 30);
    expect(
      restaurierungszeit(
        'restored/0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0-${t.microsecondsSinceEpoch}.jpg',
      ),
      t,
    );
    expect(
      restaurierungszeit('restored/0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0.jpg'),
      isNull,
    );
  });
}
