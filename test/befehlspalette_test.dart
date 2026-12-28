import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:kern/db/database.dart';
import 'package:kern/services/model_download_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/home_shell.dart';
import 'package:photo_vault/screens/album_detail_screen.dart';
import 'package:photo_vault/screens/person_detail_screen.dart';
import 'package:photo_vault/screens/reise_detail_screen.dart';
import 'package:photo_vault/screens/search_screen.dart';
import 'package:photo_vault/state/library_state.dart';

/// Die globale Suche hinter ⌘K (#728): Personen, Alben, Orte, Reisen und
/// Schlagwörter, Präfixe, Enter öffnet, zuletzt die Satzsuche.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState library;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_kuerzel_');
    // Die Einstellungen fragen beim Aufbau nach Ordnern und der Fassung.
    const ablage = MethodChannel('plugins.flutter.io/path_provider');
    const paket = MethodChannel('dev.fluttercommunity.plus/package_info');
    final bote =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(ablage, (_) async => wurzel.path);
    bote.setMockMethodCallHandler(
      paket,
      (_) async => <String, String>{
        'appName': 'Photo Vault',
        'packageName': 'de.dasevo.photovault',
        'version': '3.7.0',
        'buildNumber': '1',
      },
    );
    addTearDown(() {
      bote.setMockMethodCallHandler(ablage, null);
      bote.setMockMethodCallHandler(paket, null);
    });
    db = AppDatabase(NativeDatabase.memory());
    await db
        .into(db.people)
        .insert(PeopleCompanion.insert(id: 'p1', name: 'Anna'));
    await db
        .into(db.people)
        .insert(PeopleCompanion.insert(id: 'p2', name: 'Oma Anni'));
    await db
        .into(db.albums)
        .insert(
          AlbumsCompanion.insert(
            id: 'a1',
            name: 'Urlaub Italien',
            createdAt: DateTime(2024),
          ),
        );
    await db
        .into(db.reisen)
        .insert(
          ReisenCompanion.insert(
            id: 'r1',
            name: 'Italien 2019',
            von: DateTime(2019, 7, 1),
            bis: DateTime(2019, 7, 14),
            angelegtAm: DateTime(2019, 7, 20),
          ),
        );
    await db
        .into(db.tags)
        .insert(TagsCompanion.insert(id: 't1', name: 'Urlaub'));
    library = LibraryState()
      ..db = db
      ..paths = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'lib')),
      )
      ..modelDownloadService = ModelDownloadService(
        (Directory(
          p.join(wurzel.path, 'models'),
        )..createSync(recursive: true)).path,
      );
  });

  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  /// Abgezählte Bilder statt eines Ausschwingens – siehe
  /// menueleiste_test.dart: Die Zeitleiste dreht einen Ladekreis.
  Future<void> ruhe(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  }

  Future<void> huelle(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: HomeShell(library: library),
      ),
    );
    await tester.pump();
  }

  Future<void> abbauen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<void> befehl(WidgetTester tester, LogicalKeyboardKey taste) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(taste);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await ruhe(tester);
  }

  Future<void> palette(WidgetTester tester, String eingabe) async {
    await befehl(tester, LogicalKeyboardKey.keyK);
    expect(find.byType(TextField), findsWidgets);
    await tester.enterText(find.byType(TextField).last, eingabe);
    await ruhe(tester);
  }

  Future<void> enter(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await ruhe(tester);
  }

  testWidgets('„@an“ zeigt nur Personen, Enter öffnet die erste', (
    tester,
  ) async {
    await huelle(tester);
    await palette(tester, '@an');
    expect(find.text('Personen'), findsWidgets);
    expect(find.text('Anna'), findsOneWidget);
    expect(find.text('Oma Anni'), findsOneWidget);
    expect(find.text('Urlaub Italien'), findsNothing);
    await enter(tester);
    expect(find.text('Oma Anni'), findsNothing);
    final seite = tester.widget<PersonDetailScreen>(
      find.byType(PersonDetailScreen),
    );
    expect(seite.person.name, 'Anna');
    await abbauen(tester);
  });

  testWidgets('ohne Präfix nach Art gruppiert, zuletzt die Satzsuche', (
    tester,
  ) async {
    await huelle(tester);
    await palette(tester, 'ital');
    for (final text in [
      'Alben',
      'Urlaub Italien',
      'Reisen',
      'Italien 2019',
      '„ital“ als Satz suchen',
    ]) {
      expect(find.text(text), findsWidgets, reason: text);
    }
    final album = tester.getTopLeft(find.text('Urlaub Italien')).dy;
    final reise = tester.getTopLeft(find.text('Italien 2019')).dy;
    final satz = tester.getTopLeft(find.text('„ital“ als Satz suchen')).dy;
    expect(album, lessThan(reise));
    expect(reise, lessThan(satz));
    await tester.tap(find.text('Italien 2019'));
    await ruhe(tester);
    expect(find.byType(ReiseDetailScreen), findsOneWidget);
    await abbauen(tester);
  });

  testWidgets('„/“ für Alben, „#“ für Schlagwörter, die Satzsuche sucht', (
    tester,
  ) async {
    await huelle(tester);
    await palette(tester, '/url');
    expect(find.text('Urlaub Italien'), findsOneWidget);
    expect(find.text('Urlaub'), findsNothing);
    await enter(tester);
    expect(find.byType(AlbumDetailScreen), findsOneWidget);
    await abbauen(tester);

    await huelle(tester);
    await palette(tester, '#url');
    expect(find.text('Schlagwörter'), findsOneWidget);
    await enter(tester);
    final suche = tester.widget<SearchScreen>(find.byType(SearchScreen).last);
    expect(suche.startFilter?.tagIds, ['t1']);
    await abbauen(tester);

    await huelle(tester);
    await palette(tester, 'Hund im Schnee');
    expect(find.text('„Hund im Schnee“ als Satz suchen'), findsOneWidget);
    await enter(tester);
    final satz = tester.widget<SearchScreen>(find.byType(SearchScreen).last);
    expect(satz.startSatz, 'Hund im Schnee');
    await abbauen(tester);
  });
}
