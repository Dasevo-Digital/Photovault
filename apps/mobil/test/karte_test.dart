// #539: Die Karte holt nur Kennung und Ort, rechnet die Punkte je
// Zoomstufe einmal und baut nur die im sichtbaren Ausschnitt.
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' show MarkerLayer;
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/abgleich/kachelumleitung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/bilder.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/karte.dart';
import 'package:photo_vault_mobil/seiten/raster.dart';
import 'package:photo_vault_mobil/sitzung.dart';

void main() {
  group('Ausschnitt', () {
    test('auf jeder Seite um die Hälfte erweitert', () {
      expect(bauausschnitt((sued: 50, nord: 54, west: 8, ost: 14)), (
        sued: 48.0,
        nord: 56.0,
        west: 5.0,
        ost: 17.0,
      ));
      // Am Rand der Welt nicht darüber hinaus.
      expect(bauausschnitt((sued: -88, nord: -80, west: 170, ost: 178)), (
        sued: -90.0,
        nord: -76.0,
        west: 166.0,
        ost: 180.0,
      ));
    });

    test('über die Datumsgrenze oder den halben Globus: alles', () {
      expect(bauausschnitt((sued: 0, nord: 10, west: 175, ost: 185)), isNull);
      expect(
        bauausschnitt((sued: -60, nord: 60, west: -100, ost: 100)),
        isNull,
      );
    });

    test('ob ein Ausschnitt in einem anderen liegt', () {
      const gross = (sued: 48.0, nord: 56.0, west: 5.0, ost: 17.0);
      expect(liegtIn((sued: 50, nord: 54, west: 8, ost: 14), gross), isTrue);
      expect(liegtIn((sued: 50, nord: 57, west: 8, ost: 14), gross), isFalse);
      expect(liegtIn(gross, null), isTrue, reason: 'null ist die ganze Welt');
      expect(liegtIn(null, gross), isFalse);
    });
  });

  testWidgets('nur die Punkte im Ausschnitt, ein Tipp öffnet die Fotos', (
    tester,
  ) async {
    final ordner = Directory.systemTemp.createTempSync('pv_karte539_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    // Ohne Server holt die Karte keine Kacheln (#469) und meldet das je
    // Kachel – hier ohne Belang.
    final meldung = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exception is! KachelNurUeberServer) meldung?.call(d);
    };
    // Der Kachelspeicher der Karte fragt nach seinem Ordner.
    final kanal = const MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      kanal,
      (_) async => ordner.path,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        kanal,
        null,
      ),
    );
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.runAsync(() async {
      for (final (id, breite, laenge, tag) in [
        ('tor', 52.5163, 13.3777, 1),
        ('dom', 52.5191, 13.4010, 2),
        ('hafen', 53.5413, 9.9841, 3),
        ('oper', -33.8568, 151.2153, 4),
      ]) {
        await db.insertAsset(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: 'originals/$id.jpg',
            checksum: 'pruef-$id',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2025, 5, tag),
            importedAt: DateTime(2026),
            latitude: Value(breite),
            longitude: Value(laenge),
          ),
        );
      }
    });
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    final sitzung = Sitzung()
      ..db = db
      ..paths = pfade;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(body: Karte(sitzung: sitzung)),
      ),
    );
    Future<void> ruhe() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await tester.pump();
    }

    await ruhe();
    await ruhe();
    final punkte = find.descendant(
      of: find.byType(MarkerLayer),
      matching: find.byType(Miniatur),
    );
    // Der Schwerpunkt liegt zwischen Berlin und Sydney, etwa über Arabien.
    // Gebaut wird, was um ihn herum zu sehen ist: Berlin und Hamburg am
    // Rand, aber nicht die Oper in Sydney – vorher waren es alle drei.
    final gebaut = punkte.evaluate().length;
    expect(gebaut, lessThan(3));

    // Ohne die Oper rückt die Karte nach Deutschland: Berlin (zwei Fotos)
    // und Hamburg.
    await tester.runAsync(
      () => db.customStatement("DELETE FROM assets WHERE id = 'oper'"),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(body: Karte(sitzung: sitzung)),
      ),
    );
    await ruhe();
    await ruhe();
    expect(punkte, findsNWidgets(2));
    expect(find.text('2'), findsOneWidget, reason: 'Tor und Dom');

    await tester.tap(
      find
          .ancestor(of: find.text('2'), matching: find.byType(GestureDetector))
          .first,
    );
    await ruhe();
    await tester.pumpAndSettle();
    final raster = tester.widget<AufnahmenRaster>(find.byType(AufnahmenRaster));
    expect([for (final z in raster.zeilen) z.id], ['dom', 'tor']);
    FlutterError.onError = meldung;
  });
}
