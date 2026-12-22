import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/asset_viewer_screen.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/services/bilddekodierung.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';
import 'package:provider/provider.dart';

/// Die Vollbildansicht lädt das nächste Foto in Blätterrichtung vor (#676).
///
/// Bis hierher begann das Dekodieren erst, wenn die Seite ins Bild rückte,
/// und bei jedem Weiterblättern stand das Foto einige hundert
/// Millisekunden lang leer.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths pfade;
  late LibraryState bibliothek;
  late List<AssetData> fotos;
  const ids = ['a', 'b', 'c', 'd'];

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_vorladen_');
    db = AppDatabase(NativeDatabase.memory());
    pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    bibliothek = LibraryState()
      ..db = db
      ..paths = pfade
      ..backupService = BackupService(db, pfade);
    for (final id in ids) {
      final bild = img.Image(width: 64, height: 48);
      img.fill(bild, color: img.ColorRgb8(40 * ids.indexOf(id), 90, 160));
      pfade.absolute('originals/$id.jpg')
        ..createSync(recursive: true)
        ..writeAsBytesSync(img.encodeJpg(bild));
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: 'pruef-$id',
              type: 'IMAGE',
              widthPx: const Value(64),
              heightPx: const Value(48),
              fileCreatedAt: DateTime(2026, 6, 14),
              importedAt: DateTime(2026),
            ),
          );
    }
    fotos = [for (final id in ids) (await db.assetById(id))!];
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  });

  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  /// Lässt Uhr, Dateizugriffe und Dekodieren laufen.
  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Wie die Seite das Foto im Bildspeicher findet: derselbe Anbieter für
  /// dieselbe Datei.
  ImageCacheStatus status(String id) {
    final anbieter = begrenztesBild(pfade.absolute('originals/$id.jpg'));
    late Object schluessel;
    anbieter.obtainKey(ImageConfiguration.empty).then((k) => schluessel = k);
    return PaintingBinding.instance.imageCache.statusForKey(schluessel);
  }

  Future<void> taste(WidgetTester tester, LogicalKeyboardKey t) async {
    await tester.sendKeyEvent(t);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await warte(tester);
  }

  testWidgets('lädt das nächste Foto in Blätterrichtung vor und verwirft es '
      'beim Umkehren', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: bibliothek,
        child: MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          theme: buildDarkTheme(),
          home: AssetViewerScreen(
            assets: fotos,
            initialIndex: 1,
            paths: pfade,
            db: db,
            library: bibliothek,
          ),
        ),
      ),
    );
    await warte(tester);

    // Geöffnet auf b: vorwärts steht c bereit, a nicht – nur eines.
    expect(status('b').keepAlive, isTrue, reason: 'das gezeigte');
    expect(status('c').keepAlive, isTrue, reason: 'das nächste');
    expect(status('a').tracked, isFalse, reason: 'nur in Blätterrichtung');

    // Weiter auf c: Es wird gezeigt und bleibt, d steht bereit.
    await taste(tester, LogicalKeyboardKey.arrowRight);
    expect(status('c').keepAlive, isTrue);
    expect(status('d').keepAlive, isTrue);

    // Umkehren auf b: d ist nicht mehr der Nachbar und wird verworfen,
    // dafür steht a bereit.
    await taste(tester, LogicalKeyboardKey.arrowLeft);
    expect(status('d').tracked, isFalse, reason: 'verworfen');
    expect(status('a').keepAlive, isTrue);
    expect(status('c').keepAlive, isTrue, reason: 'gezeigt, also behalten');

    await tester.pumpWidget(const SizedBox.shrink());
    await warte(tester);
    expect(status('a').live, isFalse, reason: 'beim Schliessen losgelassen');
  });

  testWidgets('ein Nachbar, dessen Datei fehlt, meldet nach dem Loslassen '
      'keinen Fehler', (tester) async {
    // Wird der Nachbar gelöscht, während er lädt, scheitert das Laden erst
    // nach dem Loslassen. Ohne `reportErrors: false` fand der Fehler dann
    // keinen Zuhörer mehr und landete als Fehler der App im Protokoll.
    final vorlader = Bildvorlader();
    final fehlt = FileImage(File(p.join(wurzel.path, 'fehlt.jpg')));
    await vorlader.lade(fehlt);
    vorlader.loslassen();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
