import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:kern/db/database.dart';
import 'package:kern/services/jahresende.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/jahresrueckblick_screen.dart';
import 'package:photo_vault/screens/timeline_screen.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/widgets/jahresende_karte.dart';

/// Die Karte „Dein Jahr“ oben auf der Zeitleiste (#684): Sie steht vom
/// 20.12. bis zum 31.01. da, bleibt weggeklickt weg und führt in den
/// Rückblick. Die Regeln für Zeitraum und Merker prüft jahresende_test.dart.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState library;
  late JahresendeMerker merker;

  setUpAll(() async => initializeDateFormatting());

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_jahresende_');
    db = AppDatabase(NativeDatabase.memory());
    library = LibraryState()
      ..db = db
      ..paths = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'lib')),
      );
    merker = JahresendeMerker(
      File(p.join(wurzel.path, 'daten', JahresendeMerker.dateiname)),
    );
  });

  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<void> aufnahme(String id, DateTime wann, {String? land}) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: 'IMAGE',
          fileCreatedAt: wann,
          importedAt: wann,
          locationCountry: Value(land),
        ),
      );

  Widget rahmen(DateTime heute) => MaterialApp(
    localizationsDelegates: AppTexte.localizationsDelegates,
    supportedLocales: AppTexte.supportedLocales,
    locale: const Locale('de'),
    home: Scaffold(
      body: Column(
        children: [
          JahresendeKarte(library: library, jetzt: () => heute, merker: merker),
        ],
      ),
    ),
  );

  /// Der Merker liest und schreibt echte Dateien – die brauchen echte
  /// Zeit, und jeder Schritt darin eine Runde.
  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> abbauen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<void> jahrMitFotos() async {
    await aufnahme('maerz', DateTime(2026, 3, 4, 10, 5), land: 'Italy');
    await aufnahme('juli', DateTime(2026, 7, 8, 11, 7), land: 'Germany');
    await aufnahme('juli2', DateTime(2026, 7, 9, 12, 9), land: 'Germany');
  }

  final karte = find.byKey(const ValueKey('jahresendeKarte'));

  for (final (tag, sichtbar) in [
    (DateTime(2026, 12, 19, 23, 59), false),
    (DateTime(2026, 12, 20, 0, 1), true),
    (DateTime(2027, 1, 31, 23, 59), true),
    (DateTime(2027, 2, 1, 0, 1), false),
  ]) {
    testWidgets('am ${tag.day}.${tag.month}.${tag.year} '
        '${sichtbar ? 'da' : 'nicht da'}', (tester) async {
      await jahrMitFotos();
      await tester.pumpWidget(rahmen(tag));
      await warte(tester);
      expect(karte, sichtbar ? findsOneWidget : findsNothing);
      if (sichtbar) {
        expect(find.text('Dein Jahr 2026'), findsOneWidget);
        expect(find.text('3 Fotos · 3 Tage · 2 Länder'), findsOneWidget);
        expect(find.byTooltip('Für 2026 ausblenden'), findsOneWidget);
      }
      await abbauen(tester);
    });
  }

  testWidgets('ein leeres Jahr hat keine Karte', (tester) async {
    await aufnahme('alt', DateTime(2025, 5, 5, 10, 5));
    await tester.pumpWidget(rahmen(DateTime(2026, 12, 22)));
    await warte(tester);
    expect(karte, findsNothing);
    await abbauen(tester);
  });

  testWidgets('weggeklickt bleibt sie weg, auch nach einem Neustart', (
    tester,
  ) async {
    await jahrMitFotos();
    await tester.pumpWidget(rahmen(DateTime(2026, 12, 22)));
    await warte(tester);
    expect(karte, findsOneWidget);

    await tester.tap(find.byTooltip('Für 2026 ausblenden'));
    await tester.pump();
    expect(karte, findsNothing);
    // Bis die Datei geschrieben ist.
    for (var i = 0; i < 50; i++) {
      if ((await tester.runAsync(merker.weggeklickt))!.isNotEmpty) break;
      await warte(tester);
    }
    expect(await tester.runAsync(merker.weggeklickt), {2026});

    // Ein neuer Start liest die Datei.
    await abbauen(tester);
    await tester.pumpWidget(rahmen(DateTime(2027, 1, 5)));
    await warte(tester);
    expect(karte, findsNothing);
    await abbauen(tester);
  });

  testWidgets('am 20.12. erscheint sie ohne Neustart', (tester) async {
    await jahrMitFotos();
    await tester.pumpWidget(rahmen(DateTime(2026, 12, 19, 23, 59)));
    await warte(tester);
    expect(karte, findsNothing);

    // Die Uhr springt über Mitternacht; die Bibliothek bleibt, wie sie
    // ist. Spätestens nach einer Minute prüft die Karte den Tag.
    await tester.pumpWidget(rahmen(DateTime(2026, 12, 20, 0, 1)));
    await tester.pump(const Duration(minutes: 1));
    await warte(tester);
    expect(karte, findsOneWidget);
    await abbauen(tester);
  });

  testWidgets('„Ansehen“ öffnet den Rückblick des Jahres', (tester) async {
    await jahrMitFotos();
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(rahmen(DateTime(2027, 1, 10)));
    await warte(tester);
    await tester.tap(find.text('Ansehen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      tester
          .widget<JahresrueckblickScreen>(find.byType(JahresrueckblickScreen))
          .jahr,
      2026,
    );
    await abbauen(tester);
  });

  testWidgets('die Zeitleiste trägt die Karte obenauf', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        locale: const Locale('de'),
        home: Scaffold(body: TimelineScreen(library: library)),
      ),
    );
    await tester.pump();
    expect(find.byType(JahresendeKarte), findsOneWidget);
    await abbauen(tester);
  });
}
