// #731: Ab Android 13 fragt die App nach dem Recht für Benachrichtigungen –
// beim Einschalten der Sicherung und vor einer Aufzeichnung –, zeigt bei
// Ablehnung einen Hinweis in der Sicherung und nimmt ein einfarbiges
// kleines Symbol.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault_mobil/benachrichtigungen.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/sicherung.dart';
import 'package:photo_vault_mobil/sicherung/dienst.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';

const _kanal = MethodChannel('de.dasevo.photovault/benachrichtigungen');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bote =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final aufrufe = <String>[];
  var antwort = true;

  setUp(() {
    aufrufe.clear();
    antwort = true;
    bote.setMockMethodCallHandler(_kanal, (c) async {
      aufrufe.add(c.method);
      return c.method == 'einstellungen' ? null : antwort;
    });
  });
  tearDown(() {
    bote.setMockMethodCallHandler(_kanal, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('Android: fragt über den Kanal und sagt, wie es ausging', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    antwort = false;
    expect(await frageNachBenachrichtigungen(), isFalse);
    expect(await benachrichtigungenErlaubt(), isFalse);
    await oeffneBenachrichtigungseinstellungen();
    expect(aufrufe, ['frage', 'erlaubt', 'einstellungen']);
  });

  test('iOS: nur auf Wunsch, die Sicherung braucht es dort nicht', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    antwort = false;
    expect(await frageNachBenachrichtigungen(), isTrue);
    expect(aufrufe, isEmpty);
    // Für Erinnerungen und Ähnliches auch unter iOS.
    expect(await frageNachBenachrichtigungen(auchIos: true), isFalse);
    expect(aufrufe, ['frage']);
  });

  test('ohne native Seite gilt es als erlaubt', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    bote.setMockMethodCallHandler(_kanal, null);
    expect(await frageNachBenachrichtigungen(), isTrue);
    expect(await benachrichtigungenErlaubt(), isTrue);
  });

  testWidgets('abgelehnt: Hinweis in der Sicherung mit Weg zu den '
      'Einstellungen', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final ordner = Directory.systemTemp.createTempSync('pv_731_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    Sicherungsstand.oeffne(ordner)
      ..einstellungen = const Sicherungseinstellungen(an: true)
      ..schliesse();
    final dienst = Sicherungsdienst(
      ordner: ordner,
      server: Uri.parse('http://localhost:1/'),
      token: 'pv1_test',
    );
    addTearDown(dienst.dispose);
    Future<AppTexte> zeige() async {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: Sicherungsseite(dienst: dienst),
        ),
      );
      return AppTexte.of(tester.element(find.byType(Sicherungsseite)));
    }

    var t = await zeige();
    expect(find.text(t.sicherungOhneBenachrichtigung), findsNothing);

    dienst.benachrichtigungen = false;
    t = await zeige();
    expect(find.text(t.sicherungOhneBenachrichtigung), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, t.sicherungOhneBenachrichtigung),
        matching: find.text(t.sicherungEinstellungenOeffnen),
      ),
    );
    await tester.pump();
    expect(aufrufe, contains('einstellungen'));
    debugDefaultTargetPlatformOverride = null;
  });

  group('Android-Dateien', () {
    test('das Manifest nennt das Recht selbst', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(
        manifest,
        contains('android:name="android.permission.POST_NOTIFICATIONS"'),
      );
    });

    test('das kleine Symbol ist einfarbig und wird benutzt', () {
      final symbol = File(
        'android/app/src/main/res/drawable/ic_benachrichtigung.xml',
      ).readAsStringSync();
      expect(symbol, contains('<vector'));
      // Nur eine Farbe: Android färbt das Symbol ohnehin selbst ein.
      expect(
        RegExp(
          r'android:fillColor="([^"]+)"',
        ).allMatches(symbol).map((m) => m.group(1)).toSet(),
        {'#FFFFFFFF'},
      );
      final meldung = File(
        'android/app/src/main/kotlin/de/dasevo/photovault/Sicherungsmeldung.kt',
      ).readAsStringSync();
      expect(meldung, contains('setSmallIcon(R.drawable.ic_benachrichtigung)'));
      final strecke = File(
        'lib/strecke/geraetestandort.dart',
      ).readAsStringSync();
      expect(strecke, contains("name: 'ic_benachrichtigung'"));
    });
  });
}
