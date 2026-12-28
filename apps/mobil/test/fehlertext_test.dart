// Rohe Fehlertexte in der Oberfläche (Prüfkatalog MOB, Issue #418): statt
// „KeineVerbindung(…)“ oder dem JSON-Körper eine verständliche Meldung.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault_mobil/fehlertext.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/freigaben.dart';

void main() {
  final t = lookupAppTexte(const Locale('de'));

  test('Fehler werden zu Sätzen, nie zur rohen Ausnahme', () {
    expect(
      fehlertext(t, KeineVerbindung(http.ClientException('refused'))),
      t.fehlerOhneServer,
    );
    expect(
      fehlertext(t, Serverfehler(409, jsonEncode({'fehler': 'Schon da.'}))),
      'Schon da.',
    );
    expect(fehlertext(t, Serverfehler(500, '<html>')), t.fehlerAllgemein);
    expect(fehlertext(t, StateError('intern')), t.fehlerAllgemein);
    // Kein Platz für die Kopie der Bibliothek am Server (#736).
    expect(
      fehlertext(t, const AbzugOhnePlatz(noetig: 4096)),
      t.fehlerServerOhnePlatz,
    );
  });

  testWidgets('Link löschen ohne Server: Meldung statt Ausnahme', (
    tester,
  ) async {
    var geholt = false;
    final client = MockClient((r) async {
      if (r.method == 'GET' && !geholt) {
        geholt = true;
        return http.Response(
          jsonEncode({
            'freigaben': [
              {'id': 'f1', 'titel': 'Urlaub', 'link': 'https://fotos.example/'},
            ],
          }),
          200,
        );
      }
      throw http.ClientException('Connection refused');
    });
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: GeteilteLinks(
            verbindung: Serververbindung(
              Uri.parse('https://fotos.example/'),
              't',
              client: client,
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Urlaub'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.linkLoeschen).last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, t.linkLoeschen));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text(t.fehlerOhneServer), findsOneWidget);
    expect(find.textContaining('KeineVerbindung'), findsNothing);
  });

  test(
    'der technische Grund steht in einer Zeile, nur für Netz und Server',
    () {
      expect(
        technischerGrund(
          KeineVerbindung(
            TimeoutException('Download stockt', const Duration(seconds: 60)),
          ),
        ),
        'TimeoutException after 0:01:00.000000: Download stockt',
      );
      expect(
        technischerGrund(Serverfehler(503, '{"fehler":\n "pv_abzug_belegt"}')),
        'HTTP 503 {"fehler": "pv_abzug_belegt"}',
      );
      expect(technischerGrund(Serverfehler(502, '  ')), 'HTTP 502');
      expect(technischerGrund(StateError('x')), isNull);
      final lang = technischerGrund(KeineVerbindung('a' * 500))!;
      expect(lang.length, 300);
      expect(lang, endsWith('…'));
    },
  );
}
