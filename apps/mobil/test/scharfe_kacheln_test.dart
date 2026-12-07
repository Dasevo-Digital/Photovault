// #539: Scharfe Kacheln am Telefon – Spalten nach der Breite und nach
// kurzem Stillstand ein grösseres Bild für Kacheln, denen die Miniatur
// nicht genügt.
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/bilder.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/raster.dart';
import 'package:photo_vault_mobil/sitzung.dart';

/// Ein Pixel PNG – genug, damit ein Bild „da“ ist.
final _pixel = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
  0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

Rasterzeile _zeile(
  String id, {
  String type = 'IMAGE',
  int? breite = 4032,
  int? hoehe = 3024,
  String? fassung,
}) => Rasterzeile(
  id: id,
  type: type,
  originalFileName: '$id.jpg',
  relativePath: 'originals/$id.jpg',
  thumbnailRelativePath: null,
  fileCreatedAt: DateTime(2024, 5, 3),
  durationSeconds: null,
  isFavorite: false,
  isStackCover: false,
  stackId: null,
  stackSize: null,
  linkedAssetId: null,
  rating: 0,
  colorLabel: null,
  widthPx: breite,
  heightPx: hoehe,
  latitude: null,
  longitude: null,
  cameraMake: null,
  isLocked: false,
  fassung: fassung,
);

void main() {
  group('Spalten nach der Breite', () {
    test('hochkant auf dem Telefon genau die gewählten', () {
      expect(spaltenFuerBreite(4, 390), 4);
      expect(spaltenFuerBreite(2, 430), 2);
      expect(spaltenFuerBreite(6, 320), 6);
    });

    test('quer und auf dem iPad mehr, höchstens zwölf', () {
      expect(spaltenFuerBreite(4, 844), 8);
      expect(spaltenFuerBreite(4, 1024), 9);
      expect(spaltenFuerBreite(4, 1366), 12);
      expect(spaltenFuerBreite(6, 1366), 12);
      expect(spaltenFuerBreite(2, 1366), 6);
    });

    testWidgets('das Raster zeigt sie', (tester) async {
      final ordner = Directory.systemTemp.createTempSync('pv_spalten_');
      addTearDown(() => ordner.deleteSync(recursive: true));
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final pfade = (await tester.runAsync(
        () => StoragePaths.forTesting(ordner),
      ))!;
      final sitzung = Sitzung()
        ..db = db
        ..paths = pfade;
      tester.view.physicalSize = const Size(1366, 1024);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: Scaffold(
            body: AufnahmenRaster(
              sitzung: sitzung,
              zeilen: [for (var i = 0; i < 30; i++) _zeile('k$i')],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gitter = tester.widget<SliverGrid>(find.byType(SliverGrid));
      expect(
        (gitter.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
            .crossAxisCount,
        spaltenFuerBreite(sitzung.rasterspalten, 1366),
      );
    });
  });

  group('Wann die Miniatur nicht genügt', () {
    test('zwei Spalten: ja; drei nur, wenn das Bild nicht quadratisch ist', () {
      // 195 Punkte bei dreifacher Dichte, ein Querformat 4:3.
      expect(schaerfereKante(585, 585, 4032, 3024), 780);
      // Hochformat ebenso – es muss die Breite decken.
      expect(schaerfereKante(585, 585, 3024, 4032), 780);
      // Drei Spalten: 128 × 3 = 384 Bildpunkte – einem quadratischen Bild
      // genügt die Miniatur, einem 4:3 mit nur 300 Punkten Höhe nicht.
      expect(schaerfereKante(384, 384, 3024, 3024), isNull);
      expect(schaerfereKante(384, 384, 4032, 3024), 512);
      // Ohne Masse weiss niemand, was die Miniatur hat.
      expect(schaerfereKante(900, 900, null, null), isNull);
    });

    test('Fassung, die das Telefon liest, sonst ein JPEG vom Server', () async {
      final ordner = Directory.systemTemp.createTempSync('pv_scharf_');
      addTearDown(() => ordner.deleteSync(recursive: true));
      final pfade = await StoragePaths.forTesting(ordner);
      final server = Serververbindung(Uri.parse('https://fotos.example/'), 't');
      final heic = schaerfereKachel(
        pfade,
        server,
        _zeile('h', fassung: 'previews/h.jpg'),
        780,
      );
      expect(heic, BibliotheksBild(pfade, 'previews/h.jpg'));
      final jpeg = schaerfereKachel(pfade, server, _zeile('j'), 780)!;
      expect(jpeg, isA<ServerJpeg>());
      expect(
        (jpeg as ServerJpeg).pfad,
        'api/v1/aufnahmen/j/jpeg?kante=800&qualitaet=85',
      );
      expect(
        (schaerfereKachel(pfade, server, _zeile('g'), 1300)! as ServerJpeg)
            .kante,
        1600,
      );
      // Ein Video ohne Standbild und ein Foto ohne Server: Miniatur.
      expect(
        schaerfereKachel(pfade, server, _zeile('v', type: 'VIDEO'), 780),
        isNull,
      );
      expect(schaerfereKachel(pfade, null, _zeile('o'), 780), isNull);
    });
  });

  group('Nachladen erst nach kurzem Halt', () {
    Future<List<int>> zeige(WidgetTester tester, double kachel) async {
      final gefragt = <int>[];
      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final ordner = Directory.systemTemp.createTempSync('pv_scharf_');
      addTearDown(() => ordner.deleteSync(recursive: true));
      final pfade = (await tester.runAsync(
        () => StoragePaths.forTesting(ordner),
      ))!;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox.square(
              dimension: kachel,
              child: Miniatur(
                paths: pfade,
                relativ: null,
                zeile: _zeile('a'),
                schaerfer: (kante) {
                  gefragt.add(kante);
                  return MemoryImage(_pixel);
                },
              ),
            ),
          ),
        ),
      );
      return gefragt;
    }

    testWidgets('eine grosse Kachel holt es nach 250 ms', (tester) async {
      await zeige(tester, 195);
      expect(find.byType(Image), findsNothing, reason: 'noch nicht');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Image), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('vorbeiziehende Kacheln holen nichts', (tester) async {
      await zeige(tester, 195);
      await tester.pump(const Duration(milliseconds: 100));
      // Weggerollt, bevor die Viertelsekunde um war.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('eine kleine Kachel bleibt bei der Miniatur', (tester) async {
      final gefragt = await zeige(tester, 100);
      await tester.pump(const Duration(seconds: 1));
      expect(gefragt, isEmpty);
      expect(find.byType(Image), findsNothing);
    });
  });
}
