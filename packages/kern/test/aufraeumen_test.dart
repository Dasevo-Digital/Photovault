// #723: Listen zum Durchsehen beim Aufräumen – was sie anbieten, was
// behalten wurde, und dass nichts ohne Abschluss in den Papierkorb geht.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/aufraeumen.dart';
import 'package:test/test.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> aufnahme(
    String id,
    String name, {
    String? hersteller = 'Apple',
    String typ = 'IMAGE',
    double? schaerfe,
    int bytes = 1000,
    DateTime? zeit,
  }) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: name,
          relativePath: 'originals/$name',
          checksum: 'p-$id',
          type: typ,
          fileCreatedAt: zeit ?? DateTime(2026, 6, 1, 12),
          importedAt: DateTime(2026, 6, 1),
          cameraMake: Value(hersteller),
          sharpnessScore: Value(schaerfe),
          fileSizeBytes: Value(bytes),
        ),
      );

  Future<List<String>> ids(Aufraeumliste l, {int? jahr, int? monat}) async => [
    for (final a in await db.aufraeumliste(l, jahr: jahr, monat: monat)) a.id,
  ];

  /// Ein Kamerafoto, scharf und unscharf, zwei Bildschirmfotos, ein Bild aus
  /// einem Messenger, zwei Videos.
  Future<void> mischung() async {
    await aufnahme('kamera', 'IMG_0001.HEIC', schaerfe: 400);
    await aufnahme('wackel', 'IMG_0002.HEIC', schaerfe: 30);
    await aufnahme('sehrwackel', 'IMG_0003.HEIC', schaerfe: 5);
    await aufnahme(
      'android',
      'Screenshot_20260601-101500.png',
      hersteller: null,
    );
    await aufnahme('iphone', 'IMG_0004.PNG', hersteller: null);
    await aufnahme('bote', 'IMG-20260601-WA0003.jpg', hersteller: null);
    await aufnahme('klein', 'IMG_0005.MOV', typ: 'VIDEO', bytes: 5000);
    await aufnahme('gross', 'IMG_0006.MOV', typ: 'VIDEO', bytes: 90000);
  }

  test('jede Liste bietet an, was zu ihr gehört', () async {
    await mischung();
    expect((await ids(Aufraeumliste.bildschirmfotos)).toSet(), {
      'android',
      'iphone',
    });
    expect(await ids(Aufraeumliste.empfangen), ['bote']);
    expect(await ids(Aufraeumliste.unscharf), ['sehrwackel', 'wackel']);
    expect(await ids(Aufraeumliste.grosseVideos), ['gross', 'klein']);
    expect(await ids(Aufraeumliste.monat), isEmpty, reason: 'ohne Monat');
    expect((await ids(Aufraeumliste.monat, jahr: 2026, monat: 6)).length, 8);
    final zahlen = await db.aufraeumzahlen();
    expect(zahlen[Aufraeumliste.grosseVideos], (anzahl: 2, bytes: 95000));
    expect(zahlen[Aufraeumliste.bildschirmfotos]!.anzahl, 2);
    expect(zahlen[Aufraeumliste.monat]!.anzahl, 8);
  });

  test('Archiv, Papierkorb und gesperrter Ordner fehlen', () async {
    await mischung();
    await db.fuehreAus(const ArchivSetzen(['android'], true));
    await db.fuehreAus(InDenPapierkorb(['iphone']));
    await db.fuehreAus(const ArchivSetzen(['bote'], true));
    await db.customStatement(
      "UPDATE assets SET is_locked = 1 WHERE id = 'gross'",
    );
    expect(await ids(Aufraeumliste.grosseVideos), ['klein']);
    expect(await ids(Aufraeumliste.bildschirmfotos), isEmpty);
    expect(await ids(Aufraeumliste.empfangen), isEmpty);
    expect((await db.aufraeumzahlen())[Aufraeumliste.monat]!.anzahl, 4);
  });

  test(
    'Behaltenes bietet dieselbe Liste nicht wieder an, andere schon',
    () async {
      await mischung();
      await db.fuehreAus(AufraeumenBehalten(['wackel'], 'unscharf'));
      expect(await ids(Aufraeumliste.unscharf), ['sehrwackel']);
      expect(
        await ids(Aufraeumliste.monat, jahr: 2026, monat: 6),
        contains('wackel'),
      );
      final zeile = await db.select(db.aufraeumBehalten).getSingle();
      expect((zeile.assetId, zeile.liste), ('wackel', 'unscharf'));

      await db.fuehreAus(AufraeumenBehalten(['wackel'], 'unscharf', an: false));
      expect(await ids(Aufraeumliste.unscharf), ['sehrwackel', 'wackel']);
    },
  );

  test('der Befehl kommt beim Abgleich unverändert an', () {
    final b = AufraeumenBehalten(
      ['a1', 'a2'],
      'grosseVideos',
      an: false,
      zeit: DateTime.utc(2026, 12, 24, 10),
    );
    final zurueck = Befehl.ausJson(b.alsJson()) as AufraeumenBehalten;
    expect(zurueck.ids, ['a1', 'a2']);
    expect(zurueck.liste, 'grosseVideos');
    expect(zurueck.an, isFalse);
    expect(zurueck.zeit, DateTime.utc(2026, 12, 24, 10));
    expect(
      () => Befehl.ausJson({
        'art': 'aufraeumenBehalten',
        'werte': {
          'ids': ['a1'],
          'liste': 'gibtsnicht',
        },
      }),
      throwsArgumentError,
    );
  });

  test('Monat für Monat: der älteste zuerst, in Ortszeit', () async {
    await aufnahme('dez', 'a.jpg', zeit: DateTime(2025, 12, 31, 23, 30));
    await aufnahme('jan1', 'b.jpg', zeit: DateTime(2026, 1, 1, 0, 30));
    await aufnahme('jan2', 'c.jpg', zeit: DateTime(2026, 1, 20));
    expect(await db.aufraeummonate(), [
      (jahr: 2025, monat: 12, anzahl: 1),
      (jahr: 2026, monat: 1, anzahl: 2),
    ]);
    await db.fuehreAus(AufraeumenBehalten(['dez'], 'monat'));
    expect(await db.aufraeummonate(), [(jahr: 2026, monat: 1, anzahl: 2)]);
    expect((await ids(Aufraeumliste.monat, jahr: 2026, monat: 1)).toSet(), {
      'jan1',
      'jan2',
    });
  });

  test('ein gelöschtes Foto nimmt sein Behalten mit', () async {
    await mischung();
    await db.fuehreAus(AufraeumenBehalten(['bote'], 'empfangen'));
    await db.deleteAssetRows(['bote']);
    expect(await db.select(db.aufraeumBehalten).get(), isEmpty);
  });

  group('Aufraeumdurchgang', () {
    test('20 Fotos: 5 Papierkorb, 5 Archiv, der Rest behalten', () async {
      for (var i = 0; i < 20; i++) {
        await aufnahme(
          's$i',
          'Screenshot_$i.png',
          hersteller: null,
          bytes: 100 + i,
          zeit: DateTime(2026, 6, 1, 12, i),
        );
      }
      final d = Aufraeumdurchgang(
        db,
        Aufraeumliste.bildschirmfotos,
        await db.aufraeumliste(Aufraeumliste.bildschirmfotos),
      );
      final papierkorb = <String>[];
      for (var i = 0; i < 20; i++) {
        final e = switch (i % 4) {
          0 when papierkorb.length < 5 => Aufraeumentscheid.papierkorb,
          1 when d.anzahl(Aufraeumentscheid.archiv) < 5 =>
            Aufraeumentscheid.archiv,
          _ => Aufraeumentscheid.behalten,
        };
        if (e == Aufraeumentscheid.papierkorb) papierkorb.add(d.aktuell!.id);
        await d.entscheide(e);
      }
      expect(d.amEnde, isTrue);
      expect(d.anzahl(Aufraeumentscheid.papierkorb), 5);
      expect(d.anzahl(Aufraeumentscheid.archiv), 5);
      expect(d.anzahl(Aufraeumentscheid.behalten), 10);

      // Vor dem Abschluss liegt nichts im Papierkorb.
      expect(
        (await db.select(db.assets).get()).where((a) => a.isTrashed),
        isEmpty,
      );
      final bytes = d.freiwerdendeBytes;
      final weg = await d.abschliessen();
      expect(weg.toSet(), papierkorb.toSet());
      final alle = await db.select(db.assets).get();
      expect(
        bytes,
        alle
            .where((a) => a.isTrashed)
            .fold<int>(0, (s, a) => s + a.fileSizeBytes),
      );
      expect(alle.where((a) => a.isTrashed).length, 5);
      expect(alle.where((a) => a.isArchived).length, 5);

      // Beim nächsten Öffnen ist die Liste leer.
      expect(await ids(Aufraeumliste.bildschirmfotos), isEmpty);
      expect(
        (await db.aufraeumzahlen())[Aufraeumliste.bildschirmfotos]!.anzahl,
        0,
      );
    });

    test('Rückgängig nimmt jede Art zurück', () async {
      await aufnahme('a', 'Screenshot_1.png', hersteller: null);
      await aufnahme('b', 'Screenshot_2.png', hersteller: null);
      await aufnahme('c', 'Screenshot_3.png', hersteller: null);
      final d = Aufraeumdurchgang(
        db,
        Aufraeumliste.bildschirmfotos,
        await db.aufraeumliste(Aufraeumliste.bildschirmfotos),
      );
      final reihe = [for (final a in d.posten) a.id];
      await d.entscheide(Aufraeumentscheid.behalten);
      await d.entscheide(Aufraeumentscheid.archiv);
      await d.entscheide(Aufraeumentscheid.papierkorb);
      expect(d.vorgemerkt.map((a) => a.id), [reihe[2]]);

      expect(await d.rueckgaengig(), isTrue);
      expect(d.vorgemerkt, isEmpty);
      expect(d.aktuell!.id, reihe[2]);
      expect(await d.rueckgaengig(), isTrue);
      expect((await db.assetById(reihe[1]))!.isArchived, isFalse);
      expect(await d.rueckgaengig(), isTrue);
      expect(await db.select(db.aufraeumBehalten).get(), isEmpty);
      expect(await d.rueckgaengig(), isFalse);
      expect(d.position, 0);
    });
  });
}
