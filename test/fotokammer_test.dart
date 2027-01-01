import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/fotokammer_screen.dart';
import 'package:photo_vault/services/fotokammer_dienst.dart';
import 'package:photo_vault/services/sichtungsmerker.dart';

/// Die Fotokammer am Rechner (#336) gegen einen nachgebauten Server:
/// zeigen, auswählen, in Stapeln freigeben, nach Rückfrage verwerfen.
void main() {
  late List<Map<String, Object?>> eintraege;
  late List<String> anfragen;
  late List<List<String>> freigegeben;
  late List<List<String>> verworfen;
  late List<Object?> nurAbgelehnte;
  late int nachFreigabe;
  late List<Map<String, Object?>> urteile;
  late int stufe;
  late List<Object?> ziele;
  late bool erreichbar;

  final jpeg = img.encodeJpg(img.Image(width: 8, height: 6));

  Map<String, Object?> eintrag(int i, {bool bild = true}) => {
    'id': '00000000-0000-4000-8000-00000000000$i',
    'name': 'IMG_14$i.CR3',
    'groesse': 35000000,
    'datum': '2026-11-07T08:4$i:00.000Z',
    'art': 'IMAGE',
    'modell': 'Canon EOS R10',
    if (bild) 'breite': 2048,
    if (bild) 'hoehe': 1365,
  };

  Fotokammerdienst dienst() {
    final client = MockClient((r) async {
      if (!erreichbar) throw http.ClientException('Verbindung abgewiesen');
      final pfad = r.url.path;
      anfragen.add('${r.method} $pfad');
      http.Response json(Object? o) => http.Response(
        jsonEncode(o),
        200,
        headers: {'content-type': 'application/json'},
      );
      if (pfad == '/api/v1/zustand') {
        return json({
          'funktionen': {'fotokammer': stufe},
        });
      }
      if (pfad == '/api/v1/kammer') {
        return json({
          'eintraege': eintraege,
          'anzahl': eintraege.length,
          'bytes': 0,
        });
      }
      if (pfad.endsWith('/miniatur') ||
          pfad.endsWith('/vorschau') ||
          pfad.endsWith('/vollbild')) {
        return http.Response.bytes(
          jpeg,
          200,
          headers: {'content-type': 'image/jpeg'},
        );
      }
      if (pfad == '/api/v1/kammer/sichten') {
        final k = (jsonDecode(r.body) as Map).cast<String, Object?>();
        urteile.add(k);
        return json({'geaendert': 1});
      }
      final ids = (jsonDecode(r.body)['ids'] as List).cast<String>();
      if (pfad == '/api/v1/kammer/freigeben') {
        freigegeben.add(ids);
        ziele.add((jsonDecode(r.body) as Map)['ziel']);
        eintraege.removeWhere((e) => ids.contains(e['id']));
        return json({
          'ergebnisse': [
            for (final id in ids)
              {'id': id, 'ausgang': 'imported', 'aufnahme': 'a$id'},
          ],
        });
      }
      if (pfad == '/api/v1/kammer/aufnehmen') {
        return json({
          'ergebnisse': [
            for (final id in ids)
              id.startsWith('fremd')
                  ? {'aufnahme': id, 'ausgang': 'unbekannt'}
                  : {'aufnahme': id, 'ausgang': 'kammer', 'kammer': 'k$id'},
          ],
        });
      }
      if (pfad == '/api/v1/kammer/verwerfen') {
        verworfen.add(ids);
        nurAbgelehnte.add((jsonDecode(r.body) as Map)['nurAbgelehnte']);
        eintraege.removeWhere((e) => ids.contains(e['id']));
        return json({'verworfen': ids.length});
      }
      return http.Response('', 404);
    });
    return Fotokammerdienst(
      Serververbindung(Uri.parse('http://server/'), 'x', client: client),
      abgleichen: () async => nachFreigabe++,
    );
  }

  setUp(() {
    Sichtungsmerker.zuruecksetzenFuerTests();
    addTearDown(Sichtungsmerker.zuruecksetzenFuerTests);
    eintraege = [
      for (var i = 1; i <= 5; i++) eintrag(i),
      eintrag(6, bild: false),
    ];
    anfragen = [];
    freigegeben = [];
    verworfen = [];
    nurAbgelehnte = [];
    nachFreigabe = 0;
    urteile = [];
    stufe = 4;
    ziele = [];
    erreichbar = true;
  });

  Future<void> zeige(WidgetTester tester, Fotokammerdienst? d) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: FotokammerScreen(dienst: d),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('ohne Server ein Hinweis statt der Kammer', (tester) async {
    await zeige(tester, null);
    expect(find.textContaining('Photo Vault Server'), findsOneWidget);
  });

  testWidgets('ohne erreichbaren Server ein Fehler mit „Neu laden“ '
      '(BEA-162)', (tester) async {
    // Kein veralteter Server: Der Fehler steht da, lesbar, und „Neu laden“
    // versucht es noch einmal.
    erreichbar = false;
    await zeige(tester, dienst());
    expect(find.text('Fotokammer: Server nicht erreichbar'), findsOneWidget);
    expect(find.textContaining('Aktualisiere ihn'), findsNothing);
    expect(find.textContaining('KeineVerbindung'), findsNothing);
    erreichbar = true;
    await tester.tap(find.text('Neu laden'));
    await tester.pumpAndSettle();
    expect(find.textContaining('6 Fotos · '), findsOneWidget);
  });

  testWidgets('zeigt die Kammer und fragt nur nach vorhandenen Bildern', (
    tester,
  ) async {
    await zeige(tester, dienst());
    expect(find.textContaining('6 Fotos · '), findsOneWidget);
    expect(find.byIcon(Icons.circle_outlined), findsNWidgets(6));
    // Der sechste Eintrag hat keine Vorschau – nach ihr wird nicht gefragt.
    final miniaturen = anfragen.where((a) => a.endsWith('/miniatur'));
    expect(miniaturen, hasLength(5));
    expect(miniaturen.any((a) => a.contains('000000000006')), isFalse);
  });

  testWidgets('alle auswählen und in Stapeln zu vier freigeben', (
    tester,
  ) async {
    await zeige(tester, dienst());
    await tester.tap(find.byTooltip('Alle auswählen'));
    await tester.pump();
    expect(find.text('6 ausgewählt'), findsOneWidget);
    await tester.tap(find.text('Freigeben'));
    await tester.pumpAndSettle();
    expect(freigegeben.map((s) => s.length), [4, 2]);
    expect(nachFreigabe, 1);
    expect(find.textContaining('6 Fotos in die Bibliothek'), findsOneWidget);
    expect(find.textContaining('Die Fotokammer ist leer'), findsOneWidget);
  });

  testWidgets('verwerfen erst nach Rückfrage, und nur die Auswahl', (
    tester,
  ) async {
    await zeige(tester, dienst());
    await tester.tap(find.byIcon(Icons.circle_outlined).at(1));
    await tester.pump();
    expect(find.text('1 ausgewählt'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Verwerfen'));
    await tester.pumpAndSettle();
    expect(find.text('1 Foto endgültig verwerfen?'), findsOneWidget);
    // Abbrechen lässt alles, wie es war.
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(verworfen, isEmpty);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Verwerfen'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Verwerfen'));
    await tester.pumpAndSettle();
    expect(verworfen, [
      ['00000000-0000-4000-8000-000000000002'],
    ]);
    expect(find.byIcon(Icons.circle_outlined), findsNWidgets(5));
  });

  testWidgets('Auswahl umkehren', (tester) async {
    await zeige(tester, dienst());
    await tester.tap(find.byIcon(Icons.circle_outlined).first);
    await tester.pump();
    await tester.tap(find.byTooltip('Auswahl umkehren'));
    await tester.pump();
    expect(find.text('5 ausgewählt'), findsOneWidget);
  });

  testWidgets('doppelt klicken öffnet das Foto, ohne die Auswahl zu ändern', (
    tester,
  ) async {
    await zeige(tester, dienst());
    final kachel = find.byIcon(Icons.circle_outlined).at(2);
    await tester.tap(kachel);
    await tester.tap(kachel);
    await tester.pumpAndSettle();
    expect(find.textContaining('IMG_143.CR3'), findsOneWidget);
    expect(find.text('3 / 6'), findsOneWidget);
    expect(anfragen.where((a) => a.endsWith('/vorschau')), hasLength(2));
    // Leertaste wählt aus, Pfeil blättert, Esc schliesst.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('4 / 6'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('1 ausgewählt'), findsOneWidget);
  });

  testWidgets('die volle Auflösung kommt erst beim Hineinzoomen (#342)', (
    tester,
  ) async {
    await zeige(tester, dienst());
    final kachel = find.byIcon(Icons.circle_outlined).at(2);
    await tester.tap(kachel);
    await tester.tap(kachel);
    await tester.pumpAndSettle();
    Iterable<String> vollbilder() =>
        anfragen.where((a) => a.endsWith('/vollbild'));
    expect(vollbilder(), isEmpty);

    final zoom = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!;
    zoom.value = Matrix4.identity()..scaleByDouble(3, 3, 1, 1);
    await tester.pumpAndSettle();
    expect(vollbilder(), hasLength(1));
    expect(vollbilder().single, contains('000000000003'));

    // Weiter hineinzoomen fragt nicht noch einmal.
    zoom.value = Matrix4.identity()..scaleByDouble(5, 5, 1, 1);
    await tester.pumpAndSettle();
    expect(vollbilder(), hasLength(1));

    // Das nächste Foto beginnt wieder unvergrössert.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(zoom.value.getMaxScaleOnAxis(), 1);
    expect(vollbilder(), hasLength(1));
  });

  group('Serien (#348)', () {
    Map<String, Object?> serienfoto(int i, int sek, double schaerfe) => {
      ...eintrag(i),
      'datum': '2026-11-07T08:00:${sek.toString().padLeft(2, '0')}.000Z',
      'schaerfe': schaerfe,
    };

    setUp(() {
      eintraege = [
        serienfoto(1, 0, 10),
        serienfoto(2, 1, 80),
        serienfoto(3, 2, 30),
        serienfoto(4, 40, 50),
      ];
    });

    Kammereintrag ke(Map<String, Object?> j) => Kammereintrag.aus(j);

    test('kurz nacheinander ist eine Serie, die Lücke trennt', () {
      final s = kammerserien(eintraege.map(ke).toList());
      expect(s, hasLength(1));
      expect(s.single.fotos, hasLength(3));
      expect(s.single.schaerfstes!.name, 'IMG_142.CR3');
    });

    test('eine andere Kamera bricht die Serie', () {
      eintraege[1] = {...eintraege[1], 'modell': 'Andere'};
      expect(kammerserien(eintraege.map(ke).toList()), isEmpty);
    });

    test('ohne Messung gibt es kein Schärfstes', () {
      final s = kammerserien([
        for (final e in eintraege) ke({...e}..remove('schaerfe')),
      ]);
      expect(s.single.schaerfstes, isNull);
    });

    test('die schärfsten in Aufnahmefolge', () {
      final s = kammerserien(eintraege.map(ke).toList()).single;
      expect(s.schaerfste(2).map((f) => f.name), [
        'IMG_142.CR3',
        'IMG_143.CR3',
      ]);
    });

    testWidgets('die Kachel zeigt die Serie und das Schärfste', (tester) async {
      await zeige(tester, dienst());
      expect(find.byIcon(Icons.burst_mode), findsNWidgets(3));
      expect(find.byIcon(Icons.center_focus_strong), findsOneWidget);
    });

    testWidgets('Vergleichen geht mit zwei bis vier, der Zoom ist einer', (
      tester,
    ) async {
      await zeige(tester, dienst());
      final knopf = find.byTooltip('Vergleichen (2 bis 4 auswählen)');
      IconButton b() => tester.widget<IconButton>(
        find.ancestor(of: knopf, matching: find.byType(IconButton)).first,
      );
      expect(b().onPressed, isNull);
      await tester.tap(find.byTooltip('Alle auswählen'));
      await tester.pump();
      expect(b().onPressed, isNotNull);
      await tester.tap(knopf);
      await tester.pumpAndSettle();
      expect(find.text('4 Fotos im Vergleich'), findsOneWidget);
      final viewer = tester
          .widgetList<InteractiveViewer>(find.byType(InteractiveViewer))
          .toList();
      expect(viewer, hasLength(4));
      expect(
        viewer.map((v) => v.transformationController).toSet(),
        hasLength(1),
      );
      // Beim Zoomen kommt die volle Auflösung für alle.
      viewer.first.transformationController!.value = Matrix4.identity()
        ..scaleByDouble(3, 3, 1, 1);
      await tester.pumpAndSettle();
      expect(anfragen.where((a) => a.endsWith('/vollbild')), hasLength(4));
    });

    testWidgets('ausdünnen lehnt alles ausser dem Schärfsten ab', (
      tester,
    ) async {
      eintraege[0] = {...eintraege[0], 'sterne': 3};
      await zeige(tester, dienst());
      await tester.tap(find.byTooltip('Serien ausdünnen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 Foto wird'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Serien ausdünnen'));
      await tester.pumpAndSettle();
      expect(urteile.single['abgelehnt'], isTrue);
      expect(urteile.single['ids'], [eintrag(3)['id']]);
    });

    testWidgets('V vergleicht die Serie des offenen Fotos', (tester) async {
      await zeige(tester, dienst());
      final kachel = find.byIcon(Icons.circle_outlined).first;
      await tester.tap(kachel);
      await tester.tap(kachel);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.pumpAndSettle();
      expect(find.text('3 Fotos im Vergleich'), findsOneWidget);
    });
  });

  group('Ziel beim Freigeben (#349)', () {
    Future<void> setzeZiel(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Ziel beim Freigeben'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), ' Spiel ');
      await tester.enterText(find.byType(TextField).at(1), 'Fussball, Halle,');
      await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
      await tester.pumpAndSettle();
    }

    testWidgets('geht mit jedem Stapel an den Server, danach ist es leer', (
      tester,
    ) async {
      await zeige(tester, dienst());
      await setzeZiel(tester);
      expect(
        find.textContaining('Ziel: Spiel, Fussball, Halle'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Alle auswählen'));
      await tester.pump();
      await tester.tap(find.text('Freigeben'));
      await tester.pumpAndSettle();
      expect(ziele, hasLength(2));
      expect(ziele.first, {
        'album': 'Spiel',
        'schlagwoerter': ['Fussball', 'Halle'],
      });
      expect(ziele.last, ziele.first);
      expect(find.textContaining('Ziel:'), findsNothing);
    });

    testWidgets('ohne Ziel geht auch keines mit', (tester) async {
      await zeige(tester, dienst());
      await tester.tap(find.byTooltip('Alle auswählen'));
      await tester.pump();
      await tester.tap(find.text('Freigeben'));
      await tester.pumpAndSettle();
      expect(ziele, everyElement(isNull));
    });

    testWidgets('leeren nimmt es zurück', (tester) async {
      await zeige(tester, dienst());
      await setzeZiel(tester);
      await tester.tap(find.byTooltip('Ziel beim Freigeben'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leeren'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ziel:'), findsNothing);
    });

    testWidgets('ein älterer Server: kein Knopf', (tester) async {
      stufe = 3;
      await zeige(tester, dienst());
      expect(find.byTooltip('Ziel beim Freigeben'), findsNothing);
    });
  });

  group('Sichten (#345)', () {
    Future<void> oeffne(WidgetTester tester) async {
      await zeige(tester, dienst());
      final kachel = find.byIcon(Icons.circle_outlined).first;
      await tester.tap(kachel);
      await tester.tap(kachel);
      await tester.pumpAndSettle();
    }

    const erste = '00000000-0000-4000-8000-000000000001';

    testWidgets('Zahl setzt Sterne, dieselbe noch einmal löscht sie', (
      tester,
    ) async {
      await oeffne(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.pumpAndSettle();
      expect(urteile.last, {
        'ids': [erste],
        'sterne': 3,
        'abgelehnt': false,
      });
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.pumpAndSettle();
      expect(urteile.last['sterne'], 0);
    });

    testWidgets('X lehnt ab und geht zum nächsten Foto', (tester) async {
      await oeffne(tester);
      expect(find.text('1 / 6'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
      await tester.pumpAndSettle();
      expect(urteile.single['abgelehnt'], isTrue);
      expect(urteile.single['sterne'], 0);
      expect(find.text('2 / 6'), findsOneWidget);
      // U nimmt es am abgelehnten Foto zurück.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyU);
      await tester.pumpAndSettle();
      expect(urteile.last['abgelehnt'], isFalse);
    });

    // Die Zeichen über den Ziffern kennt der Prüfstand nur als Tasten des
    // Browsers; die Ansicht sieht dasselbe KeyEvent.
    Future<void> umschalt(
      WidgetTester tester,
      LogicalKeyboardKey zeichen, [
      PhysicalKeyboardKey? lage,
    ]) async {
      await tester.sendKeyDownEvent(
        LogicalKeyboardKey.shiftLeft,
        platform: 'web',
      );
      await tester.sendKeyEvent(zeichen, physicalKey: lage, platform: 'web');
      await tester.sendKeyUpEvent(
        LogicalKeyboardKey.shiftLeft,
        platform: 'web',
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Umschalt + Ziffer setzt Sterne und geht weiter (#790)', (
      tester,
    ) async {
      await oeffne(tester);
      // Umschalt + 3 auf einer deutschen Tastatur meldet „§“.
      await umschalt(
        tester,
        const LogicalKeyboardKey(0xa7),
        PhysicalKeyboardKey.digit3,
      );
      expect(urteile.single, {
        'ids': [erste],
        'sterne': 3,
        'abgelehnt': false,
      });
      expect(find.text('2 / 6'), findsOneWidget);
      // Zurück und noch einmal: gesetzt, nicht weggenommen.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      await umschalt(
        tester,
        const LogicalKeyboardKey(0xa7),
        PhysicalKeyboardKey.digit3,
      );
      expect(urteile.last['sterne'], 3);
      expect(find.text('2 / 6'), findsOneWidget);
    });

    testWidgets('Umschalt + X lehnt ab und geht weiter, gehalten nur '
        'einmal (#790)', (tester) async {
      await oeffne(tester);
      await tester.sendKeyDownEvent(
        LogicalKeyboardKey.shiftLeft,
        platform: 'web',
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX, platform: 'web');
      for (var i = 0; i < 4; i++) {
        await tester.sendKeyRepeatEvent(
          LogicalKeyboardKey.keyX,
          platform: 'web',
        );
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX, platform: 'web');
      await tester.sendKeyUpEvent(
        LogicalKeyboardKey.shiftLeft,
        platform: 'web',
      );
      await tester.pumpAndSettle();
      expect(urteile.single['abgelehnt'], isTrue);
      expect(find.text('2 / 6'), findsOneWidget);
    });

    testWidgets('X ohne Umschalt gehalten lehnt nur ein Foto ab', (
      tester,
    ) async {
      await oeffne(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
      for (var i = 0; i < 4; i++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyX);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
      await tester.pumpAndSettle();
      expect(urteile, hasLength(1));
      expect(find.text('2 / 6'), findsOneWidget);
    });

    testWidgets('mit „Nach dem Bewerten weiter“ geht die Zahl allein weiter', (
      tester,
    ) async {
      await oeffne(tester);
      await tester.tap(
        find.byTooltip(
          'Nach dem Bewerten weiter: Ziffern gehen auch ohne Umschalt zum '
          'nächsten Foto',
        ),
      );
      await tester.pumpAndSettle();
      expect(Sichtungsmerker.weiter.value, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
      await tester.pumpAndSettle();
      expect(urteile.single['sterne'], 4);
      expect(find.text('2 / 6'), findsOneWidget);
    });

    testWidgets('ein älterer Server: die Tasten tun nichts', (tester) async {
      stufe = 2;
      await oeffne(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.pumpAndSettle();
      expect(urteile, isEmpty);
      expect(find.byTooltip('Ablehnen (X)'), findsNothing);
    });

    testWidgets('abschliessen verwirft Abgelehntes und gibt den Rest frei', (
      tester,
    ) async {
      eintraege[0] = {...eintraege[0], 'abgelehnt': true};
      eintraege[1] = {...eintraege[1], 'abgelehnt': true};
      final abgelehnte = [eintraege[0]['id'], eintraege[1]['id']];
      await zeige(tester, dienst());
      expect(find.byIcon(Icons.block), findsNWidgets(2));
      await tester.tap(find.text('Sichtung abschliessen'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('2 abgelehnte Fotos werden endgültig verworfen'),
        findsOneWidget,
      );
      expect(find.textContaining('4 Fotos kommen'), findsOneWidget);
      expect(freigegeben, isEmpty);
      // Der zweite liegt im Dialog, der erste in der Leiste dahinter.
      await tester.tap(
        find.widgetWithText(FilledButton, 'Sichtung abschliessen').last,
      );
      await tester.pumpAndSettle();
      expect(freigegeben.expand((s) => s), hasLength(4));
      expect(freigegeben.expand((s) => s), isNot(contains(abgelehnte.first)));
      expect(verworfen, [abgelehnte]);
      // Nur, was dann noch abgelehnt ist (#358, #382): Hebt ein anderes
      // Gerät eine Ablehnung währenddessen auf, bleibt das Foto.
      expect(nurAbgelehnte, [true]);
    });

    testWidgets('abschliessen gibt nur frei, was schon zu sehen war (#382)', (
      tester,
    ) async {
      eintraege[0] = {...eintraege[0], 'abgelehnt': true};
      await zeige(tester, dienst());
      // Unterdessen kommt vom Handy ein neues Foto in die Kammer.
      final neu = {...eintrag(7), 'id': '00000000-0000-4000-8000-000000000077'};
      eintraege.add(neu);
      await tester.tap(find.text('Sichtung abschliessen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('5 Fotos kommen'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Sichtung abschliessen').last,
      );
      await tester.pumpAndSettle();
      expect(freigegeben.expand((s) => s), hasLength(5));
      expect(freigegeben.expand((s) => s), isNot(contains(neu['id'])));
      expect(eintraege.map((e) => e['id']), [neu['id']]);
    });

    testWidgets('abschliessen fragt vorher den Server, was jetzt gilt', (
      tester,
    ) async {
      eintraege[0] = {...eintraege[0], 'abgelehnt': true};
      eintraege[1] = {...eintraege[1], 'abgelehnt': true};
      await zeige(tester, dienst());
      // Ein anderes Gerät nimmt eine Ablehnung zurück.
      eintraege[1] = {...eintraege[1], 'abgelehnt': false};
      await tester.tap(find.text('Sichtung abschliessen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 abgelehntes Foto wird'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Sichtung abschliessen').last,
      );
      await tester.pumpAndSettle();
      expect(verworfen.expand((s) => s), hasLength(1));
      expect(freigegeben.expand((s) => s), hasLength(5));
    });

    test('viele Abgelehnte gehen in Stapeln', () async {
      final d = dienst();
      await d.verwerfen([for (var i = 0; i < 450; i++) 'x$i']);
      expect(verworfen.map((s) => s.length), [200, 200, 50]);
    });

    test('kammerAbschluss: nur Gesehenes, auch beim Verwerfen (#382)', () {
      Kammereintrag e(String id, {bool abgelehnt = false}) =>
          Kammereintrag.aus({...eintrag(1), 'id': id, 'abgelehnt': abgelehnt});
      final r = kammerAbschluss(
        [
          e('a', abgelehnt: true),
          e('b'),
          // Kam erst nach dem letzten Blick – schon abgelehnt (Vermerk beim
          // Hochladen, anderes Gerät) oder nicht: beides bleibt.
          e('c', abgelehnt: true),
          e('d'),
        ],
        {'a', 'b'},
      );
      expect(r.weg, ['a']);
      expect(r.rest, ['b']);
    });

    test('vor dem Abschliessen kommen laufende Urteile an (#382)', () async {
      final unterwegs = Completer<void>();
      final client = MockClient((r) async {
        if (r.url.path == '/api/v1/kammer/sichten') await unterwegs.future;
        return http.Response(
          jsonEncode({'geaendert': 1}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final d = Fotokammerdienst(
        Serververbindung(Uri.parse('http://server/'), 'x', client: client),
        abgleichen: () async {},
      );
      unawaited(d.sichten(['x'], abgelehnt: true));
      var angekommen = false;
      final warten = d.urteileAngekommen().then((_) => angekommen = true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(angekommen, isFalse, reason: 'das Urteil ist noch unterwegs');
      unterwegs.complete();
      await warten;
      expect(angekommen, isTrue);
      // Ein gescheitertes Urteil hält nichts auf.
      final kaputt = Fotokammerdienst(
        Serververbindung(
          Uri.parse('http://server/'),
          'x',
          client: MockClient((_) async => http.Response('nein', 500)),
        ),
        abgleichen: () async {},
      );
      await expectLater(kaputt.sichten(['x'], sterne: 2), throwsA(anything));
      await kaputt.urteileAngekommen();
    });

    test('ein Urteil während des Holens: noch einmal geholt (#382)', () async {
      late Fotokammerdienst d;
      var geholt = 0;
      final client = MockClient((r) async {
        http.Response json(Object? o) => http.Response(
          jsonEncode(o),
          200,
          headers: {'content-type': 'application/json'},
        );
        if (r.url.path == '/api/v1/kammer') {
          geholt++;
          // Beim ersten Holen kommt hier noch eine Ablehnung dazu.
          if (geholt == 1) unawaited(d.sichten(['x'], abgelehnt: true));
          return json({'eintraege': <Object>[], 'anzahl': 0, 'bytes': 0});
        }
        return json({'geaendert': 1});
      });
      d = Fotokammerdienst(
        Serververbindung(Uri.parse('http://server/'), 'x', client: client),
        abgleichen: () async {},
      );
      await d.listeNachUrteilen();
      expect(geholt, 2);
    });

    testWidgets('ohne Abgelehnte gibt es den Knopf nicht', (tester) async {
      await zeige(tester, dienst());
      expect(find.text('Sichtung abschliessen'), findsNothing);
    });
  });

  test(
    'Fotos der Bibliothek hineinlegen: zählt, nennt den Rest (#337)',
    () async {
      final d = dienst();
      final r = await d.aufnehmen([
        for (var i = 0; i < 9; i++) 'a$i',
        'fremd1',
      ]);
      expect(r.neu, 9);
      expect(r.gescheitert, {'fremd1': 'unbekannt'});
      // In Stapeln zu acht, danach einmal abgleichen.
      expect(anfragen.where((a) => a.endsWith('/aufnehmen')), hasLength(2));
      expect(nachFreigabe, 1);
    },
  );
}
