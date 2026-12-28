import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:teilen_ui/geteilte_alben.dart';

/// Familiengruppen am Rechner (#724): dieselbe Oberfläche wie am Telefon
/// (packages/teilen_ui), als Dialog im breiten Fenster.
void main() {
  http.Response json(Object? d) => http.Response(
    jsonEncode(d),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  final gruppen = [
    {
      'id': 'g1',
      'name': 'Großeltern',
      'mitglieder': [
        {'konto': 'k-max', 'name': 'max'},
        {'konto': 'k-moritz', 'name': 'moritz'},
      ],
      'alben': [
        {'id': 'urlaub', 'name': 'Urlaub'},
      ],
      'partner': true,
    },
  ];

  Serververbindung verbindung(List<String> rufe) => Serververbindung(
    Uri.parse('https://fotos.example/'),
    't',
    client: MockClient((r) async {
      rufe.add('${r.method} ${r.url.path}');
      return switch (r.url.path) {
        '/api/v1/gruppen' => json({'gruppen': gruppen}),
        '/api/v1/konten/andere' => json({
          'konten': [
            {'id': 'k-max', 'name': 'max'},
            {'id': 'k-moritz', 'name': 'moritz'},
          ],
        }),
        '/api/v1/alben/urlaub/teilungen' => json({
          'teilungen': [
            for (final (k, n) in [('k-max', 'max'), ('k-moritz', 'moritz')])
              {
                'id': 's-$k',
                'konto': k,
                'name': n,
                'beitragen': true,
                'gruppe': {'id': 'g1', 'name': 'Großeltern'},
              },
          ],
          'gruppen': [
            {
              'id': 'g1',
              'name': 'Großeltern',
              'beitragen': true,
              'mitOrt': false,
              'mitglieder': 2,
            },
          ],
        }),
        _ => http.Response('', 404),
      };
    }),
  );

  Future<void> oeffne(
    WidgetTester tester,
    Future<void> Function(BuildContext) tue,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => tue(context),
              child: const Text('los'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('los'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();
    }
  }

  testWidgets('Familiengruppen als Dialog: Mitglieder und was die Gruppe '
      'sieht', (tester) async {
    final rufe = <String>[];
    final v = verbindung(rufe);
    await oeffne(tester, (c) => familiengruppenVerwalten(c, v));
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Großeltern'), findsOneWidget);
    expect(find.text('max'), findsOneWidget);
    expect(find.text('moritz'), findsOneWidget);
    expect(find.text('Sieht: „Urlaub“, die ganze Bibliothek'), findsOneWidget);
    // Alle Konten sind schon darin: nichts mehr zum Aufnehmen.
    expect(find.text('Aufnehmen'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Schliessen'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('mit Konten teilen: die Gruppe mit ihrem Recht, die Konten '
      'darüber ohne eigene Knöpfe', (tester) async {
    final rufe = <String>[];
    final v = verbindung(rufe);
    await oeffne(
      tester,
      (c) => mitKontenTeilen(c, v, albumId: 'urlaub', titel: 'Urlaub'),
    );
    expect(find.text('über „Großeltern“'), findsNWidgets(2));
    expect(find.text('2 Mitglieder'), findsOneWidget);
    // Nur die Gruppe lässt sich entfernen.
    expect(find.byTooltip('Entfernen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
