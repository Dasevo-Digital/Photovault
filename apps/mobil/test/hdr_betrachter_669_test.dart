// HDR-Fotos im Betrachter (#669): Mit „HDR anzeigen“ auf einem
// HDR-Bildschirm legt er das Original als native EDR-Ansicht über das
// Foto – sonst bleibt alles wie bisher.
import 'dart:io';

import 'package:abgleich_ui/l10n/sync_texte.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/hdr.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/betrachter.dart';
import 'package:photo_vault_mobil/seiten/einstellungen.dart';
import 'package:photo_vault_mobil/sitzung.dart';

void main() {
  final probe = File('../../test/fixtures/gain_map/iso.jpg');
  late Directory ordner;
  late AppDatabase db;
  late Sitzung sitzung;
  late List<Map<Object?, Object?>> erstellt;
  var bildschirmKann = true;

  Verbindungsdatei verbindung({required bool hdr}) => Verbindungsdatei(
    server: Uri.parse('http://127.0.0.1:9/'),
    konto: 'konto',
    geraet: 'Telefon',
    token: 't',
    hdrAnzeigen: hdr,
  );

  setUp(() async {
    ordner = Directory.systemTemp.createTempSync('pv_hdr_betrachter_');
    db = AppDatabase(NativeDatabase.memory());
    final pfade = await StoragePaths.forTesting(ordner);
    sitzung = Sitzung(ordner: () async => ordner)
      ..db = db
      ..paths = pfade
      ..verbindung = verbindung(hdr: true);
    final original = pfade.absolute('originals/h1.jpg');
    original.parent.createSync(recursive: true);
    probe.copySync(original.path);
    await db.insertAsset(
      AssetsCompanion.insert(
        id: 'h1',
        originalFileName: 'h1.jpg',
        relativePath: 'originals/h1.jpg',
        checksum: 'pruef-h1',
        type: 'IMAGE',
        fileCreatedAt: DateTime(2026),
        importedAt: DateTime(2026),
        hatGainMap: const Value(true),
      ),
    );
    bildschirmKann = true;
    erstellt = [];
    final bote =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(
      const MethodChannel('de.dasevo.photovault/hdr'),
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
    bote.setMockMethodCallHandler(
      const MethodChannel('de.dasevo.photovault/hdr'),
      null,
    );
    bote.setMockMethodCallHandler(SystemChannels.platform_views, null);
    await db.close();
    ordner.deleteSync(recursive: true);
  });

  Rasterzeile zeile({bool hdr = true}) => Rasterzeile(
    id: 'h1',
    type: 'IMAGE',
    originalFileName: 'h1.jpg',
    relativePath: 'originals/h1.jpg',
    thumbnailRelativePath: null,
    fileCreatedAt: DateTime(2026),
    durationSeconds: null,
    isFavorite: false,
    isStackCover: false,
    stackId: null,
    stackSize: null,
    linkedAssetId: null,
    rating: 0,
    colorLabel: null,
    widthPx: null,
    heightPx: null,
    latitude: null,
    longitude: null,
    cameraMake: null,
    isLocked: false,
    hdr: hdr,
  );

  Future<void> oeffne(WidgetTester tester, Rasterzeile z) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Betrachter(sitzung: sitzung, zeilen: [z], start: 0),
      ),
    );
    // Die Verweilzeit, dann Foto, Bildschirm und Original – über echte
    // Dateien und Kanäle, jeder Schritt eine Runde.
    await tester.pump(const Duration(milliseconds: 450));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> schliesse(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
  }

  testWidgets('mit Schalter und HDR-Bildschirm liegt das Original darüber', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await oeffne(tester, zeile());
    expect(erstellt, hasLength(1));
    expect(erstellt.single['viewType'], Hdr.ansicht);
    expect(erstellt.single['params'], {
      'pfad': sitzung.paths.absolute('originals/h1.jpg').path,
    });
    expect(find.byType(HdrBild), findsOneWidget);
    await schliesse(tester);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('ohne Schalter, ohne HDR-Bildschirm oder ohne Gain Map nicht', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    sitzung.verbindung = verbindung(hdr: false);
    await oeffne(tester, zeile());
    expect(find.byType(HdrBild), findsNothing);
    await schliesse(tester);

    sitzung.verbindung = verbindung(hdr: true);
    bildschirmKann = false;
    await oeffne(tester, zeile());
    expect(find.byType(HdrBild), findsNothing);
    await schliesse(tester);

    bildschirmKann = true;
    await oeffne(tester, zeile(hdr: false));
    expect(find.byType(HdrBild), findsNothing);
    await schliesse(tester);
    expect(erstellt, isEmpty);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('ausserhalb von iOS gibt es die Ansicht nicht', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await oeffne(tester, zeile());
    expect(find.byType(HdrBild), findsNothing);
    await schliesse(tester);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('den Schalter gibt es in den Einstellungen nur unter iOS', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(500, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    sitzung.verbindung = verbindung(hdr: true);
    Future<void> zeige() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: const [
            ...AppTexte.localizationsDelegates,
            SyncTexte.delegate,
          ],
          supportedLocales: AppTexte.supportedLocales,
          home: Scaffold(body: Einstellungen(sitzung: sitzung)),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }

    await zeige();
    final t = AppTexte.of(tester.element(find.byType(Einstellungen)));
    expect(find.text(t.einstHdrAnzeigen), findsNothing);
    await tester.pumpWidget(const SizedBox());

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await zeige();
    expect(find.text(t.einstHdrAnzeigen), findsOneWidget);
    final schalter = find.descendant(
      of: find.ancestor(
        of: find.text(t.einstHdrAnzeigen),
        matching: find.byType(Row),
      ),
      matching: find.byType(Switch),
    );
    expect(tester.widget<Switch>(schalter).value, isTrue, reason: 'Vorgabe an');
    // Ausserhalb der Testuhr: Das Schreiben der Verbindungsdatei braucht
    // echte Zeit, gemeldet wird danach.
    final datei = File('${ordner.path}/verbindung.json');
    await tester.runAsync(() async {
      await tester.tap(schalter);
      for (var i = 0; i < 100; i++) {
        if (datei.existsSync() &&
            datei.readAsStringSync().contains('hdrAnzeigen')) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pump();
    expect(sitzung.hdrAnzeigen, isFalse);
    expect(tester.widget<Switch>(schalter).value, isFalse);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  test('der Schalter steht in der Verbindungsdatei, „an“ als Lücke', () async {
    // Vorgabe an: Eine Datei von vor #669 – ohne den Eintrag – zeigt HDR.
    sitzung.verbindung = verbindung(hdr: true);
    expect(sitzung.hdrAnzeigen, isTrue);
    await sitzung.setzeHdrAnzeigen(false);
    expect((await Verbindungsdatei.lies(ordner))!.hdrAnzeigen, isFalse);
    await sitzung.setzeHdrAnzeigen(true);
    final gelesen = await Verbindungsdatei.lies(ordner);
    expect(gelesen!.hdrAnzeigen, isTrue);
    expect(
      File('${ordner.path}/verbindung.json').readAsStringSync(),
      isNot(contains('hdrAnzeigen')),
    );
  });
}
