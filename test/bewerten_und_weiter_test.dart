import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/l10n/app_localizations_de.dart';
import 'package:photo_vault/screens/asset_viewer_screen.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/services/rasterauswahl.dart';
import 'package:photo_vault/services/sichtungsmerker.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';
import 'package:provider/provider.dart';

/// Sichten: Umschalt + Ziffer bewertet und geht gleich zum nächsten Foto
/// (#790), der Schalter „Nach dem Bewerten weiter“ tut es ohne Umschalt.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths pfade;
  late LibraryState bibliothek;
  late List<AssetData> fotos;
  const ids = ['a', 'b', 'c', 'd', 'e'];

  setUp(() async {
    Sichtungsmerker.zuruecksetzenFuerTests();
    wurzel = Directory.systemTemp.createTempSync('pv_bewerten_weiter_');
    db = AppDatabase(NativeDatabase.memory());
    pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    bibliothek = LibraryState()
      ..db = db
      ..paths = pfade
      ..backupService = BackupService(db, pfade);
    for (final id in ids) {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: 'pruef-$id',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2026, 6, 14),
              importedAt: DateTime(2026),
            ),
          );
    }
    fotos = [for (final id in ids) (await db.assetById(id))!];
  });

  tearDown(() async {
    Sichtungsmerker.zuruecksetzenFuerTests();
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<void> zeige(WidgetTester tester, {int start = 0}) async {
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
            initialIndex: start,
            paths: pfade,
            db: db,
            library: bibliothek,
            cullingMode: true,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    // Das Blättern dauert 220 ms.
    await tester.pump(const Duration(milliseconds: 300));
  }

  int seite(WidgetTester tester) =>
      tester.widget<PageView>(find.byType(PageView)).controller!.page!.round();

  Future<AssetData> aufnahme(WidgetTester tester, String id) async =>
      (await tester.runAsync(() => db.assetById(id)))!;

  /// Umschalt + [ziffer] – mit dem Zeichen, das eine deutsche Tastatur
  /// dabei meldet, nicht mit der Ziffer.
  Future<void> umschaltZiffer(
    WidgetTester tester,
    PhysicalKeyboardKey ziffer,
    LogicalKeyboardKey zeichen,
  ) async {
    await tester.sendKeyDownEvent(
      LogicalKeyboardKey.shiftLeft,
      platform: _plattform,
    );
    await tester.sendKeyDownEvent(
      zeichen,
      physicalKey: ziffer,
      platform: _plattform,
    );
    await tester.sendKeyUpEvent(
      zeichen,
      physicalKey: ziffer,
      platform: _plattform,
    );
    await tester.sendKeyUpEvent(
      LogicalKeyboardKey.shiftLeft,
      platform: _plattform,
    );
  }

  // Umschalt + 3 auf einer deutschen Tastatur: „§“.
  const paragraf = LogicalKeyboardKey(0xa7);

  testWidgets('Umschalt + 3 bewertet Foto 1 und zeigt Foto 2; am Ende '
      'bleibt es stehen', (tester) async {
    await zeige(tester);
    await umschaltZiffer(tester, PhysicalKeyboardKey.digit3, paragraf);
    await warte(tester);
    expect((await aufnahme(tester, 'a')).rating, 3);
    expect(seite(tester), 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await zeige(tester, start: 4);
    await umschaltZiffer(
      tester,
      PhysicalKeyboardKey.digit2,
      LogicalKeyboardKey.quote,
    );
    await warte(tester);
    expect((await aufnahme(tester, 'e')).rating, 2);
    expect(seite(tester), 4, reason: 'das letzte Foto bleibt stehen');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('ohne Umschalt wie bisher: bewerten, stehen bleiben', (
    tester,
  ) async {
    await zeige(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
    await warte(tester);
    expect((await aufnahme(tester, 'a')).rating, 4);
    expect(seite(tester), 0);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Umschalt + 6 setzt die Farbmarke und geht weiter, auch wenn '
      'sie schon gesetzt war', (tester) async {
    await db.fuehreAus(const FarbmarkeSetzen(['a'], 'red'));
    fotos[0] = (await db.assetById('a'))!;
    await zeige(tester);
    await umschaltZiffer(
      tester,
      PhysicalKeyboardKey.digit6,
      LogicalKeyboardKey.ampersand,
    );
    await warte(tester);
    expect((await aufnahme(tester, 'a')).colorLabel, 'red');
    expect(seite(tester), 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('der Schalter „Nach dem Bewerten weiter“: 4 bewertet und geht '
      'weiter', (tester) async {
    await zeige(tester);
    final de = AppTexteDe();
    await tester.tap(find.byTooltip(de.sichtungWeiterNachBewertung));
    await tester.pump();
    expect(Sichtungsmerker.weiter.value, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
    await warte(tester);
    expect((await aufnahme(tester, 'a')).rating, 4);
    expect(seite(tester), 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('gehalten springt es nicht durch die ganze Liste', (
    tester,
  ) async {
    await zeige(tester);
    await tester.sendKeyDownEvent(
      LogicalKeyboardKey.shiftLeft,
      platform: _plattform,
    );
    await tester.sendKeyDownEvent(
      LogicalKeyboardKey.exclamation,
      physicalKey: PhysicalKeyboardKey.digit1,
      platform: _plattform,
    );
    await warte(tester);
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyRepeatEvent(
        LogicalKeyboardKey.exclamation,
        physicalKey: PhysicalKeyboardKey.digit1,
        platform: _plattform,
      );
      await warte(tester);
    }
    await tester.sendKeyUpEvent(
      LogicalKeyboardKey.exclamation,
      physicalKey: PhysicalKeyboardKey.digit1,
      platform: _plattform,
    );
    await tester.sendKeyUpEvent(
      LogicalKeyboardKey.shiftLeft,
      platform: _plattform,
    );
    await warte(tester);

    expect(seite(tester), 1);
    expect((await aufnahme(tester, 'a')).rating, 1);
    expect((await aufnahme(tester, 'b')).rating, 0);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  group('zifferntaste', () {
    KeyDownEvent druck(LogicalKeyboardKey l, PhysicalKeyboardKey ph) =>
        KeyDownEvent(physicalKey: ph, logicalKey: l, timeStamp: Duration.zero);

    test('mit Umschalt nach der Lage, gleich welches Zeichen', () {
      for (final (zeichen, lage, ziffer) in [
        (LogicalKeyboardKey.exclamation, PhysicalKeyboardKey.digit1, 1),
        (paragraf, PhysicalKeyboardKey.digit3, 3),
        (LogicalKeyboardKey.percent, PhysicalKeyboardKey.digit5, 5),
        (LogicalKeyboardKey.end, PhysicalKeyboardKey.numpad1, 1),
      ]) {
        final t = zifferntaste(druck(zeichen, lage), umschalt: true);
        expect(bewertungFuerZiffer(t), ziffer, reason: '$zeichen');
      }
      expect(
        farbmarkeFuerZiffer(
          zifferntaste(
            druck(LogicalKeyboardKey.ampersand, PhysicalKeyboardKey.digit6),
            umschalt: true,
          ),
        ),
        'red',
      );
    });

    test('ohne Umschalt die logische Taste', () {
      final t = zifferntaste(
        druck(LogicalKeyboardKey.digit2, PhysicalKeyboardKey.digit7),
        umschalt: false,
      );
      expect(bewertungFuerZiffer(t), 2);
    });

    test('andere Tasten bleiben, was sie sind', () {
      final t = zifferntaste(
        druck(LogicalKeyboardKey.keyX, PhysicalKeyboardKey.keyX),
        umschalt: true,
      );
      expect(t, LogicalKeyboardKey.keyX);
    });
  });
}

/// Die Zeichen über den Ziffern kennt nur die Tastenliste des Browsers
/// als Taste; Android, das der Prüfstand sonst nachahmt, hat für „§“ keinen
/// Code. Für die Ansicht ist das gleich: Sie sieht dasselbe KeyEvent.
const _plattform = 'web';
