import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:exif/exif.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/exif_gps.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/export_service.dart';
import 'package:photo_vault/services/library_location.dart';
import 'package:photo_vault/services/secure_share_service.dart';
import 'package:photo_vault/state/library_state.dart';

/// **Eine Privatzone gibt den Ort nie hinaus (#542)** – auch nicht mit
/// „Ort mitgeben“ (#468) und auch nicht mit „Original“, das sonst Bit für
/// Bit kopiert. Ein Foto ausserhalb bleibt, wie es war.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths paths;
  late LibraryState library;
  late Directory ziel;
  var farbe = 0;

  /// Ein JPEG, das seinen Ort selbst im EXIF trägt – wie aus der Kamera.
  Uint8List jpeg(int r, double breite, double laenge) {
    final bild = img.Image(width: 8, height: 8);
    img.fill(bild, color: img.ColorRgb8(r, 0, 200));
    // Drei Brüche wie aus der Kamera; `setGpsLocation` schreibt eine
    // Kommazahl, die der Import nicht liest.
    img.IfdValueRational dms(double wert) {
      final grad = wert.floor();
      final minuten = ((wert - grad) * 60).floor();
      final sekunden = ((wert - grad) * 60 - minuten) * 60;
      return img.IfdValueRational(grad, 1)
        ..value.addAll(img.IfdValueRational(minuten, 1).value)
        ..value.addAll(
          img.IfdValueRational((sekunden * 10000).round(), 10000).value,
        );
    }

    bild.exif.gpsIfd
      ..['GPSLatitudeRef'] = img.IfdValueAscii('N')
      ..['GPSLatitude'] = dms(breite)
      ..['GPSLongitudeRef'] = img.IfdValueAscii('E')
      ..['GPSLongitude'] = dms(laenge);
    return Uint8List.fromList(img.encodeJpg(bild));
  }

  setUp(() async {
    farbe = 0;
    wurzel = Directory.systemTemp.createTempSync('pv_privatzone_');
    LibraryLocation.nutzeFuerTests(anker: wurzel);
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    library = LibraryState()
      ..db = db
      ..paths = paths;
    ziel = Directory(p.join(wurzel.path, 'ziel'))..createSync();
    // Der Bildwandler gibt zurück, was er bekommt (wie in
    // export_bearbeitung_test.dart).
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('photo_vault/image_convert'),
          (aufruf) async => switch (aufruf.method) {
            'convertToJpeg' => File(
              (aufruf.arguments as Map)['path'] as String,
            ).readAsBytesSync(),
            _ => null,
          },
        );
    // Zuhause in Kiel, 300 m, Privatzone.
    await db.fuehreAus(
      EigenenOrtSpeichern(
        ortId: 'o-heim',
        name: 'Zuhause',
        breite: 54.3201,
        laenge: 10.1287,
        radiusM: 300,
        angelegtAm: DateTime(2026, 12, 1),
        privatzone: true,
        zuhause: true,
      ),
    );
  });

  tearDown(() async {
    LibraryLocation.zuruecksetzenFuerTests();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('photo_vault/image_convert'),
          null,
        );
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<AssetData> foto(String name, double breite, double laenge) async {
    // Jedes Foto eine andere Farbe: gleiche Bytes wären ein Duplikat.
    final rein = File(p.join(wurzel.path, name))
      ..writeAsBytesSync(jpeg(farbe += 30, breite, laenge));
    final r = await ImportService(db, paths).importFile(rein.path);
    await (db.update(db.assets)..where((t) => t.id.equals(r.assetId!))).write(
      AssetsCompanion(
        latitude: Value(breite),
        longitude: Value(laenge),
        fileCreatedAt: Value(DateTime(2026, 11, 3, 9, 15, 2)),
      ),
    );
    return (await db.assetById(r.assetId!))!;
  }

  Future<({double? breite, String beilage})> lies(String name) async {
    final datei = File(p.join(ziel.path, name));
    final ort = parseExifGps(await readExifFromBytes(datei.readAsBytesSync()));
    final beilage = File(paths.xmpSidecarPath(datei.path));
    return (
      breite: ort?.latitude,
      beilage: beilage.existsSync() ? beilage.readAsStringSync() : '',
    );
  }

  test('„Original“ in der Zone: gerendert, ohne Ort in Bild und Beilage, '
      'mit Datum', () async {
    final a = await foto('heim.jpg', 54.3205, 10.1290);
    final export = ExportService(paths, library: library);
    expect(await export.imPrivatzone(a), isTrue);
    expect(
      parseExifGps(
        await readExifFromBytes(
          paths.absolute(a.relativePath).readAsBytesSync(),
        ),
      )?.latitude,
      closeTo(54.3205, 1e-5),
      reason: 'das Original trägt den Ort',
    );

    final name = await export.exportAsset(a, ziel.path);
    expect(p.extension(name), '.jpg');
    final aus = await lies(name);
    expect(aus.breite, isNull);
    expect(aus.beilage, isNot(contains('GPSLatitude')));
    final bild = img.decodeJpg(
      File(p.join(ziel.path, name)).readAsBytesSync(),
    )!;
    expect(
      bild.exif.exifIfd['DateTimeOriginal']?.toString(),
      '2026:11:03 09:15:02',
      reason: 'Aufnahmezeit bleibt, nur der Ort fällt weg',
    );
  });

  test('„Ort mitgeben“ gibt ihn ausserhalb mit, in der Zone nicht', () async {
    const vorgabe = Exportvorgabe(
      nachJpeg: true,
      maxKante: 2048,
      ortMitgeben: true,
    );
    final export = ExportService(paths, library: library);
    final drinnen = await export.exportAsset(
      await foto('heim.jpg', 54.3205, 10.1290),
      ziel.path,
      vorgabe: vorgabe,
    );
    final draussen = await export.exportAsset(
      await foto('hafen.jpg', 54.3600, 10.1500),
      ziel.path,
      vorgabe: vorgabe,
    );
    expect((await lies(drinnen)).breite, isNull);
    expect((await lies(drinnen)).beilage, isNot(contains('GPSLatitude')));
    expect((await lies(draussen)).breite, closeTo(54.36, 1e-5));
    expect((await lies(draussen)).beilage, contains('exif:GPSLatitude="54,'));
  });

  test('ein Foto ausserhalb geht als „Original“ Bit für Bit hinaus', () async {
    final a = await foto('hafen.jpg', 54.3600, 10.1500);
    final name = await ExportService(
      paths,
      library: library,
    ).exportAsset(a, ziel.path);
    expect(
      File(p.join(ziel.path, name)).readAsBytesSync(),
      paths.absolute(a.relativePath).readAsBytesSync(),
    );
    expect((await lies(name)).beilage, contains('exif:GPSLatitude="54,'));
  });

  test('ein Video in der Zone bleibt liegen statt mit Ort hinauszugehen; '
      'die Videohälfte eines Live Photos fragt nach ihrem Foto', () async {
    final bild = await foto('live.jpg', 54.3205, 10.1290);
    const relativ = 'originals/live.mov';
    paths.absolute(relativ)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(List<int>.generate(512, (i) => i % 251));
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'v1',
            originalFileName: 'live.mov',
            relativePath: relativ,
            checksum: 'c_v1',
            type: 'VIDEO',
            fileCreatedAt: DateTime(2026, 11, 3),
            importedAt: DateTime(2026, 11, 4),
            linkedAssetId: Value(bild.id),
          ),
        );
    final video = (await db.assetById('v1'))!;
    final export = ExportService(paths, library: library);
    expect(video.latitude, isNull);
    expect(await export.imPrivatzone(video), isTrue);
    await expectLater(
      export.exportAsset(video, ziel.path),
      throwsA(
        isA<OrtNichtEntfernbar>().having(
          (e) => e.dateiname,
          'dateiname',
          'live.mov',
        ),
      ),
    );
    expect(ziel.listSync(), isEmpty, reason: 'keine halbe Kopie am Ziel');
    await expectLater(
      export.zumWeitergeben(video, () async => ziel),
      throwsA(isA<OrtNichtEntfernbar>()),
    );
  });

  test('Weitergeben: in der Zone eine Fassung ohne Ort, sonst das Original; '
      'ohne Privatzone wieder das Original', () async {
    final heim = await foto('heim.jpg', 54.3205, 10.1290);
    final hafen = await foto('hafen.jpg', 54.3600, 10.1500);
    final export = ExportService(paths, library: library);
    var angelegt = 0;
    Future<Directory> ordner() async {
      angelegt++;
      return ziel;
    }

    final draussen = await export.zumWeitergeben(hafen, ordner);
    expect(draussen.ohneOrt, isFalse);
    expect(draussen.datei.path, paths.absolute(hafen.relativePath).path);
    expect(angelegt, 0, reason: 'ohne Zone kein Ordner für Kopien');

    final drinnen = await export.zumWeitergeben(heim, ordner);
    expect(drinnen.ohneOrt, isTrue);
    expect(angelegt, 1);
    expect(p.isWithin(ziel.path, drinnen.datei.path), isTrue);
    expect(
      parseExifGps(await readExifFromBytes(drinnen.datei.readAsBytesSync())),
      isNull,
    );
    expect(
      File(paths.xmpSidecarPath(drinnen.datei.path)).existsSync(),
      isFalse,
      reason: 'zum Weitergeben ohne Beilage',
    );

    // Den Schalter ausschalten: dasselbe Foto geht wieder als Original.
    final ort = (await db.alleEigenenOrte()).single;
    await db.fuehreAus(
      EigenenOrtSpeichern.von(ort.copyWith(privatzone: false)),
    );
    final wieder = await export.zumWeitergeben(heim, ordner);
    expect(wieder.ohneOrt, isFalse);
    expect(wieder.datei.path, paths.absolute(heim.relativePath).path);
  });

  test(
    'Paket zum sicheren Teilen: das Foto aus der Zone ohne Ort, das '
    'Video daraus bleibt draussen, das Foto von ausserhalb unverändert',
    () async {
      final heim = await foto('heim.jpg', 54.3205, 10.1290);
      final hafen = await foto('hafen.jpg', 54.3600, 10.1500);
      const relativ = 'originals/heim.mov';
      paths.absolute(relativ)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(List<int>.generate(512, (i) => i % 251));
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: 'v1',
              originalFileName: 'heim.mov',
              relativePath: relativ,
              checksum: 'c_v1',
              type: 'VIDEO',
              fileCreatedAt: DateTime(2026, 11, 3),
              importedAt: DateTime(2026, 11, 4),
              latitude: const Value(54.3205),
              longitude: const Value(10.1290),
            ),
          );
      final video = (await db.assetById('v1'))!;
      final paket = File(p.join(wurzel.path, 'paket.pvshare'));
      final teilen = SecureShareService(ExportService(paths, library: library));
      expect(
        await teilen.createPackage(
          [heim, video, hafen],
          paket,
          'eine-lange-passphrase',
        ),
        1,
        reason: 'ein Video ausgelassen',
      );

      final zielDb = AppDatabase(NativeDatabase.memory());
      addTearDown(zielDb.close);
      final zielPfade = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'empfaenger')),
      );
      final ergebnis = await teilen.importPackage(
        paket,
        'eine-lange-passphrase',
        ImportService(zielDb, zielPfade),
      );
      expect(ergebnis.imported, 2);
      final angekommen = {
        for (final a in await zielDb.watchTimeline().first)
          a.originalFileName: zielPfade
              .absolute(a.relativePath)
              .readAsBytesSync(),
      };
      expect(angekommen.keys, unorderedEquals(['heim.jpg', 'hafen.jpg']));
      expect(
        parseExifGps(await readExifFromBytes(angekommen['heim.jpg']!)),
        isNull,
      );
      expect(
        angekommen['hafen.jpg'],
        paths.absolute(hafen.relativePath).readAsBytesSync(),
      );

      // Nur das Video: kein Paket.
      await expectLater(
        teilen.createPackage([video], paket, 'eine-lange-passphrase'),
        throwsA(isA<OrtNichtEntfernbar>()),
      );
    },
  );

  test('die 16-Bit-Fassung aus dem RAW bleibt in der Zone liegen', () async {
    final a = await foto('heim.jpg', 54.3205, 10.1290);
    await expectLater(
      ExportService(
        paths,
        library: library,
      ).exportAsset(a, ziel.path, vorgabe: const Exportvorgabe(raw16: true)),
      throwsA(isA<OrtNichtEntfernbar>()),
    );
    expect(ziel.listSync(), isEmpty);
  });

  test('ohne Bibliothek gibt es keine Zone', () async {
    final a = await foto('heim.jpg', 54.3205, 10.1290);
    final export = ExportService(paths);
    expect(await export.imPrivatzone(a), isFalse);
  });
}
