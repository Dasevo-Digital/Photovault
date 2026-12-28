// #733: Eine Regel für die Sprache in der App und ausserhalb – Widget,
// Teilen, Benachrichtigung: die Wahl aus den Einstellungen, sonst die erste
// Sprache des Telefons, die die App kann, sonst Englisch.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:photo_vault_mobil/gemeinsam.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/sicherung/hintergrund.dart';
import 'package:photo_vault_mobil/sitzung.dart';
import 'package:photo_vault_mobil/sprache.dart';

const _gemeinsam = MethodChannel('de.dasevo.photovault/gemeinsam');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bote =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final aufrufe = <MethodCall>[];

  setUp(() {
    aufrufe.clear();
    bote.setMockMethodCallHandler(_gemeinsam, (c) async {
      aufrufe.add(c);
      return null;
    });
  });
  tearDown(() {
    bote.setMockMethodCallHandler(_gemeinsam, null);
    debugDefaultTargetPlatformOverride = null;
    Sprachregel.gewaehlt = null;
  });

  group('die Regel', () {
    Locale fuer(String? wahl, List<String> telefon) => Sprachregel.fuer(wahl, [
      for (final t in telefon) Locale.fromSubtags(languageCode: t),
    ]);

    test('die Wahl aus den Einstellungen geht vor', () {
      expect(fuer('de', ['en']), const Locale('de'));
      expect(fuer('en', ['de']), const Locale('en'));
    });

    test('sonst die erste Sprache des Telefons, die die App kann', () {
      expect(fuer(null, ['de']), const Locale('de'));
      expect(fuer(null, ['fr', 'de', 'en']), const Locale('de'));
      expect(fuer(null, ['it', 'en', 'de']), const Locale('en'));
      // Region und Schrift zählen nicht.
      expect(
        Sprachregel.fuer(null, const [
          Locale.fromSubtags(languageCode: 'de', countryCode: 'CH'),
        ]),
        const Locale('de'),
      );
    });

    test('kann sie keine davon, Englisch – überall dasselbe', () {
      expect(fuer(null, ['fr']), const Locale('en'));
      expect(fuer(null, []), const Locale('en'));
      // Eine unbekannte Wahl gilt nicht.
      expect(fuer('fr', ['fr']), const Locale('en'));
    });

    test('die Benachrichtigung folgt der Wahl', () {
      Sprachregel.gewaehlt = 'en';
      expect(telefonsprache(), const Locale('en'));
      Sprachregel.gewaehlt = 'de';
      expect(telefonsprache(), const Locale('de'));
    });
  });

  testWidgets('die App fällt bei Französisch auf Englisch zurück, nicht '
      'auf Deutsch', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    late AppTexte t;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        localeListResolutionCallback: Sprachregel.aufloesen,
        home: Builder(
          builder: (context) {
            t = AppTexte.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(t.localeName, 'en');
  });

  test('Gemeinsam.setzeSprache geht an iOS und Android, nicht an den '
      'Rechner', () async {
    for (final p in [TargetPlatform.iOS, TargetPlatform.android]) {
      debugDefaultTargetPlatformOverride = p;
      await Gemeinsam.setzeSprache('en');
      await Gemeinsam.setzeSprache(null);
    }
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await Gemeinsam.setzeSprache('de');
    expect(
      [for (final c in aufrufe) (c.method, c.arguments)],
      [
        ('sprache', 'en'),
        ('sprache', null),
        ('sprache', 'en'),
        ('sprache', null),
      ],
    );
  });

  test('die Wahl in den Einstellungen geht an Widget, Teilen und die '
      'Benachrichtigung', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final ordner = Directory.systemTemp.createTempSync('pv_733_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final sitzung = Sitzung(ordner: () async => ordner)
      ..verbindung = Verbindungsdatei(
        server: Uri.parse('https://fotos.example/'),
        konto: 'konto',
        geraet: 'Telefon',
        token: 't',
      );
    addTearDown(sitzung.dispose);
    await sitzung.setzeSprache('en');
    expect(Sprachregel.gewaehlt, 'en');
    expect(telefonsprache(), const Locale('en'));
    await sitzung.setzeSprache(null);
    expect(Sprachregel.gewaehlt, isNull);
    expect(
      [for (final c in aufrufe) (c.method, c.arguments)],
      [('sprache', 'en'), ('sprache', null)],
    );
  });

  group('dieselbe Regel in den nativen Teilen', () {
    test('iOS: Wahl aus dem Schlüsselbund, Ersatz Englisch', () {
      final swift = File(
        'ios/Gemeinsam/GemeinsameVerbindung.swift',
      ).readAsStringSync();
      final regel = RegExp(
        r'enum Sprache \{.*?\n\}',
        dotAll: true,
      ).firstMatch(swift)![0]!;
      expect(regel, contains('private static let konto = "sprache"'));
      expect(regel, contains('Locale.preferredLanguages'));
      expect(regel, contains('return "en"'));
      // Nicht mehr nur die erste Sprache des iPhones.
      expect(regel, isNot(contains('preferredLanguages.first')));
      final app = File('ios/Runner/AppDelegate.swift').readAsStringSync();
      expect(app, contains('case "sprache":'));
    });

    test('Android: Widget und seine Wahl in derselben Sprache', () {
      String kt(String name) => File(
        'android/app/src/main/kotlin/de/dasevo/photovault/$name.kt',
      ).readAsStringSync();
      expect(kt('Sprachwahl'), contains('?: "en"'));
      expect(kt('Fotowidget'), contains('Sprachwahl.kontext(context)'));
      expect(kt('Fotowidget'), contains('"sprache" ->'));
      expect(
        kt('FotowidgetWahl'),
        contains('super.attachBaseContext(Sprachwahl.kontext(neu))'),
      );
      expect(kt('MainActivity'), contains('"sprache" ->'));
    });
  });
}
