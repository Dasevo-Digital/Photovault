// #530: Passwort ändern, Konto löschen und neue Wiederherstellungscodes
// bremst und sperrt der Server wie die Anmeldung (429 mit Retry-After), und
// nach drei Fehlversuchen meldet er das Gerät ab (401, grund fehlversuche).
import 'dart:convert';

import 'package:abgleich_ui/l10n/sync_texte.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/eigenes_konto.dart';

/// Antwortet auf [pfad] der Reihe nach mit [antworten]; `GET api/v1/konto`
/// mit [konto], `GET api/v1/geraete` mit einer leeren Liste.
Serververbindung _verbindung(
  String pfad,
  List<http.Response> antworten, {
  Map<String, Object?> konto = const {},
}) => Serververbindung(
  Uri.parse('https://fotos.example/'),
  't',
  client: MockClient((r) async {
    if (r.method == 'GET' && r.url.path == '/api/v1/konto') {
      return http.Response(jsonEncode(konto), 200);
    }
    if (r.method == 'GET' && r.url.path == '/api/v1/geraete') {
      return http.Response(jsonEncode({'geraete': <Object>[]}), 200);
    }
    if (r.method == 'POST' && r.url.path == '/$pfad') {
      return antworten.removeAt(0);
    }
    return http.Response('{}', 404);
  }),
);

http.Response _gesperrt([String? nach]) => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'fehler': 'Zu viele Fehlversuche – bitte später erneut versuchen',
    }),
  ),
  429,
  headers: {
    'content-type': 'application/json; charset=utf-8',
    'retry-after': ?nach,
  },
);

http.Response _abgemeldet() => http.Response(
  jsonEncode({'fehler': 'nicht angemeldet', 'grund': 'fehlversuche'}),
  401,
);

Future<AppTexte> _zeige(WidgetTester tester, Widget seite) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('de'),
      localizationsDelegates: const [
        ...AppTexte.localizationsDelegates,
        SyncTexte.delegate,
      ],
      supportedLocales: AppTexte.supportedLocales,
      home: seite,
    ),
  );
  await tester.pumpAndSettle();
  return AppTexte.of(tester.element(find.byWidget(seite)));
}

Future<void> _ruhe(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('die Meldungen zu Sperre und Abmeldung', () async {
    final t = await AppTexte.delegate.load(const Locale('de'));
    expect(
      bestaetigungsfehler(
        t,
        Serverfehler.aus(429, '{}', {'retry-after': '90'}),
      ),
      t.eigenZuVieleVersuche(2),
    );
    expect(
      bestaetigungsfehler(t, Serverfehler.aus(429, '{}', const {})),
      t.eigenZuVieleVersuche(0),
    );
    expect(
      bestaetigungsfehler(
        t,
        Serverfehler(
          401,
          '{"fehler":"nicht angemeldet","grund":"fehlversuche"}',
        ),
      ),
      t.eigenFehlversucheAbgemeldet,
    );
    // Ein anderes 401 – das Token wurde anderswo abgemeldet.
    expect(
      bestaetigungsfehler(t, Serverfehler(401, '{"fehler":"x"}')),
      t.abgemeldetHinweis,
    );
    expect(
      bestaetigungsfehler(t, Serverfehler(403, '{"fehler":"Code falsch"}')),
      'Code falsch',
    );
  });

  testWidgets('Neue Codes: gesperrt, dann abgemeldet', (tester) async {
    var abgemeldet = 0;
    final seite = NeueCodes(
      verbindung: _verbindung('api/v1/konto/wiederherstellungscodes', [
        _gesperrt('300'),
        _abgemeldet(),
      ]),
      abgemeldet: () => abgemeldet++,
    );
    final t = await _zeige(tester, seite);
    final knopf = find.widgetWithText(FilledButton, t.eigenCodesNeu);
    await tester.enterText(
      find.widgetWithText(TextField, t.eigenPasswortAlt),
      'pw',
    );
    await tester.enterText(
      find.widgetWithText(TextField, t.eigenTotpCode),
      '111111',
    );
    await tester.pump();

    await tester.tap(knopf);
    await _ruhe(tester);
    expect(find.text(t.eigenZuVieleVersuche(5)), findsOneWidget);
    expect(abgemeldet, 0);
    expect(tester.widget<FilledButton>(knopf).onPressed, isNotNull);

    await tester.tap(knopf);
    await _ruhe(tester);
    expect(find.text(t.eigenFehlversucheAbgemeldet), findsOneWidget);
    expect(abgemeldet, 1, reason: 'wie bei jedem anderen 401');
    expect(
      tester.widget<FilledButton>(knopf).onPressed,
      isNull,
      reason: 'mit einem abgemeldeten Gerät hat ein neuer Versuch keinen Sinn',
    );
  });

  testWidgets('Passwort ändern: gesperrt, dann abgemeldet', (tester) async {
    var abgemeldet = 0;
    final seite = PasswortAendern(
      verbindung: _verbindung('api/v1/konto/passwort', [
        _gesperrt(),
        _abgemeldet(),
      ]),
      mitCode: false,
      abgemeldet: () => abgemeldet++,
    );
    final t = await _zeige(tester, seite);
    final felder = find.byType(TextField);
    await tester.enterText(felder.at(0), 'alt');
    await tester.enterText(felder.at(1), 'ein neues langes passwort');
    await tester.enterText(felder.at(2), 'ein neues langes passwort');
    final knopf = find.widgetWithText(FilledButton, t.eigenAendern);

    await tester.tap(knopf);
    await _ruhe(tester);
    expect(find.text(t.eigenZuVieleVersuche(0)), findsOneWidget);
    expect(abgemeldet, 0);

    await tester.tap(knopf);
    await _ruhe(tester);
    expect(find.text(t.eigenFehlversucheAbgemeldet), findsOneWidget);
    expect(abgemeldet, 1);
    expect(tester.widget<FilledButton>(knopf).onPressed, isNull);
  });

  testWidgets('Konto löschen: gesperrt, dann abgemeldet', (tester) async {
    var abgemeldet = 0;
    var geloescht = false;
    final seite = KontoLoeschen(
      verbindung: _verbindung(
        'api/v1/konto/loeschen',
        [_gesperrt('60'), _abgemeldet()],
        konto: {'name': 'anna', 'totp': false, 'passwort': true},
      ),
      nachDemLoeschen: () async => geloescht = true,
      abgemeldet: () => abgemeldet++,
    );
    final t = await _zeige(tester, seite);
    await _ruhe(tester);
    await tester.enterText(find.byType(TextField), 'pw');
    await tester.pump();
    final knopf = find.widgetWithText(FilledButton, t.kontoLoeschenKnopf);

    await tester.tap(knopf);
    await _ruhe(tester);
    expect(find.text(t.eigenZuVieleVersuche(1)), findsOneWidget);

    await tester.tap(knopf);
    await _ruhe(tester);
    expect(find.text(t.eigenFehlversucheAbgemeldet), findsOneWidget);
    expect(abgemeldet, 1);
    expect(geloescht, isFalse);
    expect(tester.widget<FilledButton>(knopf).onPressed, isNull);
  });

  testWidgets('ein Konto ohne Passwort bestätigt neue Codes nur mit dem Code', (
    tester,
  ) async {
    final verbindung = _verbindung(
      'api/v1/konto/wiederherstellungscodes',
      const [],
      konto: {
        'name': 'ohne',
        'totp': true,
        'passwort': false,
        'geraet': 'g1',
        'wiederherstellungscodes': 3,
      },
    );
    final t = await _zeige(
      tester,
      Scaffold(
        body: ListView(
          children: [EigenesKonto(verbindung: verbindung, abmelden: () {})],
        ),
      ),
    );
    await _ruhe(tester);
    await tester.tap(find.text(t.anmeldenCodesTitel));
    await tester.pumpAndSettle();
    expect(find.byType(NeueCodes), findsOneWidget);
    expect(find.text(t.eigenCodesHinweis), findsOneWidget);
    expect(find.widgetWithText(TextField, t.eigenPasswortAlt), findsNothing);
    expect(find.widgetWithText(TextField, t.eigenTotpCode), findsOneWidget);
  });
}
