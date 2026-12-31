// #722: Regeln auf die Herkunft sehen eine Aufnahme einzeln an – in Dart,
// was der Suchfilter „empfangen“ in SQL prüft.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/regelpruefung.dart';
import 'package:kern/services/search_filters.dart';
import 'package:test/test.dart';

void main() {
  Aufnahmeherkunft von(String? hersteller, String name, {bool video = false}) =>
      herkunftVon(hersteller: hersteller, dateiname: name, istVideo: video);

  test('mit Hersteller und gewöhnlichem Namen: aus einer Kamera', () {
    expect(von('Apple', 'IMG_0001.HEIC'), Aufnahmeherkunft.kamera);
    expect(von('FUJIFILM', 'DSCF1234.JPG'), Aufnahmeherkunft.kamera);
  });

  test('ohne Hersteller: empfangen, auch ein leerer', () {
    expect(von(null, 'IMG_0001.PNG'), Aufnahmeherkunft.empfangen);
    expect(von('', 'scan.tif'), Aufnahmeherkunft.empfangen);
  });

  test('Namen von Boten und Bildschirmfotos, gross oder klein', () {
    for (final name in [
      'IMG-20240512-WA0003.jpg',
      'VID-20240512-WA0001.mp4',
      'signal-2024-05-12-101500.jpg',
      'photo_2024-05-12_10-15-00.jpg',
      'video_2024-05-12_10-15-00.mp4',
      'Screenshot_20240512-101500.png',
      'Screen Shot 2024-05-12 at 10.15.00.png',
      'Bildschirmfoto 2024-05-12 um 10.15.00.png',
      'SCR-20240512-abc.png',
    ]) {
      expect(von('Apple', name), Aufnahmeherkunft.empfangen, reason: name);
    }
  });

  test('ähnliche Namen bleiben Kamerafotos', () {
    // `photo_____-__-__%` verlangt genau vier Zeichen nach dem Unterstrich.
    expect(von('Apple', 'photo_2024.jpg'), Aufnahmeherkunft.kamera);
    expect(von('Apple', 'mein-screenshot.png'), Aufnahmeherkunft.kamera);
    expect(von('Apple', 'IMG_20240512_WA.jpg'), Aufnahmeherkunft.kamera);
  });

  test('Videos ohne Hersteller kommen aus einer Kamera', () {
    // Canon und Olympus legen ihn in einen eigenen Block, den die App
    // nicht liest – fast die Hälfte der Videos einer Bibliothek.
    expect(von(null, 'MVI_0001.MOV', video: true), Aufnahmeherkunft.kamera);
    expect(von('', 'P1010001.MP4', video: true), Aufnahmeherkunft.kamera);
    expect(von('Apple', 'IMG_0001.MOV', video: true), Aufnahmeherkunft.kamera);
  });

  test('Videos aus Messengern bleiben empfangen, mit und ohne Hersteller', () {
    for (final name in [
      'VID-20240512-WA0001.mp4',
      'video_2024-05-12_10-15-00.mp4',
      'signal-2024-05-12-101500.mp4',
      'Screenshot_20240512-101500.mp4',
    ]) {
      expect(von(null, name, video: true), Aufnahmeherkunft.empfangen);
      expect(von('Apple', name, video: true), Aufnahmeherkunft.empfangen);
    }
  });

  test('Bildschirmaufnahmen von iPhone, Android und Mac sind empfangen', () {
    // #744: Videos zählen nur über den Namen als empfangen.
    for (final name in [
      'RPReplay_Final1715508900.MP4',
      'ScreenRecording_05-12-2024 10-15-00_1.MP4',
      'Screen_Recording_20240512-101500_Chrome.mp4',
      'Screen_recording_20240512-101500.mp4',
      'Screenrecorder-2024-05-12-10-15-00-123.mp4',
      'screen-20240512-101500.mp4',
      'Screen Recording 2024-05-12 at 10.15.00.mov',
      'Bildschirmaufnahme 2024-05-12 um 10.15.00.mov',
    ]) {
      expect(von(null, name, video: true), Aufnahmeherkunft.empfangen);
      expect(von('Apple', name, video: true), Aufnahmeherkunft.empfangen);
    }
  });

  test('ähnliche Videonamen bleiben Kameravideos', () {
    for (final name in [
      'screen-test.mp4',
      'screen-2024.mp4',
      'Screens_0001.MOV',
      'MVI_screenrecording.MOV',
      'replay_0001.mp4',
    ]) {
      expect(
        von(null, name, video: true),
        Aufnahmeherkunft.kamera,
        reason: name,
      );
    }
  });

  test('die SQL-Fassung nennt dieselben Muster', () {
    final sql = empfangenSql('assets.');
    for (final m in botennamen) {
      expect(sql, contains("lower(assets.original_file_name) LIKE '$m'"));
    }
    expect(sql, contains("assets.type = 'VIDEO'"));
    expect(sql, startsWith('(NOT ('));
  });

  group('Dart und SQL urteilen gleich', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    /// Fotos und Videos, mit und ohne Hersteller, mit gewöhnlichem Namen
    /// und mit dem eines Messengers.
    final faelle = [
      for (final typ in ['IMAGE', 'VIDEO'])
        for (final hersteller in [null, '', 'Canon'])
          for (final name in ['MVI_0001', 'VID-20240512-WA0001'])
            (
              typ: typ,
              hersteller: hersteller,
              name: '$name.${typ == 'VIDEO' ? 'mp4' : 'jpg'}',
            ),
    ];

    Future<void> lege() async {
      for (final (i, f) in faelle.indexed) {
        await db
            .into(db.assets)
            .insert(
              AssetsCompanion.insert(
                id: 'a$i',
                originalFileName: f.name,
                relativePath: 'originals/a$i/${f.name}',
                checksum: 'p$i',
                type: f.typ,
                fileCreatedAt: DateTime(2026, 6, 1, 12, i),
                importedAt: DateTime(2026, 6, 1),
                cameraMake: Value(f.hersteller),
              ),
            );
      }
    }

    Set<String> nachDart(Aufnahmeherkunft h) => {
      for (final (i, f) in faelle.indexed)
        if (herkunftVon(
              hersteller: f.hersteller,
              dateiname: f.name,
              istVideo: f.typ == 'VIDEO',
            ) ==
            h)
          'a$i',
    };

    test('empfangenSql und kameraSql', () async {
      await lege();
      Future<Set<String>> wo(String bedingung) async => {
        for (final z
            in await db
                .customSelect('SELECT id FROM assets WHERE $bedingung')
                .get())
          z.read<String>('id'),
      };
      expect(await wo(empfangenSql()), nachDart(Aufnahmeherkunft.empfangen));
      expect(await wo(kameraSql()), nachDart(Aufnahmeherkunft.kamera));
      // Fünf Fotos und nur die drei Videos mit dem Namen eines Messengers.
      expect(nachDart(Aufnahmeherkunft.empfangen), hasLength(8));
    });

    test('der Suchfilter', () async {
      await lege();
      for (final h in [Aufnahmeherkunft.kamera, Aufnahmeherkunft.empfangen]) {
        final treffer = await db.searchAssets(SearchFilters(herkunft: h));
        expect({for (final a in treffer) a.id}, nachDart(h), reason: h.name);
      }
    });

    test('Bildschirmaufnahmen: Dart, SQL und Aufräumliste gleich', () async {
      final namen = {
        'ios': 'RPReplay_Final1715508900.MP4',
        'ios18': 'ScreenRecording_05-12-2024 10-15-00_1.MP4',
        'samsung': 'Screen_Recording_20240512-101500_Chrome.mp4',
        'aosp': 'screen-20240512-101500.mp4',
        'mac': 'Bildschirmaufnahme 2024-05-12 um 10.15.00.mov',
        'film': 'IMG_0001.MOV',
        'fremd': 'screen-saver.mp4',
      };
      for (final MapEntry(key: id, value: name) in namen.entries) {
        await db
            .into(db.assets)
            .insert(
              AssetsCompanion.insert(
                id: id,
                originalFileName: name,
                relativePath: 'originals/$id/$name',
                checksum: 'b-$id',
                type: 'VIDEO',
                fileCreatedAt: DateTime(2026, 6, 1),
                importedAt: DateTime(2026, 6, 1),
                cameraMake: Value(id == 'film' ? 'Apple' : null),
              ),
            );
      }
      final nachDart = {
        for (final MapEntry(key: id, value: name) in namen.entries)
          if (herkunftVon(hersteller: null, dateiname: name, istVideo: true) ==
              Aufnahmeherkunft.empfangen)
            id,
      };
      expect(nachDart, {'ios', 'ios18', 'samsung', 'aosp', 'mac'});
      final sql = {
        for (final z
            in await db
                .customSelect('SELECT id FROM assets WHERE ${empfangenSql()}')
                .get())
          z.read<String>('id'),
      };
      expect(sql, nachDart);
      final suche = await db.searchAssets(
        const SearchFilters(herkunft: Aufnahmeherkunft.empfangen),
      );
      expect({for (final a in suche) a.id}, nachDart);
      final liste = await db.aufraeumliste(Aufraeumliste.empfangen);
      expect({for (final a in liste) a.id}, nachDart);
    });

    test(
      'die Aufräumliste „Empfangenes“ bietet keine Kameravideos an',
      () async {
        await lege();
        final liste = await db.aufraeumliste(Aufraeumliste.empfangen);
        expect({
          for (final a in liste) a.id,
        }, nachDart(Aufnahmeherkunft.empfangen));
        expect(liste.where((a) => a.type == 'VIDEO'), hasLength(3));
        expect(
          liste.where((a) => a.type == 'VIDEO').map((a) => a.originalFileName),
          everyElement(startsWith('VID-')),
        );
      },
    );
  });

  group('regelTrifftZu mit der Herkunft', () {
    const regel = AutomationRuleData(
      id: 'r',
      name: 'Empfangenes',
      triggerType: 'herkunft',
      aiTagTerm: 'empfangen',
      autoFavorite: false,
      autoArchive: true,
    );

    test('trifft Empfangenes, nicht Kamerafotos', () {
      expect(
        regelTrifftZu(regel, herkunft: Aufnahmeherkunft.empfangen),
        isTrue,
      );
      expect(regelTrifftZu(regel, herkunft: Aufnahmeherkunft.kamera), isFalse);
    });

    test('ohne bekannte Herkunft nie – etwa nach der Bilderkennung', () {
      expect(regelTrifftZu(regel, kiTags: const ['Strand']), isFalse);
      expect(regelTrifftZu(regel, herkunft: Aufnahmeherkunft.alle), isFalse);
    });
  });
}
