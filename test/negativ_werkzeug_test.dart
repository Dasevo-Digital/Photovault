import 'dart:io';
import 'dart:math' as math;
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
import 'package:photo_vault/screens/image_editor_screen.dart';
import 'package:photo_vault/screens/negativ_werkzeug.dart';
import 'package:photo_vault/services/meldungsdienst.dart';

/// Das Werkzeug „Negativ“ im Editor (#667): Ein abfotografiertes Negativ
/// wird ein Positiv, das Negativ bleibt als Variante im Stapel.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths pfade;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_negativ_');
    db = AppDatabase(NativeDatabase.memory());
    pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
  });
  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  int kodiere(double l) {
    final v = l <= 0.0031308 ? l * 12.92 : 1.055 * math.pow(l, 1 / 2.4) - 0.055;
    return (v.clamp(0.0, 1.0) * 255).round();
  }

  /// Ein Farbnegativ wie auf dem Film: Orangemaske, aussen der
  /// unbelichtete Rand, oben links blankes Licht, links ein Graukeil, in
  /// der Mitte eine Graukarte (18 %), rechts eine helle Fläche.
  Uint8List negativ() {
    const breite = 480, hoehe = 320;
    const traeger = (0.85, 0.48, 0.26);
    final bild = img.Image(width: breite, height: hoehe);
    for (var y = 0; y < hoehe; y++) {
      for (var x = 0; x < breite; x++) {
        double szene;
        if (x < 30 || x >= breite - 30 || y < 20 || y >= hoehe - 20) {
          if (x < 16 && y < 16) {
            bild.setPixelRgb(x, y, 255, 255, 255);
            continue;
          }
          szene = 0;
        } else if (x < 200) {
          szene = math.pow(2, -7 * (1 - (y - 20) / (hoehe - 41))).toDouble();
        } else if (x < 340) {
          szene = 0.18;
        } else {
          szene = 0.9;
        }
        final d = math.max(
          0,
          0.6 * math.log(math.max(szene, 1 / 128) * 128) / math.ln10,
        );
        final f = math.pow(10, -d);
        bild.setPixelRgb(
          x,
          y,
          kodiere(traeger.$1 * f),
          kodiere(traeger.$2 * f),
          kodiere(traeger.$3 * f),
        );
      }
    }
    return img.encodePng(bild);
  }

  Future<AssetData> importiere(Uint8List bytes) async {
    final quelle = File(p.join(wurzel.path, 'eingang', 'negativ.png'))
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

  Future<void> zeige(WidgetTester tester, AssetData asset) async {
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
  }

  Future<void> oeffneWerkzeug(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Negativ umkehren'));
    await warte(tester, 30);
    expect(find.text('Umkehren'), findsOneWidget);
  }

  /// Umkehren, speichern und das gespeicherte Bild lesen.
  Future<img.Image> umkehrenUndSpeichern(
    WidgetTester tester,
    AssetData a,
  ) async {
    await tester.tap(find.text('Umkehren'));
    await warte(tester, 40);
    expect(find.text('Umkehren'), findsNothing, reason: 'Werkzeug zu');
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
    return img.decodeJpg(
      await pfade.absolute(nachher.relativePath).readAsBytes(),
    )!;
  }

  List<int> farbe(img.Image b, int x, int y) {
    final q = b.getPixel(x, y);
    return [q.r.toInt(), q.g.toInt(), q.b.toInt()];
  }

  Future<void> abbauen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets('aus dem Farbnegativ wird ein Positiv, das Negativ bleibt', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final a = await importiere(negativ());
      await zeige(tester, a);
      await oeffneWerkzeug(tester);

      final pos = await umkehrenUndSpeichern(tester, a);

      expect((pos.width, pos.height), (480, 320), reason: 'volle Grösse');
      final karte = farbe(pos, 270, 160);
      expect(
        (karte[0] - karte[1]).abs(),
        lessThanOrEqualTo(6),
        reason: '$karte',
      );
      expect(
        (karte[2] - karte[1]).abs(),
        lessThanOrEqualTo(6),
        reason: '$karte',
      );
      expect(karte[1], inInclusiveRange(90, 145), reason: 'Graukarte');
      expect(farbe(pos, 400, 160)[1], greaterThan(220), reason: 'hell');
      expect(farbe(pos, 100, 22)[1], lessThan(30), reason: 'Schatten');

      final nachher = (await db.assetById(a.id))!;
      final stapel = await db.assetsInStack(nachher.stackId!);
      final alt = stapel.singleWhere((x) => x.id != a.id);
      expect(alt.checksum, a.checksum, reason: 'das Negativ bleibt');
      await abbauen(tester);
    });
  });

  testWidgets('Schwarzweiss gibt ein graues Bild', (tester) async {
    await tester.runAsync(() async {
      final a = await importiere(negativ());
      await zeige(tester, a);
      await oeffneWerkzeug(tester);
      await tester.tap(find.text('Schwarzweiß'));
      await warte(tester, 20);

      final pos = await umkehrenUndSpeichern(tester, a);

      for (final (x, y) in [(100, 100), (270, 160), (400, 160)]) {
        final f = farbe(pos, x, y);
        expect((f[0] - f[1]).abs(), lessThanOrEqualTo(2), reason: '$f');
        expect((f[2] - f[1]).abs(), lessThanOrEqualTo(2), reason: '$f');
      }
      await abbauen(tester);
    });
  });

  // Schwarzweiss, Pipette und Auto-Maske setzten die Einstellungen sofort,
  // die Punkte erst nach der Messung. Umkehren ging in der Zwischenzeit
  // schon, und ein Regler, der dann losgelassen wurde, verwarf die Messung:
  // Es blieb bei den Punkten des Farbfilms.
  testWidgets('eine Neumessung geht nicht verloren', (tester) async {
    await tester.runAsync(() async {
      final bytes = negativ();
      NegativErgebnis? ergebnis;
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: Scaffold(
            backgroundColor: Colors.black,
            body: NegativWerkzeug(
              bytes: bytes,
              fertig: (r) => ergebnis = r,
              abbrechen: () {},
            ),
          ),
        ),
      );
      await warte(tester, 30);
      ButtonStyleButton umkehren() => tester.widget(
        find.ancestor(
          of: find.text('Umkehren'),
          matching: find.bySubtype<FilledButton>(),
        ),
      );
      expect(umkehren().onPressed, isNotNull);

      await tester.tap(find.text('Schwarzweiß'));
      await tester.pump();
      expect(umkehren().onPressed, isNull, reason: 'wartet auf die Messung');
      // Noch während der Messung: Schwarz verschieben und loslassen.
      await tester.drag(find.byType(Slider).first, const Offset(60, 0));
      await tester.pump();
      await warte(tester, 30);
      expect(umkehren().onPressed, isNotNull);
      final schwarz = tester.widget<Slider>(find.byType(Slider).first).value;
      expect(schwarz, isNot(0));
      await tester.tap(find.text('Umkehren'));
      await warte(tester, 40);
      expect(ergebnis, isNotNull);

      final start = negativBeginnen(bytes)!;
      final e = start.einstellungen.copyWith(
        schwarzweiss: true,
        schwarz: schwarz,
      );
      final gemessen = negativVorschau((
        bild: start.bild,
        einstellungen: e,
        punkte: null,
      )).punkte;
      final erwartet = negativAnwenden((
        bytes: bytes,
        einstellungen: e,
        punkte: gemessen,
      ))!;
      final mitAltenPunkten = negativAnwenden((
        bytes: bytes,
        einstellungen: e,
        punkte: start.punkte,
      ))!;
      expect(
        mitAltenPunkten.bytes,
        isNot(erwartet.bytes),
        reason: 'Sonst prüfte der Test nichts.',
      );
      expect(ergebnis!.bytes, erwartet.bytes);
      await abbauen(tester);
    });
  });

  testWidgets('die Pipette nimmt die Maske dort, wo getippt wird', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final a = await importiere(negativ());
      await zeige(tester, a);
      await oeffneWerkzeug(tester);
      await tester.tap(
        find.byTooltip('Filmmaske mit der Pipette vom Filmrand nehmen'),
      );
      await warte(tester, 4);
      expect(
        find.text('Auf den unbelichteten Filmrand tippen'),
        findsOneWidget,
      );
      // Ins blanke Licht oben links statt auf den Film: Die Orangemaske
      // bleibt dann als Blau in den Schatten stehen.
      final bild = find.byKey(const ValueKey('negativBild'));
      await tester.tapAt(tester.getTopLeft(bild) + const Offset(3, 3));
      await warte(tester, 20);
      expect(find.text('Auf den unbelichteten Filmrand tippen'), findsNothing);

      final pos = await umkehrenUndSpeichern(tester, a);
      final schatten = farbe(pos, 100, 60);
      expect(schatten[2] - schatten[0], greaterThan(15), reason: '$schatten');
      await abbauen(tester);
    });
  });
}
