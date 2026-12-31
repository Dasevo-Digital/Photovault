import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/videoband_screen.dart';
import 'package:photo_vault/services/videoband.dart';
import 'package:photo_vault/state/library_state.dart';

/// Der Arbeitsbereich für Videobänder (#762) mit einem fertig analysierten
/// Band: Szenenkarten, zusammenlegen, abwählen, teilen – in einem
/// schmalen Fenster mit grosser Schrift, ohne Überlauf.
void main() {
  Szenenplan plan() => Szenenplan(
    const Bandanalyse(
      pfad: '/Bänder/Urlaub 1994.mp4',
      dauer: 30,
      grenzen: [8, 19],
      quelle: Szenenquelle.bildinhalt,
      codec: 'mpeg2video',
      bildrate: 25,
    ),
  );

  Future<void> zeige(WidgetTester tester, Szenenplan p) async {
    tester.view.physicalSize = const Size(480, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.4)),
          child: child!,
        ),
        home: VideobandScreen(library: LibraryState(), plan: p),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Szenen zeigen, zusammenlegen und abwählen', (tester) async {
    final p = plan();
    await zeige(tester, p);
    expect(tester.takeException(), isNull);
    expect(find.text('Urlaub 1994.mp4'), findsOneWidget);
    expect(find.text('Szene 1'), findsOneWidget);
    expect(find.text('Szene 3'), findsOneWidget);
    expect(find.text('0:08 – 0:19 (0:11)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('3 Szenen anlegen'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ins Archiv, mit den Szenen in einem Album'), findsOne);
    await tester.scrollUntilVisible(
      find.text('Szene 1'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(
      find.byTooltip('Mit der nächsten Szene zusammenlegen').first,
    );
    await tester.pumpAndSettle();
    expect(p.szenen, hasLength(2));
    expect(find.text('Szene 3'), findsNothing);
    expect(find.text('0:00 – 0:19 (0:19)'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    expect(p.szenen.last.uebernehmen, isFalse);
    await tester.scrollUntilVisible(
      find.text('1 Szene anlegen'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('teilen über den Dialog', (tester) async {
    final p = plan();
    await zeige(tester, p);
    await tester.tap(find.text('Teilen …').first);
    // Das Standbild kommt hier nie, der Dialog wartet sichtbar darauf.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Szene teilen'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // In der Mitte der ersten Szene, auf ein Bild gerundet.
    await tester.tap(find.widgetWithText(FilledButton, 'Teilen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect([for (final s in p.szenen) s.start], [0, 4, 8, 19]);
    expect(find.text('Szene 4'), findsOneWidget);
  });

  testWidgets('ohne Band nur die Auswahl', (tester) async {
    tester.view.physicalSize = const Size(480, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: VideobandScreen(library: LibraryState()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Choose tape'), findsOneWidget);
    expect(find.text('No tape chosen yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
