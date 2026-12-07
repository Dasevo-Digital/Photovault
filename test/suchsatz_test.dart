import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:kern/db/database.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/search_screen.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault/state/library_state.dart';

/// Der Satzleser (packages/kern/lib/services/suchsatz.dart, geprüft in
/// packages/kern/test/suchsatz_test.dart) in der Suche am Rechner: Wird er
/// überhaupt aufgerufen, und zeigt die Suche, was er verstanden hat?
void main() {
  group('Der Weg dorthin', () {
    // Die Rechnung allein zu pruefen sagt nichts darueber, ob sie jemals
    // aufgerufen wird - genau das war der Fehler in 1.9.6.
    late Directory wurzel;
    late AppDatabase db;
    late LibraryState library;

    setUp(() async {
      wurzel = Directory.systemTemp.createTempSync('pv_suchsatz_');
      db = AppDatabase(NativeDatabase.memory());
      library = LibraryState()
        ..db = db
        ..paths = await StoragePaths.forTesting(
          Directory(p.join(wurzel.path, 'lib')),
        );
      await db.createPerson(PeopleCompanion.insert(id: 'p-anna', name: 'Anna'));
      await db.insertAsset(
        AssetsCompanion.insert(
          id: 'a1',
          relativePath: 'originals/a1.jpg',
          originalFileName: 'a1.jpg',
          type: 'IMAGE',
          fileSizeBytes: const Value(10),
          checksum: 'a1',
          fileCreatedAt: DateTime(2019, 7, 4),
          importedAt: DateTime(2019, 7, 5),
          rating: const Value(5),
        ),
      );
    });

    tearDown(() async {
      await db.close();
      wurzel.deleteSync(recursive: true);
    });

    testWidgets('ein getippter Satz wird gedeutet und zeigt seine Marken', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: Scaffold(body: SearchScreen(library: library)),
        ),
      );
      // Kein pumpAndSettle: Der Bildschirm haengt an einem drift-Strom
      // (gespeicherte Suchen), und der kommt nie zur Ruhe - der Test bliebe
      // wortlos stehen statt durchzufallen. Feste Takte statt zu warten.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.enterText(
        find.byType(TextField).first,
        'Anna 2019 mit 5 Sternen',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Die Marken stehen unter dem Feld, benannt und mit ihrem Wert.
      expect(find.text('Bewertung: 5'), findsOneWidget);
      expect(find.text('Zeitraum: 2019'), findsOneWidget);
      expect(find.text('Personen: Anna'), findsOneWidget);
      expect(
        find.byTooltip('Deutung zurücknehmen und wörtlich suchen'),
        findsOneWidget,
      );

      // Den Strom abbauen, sonst bleibt sein Zeitgeber liegen und der Lauf
      // haengt am Ende (siehe kachelmitschnitt_ansicht_test.dart).
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    });
  });
}
