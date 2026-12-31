import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/asset_viewer_screen.dart';
import 'package:photo_vault/screens/serienvergleich_screen.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';
import 'package:photo_vault/widgets/asset_thumbnail_tile.dart';
import 'package:provider/provider.dart';

/// #775: Im Variantenvergleich war die Kachel als Taste ausgezeichnet und
/// tat beim Antippen nichts. Zeitlupe und Original-Clip unterscheiden sich
/// erst, wenn man sie abspielt – ein Klick öffnet die Fassung jetzt im
/// Betrachter.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths pfade;
  late LibraryState bibliothek;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_variantenvergleich_');
    db = AppDatabase(NativeDatabase.memory());
    pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    bibliothek = LibraryState()
      ..db = db
      ..paths = pfade
      ..backupService = BackupService(db, pfade);
    for (final (i, id) in ['zeitlupe', 'clip'].indexed) {
      final vorschau = pfade.absolute('thumbnails/$id.jpg');
      vorschau.parent.createSync(recursive: true);
      vorschau.writeAsBytesSync(const [0xFF, 0xD8, 0xFF, 0xD9]);
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              // Nach dem Sichern heissen beide wie die Aufnahme.
              originalFileName: 'IMG_1234.JPG',
              relativePath: 'originals/$id.jpg',
              checksum: 'pruef-$id',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2026, 5, 1, 12, i),
              importedAt: DateTime(2026, 5, 2),
              thumbnailRelativePath: Value('thumbnails/$id.jpg'),
            ),
          );
    }
    await db.createStack('variante:v1', ['zeitlupe', 'clip'], 'zeitlupe');
  });

  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  testWidgets('ein Klick auf die Kachel öffnet die Fassung im Betrachter', (
    tester,
  ) async {
    final serie = (await tester.runAsync(
      () => db.assetsByIds(['zeitlupe', 'clip']),
    ))!;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: bibliothek,
        child: MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          theme: buildDarkTheme(),
          home: SerienvergleichScreen(
            library: bibliothek,
            serie: serie,
            varianten: true,
          ),
        ),
      ),
    );
    // Lang genug für die Datenbank und den Übergang der Seite.
    Future<void> warte() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await warte();
    expect(find.byType(AssetThumbnailTile), findsNWidgets(2));

    await tester.tap(find.byType(AssetThumbnailTile).last);
    await warte();
    final betrachter = tester.widget<AssetViewerScreen>(
      find.byType(AssetViewerScreen),
    );
    expect(betrachter.assets.map((a) => a.id), ['zeitlupe', 'clip']);
    expect(betrachter.initialIndex, 1);

    // Zurück zum Vergleich – mit Zeit für den Übergang und das Neuladen.
    Navigator.of(tester.element(find.byType(AssetViewerScreen))).pop();
    await warte();
    await warte();
    expect(find.byType(AssetViewerScreen), findsNothing);
    expect(find.byType(AssetThumbnailTile), findsNWidgets(2));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
