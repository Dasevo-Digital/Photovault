import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/bildzuschnitt.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/image_editor_screen.dart';
import 'package:photo_vault/services/meldungsdienst.dart';
import 'package:photo_vault/widgets/zuschnitt_auswahl.dart';

/// Feste Seitenverhältnisse beim Zuschneiden (#616): in Bearbeiten und in
/// der Auswahl von Entwickeln.
void main() {
  group('Bearbeiten', () {
    late Directory wurzel;
    late AppDatabase db;
    late StoragePaths pfade;

    setUp(() async {
      wurzel = Directory.systemTemp.createTempSync('pv_zuschnitt_');
      db = AppDatabase(NativeDatabase.memory());
      pfade = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'lib')),
      );
    });
    tearDown(() async {
      await db.close();
      wurzel.deleteSync(recursive: true);
    });

    Future<void> warte(WidgetTester tester, [int n = 8]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
    }

    Future<(int, int)> schneide(
      WidgetTester tester,
      String verhaeltnis, {
      bool tauschen = false,
    }) async {
      final b = img.Image(width: 600, height: 400);
      img.fill(b, color: img.ColorRgb8(90, 140, 200));
      final quelle = File(p.join(wurzel.path, 'eingang', 'bild.jpg'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(img.encodeJpg(b));
      final r = await ImportService(db, pfade).importFile(quelle.path);
      final asset = (await db.assetById(r.assetId!))!;
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      addTearDown(melde.verlaufLeeren);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: ImageEditorScreen(asset: asset, db: db, paths: pfade),
        ),
      );
      await warte(tester, 20);
      await tester.tap(find.byTooltip('Zuschneiden'));
      await warte(tester, 2);
      await tester.tap(find.text(verhaeltnis));
      await warte(tester, 2);
      if (tauschen) {
        await tester.tap(find.byIcon(Icons.crop_rotate));
        await warte(tester, 2);
      }
      await tester.tap(find.text('Zuschneiden anwenden'));
      await warte(tester, 40);
      await tester.tap(find.byTooltip('Speichern'));
      await warte(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await warte(tester, 60);
      final nachher = (await db.assetById(asset.id))!;
      final datei = img.decodeJpg(
        await pfade.absolute(nachher.relativePath).readAsBytes(),
      )!;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
      return (datei.width, datei.height);
    }

    testWidgets('1:1 schneidet das grösste Quadrat', (tester) async {
      await tester.runAsync(() async {
        final (b, h) = await schneide(tester, '1:1');
        expect((b, h), (400, 400));
      });
    });

    testWidgets('3:2 getauscht ergibt Hochformat 2:3', (tester) async {
      await tester.runAsync(() async {
        final (b, h) = await schneide(tester, '3:2', tauschen: true);
        expect(h, 400);
        expect(b, closeTo(267, 1));
      });
    });
  });

  testWidgets('Entwickeln: mit Verhältnis bleibt der gezogene Rahmen in '
      'Form, Tippen setzt den grössten mittigen', (tester) async {
    final jpeg = Uint8List.fromList(
      img.encodeJpg(img.Image(width: 40, height: 20)),
    );
    var z = Bildzuschnitt();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 200,
              child: StatefulBuilder(
                builder: (context, neu) => ZuschnittAuswahl(
                  jpeg: jpeg,
                  wert: z,
                  beiAuswahl: (x) => neu(() => z = x),
                  beschreibung: 'Zuschnitt',
                  verhaeltnis: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final ort = tester.getTopLeft(find.byType(ZuschnittAuswahl));
    final g = await tester.startGesture(ort + const Offset(100, 20));
    await g.moveTo(ort + const Offset(300, 120));
    await g.up();
    await tester.pump();
    // Quadratisch in Punkten: 150 × 150 von 400 × 200.
    expect(z.breite * 400, closeTo(z.hoehe * 200, 1));
    expect(z.breite * 400, closeTo(150, 1));
    await tester.tap(find.byType(ZuschnittAuswahl));
    await tester.pump();
    expect(z.links, closeTo(.25, 1e-9));
    expect(z.oben, 0);
    expect(z.breite, closeTo(.5, 1e-9));
    expect(z.hoehe, 1);
  });
}
