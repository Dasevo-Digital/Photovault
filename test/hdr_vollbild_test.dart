import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_view/photo_view.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/asset_viewer_screen.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/services/hdr_anzeige.dart';
import 'package:photo_vault/services/library_location.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';
import 'package:provider/provider.dart';

/// HDR-Fotos im Vollbild am Mac (#669): Die native Ansicht kommt über
/// das Foto, wenn der Schalter an ist, der Bildschirm HDR kann und das
/// Original eine Gain Map trägt – sonst bleibt alles wie bisher.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final probe = File(
    p.join(Directory.current.path, 'test', 'fixtures', 'gain_map', 'iso.jpg'),
  );
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths pfade;
  late LibraryState bibliothek;
  late List<Map<Object?, Object?>> erstellt;
  var bildschirmKann = true;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_hdr_vollbild_');
    LibraryLocation.nutzeFuerTests(anker: wurzel);
    HdrAnzeige.zuruecksetzen();
    HdrAnzeige.moeglichFuerTests = true;
    bildschirmKann = true;
    erstellt = [];
    db = AppDatabase(NativeDatabase.memory());
    pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    bibliothek = LibraryState()
      ..db = db
      ..paths = pfade
      ..backupService = BackupService(db, pfade);
    final original = pfade.absolute('originals/hell.jpg');
    original.parent.createSync(recursive: true);
    probe.copySync(original.path);
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'hell',
            originalFileName: 'hell.jpg',
            relativePath: 'originals/hell.jpg',
            checksum: 'pruef-hell',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2026),
            importedAt: DateTime(2026),
            widthPx: const Value(64),
            heightPx: const Value(48),
            hatGainMap: const Value(true),
          ),
        );
    final bote =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(
      const MethodChannel('photo_vault/hdr'),
      (aufruf) async => aufruf.method == 'kannHdr' ? bildschirmKann : null,
    );
    bote.setMockMethodCallHandler(SystemChannels.platform_views, (
      aufruf,
    ) async {
      if (aufruf.method == 'create') {
        final args = aufruf.arguments as Map<Object?, Object?>;
        final params = args['params'] as Uint8List?;
        erstellt.add({
          'viewType': args['viewType'],
          if (params != null)
            'params': const StandardMessageCodec().decodeMessage(
              ByteData.sublistView(params),
            ),
        });
      }
      return null;
    });
  });

  tearDown(() async {
    final bote =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(const MethodChannel('photo_vault/hdr'), null);
    bote.setMockMethodCallHandler(SystemChannels.platform_views, null);
    HdrAnzeige.moeglichFuerTests = null;
    HdrAnzeige.zuruecksetzen();
    LibraryLocation.zuruecksetzenFuerTests();
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<void> oeffne(WidgetTester tester) async {
    final foto = (await tester.runAsync(() => db.assetById('hell')))!;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: bibliothek,
        child: MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          theme: buildDarkTheme(),
          home: AssetViewerScreen(
            assets: [foto],
            initialIndex: 0,
            paths: pfade,
            db: db,
            library: bibliothek,
          ),
        ),
      ),
    );
    // Schalter, Bildschirm und Original sind drei Schritte über echte
    // Dateien und Kanäle; jeder braucht eine Runde.
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> schliesse(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('mit Schalter und HDR-Bildschirm liegt das Original darüber', (
    tester,
  ) async {
    await tester.runAsync(() => HdrAnzeige.setze(true));
    await oeffne(tester);
    expect(erstellt, hasLength(1));
    expect(erstellt.single['viewType'], HdrAnzeige.ansicht);
    expect(erstellt.single['params'], {
      'pfad': pfade.absolute('originals/hell.jpg').path,
    });
    expect(find.byType(AppKitView), findsOneWidget);

    // Vergrössert zeigt Flutter allein, scharf bis in die Pixel.
    final foto = find.byType(PhotoView);
    await tester.tap(foto);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(foto);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.byType(AppKitView), findsNothing);
    expect(tester.takeException(), isNull);
    await schliesse(tester);
  });

  testWidgets('ohne Eintrag gilt die Vorgabe an', (tester) async {
    await oeffne(tester);
    expect(erstellt, hasLength(1));
    await schliesse(tester);
  });

  testWidgets('ohne Schalter bleibt es beim Bild von Flutter', (tester) async {
    await tester.runAsync(() => HdrAnzeige.setze(false));
    await oeffne(tester);
    expect(erstellt, isEmpty);
    await schliesse(tester);
  });

  testWidgets('auf einem SDR-Bildschirm ebenso', (tester) async {
    bildschirmKann = false;
    await tester.runAsync(() => HdrAnzeige.setze(true));
    await oeffne(tester);
    expect(erstellt, isEmpty);
    await schliesse(tester);
  });

  testWidgets('ein entwickeltes Foto zeigt die Entwicklung, ohne HDR', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await HdrAnzeige.setze(true);
      final entwickelt = pfade.developedRelativePath('hell');
      pfade.absolute(entwickelt)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(probe.readAsBytesSync());
      await (db.update(db.assets)..where((t) => t.id.equals('hell'))).write(
        AssetsCompanion(developedRelativePath: Value(entwickelt)),
      );
    });
    await oeffne(tester);
    expect(erstellt, isEmpty);
    await schliesse(tester);
  });

  test('der Schalter gilt für dieses Gerät und bleibt gemerkt', () async {
    await HdrAnzeige.lies();
    expect(HdrAnzeige.an.value, isTrue, reason: 'Vorgabe an');
    await HdrAnzeige.setze(false);
    HdrAnzeige.zuruecksetzen();
    await HdrAnzeige.lies();
    expect(HdrAnzeige.an.value, isFalse);
    await HdrAnzeige.setze(true);
    HdrAnzeige.zuruecksetzen();
    await HdrAnzeige.lies();
    expect(HdrAnzeige.an.value, isTrue);
  });
}
