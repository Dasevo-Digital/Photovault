import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/fotoritual.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/album_detail_screen.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';
import 'package:photo_vault/widgets/asset_thumbnail_tile.dart';

/// #725: Das Album eines Fotorituals zeigt am Rechner seine Fotos als
/// Reihe – vom ersten Termin an, mit dem Datum unter jedem Bild. Angelegt
/// wird das Ritual am Telefon.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState bib;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_ritualreihe_');
    db = AppDatabase(NativeDatabase.memory());
    final pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    bib = LibraryState()
      ..db = db
      ..paths = pfade
      ..backupService = BackupService(db, pfade);
    // Drei Sonntage, absichtlich nicht in der Reihenfolge angelegt.
    for (final (id, tag) in [('b', 13), ('a', 6), ('c', 20)]) {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: 'c-$id',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2026, 12, tag, 10, 5),
              importedAt: DateTime(2026, 12, tag, 11),
            ),
          );
    }
    await db.fuehreAus(AlbumAnlegen('fenster', 'Fenster', DateTime(2026)));
    await db.fuehreAus(const AlbumFuellen('fenster', ['a', 'b', 'c']));
  });

  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<void> zeige(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        theme: buildDarkTheme(),
        home: AlbumDetailScreen(
          library: bib,
          albumId: 'fenster',
          albumName: 'Fenster',
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> raeumeAb(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  List<String> reihenfolge(WidgetTester tester) => [
    for (final k in tester.widgetList<AssetThumbnailTile>(
      find.byType(AssetThumbnailTile),
    ))
      k.asset.id,
  ];

  testWidgets('ohne Ritual: das gewohnte Raster ohne Datum', (tester) async {
    await zeige(tester);
    expect(find.byType(AssetThumbnailTile), findsNWidgets(3));
    expect(find.textContaining('Fotoritual'), findsNothing);
    expect(find.textContaining('Dez. 2026'), findsNothing);
    await raeumeAb(tester);
  });

  testWidgets('mit Ritual: vom ersten Termin an, das Datum darunter', (
    tester,
  ) async {
    await db.fuehreAus(
      AlbumRitualSetzen(
        'fenster',
        Fotoritual.woechentlich([7], stunde: 10, minute: 0),
      ),
    );
    await zeige(tester);
    expect(reihenfolge(tester), ['a', 'b', 'c']);
    expect(find.text('Fotoritual: Sonntag um 10:00'), findsOneWidget);
    for (final tag in ['6. Dez. 2026', '13. Dez. 2026', '20. Dez. 2026']) {
      expect(find.textContaining(tag), findsOneWidget, reason: tag);
    }
    await raeumeAb(tester);
  });
}
