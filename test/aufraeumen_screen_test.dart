import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/aufraeumen_screen.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';

/// #723 am Rechner: Eine Liste per Taste durchsehen. Behalten und Archiv
/// gelten sofort, der Papierkorb erst nach der Rückfrage; Z nimmt zurück.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState library;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_aufraeumen_');
    db = AppDatabase(NativeDatabase.memory());
    library = LibraryState()
      ..db = db
      ..paths = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'lib')),
      );
  });

  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<AppTexte> zeige(WidgetTester tester, Widget seite) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      for (var i = 0; i < 4; i++) {
        await db
            .into(db.assets)
            .insert(
              AssetsCompanion.insert(
                id: 's$i',
                originalFileName: 'Screenshot_$i.png',
                relativePath: 'originals/Screenshot_$i.png',
                checksum: 'p-$i',
                type: 'IMAGE',
                fileCreatedAt: DateTime(2026, 6, 1, 12, i),
                importedAt: DateTime(2026, 6, 1),
                fileSizeBytes: Value(1024 * 1024 * (i + 1)),
              ),
            );
      }
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: seite,
      ),
    );
    await warte(tester);
    return lookupAppTexte(const Locale('de'));
  }

  Future<void> raeumeAb(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<AssetData> aufnahme(WidgetTester tester, String id) async =>
      (await tester.runAsync(() => db.assetById(id)))!;

  Future<void> taste(WidgetTester tester, LogicalKeyboardKey k) async {
    await tester.sendKeyEvent(k);
    await warte(tester);
  }

  testWidgets('die Übersicht zeigt, was jede Liste anbietet', (tester) async {
    final t = await zeige(tester, AufraeumenScreen(library: library));
    expect(find.text(t.aufrListeBildschirmfotos), findsOneWidget);
    expect(find.textContaining(t.aufrAnzahl(4, '10.0 MB')), findsOneWidget);
    expect(find.text('Juni 2026'), findsOneWidget);

    // Alles behalten: Beim nächsten Öffnen fehlt es.
    await tester.tap(find.text(t.aufrListeBildschirmfotos));
    await warte(tester);
    for (var i = 0; i < 4; i++) {
      await taste(tester, LogicalKeyboardKey.arrowRight);
    }
    expect(find.text(t.aufrBilanz(4, 0, 0)), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await warte(tester);
    expect(find.textContaining(t.aufrAnzahl(0, '0 KB')), findsWidgets);
    await raeumeAb(tester);
  });

  testWidgets('per Taste: Papierkorb erst nach Rückfrage, Z nimmt zurück', (
    tester,
  ) async {
    final t = await zeige(
      tester,
      AufraeumDurchsichtScreen(
        library: library,
        liste: Aufraeumliste.bildschirmfotos,
      ),
    );
    // Neueste zuerst: s3, s2, s1, s0.
    expect(find.text(t.aufrPosition(1, 4)), findsOneWidget);
    await taste(tester, LogicalKeyboardKey.arrowRight); // s3 behalten
    await taste(tester, LogicalKeyboardKey.arrowUp); // s2 ins Archiv
    await taste(tester, LogicalKeyboardKey.delete); // s1 vormerken
    await taste(tester, LogicalKeyboardKey.arrowLeft); // s0 vormerken
    expect((await aufnahme(tester, 's2')).isArchived, isTrue);
    expect((await aufnahme(tester, 's1')).isTrashed, isFalse);

    // Z holt s0 zurück, dann doch behalten.
    await taste(tester, LogicalKeyboardKey.keyZ);
    expect(find.text(t.aufrPosition(4, 4)), findsOneWidget);
    await taste(tester, LogicalKeyboardKey.keyB);

    expect(find.text(t.aufrFertigTitel), findsOneWidget);
    expect(find.text(t.aufrBilanz(2, 1, 1)), findsOneWidget);
    await tester.tap(find.text(t.aufrInDenPapierkorb));
    await warte(tester);
    expect(find.text(t.aufrPapierkorbFrage(1, '2.0 MB')), findsOneWidget);
    await tester.tap(
      find.widgetWithText(FilledButton, t.aufrInDenPapierkorb).last,
    );
    await warte(tester);

    expect((await aufnahme(tester, 's1')).isTrashed, isTrue);
    expect((await aufnahme(tester, 's0')).isTrashed, isFalse);
    expect(find.text(t.aufrGewonnen('2.0 MB')), findsOneWidget);
    final behalten = (await tester.runAsync(
      () => db.select(db.aufraeumBehalten).get(),
    ))!;
    expect(behalten.map((z) => z.assetId).toSet(), {'s3', 's0'});
    await raeumeAb(tester);
  });

  testWidgets('wer mit Vorgemerktem geht, wird gefragt und kann verwerfen', (
    tester,
  ) async {
    final t = await zeige(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AufraeumDurchsichtScreen(
                    library: library,
                    liste: Aufraeumliste.bildschirmfotos,
                  ),
                ),
              ),
              child: const Text('los'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('los'));
    await warte(tester);
    await taste(tester, LogicalKeyboardKey.delete);
    // Wie der Zurück-Knopf: fragt PopScope.
    tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await warte(tester);
    expect(find.text(t.aufrPapierkorbFrage(1, '4.0 MB')), findsOneWidget);
    await tester.tap(find.text(t.aufrVerwerfen));
    await warte(tester);
    expect(find.text('los'), findsOneWidget);
    expect((await aufnahme(tester, 's3')).isTrashed, isFalse);
    await raeumeAb(tester);
  });
}
