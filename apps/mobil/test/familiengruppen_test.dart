import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:teilen_ui/geteilte_alben.dart';

/// Familiengruppen für Freigaben (#724) auf dem Telefon – dieselben Wege
/// wie im Browser, gegen einen gestellten Server.
void main() {
  http.Response json(Object? d, [int status = 200]) => http.Response(
    jsonEncode(d),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Widget app(Widget kind, {Locale sprache = const Locale('de')}) => MaterialApp(
    locale: sprache,
    localizationsDelegates: AppTexte.localizationsDelegates,
    supportedLocales: AppTexte.supportedLocales,
    home: kind,
  );

  Future<void> ruhe(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();
    }
  }

  /// Ein Server mit den Konten max und moritz und den Gruppen von Erika.
  ({MockClient client, List<String> rufe, List<Map<String, Object?>> gruppen})
  server({
    List<Map<String, Object?>> teilungen = const [],
    List<Map<String, Object?>> albumgruppen = const [],
  }) {
    final rufe = <String>[];
    final gruppen = <Map<String, Object?>>[];
    final client = MockClient((r) async {
      rufe.add('${r.method} ${r.url.path}');
      final teile = r.url.pathSegments;
      if (r.url.path == '/api/v1/konten/andere') {
        return json({
          'konten': [
            {'id': 'k-max', 'name': 'max'},
            {'id': 'k-moritz', 'name': 'moritz'},
          ],
        });
      }
      // Einen vergebenen Namen meldet der Server ohne den Namen.
      bool vergeben(Object? name, [Object? ausser]) => gruppen.any(
        (g) =>
            g['id'] != ausser &&
            '${g['name']}'.toLowerCase() == '$name'.toLowerCase(),
      );
      final schonDa = json({
        'fehler': 'Eine Gruppe mit diesem Namen gibt es schon.',
      }, 409);
      if (r.url.path == '/api/v1/gruppen') {
        if (r.method == 'POST') {
          final name = (jsonDecode(r.body) as Map)['name'];
          if (vergeben(name)) return schonDa;
          final g = <String, Object?>{
            'id': 'g${gruppen.length + 1}',
            'name': name,
            'mitglieder': <Map<String, Object?>>[],
            'alben': const [],
            'partner': false,
          };
          gruppen.add(g);
          return json(g, 201);
        }
        return json({'gruppen': gruppen});
      }
      if (teile.length >= 4 && teile[2] == 'gruppen') {
        final g = gruppen.firstWhere((g) => g['id'] == teile[3]);
        if (teile.length == 4 && r.method == 'PUT') {
          final name = (jsonDecode(r.body) as Map)['name'];
          if (vergeben(name, g['id'])) return schonDa;
          g['name'] = name;
          return json(g);
        }
        if (teile.length == 4 && r.method == 'DELETE') {
          gruppen.remove(g);
          return http.Response('', 204);
        }
        final mitglieder = g['mitglieder']! as List<Map<String, Object?>>;
        final konto = teile[5];
        if (r.method == 'PUT') {
          mitglieder.add({
            'konto': konto,
            'name': konto.replaceFirst('k-', ''),
          });
          return json(g);
        }
        mitglieder.removeWhere((m) => m['konto'] == konto);
        return http.Response('', 204);
      }
      if (r.url.path == '/api/v1/alben/urlaub/teilungen') {
        return json({'teilungen': teilungen, 'gruppen': albumgruppen});
      }
      if (r.url.path.startsWith('/api/v1/alben/urlaub/gruppen/')) {
        return json(gruppen.first);
      }
      if (r.url.path == '/api/v1/partner') {
        return json({'meine': const [], 'gruppen': const [], 'mitMir': []});
      }
      if (r.url.path.startsWith('/api/v1/partner/gruppen/')) {
        return http.Response('', 204);
      }
      return http.Response('', 404);
    });
    return (client: client, rufe: rufe, gruppen: gruppen);
  }

  Serververbindung verbindung(MockClient c) =>
      Serververbindung(Uri.parse('https://fotos.example/'), 't', client: c);

  Widget knopf(
    String text,
    Future<void> Function(BuildContext) tue, {
    Locale sprache = const Locale('de'),
  }) => app(
    Scaffold(
      body: Builder(
        builder: (context) =>
            TextButton(onPressed: () => tue(context), child: Text(text)),
      ),
    ),
    sprache: sprache,
  );

  testWidgets('Gruppen anlegen, Mitglieder aufnehmen und entfernen, '
      'umbenennen und löschen', (tester) async {
    final s = server();
    final v = verbindung(s.client);
    await tester.pumpWidget(
      knopf('gruppen', (c) => familiengruppenVerwalten(c, v)),
    );
    await tester.tap(find.text('gruppen'));
    await ruhe(tester);
    expect(find.text('Familiengruppen'), findsOneWidget);
    expect(find.text('Noch keine Gruppen.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Großeltern');
    await tester.tap(find.widgetWithText(FilledButton, 'Anlegen'));
    await ruhe(tester);
    expect(s.rufe, contains('POST /api/v1/gruppen'));
    expect(find.text('Großeltern'), findsOneWidget);
    expect(find.text('Noch niemand in der Gruppe.'), findsOneWidget);
    expect(
      find.text(
        'Sieht noch nichts – teile ein Album oder deine Bibliothek mit '
        'der Gruppe.',
      ),
      findsOneWidget,
    );

    // max steht schon zur Wahl.
    await tester.tap(find.widgetWithText(TextButton, 'Aufnehmen'));
    await ruhe(tester);
    expect(s.rufe, contains('PUT /api/v1/gruppen/g1/mitglieder/k-max'));
    expect(find.text('max'), findsOneWidget);

    await tester.tap(find.byTooltip('max aus der Gruppe nehmen'));
    await ruhe(tester);
    expect(s.rufe, contains('DELETE /api/v1/gruppen/g1/mitglieder/k-max'));
    expect(find.text('Noch niemand in der Gruppe.'), findsOneWidget);

    await tester.tap(find.byTooltip('Umbenennen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Oma und Opa');
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await ruhe(tester);
    expect(s.rufe, contains('PUT /api/v1/gruppen/g1'));
    expect(find.text('Oma und Opa'), findsOneWidget);

    await tester.tap(find.byTooltip('Gruppe löschen'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Die Gruppe „Oma und Opa“ löschen?'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Gruppe löschen'));
    await ruhe(tester);
    expect(s.rufe, contains('DELETE /api/v1/gruppen/g1'));
    expect(find.text('Noch keine Gruppen.'), findsOneWidget);
  });

  testWidgets('auf Englisch: ein vergebener Name und die Alben einer Gruppe '
      'in der Sprache der App', (tester) async {
    final s = server();
    s.gruppen.addAll([
      {
        'id': 'g1',
        'name': 'Family',
        'mitglieder': const [],
        'alben': [
          {'id': 'urlaub', 'name': 'Holiday'},
        ],
        'partner': true,
      },
      {
        'id': 'g2',
        'name': 'Grandparents',
        'mitglieder': const [],
        'alben': const [],
        'partner': false,
      },
    ]);
    final v = verbindung(s.client);
    await tester.pumpWidget(
      knopf(
        'gruppen',
        (c) => familiengruppenVerwalten(c, v),
        sprache: const Locale('en'),
      ),
    );
    await tester.tap(find.text('gruppen'));
    await ruhe(tester);
    expect(find.text('Sees: “Holiday”, the whole library'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'family');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await ruhe(tester);
    expect(find.text('A group named “family” already exists.'), findsOneWidget);

    await tester.tap(find.byTooltip('Rename').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'FAMILY');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await ruhe(tester);
    expect(s.rufe, contains('PUT /api/v1/gruppen/g2'));
    expect(find.text('A group named “FAMILY” already exists.'), findsOneWidget);
    expect(find.textContaining('gibt es schon'), findsNothing);
  });

  testWidgets('mit Konten teilen: eine Gruppe wählen; was über sie geteilt '
      'ist, lässt sich nur dort ändern', (tester) async {
    final s = server(
      teilungen: [
        {
          'id': 's1',
          'konto': 'k-max',
          'name': 'max',
          'beitragen': false,
          'gruppe': {'id': 'g1', 'name': 'Großeltern'},
        },
      ],
    );
    s.gruppen.add({
      'id': 'g1',
      'name': 'Großeltern',
      'mitglieder': [
        {'konto': 'k-max', 'name': 'max'},
      ],
      'alben': const [],
      'partner': false,
    });
    final v = verbindung(s.client);
    await tester.pumpWidget(
      knopf(
        'teilen',
        (c) => mitKontenTeilen(c, v, albumId: 'urlaub', titel: 'Urlaub'),
      ),
    );
    await tester.tap(find.text('teilen'));
    await ruhe(tester);
    expect(find.text('über „Großeltern“'), findsOneWidget);
    // Keine Knöpfe für die Zeile über die Gruppe: nur der eine der
    // Gruppe – und kein Entfernen, solange das Album keiner Gruppe gehört.
    expect(find.byTooltip('Entfernen'), findsNothing);

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Mit Gruppe teilen'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Mit Gruppe teilen'));
    await ruhe(tester);
    expect(s.rufe, contains('PUT /api/v1/alben/urlaub/gruppen/g1'));
    expect(find.text('Gruppen verwalten …'), findsOneWidget);
  });

  testWidgets('Bibliothek teilen: mit einer Gruppe', (tester) async {
    final s = server();
    s.gruppen.add({
      'id': 'g1',
      'name': 'Familie',
      'mitglieder': const [],
      'alben': const [],
      'partner': false,
    });
    final v = verbindung(s.client);
    await tester.pumpWidget(knopf('teilen', (c) => bibliothekTeilen(c, v)));
    await tester.tap(find.text('teilen'));
    await ruhe(tester);
    expect(find.text('Familiengruppen'), findsOneWidget);
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Mit Gruppe teilen'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Mit Gruppe teilen'));
    await ruhe(tester);
    expect(s.rufe, contains('PUT /api/v1/partner/gruppen/g1'));
  });

  testWidgets('ein Server ohne Gruppen: Teilen geht wie bisher', (
    tester,
  ) async {
    final v = verbindung(
      MockClient((r) async {
        if (r.url.path == '/api/v1/konten/andere') {
          return json({'konten': const []});
        }
        if (r.url.path == '/api/v1/alben/urlaub/teilungen') {
          return json({'teilungen': const []});
        }
        return http.Response('', 404);
      }),
    );
    await tester.pumpWidget(
      knopf(
        'teilen',
        (c) => mitKontenTeilen(c, v, albumId: 'urlaub', titel: 'Urlaub'),
      ),
    );
    await tester.tap(find.text('teilen'));
    await ruhe(tester);
    expect(find.text('Mit niemandem geteilt.'), findsOneWidget);
    expect(find.text('Mit Gruppe teilen'), findsNothing);
  });
}
