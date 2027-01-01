import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:kern/services/face_postprocess.dart' show DetectedFace;
import 'package:photo_vault/screens/image_editor_screen.dart';
import 'package:photo_vault/screens/rote_augen_werkzeug.dart';
import 'package:photo_vault/services/meldungsdienst.dart';

/// Das Werkzeug „Rote Augen“ im Editor (#616): Eine angetippte rote
/// Pupille wird dunkel, das Foto davor bleibt als Variante im Stapel.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths pfade;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_rote_augen_');
    db = AppDatabase(NativeDatabase.memory());
    pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
  });
  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  /// Ein Gesicht mit zwei roten Pupillen bei (60, 60) und (140, 60).
  Uint8List gesicht() {
    final bild = img.Image(width: 200, height: 140);
    img.fill(bild, color: img.ColorRgb8(225, 180, 150));
    for (final cx in [60, 140]) {
      img.fillCircle(
        bild,
        x: cx,
        y: 60,
        radius: 14,
        color: img.ColorRgb8(240, 240, 238),
      );
      img.fillCircle(
        bild,
        x: cx,
        y: 60,
        radius: 7,
        color: img.ColorRgb8(205, 42, 36),
      );
    }
    return img.encodePng(bild);
  }

  Future<AssetData> importiere(Uint8List bytes) async {
    final quelle = File(p.join(wurzel.path, 'eingang', 'gesicht.png'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);
    final r = await ImportService(db, pfade).importFile(quelle.path);
    expect(r.outcome, ImportOutcome.imported);
    return (await db.assetById(r.assetId!))!;
  }

  Future<void> warte(WidgetTester tester, [int n = 8]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
  }

  testWidgets('angetippte rote Pupillen werden dunkel, das Foto bleibt', (
    tester,
  ) async {
    await tester.runAsync(() async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      addTearDown(melde.verlaufLeeren);
      final a = await importiere(gesicht());
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: ImageEditorScreen(asset: a, db: db, paths: pfade),
        ),
      );
      await warte(tester, 20);
      await tester.tap(find.byTooltip('Rote Augen entfernen'));
      await warte(tester, 30);
      // Ohne Modell: von Hand.
      expect(
        find.text('Ohne Gesichtserkennung: auf die roten Augen tippen.'),
        findsOneWidget,
      );
      final korrigieren = find.widgetWithText(FilledButton, 'Korrigieren');
      expect(tester.widget<FilledButton>(korrigieren).onPressed, isNull);

      final bild = find.byKey(const ValueKey('roteAugenBild'));
      final ecke = tester.getTopLeft(bild);
      final groesse = tester.getSize(bild);
      for (final cx in [60, 140]) {
        await tester.tapAt(
          ecke + Offset(cx / 200 * groesse.width, 60 / 140 * groesse.height),
        );
        await warte(tester, 20);
      }
      expect(tester.widget<FilledButton>(korrigieren).onPressed, isNotNull);
      await tester.tap(korrigieren);
      await warte(tester, 40);
      expect(find.text('Korrigieren'), findsNothing, reason: 'Werkzeug zu');

      await tester.tap(find.byTooltip('Speichern'));
      await warte(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await warte(tester, 60);
      final nachher = (await db.assetById(a.id))!;
      final neu = img.decodeJpg(
        await pfade.absolute(nachher.relativePath).readAsBytes(),
      )!;
      expect((neu.width, neu.height), (200, 140), reason: 'volle Grösse');
      for (final cx in [60, 140]) {
        final q = neu.getPixel(cx - 2, 61);
        expect(q.r, lessThan(70), reason: 'Pupille bei $cx');
        expect((q.r - q.g).abs(), lessThan(20));
      }
      final haut = neu.getPixel(100, 110);
      expect(haut.r, inInclusiveRange(215, 235));

      final stapel = await db.assetsInStack(nachher.stackId!);
      final alt = stapel.singleWhere((x) => x.id != a.id);
      expect(alt.checksum, a.checksum, reason: 'das Foto davor bleibt');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    });
  });

  testWidgets('erkannte Gesichter werden beim Öffnen korrigiert', (
    tester,
  ) async {
    await tester.runAsync(() async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      addTearDown(melde.verlaufLeeren);
      RoteAugenErgebnis? ergebnis;
      var gesucht = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: Scaffold(
            body: RoteAugenWerkzeug(
              bytes: gesicht(),
              gesichterFinden: (bild) async {
                gesucht++;
                return [
                  DetectedFace(
                    0.2,
                    0.2,
                    0.6,
                    0.6,
                    0.9,
                    landmarks: const [0.3, 60 / 140, 0.7, 60 / 140],
                  ),
                ];
              },
              fertig: (r) => ergebnis = r,
              abbrechen: () {},
            ),
          ),
        ),
      );
      await warte(tester, 40);
      expect(gesucht, 1);
      expect(find.text('2 rote Augen korrigiert.'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Korrigieren'));
      await warte(tester, 40);
      final r = ergebnis!;
      final neu = img.decodeJpg(r.bytes)!;
      expect(neu.getPixel(140, 60).r, lessThan(70));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    });
  });
}
