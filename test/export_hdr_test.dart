import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/gain_map.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/wasserzeichen.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/export_service.dart';
import 'package:photo_vault/services/farbverwaltung.dart';
import 'package:photo_vault/services/library_location.dart';
import 'package:photo_vault/services/native_image_converter.dart';

/// „HDR erhalten“ beim Export (#669): Ein Foto mit Gain Map geht als JPEG
/// mit Gain Map hinaus, wo nichts danach das Bild neu kodiert – sonst wie
/// bisher als SDR-JPEG.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final proben = p.join(Directory.current.path, 'test', 'fixtures', 'gain_map');
  late Directory tempRoot;
  late AppDatabase db;
  late StoragePaths paths;
  late Directory ziel;
  late List<MethodCall> aufrufe;
  Uint8List? hdrAntwort;

  Uint8List probe(String name) => File(p.join(proben, name)).readAsBytesSync();

  setUp(() async {
    tempRoot = Directory.systemTemp.createTempSync('pv_export_hdr_');
    LibraryLocation.nutzeFuerTests(anker: tempRoot);
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(
      Directory(p.join(tempRoot.path, 'lib')),
    );
    ziel = Directory(p.join(tempRoot.path, 'ziel'))..createSync();
    aufrufe = [];
    // Der Wandler liefert für den HDR-Weg ein echtes JPEG mit Gain Map
    // (wie Core Image es schreibt), für den bisherigen eines ohne.
    hdrAntwort = probe('iso.jpg');
    NativeImageConverter.kanalFuerTests = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('photo_vault/image_convert'),
          (aufruf) async {
            aufrufe.add(aufruf);
            return switch (aufruf.method) {
              'canWriteGainMap' => true,
              'convertToJpegWithGainMap' => hdrAntwort,
              'convertToJpeg' => probe('ohne.jpg'),
              _ => null,
            };
          },
        );
  });

  tearDown(() async {
    NativeImageConverter.kanalFuerTests = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('photo_vault/image_convert'),
          null,
        );
    LibraryLocation.zuruecksetzenFuerTests();
    await db.close();
    tempRoot.deleteSync(recursive: true);
  });

  Future<AssetData> importiere(String name) async {
    final quelle = File(p.join(tempRoot.path, name))
      ..writeAsBytesSync(probe(name));
    final r = await ImportService(db, paths).importFile(quelle.path);
    expect(r.outcome, ImportOutcome.imported, reason: '${r.error}');
    return (await db.assetById(r.assetId!))!;
  }

  Iterable<String> methoden() => aufrufe.map((a) => a.method);

  Future<String> exportiere(AssetData a, Exportvorgabe v) =>
      ExportService(paths).exportAsset(a, ziel.path, vorgabe: v);

  final gross = Exportvorgabe.ausGroesse(Exportgroesse.gross, mitHdr: true);

  test('ein Foto mit Gain Map geht als JPEG mit Gain Map hinaus, mit Datum '
      'und Kamera, ohne Ort', () async {
    final roh = await importiere('iso.jpg');
    expect(roh.hatGainMap, isTrue);
    await (db.update(db.assets)..where((t) => t.id.equals(roh.id))).write(
      AssetsCompanion(
        fileCreatedAt: Value(DateTime(2026, 7, 4, 18, 30, 5)),
        cameraMake: const Value('Beispielkamera'),
        latitude: const Value(51.3),
        longitude: const Value(12.4),
      ),
    );
    final a = (await db.assetById(roh.id))!;

    final name = await exportiere(a, gross);

    expect(p.extension(name), '.jpg');
    final bytes = File(p.join(ziel.path, name)).readAsBytesSync();
    expect(await jpegHatGainMap(bytes), isTrue);
    expect(methoden(), contains('convertToJpegWithGainMap'));
    expect(methoden(), isNot(contains('convertToJpeg')));
    final hdr = aufrufe.firstWhere(
      (a) => a.method == 'convertToJpegWithGainMap',
    );
    expect((hdr.arguments as Map)['maxDimension'], 4096);

    final exif = img.decodeJpg(bytes)!.exif;
    expect(exif.exifIfd['DateTimeOriginal']?.toString(), '2026:07:04 18:30:05');
    expect(exif.imageIfd.make, 'Beispielkamera');
    expect(exif.gpsIfd.isEmpty, isTrue, reason: 'gerendert ohne Ort');
  });

  test('ohne den Schalter bleibt es beim SDR-Weg', () async {
    final a = await importiere('iso.jpg');
    await exportiere(a, Exportvorgabe.ausGroesse(Exportgroesse.gross));
    expect(methoden(), isNot(contains('convertToJpegWithGainMap')));
    expect(methoden(), contains('convertToJpeg'));
  });

  test(
    'ein Foto ohne Gain Map und ein entwickeltes gehen den SDR-Weg',
    () async {
      await exportiere(await importiere('ohne.jpg'), gross);
      expect(methoden(), isNot(contains('convertToJpegWithGainMap')));

      final a = await importiere('iso.jpg');
      final entwickelt = paths.developedRelativePath(a.id);
      paths.absolute(entwickelt)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(probe('ohne.jpg'));
      await (db.update(db.assets)..where((t) => t.id.equals(a.id))).write(
        AssetsCompanion(developedRelativePath: Value(entwickelt)),
      );
      await exportiere((await db.assetById(a.id))!, gross);
      expect(methoden(), isNot(contains('convertToJpegWithGainMap')));
    },
  );

  test('mit einem Ausgabeprofil, das umrechnet, wird SDR gerendert', () async {
    await (await Farbverwaltung.fuer(
      paths,
    )).speichern(const Farbeinstellungen(ausgabe: 'p3'));
    await exportiere(await importiere('iso.jpg'), gross);
    expect(methoden(), isNot(contains('convertToJpegWithGainMap')));
    expect(methoden(), contains('convertToJpeg'));
  });

  test('liefert der Wandler nichts oder ein JPEG ohne Gain Map, rendert der '
      'Export wie bisher', () async {
    final a = await importiere('iso.jpg');
    hdrAntwort = null;
    await exportiere(a, gross);
    expect(methoden(), contains('convertToJpeg'));

    aufrufe.clear();
    hdrAntwort = probe('ohne.jpg');
    final name = await exportiere(a, gross);
    expect(methoden(), containsAllInOrder(['convertToJpegWithGainMap']));
    expect(methoden(), contains('convertToJpeg'));
    expect(
      File(p.join(ziel.path, name)).existsSync(),
      isTrue,
      reason: 'das SDR-JPEG geht trotzdem hinaus',
    );
  });

  test('der Schalter wirkt nur, wo nichts neu kodiert', () {
    expect(gross.mitHdr, isTrue);
    expect(
      Exportvorgabe.ausGroesse(Exportgroesse.original, mitHdr: true).mitHdr,
      isFalse,
      reason: 'das Original wird kopiert und behält seine Gain Map ohnehin',
    );
    expect(
      Exportvorgabe.ausGroesse(Exportgroesse.raw16, mitHdr: true).mitHdr,
      isFalse,
    );
    expect(
      const Exportvorgabe(
        nachJpeg: true,
        metadatenEntfernen: true,
        mitHdr: true,
      ).mitHdr,
      isFalse,
    );
    expect(
      const Exportvorgabe(
        nachJpeg: true,
        gesichterVerdecken: true,
        mitHdr: true,
      ).mitHdr,
      isFalse,
    );
    expect(
      const Exportvorgabe(
        nachJpeg: true,
        wasserzeichen: Wasserzeichen(text: 'Probe'),
        mitHdr: true,
      ).mitHdr,
      isFalse,
    );
  });

  test(
    'der Dialog fragt nur, wo der Wandler eine Gain Map schreiben kann',
    () async {
      expect(await NativeImageConverter.kannGainMapSchreiben(), isTrue);
      NativeImageConverter.kanalFuerTests = false;
      expect(await NativeImageConverter.kannGainMapSchreiben(), isFalse);
    },
  );
}
