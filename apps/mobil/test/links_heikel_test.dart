// Heikle Fotos vor dem Teilen (#727): Das Blatt fragt den Server, zeigt,
// was er nennt, und schickt „Weglassen“ als `ohne` bzw. „Trotzdem“ als
// Befehl. Kann der Server nicht prüfen, wird ohne Frage geteilt.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault_mobil/bilder.dart' show ServerJpeg;
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/freigaben.dart';

final t = lookupAppTexte(const Locale('de'));

class _Mitschrift {
  final anfragen = <http.Request>[];

  Map<String, Object?>? _koerper(String pfad) {
    for (final r in anfragen) {
      if (r.method == 'POST' && r.url.path.endsWith(pfad)) {
        return (jsonDecode(r.body) as Map).cast<String, Object?>();
      }
    }
    return null;
  }

  Map<String, Object?>? get angelegt => _koerper('api/v1/freigaben');
  Map<String, Object?>? get befehl => _koerper('api/v1/befehle');
  Map<String, Object?>? get gefragt => _koerper('api/v1/heikel');

  /// Die Pfade der POST-Anfragen, der Reihe nach.
  List<String> get reihe => [
    for (final r in anfragen)
      if (r.method == 'POST') r.url.path.split('api/v1/').last,
  ];
}

Future<_Mitschrift> _oeffne(
  WidgetTester tester, {
  bool geprueft = true,
  bool anlegenScheitert = false,
}) async {
  final m = _Mitschrift();
  final client = MockClient((r) async {
    m.anfragen.add(r);
    final pfad = r.url.path;
    if (pfad.endsWith('api/v1/heikel')) {
      return http.Response(
        jsonEncode({
          'geprueft': geprueft,
          'aufnahmen': [
            if (geprueft) {'id': 'b', 'name': 'b.jpg', 'stand': 's1'},
          ],
        }),
        200,
      );
    }
    if (pfad.endsWith('api/v1/befehle')) return http.Response('{}', 200);
    if (pfad.endsWith('api/v1/freigaben')) {
      if (anlegenScheitert) {
        return http.Response(jsonEncode({'fehler': 'kaputt'}), 500);
      }
      return http.Response(
        jsonEncode({
          'id': 'f1',
          'link': 'https://fotos.example/teilen/abcdefghijklmnopqrstuv',
        }),
        201,
      );
    }
    // Die Miniatur: Im Test gibt es keine.
    return http.Response('', 404);
  });
  final verbindung = Serververbindung(
    Uri.parse('https://fotos.example/'),
    'token',
    client: client,
  );
  tester.view.physicalSize = const Size(1200, 2600);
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
            onPressed: () => alsLinkTeilen(
              context,
              verbindung,
              ids: const ['a', 'b'],
              titel: 'Strand',
            ),
            child: const Text('teilen'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('teilen'));
  await tester.pumpAndSettle();
  return m;
}

Future<void> _warte(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

Future<void> _erstellen(WidgetTester tester) async {
  await tester.ensureVisible(find.text(t.linkErstellen));
  await tester.tap(find.text(t.linkErstellen));
  await _warte(tester);
}

void main() {
  testWidgets('erst gefragt, dann „Weglassen“: ohne das Foto angelegt', (
    tester,
  ) async {
    final m = await _oeffne(tester);
    await _erstellen(tester);
    expect(m.gefragt, {
      'ids': ['a', 'b'],
    });
    expect(m.angelegt, isNull, reason: 'erst fragen, dann anlegen');
    expect(find.text(t.heikelTitel), findsOneWidget);
    expect(find.text(t.heikelText(1)), findsOneWidget);
    // Das Foto steht als Kachel im Dialog.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is ServerJpeg &&
            (w.image as ServerJpeg).id == 'b',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(t.heikelWeglassen));
    await _warte(tester);
    expect(m.angelegt?['ohne'], ['b']);
    expect(m.angelegt?['ids'], ['a', 'b']);
    expect(m.befehl, isNull);
  });

  testWidgets('„Trotzdem teilen“ merkt es sich am Server und teilt alles', (
    tester,
  ) async {
    final m = await _oeffne(tester);
    await _erstellen(tester);
    await tester.tap(find.text(t.heikelTrotzdem));
    await _warte(tester);
    final b = m.befehl!;
    expect(b['art'], 'trotzdemTeilen');
    expect((b['werte']! as Map)['ids'], ['b']);
    expect(m.angelegt, isNotNull);
    expect(m.angelegt!.containsKey('ohne'), isFalse);
    // Gemerkt wird erst, wenn der Link steht.
    expect(m.reihe, ['heikel', 'freigaben', 'befehle']);
  });

  testWidgets('scheitert das Anlegen, wird „Trotzdem teilen“ nicht gemerkt', (
    tester,
  ) async {
    final m = await _oeffne(tester, anlegenScheitert: true);
    await _erstellen(tester);
    await tester.tap(find.text(t.heikelTrotzdem));
    await _warte(tester);
    expect(m.angelegt, isNotNull);
    expect(m.befehl, isNull, reason: 'beim nächsten Mal wieder fragen');
    expect(find.text(t.linkErstellen), findsOneWidget);
  });

  testWidgets('abgebrochen: kein Link', (tester) async {
    final m = await _oeffne(tester);
    await _erstellen(tester);
    await tester.tap(find.text(t.abbrechen));
    await _warte(tester);
    expect(m.angelegt, isNull);
    expect(find.text(t.linkErstellen), findsOneWidget);
  });

  testWidgets('kann der Server nicht prüfen, wird ohne Frage geteilt', (
    tester,
  ) async {
    final m = await _oeffne(tester, geprueft: false);
    await _erstellen(tester);
    expect(find.text(t.heikelTitel), findsNothing);
    expect(m.angelegt, isNotNull);
    expect(m.angelegt!.containsKey('ohne'), isFalse);
  });
}
