import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/initialisierungsfehler_screen.dart';

void main() {
  testWidgets('Startfehler zeigt Einzelheiten und lässt sich wiederholen', (
    tester,
  ) async {
    var versuche = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: InitialisierungsfehlerScreen(
          fehler: 'database is locked',
          erneutVersuchen: () async => versuche++,
        ),
      ),
    );
    final t = AppTexte.of(tester.element(find.byType(Scaffold)));

    expect(find.text(t.startFehlerTitel), findsOneWidget);
    expect(find.text('database is locked'), findsOneWidget);
    await tester.tap(find.text(t.startFehlerErneut));
    await tester.pump();

    expect(versuche, 1);
  });

  testWidgets('eine neuere Bibliothek bekommt ihre eigene Erklärung', (
    tester,
  ) async {
    const fehler = 'DriftRemoteException: pv_neuere_bibliothek: schema 96 > 95';
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: InitialisierungsfehlerScreen(
          fehler: fehler,
          erneutVersuchen: () async {},
        ),
      ),
    );
    final t = AppTexte.of(tester.element(find.byType(Scaffold)));

    expect(find.text(t.startFehlerNeuerTitel), findsOneWidget);
    expect(find.text(t.startFehlerNeuerText), findsOneWidget);
    expect(find.text(t.startFehlerTitel), findsNothing);
    expect(find.text(fehler), findsOneWidget);
  });

  testWidgets('ohne Kopie vor dem Umstufen: Erklärung, erneut oder bewusst '
      'ohne Kopie (#789)', (tester) async {
    const fehler =
        'pv_umstufung_ohne_kopie: schema 108 -> 109 (disk full): '
        'database or disk is full';
    var erneut = 0, ohne = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: InitialisierungsfehlerScreen(
          fehler: fehler,
          erneutVersuchen: () async => erneut++,
          ohneKopieUmstufen: () async => ohne++,
        ),
      ),
    );
    final t = AppTexte.of(tester.element(find.byType(Scaffold)));

    expect(find.text(t.startFehlerOhneKopieTitel), findsOneWidget);
    expect(find.text(t.startFehlerOhneKopieText), findsOneWidget);
    expect(find.text(fehler), findsOneWidget);
    await tester.tap(find.text(t.startFehlerOhneKopieFortfahren));
    await tester.pump();
    expect((erneut, ohne), (0, 1));
    await tester.tap(find.text(t.startFehlerErneut));
    await tester.pump();
    expect((erneut, ohne), (1, 1));
  });

  testWidgets('andere Startfehler bieten kein Umstufen ohne Kopie an', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: InitialisierungsfehlerScreen(
          fehler: 'database is locked',
          erneutVersuchen: () async {},
          ohneKopieUmstufen: () async {},
        ),
      ),
    );
    final t = AppTexte.of(tester.element(find.byType(Scaffold)));
    expect(find.text(t.startFehlerOhneKopieFortfahren), findsNothing);
  });

  testWidgets('nach einer abgebrochenen Umstufung lässt sich die Kopie von '
      'davor zurückholen (#789)', (tester) async {
    var neu = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: InitialisierungsfehlerScreen(
          fehler: 'SqliteException(1): duplicate column name: ritual',
          erneutVersuchen: () async {},
          abgebrocheneUmstufung: DateTime(2027, 1, 1, 9, 30),
          umstufungNeuBeginnen: () async => neu++,
        ),
      ),
    );
    final t = AppTexte.of(tester.element(find.byType(Scaffold)));

    expect(find.textContaining('09:30'), findsOneWidget);
    await tester.tap(find.text(t.startFehlerAbgebrochenAktion));
    await tester.pump();
    expect(neu, 1);
  });
}
