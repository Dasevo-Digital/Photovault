import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/automation_rules_screen.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';

/// #722 am Rechner: eine Regel „Herkunft: Bildschirmfoto/Messenger“, die
/// ins Archiv legt. Vor dem Speichern zeigt eine Vorschau, welche
/// vorhandenen Fotos passen; angewendet wird nur auf Wunsch.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState library;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_regelvorschau_');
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

  Future<void> aufnahme(String id, String name, {String? hersteller}) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: name,
          relativePath: 'originals/$name',
          checksum: 'p-$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2026, 6, 1),
          importedAt: DateTime(2026, 6, 1),
          cameraMake: Value(hersteller),
        ),
      );

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<AppTexte> regelAnlegen(WidgetTester tester) async {
    final t = lookupAppTexte(const Locale('de'));
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await aufnahme('kamera', 'IMG_0001.HEIC', hersteller: 'Apple');
      await aufnahme('bote', 'IMG-20241224-WA0003.jpg', hersteller: 'Apple');
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: AutomationRulesScreen(library: library),
      ),
    );
    await warte(tester);
    await tester.tap(find.byTooltip(t.regelNeu));
    await warte(tester);
    await tester.enterText(
      find.widgetWithText(TextField, t.regelNameFeld),
      'Empfangenes',
    );
    await tester.tap(find.text(t.regelAusloeserOrt).last);
    await warte(tester);
    await tester.tap(find.text(t.regelAusloeserHerkunft).last);
    await warte(tester);
    expect(find.text(t.regelHerkunftHinweis), findsOneWidget);
    await tester.tap(find.text(t.regelArchivieren));
    await warte(tester);
    await tester.tap(find.text(t.allgSpeichern));
    await warte(tester);
    expect(find.text(t.regelVorschauText(1, 'Empfangenes')), findsOneWidget);
    return t;
  }

  Future<void> raeumeAb(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets('„Nur für neue Fotos“ speichert, ohne Vorhandenes zu ändern', (
    tester,
  ) async {
    final t = await regelAnlegen(tester);
    await tester.tap(find.text(t.regelNurNeue));
    await warte(tester);

    final regeln = (await tester.runAsync(db.allAutomationRules))!;
    expect(regeln.single.triggerType, 'herkunft');
    expect(regeln.single.aiTagTerm, 'empfangen');
    expect(regeln.single.autoArchive, isTrue);
    final bote = (await tester.runAsync(() => db.assetById('bote')))!;
    expect(bote.isArchived, isFalse);
    // In der Liste steht die Aktion.
    expect(find.textContaining(t.regelArchivTeil), findsOneWidget);
    await raeumeAb(tester);
  });

  testWidgets('„Auch auf vorhandene anwenden“ archiviert nur Empfangenes', (
    tester,
  ) async {
    final t = await regelAnlegen(tester);
    await tester.tap(find.text(t.regelAuchVorhandene(1)));
    await warte(tester);

    final bote = (await tester.runAsync(() => db.assetById('bote')))!;
    final kamera = (await tester.runAsync(() => db.assetById('kamera')))!;
    expect(bote.isArchived, isTrue);
    expect(kamera.isArchived, isFalse);
    await raeumeAb(tester);
  });

  testWidgets('Abbrechen in der Vorschau speichert nichts', (tester) async {
    final t = await regelAnlegen(tester);
    await tester.tap(find.text(t.allgAbbrechen).last);
    await warte(tester);
    expect((await tester.runAsync(db.allAutomationRules))!, isEmpty);
    await raeumeAb(tester);
  });
}
