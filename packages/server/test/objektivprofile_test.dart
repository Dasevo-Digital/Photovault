import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/lensfun_datenbank.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:test/test.dart';

/// Die Objektivprofile aus Lensfun (#792) auf dem Server: dieselben Regeln
/// wie in der App, die Angaben aus der Bibliothek.
///
/// Die Datenbank ist selbst geschrieben, im Format von Lensfun, mit
/// erfundenen Zahlen.
void main() {
  const xml = '''<?xml version="1.0" encoding="utf-8"?>
<lensdatabase version="2">
    <mount><name>Canon EF</name></mount>
    <camera>
        <maker>Canon</maker>
        <model>Canon EOS 5D Mark III</model>
        <mount>Canon EF</mount>
        <cropfactor>1</cropfactor>
    </camera>
    <camera>
        <maker>Sony</maker>
        <model>ILCE-7M3</model>
        <mount>Canon EF</mount>
        <cropfactor>1</cropfactor>
    </camera>
    <lens>
        <maker>Canon</maker>
        <model>Canon EF 24-105mm f/4L IS USM</model>
        <mount>Canon EF</mount>
        <cropfactor>1</cropfactor>
        <calibration>
            <distortion model="ptlens" focal="24" a="0.02" b="-0.05" c="0"/>
            <vignetting model="pa" focal="24" aperture="4" distance="1000" k1="-0.5" k2="-0.2" k3="-0.1"/>
        </calibration>
    </lens>
</lensdatabase>
''';

  late Directory ordner;
  late Serverobjektivprofile profile;
  late AppDatabase db;
  var nummer = 0;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_objektiv_');
    profile = Serverobjektivprofile.mit(LensfunDatenbank.ausXml([xml]));
    db = AppDatabase(NativeDatabase.memory());
  });
  tearDown(() async {
    await db.close();
    ordner.deleteSync(recursive: true);
  });

  Future<AssetData> aufnahme(
    String datei, {
    String kamera = 'Canon EOS 5D Mark III',
    String hersteller = 'Canon',
  }) async {
    final id = 'a${nummer++}';
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: datei,
            relativePath: 'originals/$datei',
            checksum: 'c_$id',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2026),
            importedAt: DateTime(2026),
            cameraMake: Value(hersteller),
            cameraModel: Value(kamera),
            lensModel: const Value('Canon EF 24-105mm f/4L IS USM'),
            focalLengthMm: const Value(24),
            fNumber: const Value(4),
          ),
        );
    return (await db.assetById(id))!;
  }

  File original(String name, [List<int> inhalt = const [1, 2, 3]]) =>
      File('${ordner.path}/$name')..writeAsBytesSync(inhalt);

  test('ein RAW mit bekannter Kamera bekommt das ganze Profil', () async {
    final p = await profile.suche(await aufnahme('x.cr2'), original('x.cr2'));
    expect(p, isNotNull);
    expect(p!.hatVerzeichnung, isTrue);
    expect(p.hatRandabdunklung, isTrue);
  });

  test('JPEG und HEIC hat die Kamera schon korrigiert', () async {
    for (final n in ['x.jpg', 'x.heic']) {
      expect(await profile.suche(await aufnahme(n), original(n)), isNull);
    }
  });

  test('eine unbekannte Kamera hat keins', () async {
    final a = await aufnahme('x.cr2', kamera: 'Canon EOS 1');
    expect(await profile.suche(a, original('x.cr2')), isNull);
  });

  test('ein Sony-RAW ohne eigene Korrekturdaten behält die Verzeichnung; '
      'eine unlesbare Datei gilt als ohne', () async {
    final a = await aufnahme('x.arw', kamera: 'ILCE-7M3', hersteller: 'Sony');
    final p = await profile.suche(a, original('x.arw'));
    expect(p!.hatVerzeichnung, isTrue);
  });

  test('ein Sony-RAW mit eigenen Korrekturdaten entzerrt der Wandler; vom '
      'Profil bleibt die Randabdunklung', () async {
    final a = await aufnahme('y.arw', kamera: 'ILCE-7M3', hersteller: 'Sony');
    final p = await profile.suche(a, original('y.arw', _sonyTiff()));
    expect(p!.hatVerzeichnung, isFalse);
    expect(p.hatRandabdunklung, isTrue);
  });

  test('ohne Dateien im Ordner der Modelle gibt es keine Profile', () async {
    final leer = Serverobjektivprofile(ordner);
    expect(await leer.datenbank(), isNull);
    expect(
      await leer.suche(await aufnahme('x.cr2'), original('x.cr2')),
      isNull,
    );
  });
}

/// Das Nötigste einer ARW-Datei mit Sonys Korrekturdaten: IFD0 mit dem
/// Verweis auf das Verzeichnis der Rohdaten (0x014A), dort
/// `DistortionCorrParams` (0x7037) – wie in test/objektivkorrektur_sony_test.dart
/// der App.
Uint8List _sonyTiff() {
  const stuetzwerte = [
    -7,
    -4,
    -22,
    -47,
    -97,
    -155,
    -234,
    -327,
    -453,
    -604,
    -798,
  ];
  final b = ByteData(256)
    ..setUint8(0, 0x49)
    ..setUint8(1, 0x49)
    ..setUint16(2, 42, Endian.little)
    ..setUint32(4, 8, Endian.little)
    ..setUint16(8, 1, Endian.little)
    ..setUint16(10, 0x014A, Endian.little)
    ..setUint16(12, 4, Endian.little)
    ..setUint32(14, 1, Endian.little)
    ..setUint32(18, 26, Endian.little)
    ..setUint32(22, 0, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 0x7037, Endian.little)
    ..setUint16(30, 8, Endian.little)
    ..setUint32(32, 17, Endian.little)
    ..setUint32(36, 64, Endian.little)
    ..setUint32(40, 0, Endian.little)
    ..setInt16(64, stuetzwerte.length, Endian.little);
  for (var i = 0; i < stuetzwerte.length; i++) {
    b.setInt16(66 + 2 * i, stuetzwerte[i], Endian.little);
  }
  return b.buffer.asUint8List();
}
