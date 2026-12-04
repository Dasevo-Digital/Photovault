import 'package:abgleich_ui/l10n/sync_texte.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/server_eigenes_konto_screen.dart';

/// „Mein Konto“ am Rechner (Issue #110): Geräte, Passwort und die
/// Verknüpfung mit dem Anbieter – wie in Browser und Handy. Dazu „Konto
/// löschen“, das Apple für den Mac App Store verlangt (#529).
void main() {
  late List<String> anfragen;
  late List<Map<String, Object?>> geraete;
  late bool oidc;
  late List<Map<String, Object?>> loeschungen;
  late String? loeschAblehnung;

  setUp(() {
    anfragen = [];
    loeschungen = [];
    loeschAblehnung = null;
    oidc = true;
    geraete = [
      {'id': 'g1', 'name': 'Rechner', 'zuletzt': '2026-10-19T08:00:00Z'},
      {
        'id': 'g2',
        'name': 'iPhone',
        'zuletzt': '2026-10-18T19:30:00Z',
        'adresse': '198.51.100.7',
      },
    ];
  });

  Serververbindung verbindung() => Serververbindung(
    Uri.parse('http://server/'),
    'token',
    client: MockClient((r) async {
      anfragen.add('${r.method} ${r.url.path}');
      http.Response json(Object o) => http.Response(
        jsonEncode(o),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
      return switch ((r.method, r.url.path)) {
        ('GET', '/api/v1/konto') => json({
          'name': 'erika',
          'verwalter': true,
          'totp': true,
          'oidc': <String>[],
          'geraet': 'g1',
        }),
        ('GET', '/api/v1/geraete') => json({'geraete': geraete}),
        ('GET', '/api/v1/zustand') => json({
          'protokoll': 2,
          'anmeldung': {'totp': true, 'oidc': oidc},
        }),
        ('DELETE', '/api/v1/geraete/g2') => () {
          geraete.removeWhere((g) => g['id'] == 'g2');
          return http.Response('', 204);
        }(),
        ('POST', '/api/v1/konto/passwort') => () {
          final k = jsonDecode(r.body) as Map;
          if (k['alt'] == 'falsches passwort') {
            return http.Response(
              jsonEncode({'fehler': 'Passwort oder Code stimmt nicht'}),
              403,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          expect(k['code'], '123456', reason: 'mit TOTP der Code');
          return json({'ok': true});
        }(),
        ('POST', '/api/v1/konto/loeschen') => () {
          loeschungen.add((jsonDecode(r.body) as Map).cast());
          return switch (loeschAblehnung) {
            final code? => http.Response(
              jsonEncode({'fehler': 'abgelehnt', 'code': code}),
              code == 'letzter_verwalter' ? 409 : 403,
              headers: {'content-type': 'application/json; charset=utf-8'},
            ),
            null => json({'ok': true}),
          };
        }(),
        _ => http.Response('nicht da', 404),
      };
    }),
  );

  Future<AppTexte> zeige(
    WidgetTester tester, {
    Future<void> Function()? nachDemLoeschen,
  }) async {
    tester.view.physicalSize = const Size(1100, 1700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: const [
          ...AppTexte.localizationsDelegates,
          SyncTexte.delegate,
        ],
        supportedLocales: AppTexte.supportedLocales,
        // Wie in den Einstellungen: Die Kontoseite liegt über einer anderen
        // und schliesst sich nach dem Löschen selbst.
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ServerEigenesKontoScreen(
                    verbindung: verbindung(),
                    nachDemLoeschen: nachDemLoeschen,
                  ),
                ),
              ),
              child: const Text('Einstellungen'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Einstellungen'));
    await tester.pumpAndSettle();
    return AppTexte.of(tester.element(find.byType(ServerEigenesKontoScreen)));
  }

  testWidgets('Konto, Geräte, ein anderes Gerät abmelden', (tester) async {
    final t = await zeige(tester);
    expect(
      find.text(
        'erika · ${t.serverKontoVerwalter} · '
        '${t.serverKontoMitTotp}',
      ),
      findsOneWidget,
    );
    expect(find.text('Rechner (${t.serverDiesesGeraet})'), findsOneWidget);
    expect(find.text('iPhone'), findsOneWidget);
    expect(find.textContaining('198.51.100.7'), findsOneWidget);
    // Nur das andere Gerät hat einen Knopf – dieser Rechner geht über
    // „Trennen“.
    expect(find.text(t.serverGeraetAbmelden), findsOneWidget);
    await tester.tap(find.text(t.serverGeraetAbmelden));
    await tester.pumpAndSettle();
    expect(find.text(t.serverGeraetAbmeldenFrage('iPhone')), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, t.serverGeraetAbmelden));
    await tester.pumpAndSettle();
    expect(anfragen, contains('DELETE /api/v1/geraete/g2'));
    expect(find.text('iPhone'), findsNothing);
  });

  testWidgets('Passwort ändern: mit Code, ungleich wird abgefangen', (
    tester,
  ) async {
    final t = await zeige(tester);
    await tester.tap(find.text(t.serverPasswortAendern));
    await tester.pumpAndSettle();
    final felder = find.byType(TextField);
    expect(felder, findsNWidgets(4), reason: 'alt, neu, neu, Code');
    await tester.enterText(felder.at(0), 'alt passwort 1');
    await tester.enterText(felder.at(1), 'ein neues langes passwort');
    await tester.enterText(felder.at(2), 'ein anderes langes passwort');
    await tester.tap(find.text(t.serverAendern));
    await tester.pumpAndSettle();
    expect(find.text(t.serverPasswortUngleich), findsOneWidget);
    expect(anfragen, isNot(contains('POST /api/v1/konto/passwort')));
    await tester.enterText(felder.at(2), 'ein neues langes passwort');
    await tester.enterText(felder.at(3), '123456');
    await tester.tap(find.text(t.serverAendern));
    await tester.pumpAndSettle();
    expect(anfragen, contains('POST /api/v1/konto/passwort'));
    expect(find.byType(AlertDialog), findsNothing);
  });

  // SIC-132: Die Ablehnung des Servers stand als rohes JSON da.
  testWidgets('Passwort ändern: die Ablehnung des Servers als Satz', (
    tester,
  ) async {
    final t = await zeige(tester);
    await tester.tap(find.text(t.serverPasswortAendern));
    await tester.pumpAndSettle();
    final felder = find.byType(TextField);
    await tester.enterText(felder.at(0), 'falsches passwort');
    await tester.enterText(felder.at(1), 'ein neues langes passwort');
    await tester.enterText(felder.at(2), 'ein neues langes passwort');
    await tester.tap(find.text(t.serverAendern));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Passwort oder Code stimmt nicht'), findsOneWidget);
    expect(find.textContaining('{'), findsNothing);
  });

  // SIC-137: Ohne Server stand die rohe Ausnahme da,
  // „KeineVerbindung(ClientException with SocketException: …)“.
  testWidgets('ohne Server ein verständlicher Satz', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: ServerEigenesKontoScreen(
          verbindung: Serververbindung(
            Uri.parse('http://server/'),
            'token',
            client: MockClient(
              (_) async => throw http.ClientException('Connection refused'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final t = AppTexte.of(
      tester.element(find.byType(ServerEigenesKontoScreen)),
    );
    expect(find.text(t.serverGeradeNichtErreichbar), findsOneWidget);
    expect(find.textContaining('KeineVerbindung'), findsNothing);
  });

  testWidgets('die Verknüpfung steht nur da, wo der Server einen Anbieter '
      'kennt', (tester) async {
    var t = await zeige(tester);
    expect(find.text(t.serverOidcTitel), findsOneWidget);
    expect(find.text(t.serverOidcNicht), findsOneWidget);
    expect(find.text(t.serverOidcVerknuepfen), findsOneWidget);

    oidc = false;
    await tester.pumpWidget(const SizedBox());
    t = await zeige(tester);
    expect(find.text(t.serverOidcTitel), findsNothing);
  });

  group('Konto löschen (#529)', () {
    testWidgets('nur, wo die Einstellungen wissen, was danach geschieht', (
      tester,
    ) async {
      final t = await zeige(tester);
      expect(find.text(t.serverKontoLoeschen), findsNothing);
    });

    testWidgets('mit Passwort und Code; danach löst sich der Rechner', (
      tester,
    ) async {
      var geloest = 0;
      final t = await zeige(tester, nachDemLoeschen: () async => geloest++);
      await tester.ensureVisible(find.text(t.serverKontoLoeschen));
      await tester.tap(find.text(t.serverKontoLoeschen));
      await tester.pumpAndSettle();
      expect(find.text(t.serverKontoLoeschenText('erika', 30)), findsOneWidget);
      final knopf = find.widgetWithText(
        FilledButton,
        t.serverKontoLoeschenKnopf,
      );
      bool aktiv() => tester.widget<FilledButton>(knopf).onPressed != null;
      expect(aktiv(), isFalse, reason: 'ohne Passwort');
      final felder = find.byType(TextField);
      expect(felder, findsNWidgets(2), reason: 'Passwort und Code');
      await tester.enterText(felder.at(0), 'ein langes passwort');
      await tester.pump();
      expect(aktiv(), isFalse, reason: 'mit TOTP braucht es den Code');

      // Falsch bestätigt: ein Satz, der Dialog bleibt offen.
      loeschAblehnung = 'bestaetigung';
      await tester.enterText(felder.at(1), '000000');
      await tester.pump();
      await tester.tap(knopf);
      await tester.pumpAndSettle();
      expect(find.text(t.serverKontoLoeschenFalsch), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(geloest, 0);

      loeschAblehnung = null;
      await tester.enterText(felder.at(1), '123456');
      await tester.pump();
      await tester.tap(knopf);
      await tester.pumpAndSettle();
      expect(loeschungen.last, {
        'passwort': 'ein langes passwort',
        'code': '123456',
      });
      expect(geloest, 1);
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.byType(ServerEigenesKontoScreen),
        findsNothing,
        reason: 'die Kontoseite schliesst sich',
      );
    });

    testWidgets('der letzte Verwalter erfährt, warum es nicht geht', (
      tester,
    ) async {
      var geloest = 0;
      final t = await zeige(tester, nachDemLoeschen: () async => geloest++);
      await tester.ensureVisible(find.text(t.serverKontoLoeschen));
      await tester.tap(find.text(t.serverKontoLoeschen));
      await tester.pumpAndSettle();
      loeschAblehnung = 'letzter_verwalter';
      final felder = find.byType(TextField);
      await tester.enterText(felder.at(0), 'ein langes passwort');
      await tester.enterText(felder.at(1), '123456');
      await tester.pump();
      await tester.tap(
        find.widgetWithText(FilledButton, t.serverKontoLoeschenKnopf),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.serverKontoLoeschenLetzterVerwalter), findsOneWidget);
      expect(geloest, 0);
      // Abbrechen lässt alles, wie es war.
      await tester.tap(find.text(t.allgAbbrechen));
      await tester.pumpAndSettle();
      expect(find.byType(ServerEigenesKontoScreen), findsOneWidget);
    });
  });
}
