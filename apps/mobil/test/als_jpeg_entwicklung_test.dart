import 'dart:convert';

import 'package:abgleich_ui/l10n/sync_texte.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/als_jpeg.dart';

/// „JPEG – volle Grösse“ eines entwickelten Fotos (#793): Ein Server, der
/// es aus dem Original rechnet, meldet `funktionen.entwicklungVoll`; ein
/// älterer schickt die gespeicherte Entwicklung mit höchstens 4096 px.
/// Bis hierher stand in beiden Fällen nur „volle Grösse“ da.
void main() {
  Future<BuildContext> oeffne(WidgetTester tester) async {
    late BuildContext innen;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: const [
          ...AppTexte.localizationsDelegates,
          SyncTexte.delegate,
        ],
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (c) {
              innen = c;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    return innen;
  }

  testWidgets('die volle Grösse sagt, woher ein entwickeltes Foto kommt', (
    tester,
  ) async {
    final innen = await oeffne(tester);
    final t = AppTexte.of(innen);

    var antwort = frageTeilart(
      innen,
      mitFotos: true,
      mitVideos: false,
      entwicklungVoll: true,
    );
    await tester.pumpAndSettle();
    expect(find.text(t.jpegVolleGroesse), findsOneWidget);
    expect(find.textContaining(t.teilenJpegAusOriginal), findsOneWidget);
    expect(find.textContaining(t.teilenJpegGespeichert), findsNothing);
    await tester.tap(find.text(t.jpegVolleGroesse));
    await tester.pumpAndSettle();
    expect(await antwort, (original: false, kante: 0));

    // Ein Server ohne die Rechnung: Die Zeile sagt die Grenze.
    antwort = frageTeilart(innen, mitFotos: true, mitVideos: false);
    await tester.pumpAndSettle();
    expect(find.textContaining(t.teilenJpegGespeichert), findsOneWidget);
    expect(find.textContaining(t.teilenJpegAusOriginal), findsNothing);
    expect(t.teilenJpegGespeichert, contains('4096'));
    await tester.tap(find.text(t.jpegKante(1024)));
    await tester.pumpAndSettle();
    expect(await antwort, (original: false, kante: 1024));
  });

  testWidgets('wenn es die gespeicherte wurde, sagt die App warum', (
    tester,
  ) async {
    final t = AppTexte.of(await oeffne(tester));
    expect(
      nurGespeichertHinweis(t, (gespeichert: 1, grund: 'maske_fehlt')),
      t.teilenNurGespeichertWeil(t.teilenGrundMaske),
    );
    expect(
      nurGespeichertHinweis(t, (gespeichert: 1, grund: 'fremd')),
      contains('darktable'),
    );
    // Ein unbekannter Grund (ein neuerer Server) und mehrere Fotos: die
    // allgemeine Meldung mit der Anzahl.
    expect(
      nurGespeichertHinweis(t, (gespeichert: 1, grund: 'neu')),
      t.teilenNurGespeichert(1),
    );
    expect(
      nurGespeichertHinweis(t, (gespeichert: 3, grund: null)),
      allOf(contains('3 Fotos'), contains('4096')),
    );
  });

  test(
    'fragt nach, bis der Server fertig ist, und meldet den Fortschritt',
    () async {
      final antworten = [
        (202, {'bereit': false, 'fortschritt': 0}),
        (202, {'bereit': false, 'fortschritt': 0.4}),
        (202, {'bereit': false, 'fortschritt': 0.9}),
        (200, {'bereit': true, 'entwicklung': 'gespeichert', 'grund': 'zeit'}),
      ];
      final anfragen = <Uri>[];
      final v = Serververbindung(
        Uri.parse('https://server.example/'),
        'token',
        client: MockClient((r) async {
          anfragen.add(r.url);
          final (status, inhalt) = antworten.removeAt(0);
          return http.Response(
            jsonEncode(inhalt),
            status,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      final anteile = <double>[];
      final d = await warteAufEntwicklung(
        v,
        'a b',
        fortschritt: anteile.add,
        abstand: Duration.zero,
      );
      expect(d, {
        'bereit': true,
        'entwicklung': 'gespeichert',
        'grund': 'zeit',
      });
      expect(anteile, [0, 0.4, 0.9]);
      expect(anfragen, hasLength(4));
      expect(anfragen.first.path, '/api/v1/aufnahmen/a%20b/jpeg');
      expect(anfragen.first.queryParameters, {
        'entwicklung': 'voll',
        'pruefen': '1',
      });
    },
  );

  test('ein Foto ohne Entwicklung ist sofort bereit', () async {
    var n = 0;
    final v = Serververbindung(
      Uri.parse('https://server.example/'),
      'token',
      client: MockClient((r) async {
        n++;
        return http.Response(jsonEncode({'bereit': true}), 200);
      }),
    );
    expect(await warteAufEntwicklung(v, 'a'), {'bereit': true});
    expect(n, 1);
  });
}
