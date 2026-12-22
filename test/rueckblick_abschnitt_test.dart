import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/explore_screen.dart';
import 'package:photo_vault/state/library_state.dart';

/// **Der Rückblick in Entdecken blieb nach Mitternacht auf dem Starttag
/// (#648).**
///
/// Der Tag stand als `static final _heute = DateTime.now()` im Abschnitt –
/// einmal je Programmstart festgelegt. Auf einem Rechner, der tagelang
/// läuft, zeigte „Vor 3 Jahren" weiter die Bilder des Starttags, und
/// Monat und Jahr der Diashow kamen aus demselben veralteten Wert. Jetzt
/// wird der Tag bei jedem Laden bestimmt, und ein neuer Tag lädt neu, auch
/// ohne Änderung an der Bibliothek.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState library;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_rueckblick_');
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

  Future<void> aufnahme(String id, DateTime wann) => db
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
        ),
      );

  Widget rahmen(DateTime heute) => MaterialApp(
    localizationsDelegates: AppTexte.localizationsDelegates,
    supportedLocales: AppTexte.supportedLocales,
    locale: const Locale('de'),
    home: Scaffold(
      body: SingleChildScrollView(
        child: RueckblickAbschnitt(library: library, heute: heute),
      ),
    ),
  );

  Future<void> abbauen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets('nach Mitternacht zeigt der Abschnitt den neuen Tag', (
    tester,
  ) async {
    // Krumme Uhrzeiten: Volle Stunden gelten als erfunden.
    await aufnahme('vor-drei-jahren', DateTime(2023, 12, 21, 15, 17));
    await aufnahme('vor-fuenf-jahren', DateTime(2021, 12, 22, 9, 41));

    await tester.pumpWidget(rahmen(DateTime(2026, 12, 21, 23, 59)));
    await tester.pumpAndSettle();
    expect(find.text('Vor 3 Jahren'), findsOneWidget);
    expect(find.text('Vor 5 Jahren'), findsNothing);

    // Die Uhr springt über Mitternacht; an der Bibliothek ändert sich
    // nichts. Spätestens nach einer Minute prüft der Abschnitt den Tag.
    await tester.pumpWidget(rahmen(DateTime(2026, 12, 22, 0, 1)));
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('Vor 5 Jahren'), findsOneWidget);
    expect(find.text('Vor 3 Jahren'), findsNothing);

    await abbauen(tester);
  });

  testWidgets('der Monatsrückblick nennt den Monat des neuen Tages', (
    tester,
  ) async {
    // Am 30. November und am 1. Dezember hat der Tag selbst nichts; dann
    // tritt der Monat ein – und der muss der von heute sein, nicht der
    // vom Programmstart.
    await aufnahme('november', DateTime(2024, 11, 3, 10, 5));
    await aufnahme('dezember', DateTime(2023, 12, 9, 10, 5));

    await tester.pumpWidget(rahmen(DateTime(2026, 11, 30, 22)));
    await tester.pumpAndSettle();
    expect(find.text('Im November vor 2 Jahren'), findsOneWidget);

    await tester.pumpWidget(rahmen(DateTime(2026, 12, 1, 6)));
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('Im Dezember vor 3 Jahren'), findsOneWidget);
    expect(find.text('Im November vor 2 Jahren'), findsNothing);

    await abbauen(tester);
  });
}
