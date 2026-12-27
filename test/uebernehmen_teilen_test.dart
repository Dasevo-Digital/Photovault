import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:teilen_ui/geteilte_alben.dart';
import 'package:teilen_ui/uebernehmen.dart';

/// „In meine Bibliothek übernehmen“ (#700) am Rechner und am Telefon
/// (packages/teilen_ui): in Teilen zum Server, mit einer Meldung danach.
void main() {
  final partner = GeteiltesAlbum.partner({'konto': 'k-erika', 'name': 'Erika'});
  final album = GeteiltesAlbum.aus({
    'id': 't 1',
    'name': 'Urlaub',
    'besitzer': 'Erika',
  });

  ({Serververbindung v, List<(String, List<Object?>)> anfragen}) server(
    String Function(String id) ausgang, {
    int status = 200,
  }) {
    final anfragen = <(String, List<Object?>)>[];
    final v = Serververbindung(
      Uri.parse('https://fotos.example/'),
      't',
      client: MockClient((r) async {
        final ids = (jsonDecode(r.body) as Map)['aufnahmen'] as List;
        anfragen.add((r.url.path, ids));
        return http.Response(
          jsonEncode(
            status == 200
                ? {
                    'ergebnisse': [
                      for (final id in ids)
                        {'quelle': id, 'ausgang': ausgang('$id')},
                    ],
                  }
                : {'fehler': 'voll'},
          ),
          status,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    return (v: v, anfragen: anfragen);
  }

  test('in Teilen zu je 10, an die Freigabe, Ausgänge gezählt', () async {
    final s = server(
      (id) => switch (id) {
        'a0' => 'schonDa',
        'a1' => 'duplicateSkipped',
        'a2' => 'wartet',
        'a3' => 'fehlt',
        _ => 'imported',
      },
    );
    final u = await uebernimm(s.v, partner, [
      for (var i = 0; i < 45; i++) 'a$i',
    ]);
    expect([for (final a in s.anfragen) a.$2.length], [10, 10, 10, 10, 5]);
    expect(s.anfragen.first.$1, '/api/v1/partner/von/k-erika/uebernehmen');
    expect(
      (u.neu, u.schonDa, u.wartet, u.fehler, u.voll),
      (41, 2, 1, 1, false),
    );
  });

  test('ein geteiltes Album; voll hält an', () async {
    final s = server((_) => 'imported', status: 507);
    final u = await uebernimm(s.v, album, [for (var i = 0; i < 30; i++) 'a$i']);
    expect(s.anfragen, hasLength(1));
    expect(s.anfragen.single.$1, '/api/v1/geteilt/t%201/uebernehmen');
    expect((u.neu, u.voll), (0, true));
  });

  testWidgets('die Meldung sagt, wie es ausging', (tester) async {
    final s = server((id) => id == 'b' ? 'schonDa' : 'imported');
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  uebernimmMitMeldung(context, s.v, album, ['a', 'b', 'c']),
              child: const Text('los'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('los'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        '2 in deine Bibliothek übernommen · Lag schon in deiner Bibliothek',
      ),
      findsOneWidget,
    );
  });
}
