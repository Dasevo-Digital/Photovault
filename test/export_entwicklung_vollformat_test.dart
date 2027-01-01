import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/bildzuschnitt.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/develop_render.dart';
import 'package:photo_vault/services/entwicklung_aus_original.dart';
import 'package:photo_vault/services/export_service.dart';
import 'package:photo_vault/services/exportlauf.dart';
import 'package:photo_vault/services/hochskalieren.dart' show jpegMasseAusDatei;
import 'package:photo_vault/services/library_location.dart';
import 'package:photo_vault/services/native_image_converter.dart';
import 'package:photo_vault/state/library_state.dart';

/// Export entwickelter Fotos in voller Auflösung (#788): Bis 3.91 kam ein
/// entwickeltes 45-MP-RAW auch mit „volle Auflösung“ nur mit den 4096 px
/// der gespeicherten Entwicklung heraus. Jetzt rechnet der Export die
/// Entwicklung aus dem Original, wenn er grösser werden soll.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths paths;
  late LibraryState library;
  late Directory ziel;

  /// Was der Kanal zu rendern bekam.
  late List<Map<Object?, Object?>> entwickelt;
  late List<String> gewandelt;

  /// `false`: developImage scheitert (wie ein Original, das sich nicht
  /// lesen lässt).
  var rendertDieEntwicklung = true;

  // Ein „45-MP-RAW“: 8192 × 5464. Die Datei selbst ist klein; der Kanal
  // rechnet die Masse so wie Core Image.
  const breite = 8192, hoehe = 5464;
  final zuschnitt = Bildzuschnitt(
    links: 0.1,
    oben: 0.1,
    breite: 0.8,
    hoehe: 0.8,
  );

  Uint8List jpeg(int w, int h, int r, int g, int b) {
    final bild = img.Image(width: w, height: h);
    img.fill(bild, color: img.ColorRgb8(r, g, b));
    return Uint8List.fromList(img.encodeJpg(bild, quality: 50));
  }

  setUp(() async {
    rendertDieEntwicklung = true;
    wurzel = Directory.systemTemp.createTempSync('pv_export_voll_');
    LibraryLocation.nutzeFuerTests(anker: wurzel);
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    library = LibraryState()
      ..db = db
      ..paths = paths;
    ziel = Directory(p.join(wurzel.path, 'ziel'))..createSync();
    entwickelt = [];
    gewandelt = [];
    DevelopRender.istMassgeblichFuerTests = false;
    NativeImageConverter.kanalFuerTests = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('photo_vault/image_convert'),
          (aufruf) async {
            final a = aufruf.arguments as Map<Object?, Object?>?;
            switch (aufruf.method) {
              case 'ping':
                return true;
              case 'convertToJpeg':
                gewandelt.add(a!['path']! as String);
                return File(a['path']! as String).readAsBytesSync();
              case 'developImage':
                entwickelt.add(a!);
                if (!rendertDieEntwicklung) return null;
                // Wie Core Image: zugeschnitten, die Kante gilt dem
                // Ausschnitt, vergrössert wird nie.
                final z = a['zuschnittBreite'] == null
                    ? Bildzuschnitt.ganz
                    : Bildzuschnitt(
                        links: a['zuschnittLinks']! as double,
                        oben: a['zuschnittOben']! as double,
                        breite: a['zuschnittBreite']! as double,
                        hoehe: a['zuschnittHoehe']! as double,
                        drehungen: a['zuschnittDrehungen']! as int,
                      );
                final m = masseNachZuschnitt(z, breite, hoehe);
                final kante = a['maxDimension']! as int;
                final lang = m.breite > m.hoehe ? m.breite : m.hoehe;
                final f = kante < lang ? kante / lang : 1.0;
                return jpeg(
                  (m.breite * f).round(),
                  (m.hoehe * f).round(),
                  0,
                  200,
                  0,
                );
            }
            return null;
          },
        );
  });

  tearDown(() async {
    DevelopRender.istMassgeblichFuerTests = null;
    NativeImageConverter.kanalFuerTests = null;
    LibraryLocation.zuruecksetzenFuerTests();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('photo_vault/image_convert'),
          null,
        );
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  /// Ein entwickeltes Foto: Belichtung, eine Maske, 80 % Zuschnitt, und
  /// die gespeicherte Fassung (blau, 4096 px an der langen Kante des
  /// Ausschnitts – hier klein, die Masse zählen nicht).
  Future<AssetData> entwickeltesFoto({bool mitMaske = true}) async {
    final rein = File(p.join(wurzel.path, 'berg.jpg'))
      ..writeAsBytesSync(jpeg(8, 6, 200, 0, 0));
    final id = (await ImportService(db, paths).importFile(rein.path)).assetId!;
    await db.updateThumbnailInfo(id, widthPx: breite, heightPx: hoehe);
    final gespeichert = paths.developedRelativePath(id);
    paths.absolute(gespeichert)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(jpeg(8, 6, 0, 0, 200));
    await db.saveDevelopResult(
      id,
      settings: DevelopSettingsCompanion.insert(
        assetId: id,
        exposure: const Value(0.7),
        cropJson: Value(zuschnitt.json),
        updatedAt: DateTime(2027, 1, 1),
      ),
      developedRelativePath: gespeichert,
    );
    if (mitMaske) {
      const maske = 'masken/himmel.png';
      paths.absolute(maske)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(img.encodePng(img.Image(width: 4, height: 3)));
      await db.createDevelopMask(
        DevelopMasksCompanion.insert(
          assetId: id,
          maskRelativePath: maske,
          label: 'Himmel',
          exposure: const Value(-0.5),
          createdAt: DateTime(2027, 1, 1),
        ),
      );
    }
    return (await db.assetById(id))!;
  }

  test('volle Auflösung: aus dem Original gerechnet, in der Kante des '
      'Ausschnitts, mit Reglern und Maske', () async {
    final a = await entwickeltesFoto();
    final name = await ExportService(
      paths,
      library: library,
    ).exportAsset(a, ziel.path, vorgabe: const Exportvorgabe(nachJpeg: true));
    final aufruf = entwickelt.single;
    expect(aufruf['path'], paths.absolute(a.relativePath).path);
    expect(aufruf['exposure'], 0.7);
    expect(aufruf['zuschnittBreite'], 0.8);
    final masken = aufruf['masks']! as List<Object?>;
    expect((masken.single! as Map)['exposure'], -0.5);
    expect(gewandelt, isEmpty, reason: 'nicht aus der gespeicherten Fassung');

    final datei = File(p.join(ziel.path, name));
    final masse = await jpegMasseAusDatei(datei);
    final soll = masseNachZuschnitt(zuschnitt, breite, hoehe);
    expect(masse, (breite: soll.breite, hoehe: soll.hoehe));
    expect(soll.breite, 6554, reason: '80 % von 8192');
    final pixel = img.decodeJpg(datei.readAsBytesSync())!.getPixel(10, 10);
    expect(pixel.g, greaterThan(pixel.b), reason: 'das neu gerechnete Bild');
  });

  test('eine Kante über 4096 ebenso, darunter die gespeicherte Fassung '
      'wie bisher', () async {
    final a = await entwickeltesFoto(mitMaske: false);
    final export = ExportService(paths, library: library);
    await export.exportAsset(
      a,
      ziel.path,
      vorgabe: const Exportvorgabe(nachJpeg: true, maxKante: 6000),
    );
    expect(entwickelt.single['maxDimension'], 6000);

    entwickelt.clear();
    for (final g in [Exportgroesse.gross, Exportgroesse.web]) {
      await export.exportAsset(a, ziel.path, groesse: g);
    }
    expect(entwickelt, isEmpty, reason: 'schnell wie bisher');
    expect(gewandelt, [
      for (var i = 0; i < 2; i++) paths.absolute(a.developedRelativePath!).path,
    ]);
  });

  test('lässt sich das Original nicht rendern: gespeicherte Fassung, und '
      'der Lauf zählt es', () async {
    rendertDieEntwicklung = false;
    final a = await entwickeltesFoto();
    final bilanz = await Exportlauf(
      ExportService(paths, library: library),
      ziel.path,
      vorgabe: const Exportvorgabe(nachJpeg: true),
    ).laufe([a]);
    expect(bilanz.exportiert, 1);
    expect(bilanz.nurGespeicherteFassung, 1);
    expect(gewandelt.single, paths.absolute(a.developedRelativePath!).path);
  });

  test('fehlt die Maske oder die Farbtabelle, rechnet der Export nicht ohne '
      'sie', () async {
    final a = await entwickeltesFoto();
    paths.absolute('masken/himmel.png').deleteSync();
    var begrenzt = 0;
    final export = ExportService(paths, library: library);
    await export.exportAsset(
      a,
      ziel.path,
      vorgabe: const Exportvorgabe(nachJpeg: true),
      nurGespeicherteFassung: () => begrenzt++,
    );
    expect(entwickelt, isEmpty);
    expect(begrenzt, 1);

    await (db.update(db.developSettings)..where((t) => t.assetId.equals(a.id)))
        .write(const DevelopSettingsCompanion(lutPath: Value('luts/weg.cube')));
    await db.deleteDevelopMask((await db.masksForAsset(a.id)).single.id);
    await export.exportAsset(
      a,
      ziel.path,
      vorgabe: const Exportvorgabe(nachJpeg: true),
      nurGespeicherteFassung: () => begrenzt++,
    );
    expect(entwickelt, isEmpty);
    expect(begrenzt, 2);
  });

  test('eine Restaurierung geht vor', () async {
    final a = await entwickeltesFoto();
    const restauriert = 'restauriert/berg.jpg';
    paths.absolute(restauriert)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(jpeg(8, 6, 90, 90, 90));
    await (db.update(db.assets)..where((t) => t.id.equals(a.id))).write(
      const AssetsCompanion(restoredRelativePath: Value(restauriert)),
    );
    await ExportService(paths, library: library).exportAsset(
      (await db.assetById(a.id))!,
      ziel.path,
      vorgabe: const Exportvorgabe(nachJpeg: true),
    );
    expect(entwickelt, isEmpty);
    expect(gewandelt.single, paths.absolute(restauriert).path);
  });

  group('wann aus dem Original', () {
    test('nur grösser als die gespeicherte Fassung', () {
      expect(entwicklungAusOriginalNoetig(zielkante: 2048), isFalse);
      expect(entwicklungAusOriginalNoetig(zielkante: 4096), isFalse);
      expect(entwicklungAusOriginalNoetig(zielkante: 4097), isTrue);
      expect(entwicklungAusOriginalNoetig(), isTrue);
      // Ein kleines Original ist schon ganz gespeichert.
      expect(entwicklungAusOriginalNoetig(vollkante: 3000), isFalse);
      expect(entwicklungAusOriginalNoetig(vollkante: 6554), isTrue);
    });
  });
}
