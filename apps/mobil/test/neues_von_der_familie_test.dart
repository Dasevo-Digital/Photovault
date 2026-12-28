import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:teilen_ui/geteilte_alben.dart';

/// Neues von der Familie (#721) auf dem Telefon: die Karten über den
/// Alben, die Marke „n neu“ an den geteilten Alben, und das Öffnen
/// markiert als gesehen – gegen einen gestellten Server.
void main() {
  http.Response json(Object? d, [int status = 200]) => http.Response(
    jsonEncode(d),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Map<String, Object?> karte({
    String ort = 'geteilt:t1',
    String art = 'geteilt',
    String ziel = 't1',
    String name = 'Urlaub',
    int fotos = 3,
    int kommentare = 1,
    bool neuGeteilt = false,
    String zuletzt = '2026-12-28T10:00:00Z',
  }) => {
    'id': '$ort@2026-12-28',
    'ort': ort,
    'art': art,
    'ziel': ziel,
    'name': name,
    'besitzer': 'erika',
    'tag': '2026-12-28',
    'zuletzt': zuletzt,
    'fotos': fotos,
    'beitraege': 0,
    'kommentare': kommentare,
    'gefaellt': 0,
    'beschriftungen': 0,
    'neuGeteilt': neuGeteilt,
    'zeitkapsel': false,
    'von': ['erika'],
    if (kommentare > 0) 'kommentar': {'name': 'erika', 'text': 'Schön!'},
    'bilder': [
      {'id': 'a1', 'stand': 's1'},
    ],
  };

  /// Ein Server mit [karten]; `null` heisst: kennt keine Neuigkeiten.
  /// [stand] schickt er mit den Karten; [staende] hält fest, welchen Stand
  /// jedes Markieren mitschickte.
  ({
    Serververbindung v,
    List<String> rufe,
    List<Object?> gesehen,
    List<Object?> staende,
    List<String?> versaetze,
  })
  server(
    List<Map<String, Object?>>? karten, {
    Map<String, int> orte = const {},
    String? stand,
  }) {
    final rufe = <String>[];
    final gesehen = <Object?>[];
    final staende = <Object?>[];
    final versaetze = <String?>[];
    var jetzt = karten;
    var jetztOrte = orte;
    final client = MockClient((r) async {
      rufe.add('${r.method} ${r.url.path}');
      switch (r.url.path) {
        case '/api/v1/neuigkeiten':
          versaetze.add(r.url.queryParameters['versatz']);
          if (jetzt == null) return http.Response('', 404);
          return json({'karten': jetzt, 'orte': jetztOrte, 'stand': ?stand});
        case '/api/v1/neuigkeiten/gesehen':
          final inhalt = jsonDecode(r.body) as Map;
          final orte = inhalt['orte'] as List;
          gesehen.add(orte);
          staende.add(inhalt['stand']);
          // Gesehen ist gesehen: Die Karten des Ortes gehen.
          jetzt = [
            for (final k in jetzt ?? const <Map<String, Object?>>[])
              if (!orte.contains('*') && !orte.contains(k['ort'])) k,
          ];
          jetztOrte = {
            for (final e in jetztOrte.entries)
              if (!orte.contains('*') && !orte.contains(e.key)) e.key: e.value,
          };
          return http.Response('', 204);
        case '/api/v1/kontobeitraege':
          return json({
            'alben': [
              {
                'id': 'urlaub',
                'name': 'Urlaub',
                'anzahl': 2,
                'von': ['max'],
              },
            ],
          });
        case '/api/v1/geteilt':
          return json({
            'alben': [
              {
                'id': 't1',
                'name': 'Urlaub',
                'besitzer': 'erika',
                'beitragen': false,
                'mitOrt': false,
                'anzahl': 5,
              },
            ],
          });
        case '/api/v1/partner':
          return json({'meine': const [], 'mitMir': const []});
        case '/api/v1/geteilt/t1':
          return json({
            'album': {
              'id': 't1',
              'name': 'Urlaub',
              'besitzer': 'erika',
              'beitragen': false,
              'mitOrt': false,
            },
            'aufnahmen': const [],
          });
      }
      return http.Response('', 404);
    });
    return (
      v: Serververbindung(
        Uri.parse('https://fotos.example/'),
        't',
        client: client,
      ),
      rufe: rufe,
      gesehen: gesehen,
      staende: staende,
      versaetze: versaetze,
    );
  }

  Future<void> ruhe(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<List<String>> zeige(WidgetTester tester, Serververbindung v) async {
    final geoeffnet = <String>[];
    final z = Teilungszugang(verbindung: v);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              NeuesVonDerFamilie(
                zugang: z,
                oeffne: (id, name) async => geoeffnet.add('$id/$name'),
              ),
              GeteilteAlben(
                zugang: z,
                raster: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 200,
                  childAspectRatio: 0.82,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await ruhe(tester);
    return geoeffnet;
  }

  testWidgets('die Karte sagt, was neu ist; die Marke am geteilten Album '
      'zeigt die neuen Fotos, und das Öffnen markiert beides', (tester) async {
    final s = server([karte()], orte: {'geteilt:t1': 3}, stand: '1000');
    await zeige(tester, s.v);
    expect(find.text('Neues von der Familie'), findsOneWidget);
    expect(find.text('3 neue Fotos · 1 Kommentar'), findsOneWidget);
    expect(find.textContaining('von erika · '), findsOneWidget);
    expect(find.text('erika: „Schön!“'), findsOneWidget);
    // Einmal an der Karte, einmal an der Kachel unter „Geteilt mit mir“.
    expect(find.text('3 neu'), findsNWidgets(2));
    // Karten und Marken fragen gemeinsam – mit der Ortszeit des Geräts,
    // damit die Karten nach seinen Tagen gehen.
    expect(s.rufe.where((r) => r == 'GET /api/v1/neuigkeiten'), hasLength(1));
    expect(s.versaetze, ['${DateTime.now().timeZoneOffset.inMinutes}']);

    await tester.tap(find.text('3 neue Fotos · 1 Kommentar'));
    await ruhe(tester);
    expect(s.gesehen.first, ['geteilt:t1']);
    // Ein geöffneter Ort ist bis jetzt gesehen, nicht bis zum Stand.
    expect(s.staende.first, isNull);
    expect(find.byType(GeteiltesAlbumSeite), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await ruhe(tester);
    expect(find.text('Neues von der Familie'), findsNothing);
    expect(find.text('3 neu'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('„Alles gesehen“ markiert alles bis zum Stand der Karten', (
    tester,
  ) async {
    final s = server([
      karte(),
      karte(ort: 'album:urlaub', art: 'album', ziel: 'urlaub', fotos: 0),
    ], stand: '1798000000000');
    await zeige(tester, s.v);
    expect(find.text('1 Kommentar'), findsOneWidget);
    await tester.tap(find.text('Alles gesehen'));
    await ruhe(tester);
    expect(s.gesehen, [
      ['*'],
    ]);
    expect(s.staende, ['1798000000000']);
    expect(find.text('Neues von der Familie'), findsNothing);
  });

  testWidgets('„Alles gesehen“ bei einem Server ohne Stand: wie bisher', (
    tester,
  ) async {
    final s = server([karte()]);
    await zeige(tester, s.v);
    await tester.tap(find.text('Alles gesehen'));
    await ruhe(tester);
    expect(s.gesehen, [
      ['*'],
    ]);
    expect(s.staende, [null]);
  });

  testWidgets('ein eigenes Album: das Öffnen markiert auch die Beiträge '
      'darin (#295)', (tester) async {
    final s = server([
      karte(
        ort: 'album:urlaub',
        art: 'album',
        ziel: 'urlaub',
        fotos: 2,
        kommentare: 0,
      ),
    ]);
    final geoeffnet = await zeige(tester, s.v);
    await tester.tap(find.text('2 neue Fotos'));
    await ruhe(tester);
    expect(geoeffnet, ['urlaub/Urlaub']);
    expect(s.gesehen, [
      ['album:urlaub'],
    ]);
    expect(
      s.rufe,
      contains('POST /api/v1/alben/urlaub/kontobeitraege/gesehen'),
    );
  });

  testWidgets('viele Karten: erst fünf, dann die weiteren', (tester) async {
    final s = server([
      for (var i = 0; i < 7; i++)
        karte(ort: 'geteilt:t$i', ziel: 't$i', name: 'Album $i', fotos: i + 1),
    ]);
    await zeige(tester, s.v);
    expect(find.text('Album 4'), findsOneWidget);
    expect(find.text('Album 5'), findsNothing);
    await tester.tap(find.text('2 weitere zeigen'));
    await tester.pumpAndSettle();
    expect(find.text('Album 6'), findsOneWidget);
  });

  testWidgets('ein Server ohne Neuigkeiten: die Karte der neuen Beiträge '
      'wie bisher', (tester) async {
    final s = server(null);
    await zeige(tester, s.v);
    expect(find.text('Neues von der Familie'), findsNothing);
    expect(find.text('Neu in deinen geteilten Alben'), findsOneWidget);
    expect(find.text('3 neu'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
