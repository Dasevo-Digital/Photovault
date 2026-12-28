// #725: Fotorituale am Telefon – Erinnerungen planen, die nach einem Foto
// entfallen, Ritualfotos nach der Sicherung ins Album legen, und die Seite
// zum Anlegen, Ändern und Beenden.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/fotoritual.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/rituale/ritualkanal.dart';
import 'package:photo_vault_mobil/rituale/ritualplan.dart';
import 'package:photo_vault_mobil/seiten/rituale.dart';
import 'package:photo_vault_mobil/seiten/start.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';
import 'package:photo_vault_mobil/sicherung/uebernahme.dart';
import 'package:photo_vault_mobil/sitzung.dart';

import 'hilfen/kopie.dart';

/// Sonntags um 10 Uhr; der 6. Dezember 2026 ist ein Sonntag.
final _sonntags = Fotoritual.woechentlich([7], stunde: 10, minute: 0);

Ritualstand _stand(
  String id,
  Fotoritual r, {
  Set<int> fotoTage = const {},
  String? name,
}) => Ritualstand(
  albumId: id,
  name: name ?? 'Album $id',
  ritual: r,
  fotoTage: fotoTage,
);

Future<void> _aufnahme(AppDatabase db, String id, DateTime zeit) =>
    db.insertAsset(
      AssetsCompanion.insert(
        id: id,
        originalFileName: '$id.jpg',
        relativePath: 'originals/$id.jpg',
        checksum: 'pruef-$id',
        type: 'IMAGE',
        fileCreatedAt: zeit,
        importedAt: zeit,
      ),
    );

void main() {
  group('Erinnerungen planen', () {
    test('jeder Termin einzeln, der früheste zuerst, nur in der Zukunft', () {
      // Samstag, 5.12.2026, 18 Uhr.
      final jetzt = DateTime(2026, 12, 5, 18);
      final plan = planeErinnerungen(
        [
          _stand('fenster', _sonntags),
          _stand('monat', Fotoritual.monatlich(15, stunde: 9, minute: 30)),
        ],
        jetzt,
        text: 'Zeit',
        voraus: const Duration(days: 21),
      );
      expect(
        [for (final e in plan) e.zeit],
        [
          DateTime(2026, 12, 6, 10),
          DateTime(2026, 12, 13, 10),
          DateTime(2026, 12, 15, 9, 30),
          DateTime(2026, 12, 20, 10),
        ],
      );
      expect(plan.first.titel, 'Album fenster');
      expect(plan.first.text, 'Zeit');
      expect(plan.first.kennung, 'ritual-fenster-20261206');
    });

    test('ein Tag mit Foto bekommt keine Erinnerung', () {
      final jetzt = DateTime(2026, 12, 6, 8);
      final plan = planeErinnerungen(
        [
          _stand('fenster', _sonntags, fotoTage: {20261206}),
        ],
        jetzt,
        text: 'Zeit',
        voraus: const Duration(days: 10),
      );
      expect([for (final e in plan) e.tag], [20261213]);
    });

    test('heute nach der Uhrzeit nicht mehr', () {
      final plan = planeErinnerungen(
        [_stand('fenster', _sonntags)],
        DateTime(2026, 12, 6, 10, 0, 1),
        text: 'Zeit',
        voraus: const Duration(days: 7),
      );
      expect([for (final e in plan) e.tag], [20261213]);
    });

    test('höchstens so viele, wie das System hält', () {
      final taeglich = Fotoritual.woechentlich(
        [1, 2, 3, 4, 5, 6, 7],
        stunde: 8,
        minute: 0,
      );
      final plan = planeErinnerungen(
        [_stand('a', taeglich), _stand('b', taeglich)],
        DateTime(2026, 12, 1),
        text: 'Zeit',
      );
      expect(plan, hasLength(48));
      expect(plan.last.zeit.isBefore(DateTime(2026, 12, 26)), isTrue);
    });

    test('mit App-Sperre ohne Namen des Albums', () {
      final plan = planeErinnerungen(
        [_stand('fenster', _sonntags, name: 'Bauch')],
        DateTime(2026, 12, 5),
        text: 'Zeit',
        titel: 'Fotoritual',
        voraus: const Duration(days: 3),
      );
      expect(plan.single.titel, 'Fotoritual');
    });

    test('die gezeigte Erinnerung von heute fällt mit dem Foto weg', () {
      final jetzt = DateTime(2026, 12, 6, 12);
      final zurueck = erledigteVonHeute([
        _stand('mit', _sonntags, fotoTage: {20261206}),
        _stand('ohne', _sonntags),
        _stand(
          'montags',
          Fotoritual.woechentlich([1], stunde: 8, minute: 0),
          fotoTage: {20261206},
        ),
      ], jetzt);
      expect([for (final e in zurueck) e.kennung], ['ritual-mit-20261206']);
    });

    test('die Nummer bleibt fest und positiv', () {
      final e = Ritualerinnerung(
        albumId: 'fenster',
        tag: 20261206,
        zeit: DateTime(2026, 12, 6, 10),
        titel: 'x',
        text: 'y',
      );
      final gleich = Ritualerinnerung(
        albumId: 'fenster',
        tag: 20261206,
        zeit: DateTime(2026, 12, 6, 11),
        titel: 'anders',
        text: 'auch',
      );
      expect(e.nummer, gleich.nummer);
      expect(e.nummer, inInclusiveRange(0, 0x7fffffff));
      expect(
        e.nummer,
        isNot(
          Ritualerinnerung(
            albumId: 'fenster',
            tag: 20261213,
            zeit: DateTime(2026, 12, 13, 10),
            titel: 'x',
            text: 'y',
          ).nummer,
        ),
      );
    });
  });

  group('nach einem Wechsel der Zeitzone (Android)', () {
    test('die Erinnerung trägt Tag und Uhrzeit ohne Zone', () {
      final e = Ritualerinnerung(
        albumId: 'fenster',
        tag: 20260307,
        zeit: DateTime(2026, 3, 7, 9, 5),
        titel: 'x',
        text: 'y',
      );
      expect(e.ortszeit, '2026-03-07T09:05');
      expect(e.alsKarte()['ortszeit'], '2026-03-07T09:05');
      expect(
        e.alsKarte()['zeit'],
        DateTime(2026, 3, 7, 9, 5).millisecondsSinceEpoch,
      );
      // Auch aus einer Zeit in UTC die Ortszeit des Telefons.
      final ort = DateTime.utc(2026, 3, 7, 12).toLocal();
      String zwei(int n) => n.toString().padLeft(2, '0');
      expect(
        Ritualerinnerung(
          albumId: 'a',
          tag: 1,
          zeit: DateTime.utc(2026, 3, 7, 12),
          titel: '',
          text: '',
        ).ortszeit,
        '${ort.year}-${zwei(ort.month)}-${zwei(ort.day)}'
        'T${zwei(ort.hour)}:${zwei(ort.minute)}',
      );
    });

    // Kotlin läuft hier nicht – geprüft wird am Quelltext, gebaut mit
    // `flutter build apk --debug`.
    test('der Wecker rechnet die Termine aus ihrer Ortszeit neu', () {
      final kt = File(
        'android/app/src/main/kotlin/de/dasevo/photovault/Rituale.kt',
      ).readAsStringSync();
      expect(kt, contains('.put("ortszeit", m["ortszeit"] as? String ?: "")'));
      expect(
        kt,
        contains('Intent.ACTION_TIMEZONE_CHANGED -> Rituale.stelleWieder('),
      );
      expect(kt, contains('Intent.ACTION_TIME_CHANGED,'));
      expect(kt, contains('zeitIn(e, zone)?.let { e.put("zeit", it) }'));
      expect(
        kt,
        contains('zeitIn(e, TimeZone.getDefault())?.let { e.put("zeit", it) }'),
      );
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      final wecker = manifest.substring(
        manifest.indexOf('android:name=".RitualWecker"'),
        manifest.indexOf('</receiver>', manifest.indexOf('.RitualWecker')),
      );
      expect(wecker, contains('android.intent.action.TIMEZONE_CHANGED'));
      expect(wecker, contains('android.intent.action.TIME_SET'));
    });
  });

  group('aus der Bibliothek', () {
    late AppDatabase db;

    setUp(() async {
      db = testkopie();
      await db.fuehreAus(AlbumAnlegen('fenster', 'Fenster', DateTime(2026)));
      await db.fuehreAus(AlbumAnlegen('ohne', 'Ohne Ritual', DateTime(2026)));
      await db.fuehreAus(AlbumRitualSetzen('fenster', _sonntags));
    });

    tearDown(() => db.close());

    test('Fototage aus dem Album und aus der wartenden Kamera', () async {
      await _aufnahme(db, 'a1', DateTime(2026, 11, 29, 10, 5));
      await db.fuehreAus(const AlbumFuellen('fenster', ['a1']));
      final rituale = await ladeRituale(
        db,
        offen: [
          (lokal: 'l1', album: 'fenster', zeit: DateTime(2026, 12, 6, 10, 2)),
          (lokal: 'l2', album: 'ohne', zeit: DateTime(2026, 12, 6, 10, 2)),
        ],
      );
      expect(rituale, hasLength(1));
      expect(rituale.single.fotoTage, {20261129, 20261206});
      expect(rituale.single.serie(DateTime(2026, 12, 6, 12)), 2);
    });

    test('der Planer plant neu, wenn ein Foto ins Album kommt', () async {
      final geplant = <List<Ritualerinnerung>>[];
      final planer = Ritualplaner(
        db: () => db,
        text: 'Zeit',
        uhr: () => DateTime(2026, 12, 6, 8),
        ruhe: const Duration(milliseconds: 10),
        plane: (e, z) async => geplant.add(e),
      )..starte();
      addTearDown(planer.beende);
      await planer.jetzt();
      expect(geplant, hasLength(1));
      expect(geplant.last.first.tag, 20261206);

      // Unverändert: Das System wird nicht noch einmal gefragt.
      await planer.jetzt();
      expect(geplant, hasLength(1));

      await _aufnahme(db, 'a2', DateTime(2026, 12, 6, 7, 30));
      await db.fuehreAus(const AlbumFuellen('fenster', ['a2']));
      await Future<void>.delayed(const Duration(milliseconds: 80));
      await planer.jetzt();
      expect(geplant.last.first.tag, 20261213);

      // Ritual beendet: nichts mehr geplant.
      await db.fuehreAus(const AlbumRitualSetzen('fenster', null));
      await Future<void>.delayed(const Duration(milliseconds: 80));
      await planer.jetzt();
      expect(geplant.last, isEmpty);
    });

    test(
      'lehnt das System ab (iOS ohne Erlaubnis), plant der nächste '
      'Anlass neu; eine neue Erlaubnis plant auch gleiche Termine neu',
      () async {
        final geplant = <List<Ritualerinnerung>>[];
        var ablehnen = true;
        bool? erlaubt = false;
        final planer = Ritualplaner(
          db: () => db,
          text: 'Zeit',
          uhr: () => DateTime(2026, 12, 6, 8),
          // Keine Durchgänge von selbst.
          ruhe: const Duration(hours: 1),
          erlaubt: () async => erlaubt,
          plane: (e, z) async {
            geplant.add(e);
            if (ablehnen) throw PlatformException(code: 'abgelehnt');
          },
        )..starte();
        addTearDown(planer.beende);
        await planer.jetzt();
        // Die Frage nach Mitteilungen ist noch offen: abgelehnt, nicht
        // gemerkt – jeder Anlass fragt wieder.
        final abgelehnt = geplant.length;
        expect(abgelehnt, greaterThanOrEqualTo(1));
        await planer.jetzt();
        expect(geplant, hasLength(abgelehnt + 1));

        // Erlaubt: Dieselben Termine gehen noch einmal hinaus, dann nicht mehr.
        ablehnen = false;
        erlaubt = true;
        await planer.jetzt();
        expect(geplant, hasLength(abgelehnt + 2));
        await planer.jetzt();
        expect(geplant, hasLength(abgelehnt + 2));

        // In den Einstellungen aus- und wieder eingeschaltet.
        erlaubt = false;
        await planer.jetzt();
        erlaubt = true;
        await planer.jetzt();
        expect(geplant, hasLength(abgelehnt + 4));
        expect(geplant.last, geplant.first);
        expect(geplant.last.first.tag, 20261206);
      },
    );

    test('der Kanal meldet die Ablehnung des Systems weiter', () async {
      const kanal = MethodChannel('de.dasevo.photovault/rituale');
      final boten =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      boten.setMockMethodCallHandler(kanal, (c) async {
        throw PlatformException(code: 'abgelehnt');
      });
      addTearDown(() => boten.setMockMethodCallHandler(kanal, null));
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final e = planeErinnerungen(
        [_stand('fenster', _sonntags)],
        DateTime(2026, 12, 5),
        text: 'Zeit',
        voraus: const Duration(days: 3),
      );
      await expectLater(
        Ritualkanal.plane(e),
        throwsA(isA<PlatformException>()),
      );
    });
  });

  group('Ritualfotos nach der Sicherung ins Album', () {
    late Directory ordner;
    late Sicherungsstand stand;
    late AppDatabase db;

    setUp(() async {
      ordner = Directory.systemTemp.createTempSync('pv_ritualfoto_');
      stand = Sicherungsstand.oeffne(ordner);
      db = testkopie();
      await db.fuehreAus(AlbumAnlegen('fenster', 'Fenster', DateTime(2026)));
    });

    tearDown(() async {
      stand.schliesse();
      await db.close();
      ordner.deleteSync(recursive: true);
    });

    Future<Set<String>> inhalt(String albumId) async => {
      for (final z in await (db.select(
        db.albumAssets,
      )..where((t) => t.albumId.equals(albumId))).get())
        z.assetId,
    };

    test('erst wenn die Kopie das Foto kennt, dann genau einmal', () async {
      final jetzt = DateTime.now();
      stand.merkeRitualfoto('l1', 'fenster', jetzt);
      final u = Uebernahme(stand: stand, db: db);

      // Noch nicht gesichert: bleibt gemerkt.
      expect(await u.ritualfotos(), 0);
      expect(stand.ritualfotos(), hasLength(1));

      // Gesichert, aber die Kopie kennt die Aufnahme noch nicht.
      stand.erledige('l1', jetzt, ausgang: 'hochgeladen', aufnahme: 'a1');
      expect(await u.ritualfotos(), 0);
      expect(stand.ritualfotos(), hasLength(1));

      await _aufnahme(db, 'a1', jetzt);
      expect(await u.ritualfotos(), 1);
      expect(await inhalt('fenster'), {'a1'});
      expect(stand.ritualfotos(), isEmpty);
      expect(await u.ritualfotos(), 0);
    });

    test('auch wenn Favoriten und Alben des Telefons aus sind', () async {
      final jetzt = DateTime.now();
      stand
        ..merkeRitualfoto('l1', 'fenster', jetzt)
        ..erledige('l1', jetzt, ausgang: 'hochgeladen', aufnahme: 'a1');
      await _aufnahme(db, 'a1', jetzt);
      final r = await Uebernahme(stand: stand, db: db).fuehreAus(const [], []);
      expect(r, (favoriten: 0, inAlben: 1));
      expect(await inhalt('fenster'), {'a1'});
    });

    test('das Album ist inzwischen weg: das Foto bleibt nur in der '
        'Bibliothek', () async {
      final jetzt = DateTime.now();
      stand
        ..merkeRitualfoto('l1', 'weg', jetzt)
        ..erledige('l1', jetzt, ausgang: 'hochgeladen', aufnahme: 'a1');
      await _aufnahme(db, 'a1', jetzt);
      expect(await Uebernahme(stand: stand, db: db).ritualfotos(), 0);
      expect(stand.ritualfotos(), isEmpty);
    });

    test('was nach der Frist nicht gesichert ist, fällt weg', () {
      stand.merkeRitualfoto(
        'alt',
        'fenster',
        DateTime.now().subtract(
          Sicherungsstand.ritualfotoFrist + const Duration(days: 1),
        ),
      );
      stand.merkeRitualfoto('neu', 'fenster', DateTime.now());
      expect([for (final r in stand.ritualfotos()) r.lokal], ['neu']);
    });
  });

  group('die Seite', () {
    Future<(Sitzung, AppDatabase)> sitzung(WidgetTester tester) async {
      final ordner = Directory.systemTemp.createTempSync('pv_rituale_seite_');
      addTearDown(() => ordner.deleteSync(recursive: true));
      final db = testkopie();
      addTearDown(db.close);
      final pfade = (await tester.runAsync(
        () => StoragePaths.forTesting(ordner),
      ))!;
      return (
        Sitzung()
          ..db = db
          ..paths = pfade,
        db,
      );
    }

    Future<void> ruhe(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 350));
      }
      await tester.pumpAndSettle();
    }

    Widget app(Sitzung s) => MaterialApp(
      locale: const Locale('de'),
      localizationsDelegates: AppTexte.localizationsDelegates,
      supportedLocales: AppTexte.supportedLocales,
      home: RitualeSeite(sitzung: s),
    );

    testWidgets('anlegen mit neuem Album, dann beenden', (tester) async {
      final (s, db) = await sitzung(tester);
      final befehle = <Befehl<Object?>>[];
      db.befehlsbeobachter.add((b, _) => befehle.add(b));
      await tester.pumpWidget(app(s));
      await ruhe(tester);
      expect(find.textContaining('Noch kein Ritual'), findsOneWidget);

      await tester.tap(find.text('Neues Ritual'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Blick aus dem Fenster');
      await tester.tap(find.text('Monatlich'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Speichern'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await ruhe(tester);

      expect(
        [for (final b in befehle) b.art],
        ['albumAnlegen', 'albumRitualSetzen'],
      );
      final alben = await tester.runAsync(db.ritualalben);
      expect(alben!.single.name, 'Blick aus dem Fenster');
      final r = Fotoritual.aus(alben.single.ritual)!;
      expect(r.rhythmus, Ritualrhythmus.monat);
      expect(r.stunde, 10);

      expect(find.text('Blick aus dem Fenster'), findsOneWidget);
      expect(find.text('Noch keine Serie'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ritual beenden').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Ritual beenden'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await ruhe(tester);
      expect(await tester.runAsync(db.ritualalben), isEmpty);
      // Das Album bleibt.
      expect((await tester.runAsync(db.alleAlben))!, hasLength(1));
      expect(find.textContaining('Noch kein Ritual'), findsOneWidget);
    });

    testWidgets('die Serie zählt die Tage mit Foto', (tester) async {
      final (s, db) = await sitzung(tester);
      final heute = DateTime.now();
      final heuteTag = DateTime(heute.year, heute.month, heute.day);
      await tester.runAsync(() async {
        await db.fuehreAus(AlbumAnlegen('fenster', 'Fenster', DateTime(2026)));
        await db.fuehreAus(
          AlbumRitualSetzen(
            'fenster',
            Fotoritual.woechentlich(
              [1, 2, 3, 4, 5, 6, 7],
              stunde: 8,
              minute: 0,
            ),
          ),
        );
        // Heute und die beiden Tage davor.
        for (var i = 0; i < 3; i++) {
          final tag = DateTime(
            heuteTag.year,
            heuteTag.month,
            heuteTag.day - i,
            12,
          );
          await _aufnahme(db, 'a$i', tag);
        }
        await db.fuehreAus(const AlbumFuellen('fenster', ['a0', 'a1', 'a2']));
      });
      await tester.pumpWidget(app(s));
      await ruhe(tester);
      expect(find.text('3 Termine in Folge'), findsOneWidget);
      expect(find.text('Heute erledigt'), findsOneWidget);
      expect(find.text('Jeden Tag um 08:00'), findsOneWidget);
    });
  });

  group('auf der Startseite', () {
    const kanal = MethodChannel('de.dasevo.photovault/rituale');
    late List<List<String>> titel;

    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(kanal, null),
    );

    testWidgets('in der Gastansicht ohne Namen des Albums', (tester) async {
      titel = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(kanal, (c) async {
            if (c.method == 'erlaubt') return true;
            if (c.method != 'plane') return null;
            final w = c.arguments as Map;
            titel.add([
              for (final e in w['erinnerungen'] as List)
                '${(e as Map)['titel']}',
            ]);
            return null;
          });
      final ordner = Directory.systemTemp.createTempSync('pv_rituale_start_');
      addTearDown(() => ordner.deleteSync(recursive: true));
      final db = testkopie();
      addTearDown(db.close);
      final pfade = (await tester.runAsync(
        () => StoragePaths.forTesting(ordner),
      ))!;
      await tester.runAsync(() async {
        await db.fuehreAus(AlbumAnlegen('bauch', 'Bauch', DateTime(2026)));
        await db.fuehreAus(
          AlbumRitualSetzen(
            'bauch',
            Fotoritual.woechentlich(
              [1, 2, 3, 4, 5, 6, 7],
              stunde: 8,
              minute: 0,
            ),
          ),
        );
      });
      final sitzung = Sitzung()
        ..db = db
        ..paths = pfade;
      Future<void> ruhe() async {
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: Start(sitzung: sitzung),
        ),
      );
      await ruhe();
      expect(titel.last, isNotEmpty);
      expect(titel.last.toSet(), {'Bauch'});

      // Ein Gast hat das Telefon: Das Banner über der App nennt kein Album.
      sitzung.gastansichten.value++;
      await ruhe();
      expect(titel.last.toSet(), {'Fotoritual'});

      sitzung.gastansichten.value--;
      await ruhe();
      expect(titel.last.toSet(), {'Bauch'});

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 10));
    });
  });

  // Swift läuft hier nicht – geprüft wird am Quelltext, gebaut mit
  // `flutter build ios --simulator --debug`.
  group('die Kamera unter iOS und die App-Sperre', () {
    late String swift;
    setUpAll(() => swift = File('ios/Runner/Rituale.swift').readAsStringSync());

    test('liegt über Flutter: Das Öffnen zählt nicht als weg, der '
        'Hintergrund schon', () {
      expect(swift, contains('w.modalPresentationStyle = .overFullScreen'));
      expect(swift, isNot(contains('modalPresentationStyle = .fullScreen')));
      expect(swift, contains('w.modalPresentationCapturesStatusBarAppearance'));
    });

    test('schliesst im Hintergrund selbst, wenn die Sperre an ist', () {
      expect(swift, contains('UIScene.didEnterBackgroundNotification'));
      expect(swift, contains('if Abdeckung.an { schliesse() }'));
    });

    test('schliessen während der Einblendung wartet, bis sie steht', () {
      final schliesse = swift.substring(
        swift.indexOf('static func schliesse()'),
        swift.indexOf('private static func beobachteHintergrund()'),
      );
      expect(schliesse, contains('w.isBeingPresented'));
      expect(schliesse, contains('w.transitionCoordinator'));
    });

    test('wartet sie beim Schliessen noch auf den Kamerazugriff, geht sie '
        'nicht mehr auf', () {
      expect(swift, contains('geschlossen += 1'));
      expect(swift, contains('guard stand == geschlossen else {'));
    });
  });

  group('Erinnerungen unter iOS', () {
    late String swift;
    setUpAll(() => swift = File('ios/Runner/Rituale.swift').readAsStringSync());

    test('lehnt iOS sie ab, erfährt Dart es', () {
      final plane = swift.substring(
        swift.indexOf('private static func plane('),
        swift.indexOf('private final class Ersterfehler'),
      );
      expect(plane, contains('if let f { fehler.merke(f) }'));
      expect(plane, contains('gruppe.notify(queue: .main)'));
      expect(plane, contains('FlutterError(code: "abgelehnt"'));
    });
  });
}
