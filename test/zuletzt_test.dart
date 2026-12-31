import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/zuletzt.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/asset_viewer_screen.dart';
import 'package:photo_vault/screens/explore_screen.dart';
import 'package:photo_vault/screens/zuletzt_screen.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/services/zuletzt_verlauf.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';
import 'package:photo_vault/widgets/asset_thumbnail_tile.dart';
import 'package:provider/provider.dart';

/// #764 am Rechner: Das Vollbild merkt sich, was zwei Sekunden zu sehen
/// war; Entdecken und die Seite „Zuletzt“ zeigen es, ohne Gesperrtes, und
/// „Verlauf leeren“ leert es.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths pfade;
  late LibraryState bibliothek;
  late Zuletztablage ablage;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_zuletzt_rechner_');
    db = AppDatabase(NativeDatabase.memory());
    pfade = await StoragePaths.forTesting(Directory(p.join(wurzel.path, 'l')));
    bibliothek = LibraryState()
      ..db = db
      ..paths = pfade
      ..backupService = BackupService(db, pfade);
    for (final id in ['a', 'b', 'c', 'gesperrt']) {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'o/$id.jpg',
              checksum: 'c$id',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2026, 6, 1),
              importedAt: DateTime(2026, 6, 1),
              isLocked: Value(id == 'gesperrt'),
            ),
          );
    }
    ablage = Zuletztablage(File(p.join(wurzel.path, 'zuletzt.json')));
    await ablage.lade();
    Zuletztverlauf.nutzeFuerTests(ablage);
  });

  tearDown(() async {
    // Nicht auf das Schreiben warten: Es hängt an der Testuhr, die mit dem
    // Test endet.
    Zuletztverlauf.zuruecksetzenFuerTests();
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Widget app(Widget kind) => ChangeNotifierProvider.value(
    value: bibliothek,
    child: MaterialApp(
      locale: const Locale('de'),
      localizationsDelegates: AppTexte.localizationsDelegates,
      supportedLocales: AppTexte.supportedLocales,
      theme: buildDarkTheme(),
      home: kind,
    ),
  );

  /// Lässt Dateien, Datenbank und Uhr laufen.
  Future<void> warte(WidgetTester tester, {int runden = 6}) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Die Testuhr um [d] weiter, dann was an echten Abläufen wartet.
  Future<void> laufe(WidgetTester tester, Duration d) async {
    await tester.pump(d);
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  /// Blättert eins weiter, mit der Bewegung der Seite.
  Future<void> weiter(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  Future<List<AssetData>> fotos(List<String> ids) => db.assetsByIds(ids);

  List<String> kacheln() => [
    for (final e in find.byType(AssetThumbnailTile).evaluate())
      (e.widget as AssetThumbnailTile).asset.id,
  ];

  testWidgets('erst nach zwei Sekunden, nicht beim Durchblättern, nie '
      'gesperrt', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final alle = (await tester.runAsync(
      () => fotos(['a', 'b', 'c', 'gesperrt']),
    ))!;
    await tester.pumpWidget(
      app(
        AssetViewerScreen(
          assets: alle,
          initialIndex: 0,
          paths: pfade,
          db: db,
          library: bibliothek,
        ),
      ),
    );
    await laufe(tester, const Duration(milliseconds: 1500));
    expect(ablage.angesehen, isEmpty, reason: 'zu kurz');
    await laufe(tester, const Duration(milliseconds: 600));
    expect(ablage.angesehen.map((e) => e.id), ['a']);

    // b nur kurz, c lange.
    await weiter(tester);
    await laufe(tester, const Duration(milliseconds: 800));
    await weiter(tester);
    await laufe(tester, const Duration(milliseconds: 2100));
    expect(ablage.angesehen.map((e) => e.id), ['c', 'a']);

    // Das gesperrte zählt nicht, so lange es auch offen ist.
    await weiter(tester);
    await laufe(tester, const Duration(seconds: 3));
    expect(ablage.angesehen.map((e) => e.id), ['c', 'a']);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('die Seite zeigt den Verlauf in seiner Reihenfolge, ohne '
      'Gesperrtes, und „Verlauf leeren“ leert ihn', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await ablage.merkeAngesehen('a');
      await ablage.merkeAngesehen('gesperrt');
      await ablage.merkeAngesehen('c');
      await ablage.merkeAngesehen('b');
    });
    await tester.pumpWidget(app(ZuletztScreen(library: bibliothek)));
    await warte(tester);
    expect(kacheln(), ['b', 'c', 'a']);

    await tester.tap(find.text('Verlauf leeren'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, 'Verlauf leeren'));
    await tester.pump();
    await warte(tester, runden: 30);
    expect(ablage.angesehen, isEmpty);
    expect(kacheln(), isEmpty);
    expect(find.textContaining('Noch nichts angesehen.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('ausgeschaltet: nichts gemerkt, und der Streifen in Entdecken '
      'verschwindet', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => ablage.merkeAngesehen('a'));
    await tester.pumpWidget(
      app(Scaffold(body: ExploreScreen(library: bibliothek))),
    );
    await warte(tester);
    expect(find.text('Zuletzt angesehen'), findsOneWidget);
    // Ohne Bearbeitung und ohne Geteiltes stehen die anderen beiden nicht da.
    expect(find.text('Zuletzt bearbeitet'), findsNothing);
    expect(find.text('Zuletzt geteilt'), findsNothing);

    await tester.runAsync(() async {
      await ablage.setzeAn(false);
      await ablage.merkeAngesehen('b');
    });
    await warte(tester, runden: 30);
    expect(ablage.angesehen, isEmpty);
    expect(find.text('Zuletzt angesehen'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('bearbeitet steht in Entdecken, das zuletzt bearbeitete vorn', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      for (final (id, tag) in [('a', 1), ('c', 3), ('gesperrt', 5)]) {
        await db
            .into(db.developSettings)
            .insert(
              DevelopSettingsCompanion.insert(
                assetId: id,
                updatedAt: DateTime(2026, 12, tag),
              ),
            );
      }
    });
    await tester.pumpWidget(
      app(ZuletztScreen(library: bibliothek, art: Zuletztart.bearbeitet)),
    );
    await warte(tester);
    expect(kacheln(), ['c', 'a']);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });
}
