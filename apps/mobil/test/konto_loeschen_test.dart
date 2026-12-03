// „Konto löschen“ auf dem Telefon (#507): Apple verlangt es für Apps, in
// denen sich ein Konto anlegen lässt.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/eigenes_konto.dart';

void main() {
  Future<(List<Map<String, Object?>>, List<bool>)> baue(
    WidgetTester tester, {
    required Map<String, Object?> konto,
    required List<http.Response> antworten,
  }) async {
    final geschickt = <Map<String, Object?>>[];
    final fertig = <bool>[];
    final client = MockClient((r) async {
      switch ('${r.method} ${r.url.path}') {
        case 'GET /api/v1/konto':
          return http.Response(jsonEncode(konto), 200);
        case 'POST /api/v1/konto/loeschen':
          geschickt.add((jsonDecode(r.body) as Map).cast());
          return antworten.removeAt(0);
      }
      return http.Response('{}', 404);
    });
    final verbindung = Serververbindung(
      Uri.parse('https://fotos.example/'),
      't',
      client: client,
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: KontoLoeschen(
          verbindung: verbindung,
          nachDemLoeschen: () async => fertig.add(true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (geschickt, fertig);
  }

  testWidgets('mit Passwort und Code; der letzte Verwalter erfährt warum', (
    tester,
  ) async {
    final (geschickt, fertig) = await baue(
      tester,
      konto: {'name': 'anna', 'totp': true, 'passwort': true},
      antworten: [
        http.Response(
          jsonEncode({'fehler': 'x', 'code': 'letzter_verwalter'}),
          409,
        ),
        http.Response(jsonEncode({'fehler': 'x', 'code': 'bestaetigung'}), 403),
        http.Response(jsonEncode({'geloescht': true}), 200),
      ],
    );
    final t = AppTexte.of(tester.element(find.byType(KontoLoeschen)));
    expect(find.text(t.kontoLoeschenText('anna', 30)), findsOneWidget);
    final knopf = find.widgetWithText(FilledButton, t.kontoLoeschenKnopf);
    expect(tester.widget<FilledButton>(knopf).onPressed, isNull);

    await tester.enterText(find.byType(TextField).at(0), 'geheim');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(knopf).onPressed,
      isNull,
      reason: 'mit TOTP erst mit Code',
    );
    await tester.enterText(find.byType(TextField).at(1), '123456');
    await tester.pump();

    await tester.tap(knopf);
    await tester.pumpAndSettle();
    expect(find.text(t.kontoLoeschenLetzterVerwalter), findsOneWidget);
    await tester.tap(knopf);
    await tester.pumpAndSettle();
    expect(find.text(t.kontoLoeschenFalsch), findsOneWidget);
    expect(fertig, isEmpty);

    await tester.tap(knopf);
    await tester.pumpAndSettle();
    expect(geschickt.last, {'passwort': 'geheim', 'code': '123456'});
    expect(fertig, [true]);
  });

  testWidgets('ohne Passwort bestätigt der Kontoname', (tester) async {
    final (geschickt, fertig) = await baue(
      tester,
      konto: {'name': 'Anna', 'totp': false, 'passwort': false},
      antworten: [
        http.Response(jsonEncode({'geloescht': true}), 200),
      ],
    );
    final t = AppTexte.of(tester.element(find.byType(KontoLoeschen)));
    final knopf = find.widgetWithText(FilledButton, t.kontoLoeschenKnopf);
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ann');
    await tester.pump();
    expect(tester.widget<FilledButton>(knopf).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'anna');
    await tester.pump();
    await tester.tap(knopf);
    await tester.pumpAndSettle();
    expect(geschickt.single, {'name': 'anna'});
    expect(fertig, [true]);
  });
}
