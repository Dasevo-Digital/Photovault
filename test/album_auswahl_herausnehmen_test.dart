import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/album_detail_screen.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';
import 'package:photo_vault/widgets/asset_thumbnail_tile.dart';

/// #536: Aus dem Album nehmen ging Foto für Foto – je Foto ein Befehl, eine
/// Schreibrunde, ein Neuaufbau des Albums und verbunden ein eigener Befehl
/// an den Server. Jetzt ist es ein Befehl mit allen Kennungen.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState bib;
  late List<Befehl<Object?>> befehle;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_album_raus_');
    db = AppDatabase(NativeDatabase.memory());
    final pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    bib = LibraryState()
      ..db = db
      ..paths = pfade
      ..backupService = BackupService(db, pfade);
    for (var i = 0; i < 4; i++) {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: 'a$i',
              originalFileName: 'a$i.jpg',
              relativePath: 'originals/a$i.jpg',
              checksum: 'c-a$i',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2026, 6, 14, 9 + i),
              importedAt: DateTime(2026),
            ),
          );
    }
    await db.fuehreAus(AlbumAnlegen('alb', 'Sommer', DateTime(2026)));
    await db.fuehreAus(const AlbumFuellen('alb', ['a0', 'a1', 'a2', 'a3']));
    befehle = [];
    db.befehlsbeobachter.add((befehl, _) => befehle.add(befehl));
  });

  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<void> warte(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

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
          albumId: 'alb',
          albumName: 'Sommer',
        ),
      ),
    );
    await warte(tester);
  }

  Future<void> raeumeAb(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<Set<String>> imAlbum(WidgetTester tester) async => {
    ...(await tester.runAsync(
      () => db.assetsInAlbumOnce('alb'),
    ))!.map((a) => a.id),
  };

  List<AusAlbumNehmen> herausgenommen() =>
      befehle.whereType<AusAlbumNehmen>().toList();

  testWidgets('Löschen der Auswahl: ein Befehl mit allen Kennungen', (
    tester,
  ) async {
    await zeige(tester);
    expect(find.byType(AssetThumbnailTile), findsNWidgets(4));
    for (final i in [0, 1, 2]) {
      await tester.longPress(find.byType(AssetThumbnailTile).at(i));
      await tester.pump();
    }
    await tester.tap(find.byTooltip('Löschen'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ),
    );
    await warte(tester);

    final raus = herausgenommen();
    expect(raus, hasLength(1), reason: 'nicht ein Befehl je Foto');
    expect(raus.single.ids, hasLength(3));
    // Der Rest bleibt, wie er war: Die drei liegen im Papierkorb, und im
    // Album steht nur noch das älteste (das Album zeigt das Neueste oben).
    expect(befehle.whereType<InDenPapierkorb>().single.ids, hasLength(3));
    expect(await imAlbum(tester), {'a0'});
    await raeumeAb(tester);
  });

  testWidgets('Abwählen im Fotowähler: ein Befehl für alle abgewählten', (
    tester,
  ) async {
    await zeige(tester);
    await tester.tap(find.byTooltip('Fotos hinzufügen'));
    await tester.pumpAndSettle();
    await warte(tester);
    // Im Wähler sind alle vier angehakt; zwei werden abgewählt.
    for (final i in [0, 1]) {
      await tester.tap(find.byType(AssetThumbnailTile).at(i));
      await tester.pump();
    }
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();
    await warte(tester);

    final raus = herausgenommen();
    expect(raus, hasLength(1), reason: 'nicht ein Befehl je Foto');
    expect(raus.single.ids, hasLength(2));
    expect(await imAlbum(tester), hasLength(2));
    await raeumeAb(tester);
  });

  test('auch eine Auswahl über die Grenze von SQLite hinaus', () async {
    // Mehr als 32.766 Kennungen nähme SQLite in einem `IN (…)` nicht; bis
    // #536 kam das nie vor, weil jedes Foto einzeln ging.
    await db.fuehreAus(
      AusAlbumNehmen('alb', [
        for (var i = 0; i < 40000; i++) 'fehlt$i',
        'a1',
        'a2',
      ]),
    );
    expect(
      {for (final a in await db.assetsInAlbumOnce('alb')) a.id},
      {'a0', 'a3'},
    );
  });
}
