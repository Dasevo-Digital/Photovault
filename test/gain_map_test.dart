import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/bearbeitung_speichern.dart';
import 'package:kern/services/gain_map.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

/// HDR-Fotos mit Gain Map erkennen (#669): Apples Hilfsebene in HEIC und
/// JPEG, ISO 21496-1 in beiden, Ultra HDR von Android – und nichts bei
/// gewöhnlichen Fotos.
///
/// Die Dateien in test/fixtures/gain_map/ sind 64 × 48 Punkte gross und
/// mit ImageIO und Core Image erzeugt: `iso.*` über `kCIImageRepresentation
/// HDRImage` (ISO 21496-1, wie iOS 18), `apple.*` mit einer Hilfsebene
/// `kCGImageAuxiliaryDataTypeHDRGainMap` (wie iOS 14 bis 17), `ohne.*`
/// ohne Gain Map.
void main() {
  File probe(String name) => File('test/fixtures/gain_map/$name');

  group('erkennt', () {
    for (final name in ['iso.heic', 'apple.heic', 'iso.jpg', 'apple.jpg']) {
      test(name, () async {
        expect(await hatGainMap(probe(name)), isTrue);
      });
    }
    test('ein JPEG im Speicher', () async {
      expect(
        await jpegHatGainMap(await probe('apple.jpg').readAsBytes()),
        isTrue,
      );
      expect(
        await jpegHatGainMap(await probe('iso.jpg').readAsBytes()),
        isTrue,
      );
    });
    test('Ultra HDR: XMP im Namensraum hdr-gain-map im ersten Bild', () async {
      expect(await jpegHatGainMap(_jpegMitXmp(_ultraHdrXmp)), isTrue);
    });
  });

  group('nicht', () {
    for (final name in ['ohne.heic', 'ohne.jpg']) {
      test(name, () async {
        expect(await hatGainMap(probe(name)), isFalse);
      });
    }
    test('ein XMP ohne Gain Map', () async {
      expect(
        await jpegHatGainMap(_jpegMitXmp('<x:xmpmeta>dc:creator</x:xmpmeta>')),
        isFalse,
      );
    });
    test('eine abgeschnittene, leere oder fehlende Datei', () async {
      final temp = await Directory.systemTemp.createTemp('pv_gainmap_');
      addTearDown(() => temp.delete(recursive: true));
      final voll = await probe('apple.jpg').readAsBytes();
      // Bis ins MPF hinein: das zweite Bild fehlt.
      final halb = File(p.join(temp.path, 'halb.jpg'))
        ..writeAsBytesSync(voll.sublist(0, 900));
      expect(await hatGainMap(halb), isFalse);
      final leer = File(p.join(temp.path, 'leer.heic'))..writeAsBytesSync([]);
      expect(await hatGainMap(leer), isFalse);
      expect(await hatGainMap(File(p.join(temp.path, 'fort.jpg'))), isFalse);
      final muell = File(p.join(temp.path, 'muell.heic'))
        ..writeAsBytesSync(List.generate(5000, (i) => i * 7 % 256));
      expect(await hatGainMap(muell), isFalse);
    });
    test('ein MPF, dessen zweites Bild hinter dem Ende liegen soll', () async {
      final b = await probe('apple.jpg').readAsBytes();
      // Das zweite Bild abschneiden, das MPF bleibt.
      final ohneZweites = Uint8List.sublistView(b, 0, _ersteBildEnde(b));
      expect(await jpegHatGainMap(ohneZweites), isFalse);
    });
  });

  group('Import und Nachlauf', () {
    late Directory wurzel;
    late AppDatabase db;
    late StoragePaths paths;
    late ImportService importer;

    setUp(() async {
      wurzel = Directory.systemTemp.createTempSync('pv_gainmap_import_');
      paths = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'bibliothek')),
      );
      db = AppDatabase(NativeDatabase.memory());
      importer = ImportService(db, paths);
    });
    tearDown(() async {
      await db.close();
      wurzel.deleteSync(recursive: true);
    });

    Future<AssetData> importiere(String name) async {
      final quelle = File(p.join(wurzel.path, name));
      await probe(name).copy(quelle.path);
      final r = await importer.importFile(quelle.path);
      expect(r.outcome, ImportOutcome.imported, reason: '${r.error}');
      return (await db.assetById(r.assetId!))!;
    }

    test('der Import hält fest, ob eine Gain Map da ist', () async {
      expect((await importiere('iso.heic')).hatGainMap, isTrue);
      expect((await importiere('apple.jpg')).hatGainMap, isTrue);
      expect((await importiere('ohne.jpg')).hatGainMap, isFalse);
    });

    test('der Nachlauf trägt für ältere Fotos nach, was fehlt', () async {
      final mit = await importiere('apple.heic');
      final ohne = await importiere('ohne.heic');
      // Der Stand vor Schema 112: Niemand hat nachgesehen.
      await db.customStatement('UPDATE assets SET hat_gain_map = NULL');

      expect(await leseGainMapsNach(db, paths), 1);
      expect((await db.assetById(mit.id))!.hatGainMap, isTrue);
      expect((await db.assetById(ohne.id))!.hatGainMap, isFalse);
      // Ein zweiter Lauf findet nichts mehr zu tun.
      expect(await db.fotosOhneGainMapAngabe(), isEmpty);
    });

    test('eine Bearbeitung vom iPhone bringt ihre Gain Map mit, eine vom '
        'Rechner nicht; das Original als Variante behält seine', () async {
      final a = await importiere('iso.heic');
      final e = await speichereBearbeitung(
        db: db,
        paths: paths,
        asset: a,
        jpeg: await probe('apple.jpg').readAsBytes(),
      );
      expect((await db.assetById(a.id))!.hatGainMap, isTrue);
      expect((await db.assetById(e.original!))!.hatGainMap, isTrue);

      final b = await importiere('apple.heic');
      await speichereBearbeitung(
        db: db,
        paths: paths,
        asset: b,
        jpeg: await probe('ohne.jpg').readAsBytes(),
      );
      expect((await db.assetById(b.id))!.hatGainMap, isFalse);
    });

    test('fehlt die Datei, bleibt die Frage offen', () async {
      final a = await importiere('iso.jpg');
      await db.customStatement('UPDATE assets SET hat_gain_map = NULL');
      await paths.absolute(a.relativePath).delete();
      expect(await leseGainMapsNach(db, paths), 0);
      expect((await db.assetById(a.id))!.hatGainMap, isNull);
    });
  });
}

const _ultraHdrXmp =
    '<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF><rdf:Description '
    'xmlns:hdrgm="http://ns.adobe.com/hdr-gain-map/1.0/" hdrgm:Version="1.0"/>'
    '</rdf:RDF></x:xmpmeta>';

/// Ein JPEG-Kopf mit einem XMP-Block und einem leeren Bild dahinter.
Uint8List _jpegMitXmp(String xmp) {
  final inhalt = [
    ...ascii.encode('http://ns.adobe.com/xap/1.0/\u0000'),
    ...utf8.encode(xmp),
  ];
  final laenge = inhalt.length + 2;
  return Uint8List.fromList([
    0xFF, 0xD8, //
    0xFF, 0xE1, laenge >> 8, laenge & 0xFF, ...inhalt,
    0xFF, 0xDA, 0x00, 0x02,
    0xFF, 0xD9,
  ]);
}

/// Wo das erste Bild von [b] endet: hinter dem ersten `FFD9`, das auf
/// die Bilddaten folgt.
int _ersteBildEnde(Uint8List b) {
  var sos = 2;
  while (!(b[sos] == 0xFF && b[sos + 1] == 0xDA)) {
    sos += 2 + (b[sos + 2] << 8 | b[sos + 3]);
  }
  for (var i = sos; i + 1 < b.length; i++) {
    if (b[i] == 0xFF && b[i + 1] == 0xD9) return i + 2;
  }
  return b.length;
}
