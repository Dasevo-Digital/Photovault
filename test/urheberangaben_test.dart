import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:exif/exif.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/beilagenangaben.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/jpeg_angaben.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/urheberangaben.dart';
import 'package:kern/services/xmp_lesen.dart';
import 'package:kern/services/xmp_writer.dart';
import 'package:path/path.dart' as p;

/// Urheber und Copyright (#542): Was die Datei nennt, bleibt; wo nichts
/// steht, füllt die Vorlage der Bibliothek – die einer Kameravorgabe vor
/// der allgemeinen, `{jahr}` aus dem Aufnahmedatum. Exportiert gehen die
/// Angaben ins EXIF und in die XMP-Beilage, und von dort wieder herein.
void main() {
  late Directory wurzel;
  late Directory eingang;
  late AppDatabase db;
  late StoragePaths paths;
  late ImportService importer;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_urheber_');
    eingang = Directory(p.join(wurzel.path, 'eingang'))..createSync();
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

  /// Ein kleines JPEG mit den gegebenen EXIF-Angaben. [farbe] macht
  /// Dateien mit gleichen Angaben verschieden – sonst wäre die zweite ein
  /// Duplikat.
  Uint8List jpeg({
    String? artist,
    String? copyright,
    String? make,
    String? model,
    String? aufgenommen,
    int farbe = 0,
  }) {
    final bild = img.Image(width: 16, height: 16)
      ..clear(img.ColorRgb8(farbe, 90, 140));
    final roh = img.encodeJpg(bild);
    final exif = img.ExifData();
    if (make != null) exif.imageIfd.make = make;
    if (model != null) exif.imageIfd.model = model;
    if (artist != null) {
      exif.imageIfd['Artist'] = img.IfdValueAscii.list(utf8.encode(artist));
    }
    if (copyright != null) {
      exif.imageIfd['Copyright'] = img.IfdValueAscii.list(
        utf8.encode(copyright),
      );
    }
    if (aufgenommen != null) {
      exif.exifIfd['DateTimeOriginal'] = img.IfdValueAscii(aufgenommen);
    }
    return img.injectJpgExif(roh, exif) ?? roh;
  }

  /// [jpeg] mit einem eingebetteten XMP-Paket, wie Lightroom es schreibt.
  Uint8List mitXmp(Uint8List jpeg, String xmp) {
    final inhalt = [
      ...latin1.encode('http://ns.adobe.com/xap/1.0/\u0000'),
      ...utf8.encode(xmp),
    ];
    final laenge = inhalt.length + 2;
    return Uint8List.fromList([
      0xFF, 0xD8, 0xFF, 0xE1, laenge >> 8, laenge & 0xFF, //
      ...inhalt,
      ...jpeg.sublist(2),
    ]);
  }

  const xmpMitUrheber =
      '<x:xmpmeta xmlns:x="adobe:ns:meta/">'
      '<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">'
      '<rdf:Description rdf:about="" '
      'xmlns:dc="http://purl.org/dc/elements/1.1/">'
      '<dc:creator><rdf:Seq><rdf:li>Lena Beispiel</rdf:li>'
      '<rdf:li>Tom Beispiel</rdf:li></rdf:Seq></dc:creator>'
      '<dc:rights><rdf:Alt><rdf:li xml:lang="de">© Lena (deutsch)</rdf:li>'
      '<rdf:li xml:lang="x-default">© Lena Beispiel</rdf:li>'
      '</rdf:Alt></dc:rights>'
      '</rdf:Description></rdf:RDF></x:xmpmeta>';

  Future<AssetData> importiere(String name, Uint8List bytes) async {
    final datei = File(p.join(eingang.path, name))..writeAsBytesSync(bytes);
    final ergebnis = await importer.importFile(datei.path);
    expect(ergebnis.outcome, ImportOutcome.imported, reason: ergebnis.error);
    return (await db.assetsByIds([ergebnis.assetId!])).single;
  }

  Future<void> vorlage(String? urheber, String? rechte) => db.fuehreAus(
    UrhebervorlageSetzen(Urheberangaben.bereinigt(urheber, rechte)),
  );

  Future<void> kameravorgabe(String urheber, String rechte) => db.fuehreAus(
    KameravorgabeSpeichern(
      CameraPresetsCompanion.insert(
        id: 'k1',
        cameraMake: 'Canon',
        cameraModel: 'Canon EOS R10',
        urheber: Value(urheber),
        rechte: Value(rechte),
      ),
    ),
  );

  group('Vorlage', () {
    test('{jahr} und {year} werden zum Aufnahmejahr, leer heisst nichts', () {
      const v = Urheberangaben(urheber: 'Max', rechte: '© {jahr} Max, {year}');
      expect(
        v.fuerJahr(2019),
        const Urheberangaben(urheber: 'Max', rechte: '© 2019 Max, 2019'),
      );
      expect(Urheberangaben.bereinigt('  ', '\n'), Urheberangaben.keine);
      expect(Urheberangaben.bereinigt(' Max ', null).urheber, 'Max');
      expect(
        Urheberangaben.bereinigt('x' * 2000, null).urheber!.length,
        Urheberangaben.hoechstensZeichen,
      );
    });

    test('eine Kameravorgabe ersetzt die allgemeine ganz', () {
      const v = Urhebervorlagen(
        Urheberangaben(urheber: 'Max', rechte: '© {jahr} Max'),
        {('Canon', 'EOS R10'): Urheberangaben(urheber: 'Anna')},
      );
      expect(
        v.fuer('Canon', 'EOS R10', 2020),
        const Urheberangaben(urheber: 'Anna'),
        reason: 'kein „© Max“ neben „Anna“',
      );
      expect(v.fuer('Sony', 'A7', 2020).rechte, '© 2020 Max');
      expect(v.fuer(null, null, 2020).urheber, 'Max');
    });
  });

  group('Import', () {
    test('was die Datei nennt, bleibt – auch mit Vorlage', () async {
      await vorlage('Max', '© {jahr} Max');
      final a = await importiere(
        'eigen.jpg',
        jpeg(artist: 'Łukasz Müller', copyright: '© 2018 Łukasz Müller'),
      );
      expect((a.urheber, a.rechte), ('Łukasz Müller', '© 2018 Łukasz Müller'));
    });

    test('ohne Angabe kommt die Vorlage, mit dem Jahr der Aufnahme', () async {
      await vorlage('Max', '© {jahr} Max');
      final a = await importiere(
        'ohne.jpg',
        jpeg(aufgenommen: '2019:05:04 10:00:00'),
      );
      expect((a.urheber, a.rechte), ('Max', '© 2019 Max'));
    });

    test('ohne Vorlage und ohne Angabe bleibt beides leer', () async {
      final a = await importiere('leer.jpg', jpeg());
      expect((a.urheber, a.rechte), (null, null));
    });

    test('die Kameravorgabe geht der allgemeinen Vorlage vor', () async {
      await vorlage('Max', '© {jahr} Max');
      await kameravorgabe('Anna', '© {jahr} Anna');
      final canon = await importiere(
        'canon.jpg',
        jpeg(
          make: 'Canon',
          model: 'Canon EOS R10',
          aufgenommen: '2021:07:01 12:00:00',
        ),
      );
      final andere = await importiere(
        'andere.jpg',
        jpeg(
          make: 'Sony',
          model: 'ILCE-7',
          aufgenommen: '2021:07:01 12:00:00',
          farbe: 50,
        ),
      );
      expect((canon.urheber, canon.rechte), ('Anna', '© 2021 Anna'));
      expect((andere.urheber, andere.rechte), ('Max', '© 2021 Max'));
    });

    test(
      'nennt die Datei nur den Urheber, kommt kein Copyright dazu',
      () async {
        // Die Vorlage spricht für den Besitzer der Bibliothek, die Datei
        // womöglich für jemand anderen.
        await vorlage('Max', '© {jahr} Max');
        final a = await importiere('nur_urheber.jpg', jpeg(artist: 'Anna'));
        expect((a.urheber, a.rechte), ('Anna', null));
      },
    );

    test('ohne EXIF zählt das eingebettete XMP', () async {
      await vorlage('Max', '© {jahr} Max');
      final a = await importiere(
        'lightroom.jpg',
        mitXmp(jpeg(), xmpMitUrheber),
      );
      expect(
        (a.urheber, a.rechte),
        ('Lena Beispiel, Tom Beispiel', '© Lena Beispiel'),
      );
    });
  });

  group('Beilage', () {
    test('über den Text eines Uploads hin und zurück', () {
      const b = Beilagenangaben(sterne: 3, urheber: 'Anna', rechte: '© Anna');
      final zurueck = Beilagenangaben.ausText(b.alsText())!;
      expect((zurueck.urheber, zurueck.rechte), ('Anna', '© Anna'));
      // Zu lang für die Kopfzeile: Die Angaben fallen weg, nicht der
      // Upload.
      final lang = Beilagenangaben(sterne: 4, rechte: 'x' * 5000);
      final kurz = Beilagenangaben.ausText(lang.alsText())!;
      expect((kurz.sterne, kurz.rechte), (4, null));
    });

    test('ersetzt, was der Import aus der Vorlage nahm', () async {
      await vorlage('Max', '© {jahr} Max');
      final a = await importiere('mit_beilage.jpg', jpeg());
      expect(a.urheber, 'Max');
      final beilage = parseXmpContent(xmpMitUrheber)!.alsBeilage;
      await beilage.wendeAn(db, a.id);
      final danach = (await db.assetsByIds([a.id])).single;
      expect(
        (danach.urheber, danach.rechte),
        ('Lena Beispiel, Tom Beispiel', '© Lena Beispiel'),
      );
    });

    test('nennt sie nur einen Urheber, fällt die Vorlage ganz weg', () async {
      await vorlage('Max', '© {jahr} Max');
      final a = await importiere('nur_name.jpg', jpeg());
      await const Beilagenangaben(urheber: 'Anna').wendeAn(db, a.id);
      final danach = (await db.assetsByIds([a.id])).single;
      expect((danach.urheber, danach.rechte), ('Anna', null));
    });
  });

  group('Export', () {
    Future<AssetData> mitAngaben(String urheber, String rechte) async {
      final a = await importiere('export.jpg', jpeg());
      await db.fuehreAus(
        UrheberangabenSetzen([
          a.id,
        ], Urheberangaben(urheber: urheber, rechte: rechte)),
      );
      return (await db.assetsByIds([a.id])).single;
    }

    test('die XMP-Beilage trägt dc:creator und dc:rights, und sie kommen '
        'wieder herein', () async {
      final a = await mitAngaben('Łukasz <Müller> & Co', '© 2024 Łukasz');
      final xmp = buildXmpPacket(a, const []);
      expect(xmp, contains('<dc:creator>'));
      expect(xmp, contains('xml:lang="x-default"'));
      final gelesen = parseXmpContent(xmp)!;
      expect(
        (gelesen.urheber, gelesen.rechte),
        ('Łukasz <Müller> & Co', '© 2024 Łukasz'),
      );
    });

    test('ohne Angaben steht nichts davon in der Beilage', () async {
      final a = await importiere('ohne_export.jpg', jpeg());
      final xmp = buildXmpPacket(a, const []);
      expect(xmp, isNot(contains('dc:creator')));
      expect(xmp, isNot(contains('dc:rights')));
    });

    test('ein gerendertes JPEG trägt Artist und Copyright, auch mit '
        'Umlauten', () async {
      final a = await mitAngaben('Łukasz Müller', '© 2024 Łukasz Müller');
      final aus = mitAufnahmeangaben(
        img.encodeJpg(img.Image(width: 8, height: 8)),
        a,
      );
      final tags = await readExifFromBytes(aus);
      expect(
        urheberAusExif(tags),
        const Urheberangaben(
          urheber: 'Łukasz Müller',
          rechte: '© 2024 Łukasz Müller',
        ),
      );
    });

    test('Latin-1 aus einer Kamera wird trotzdem gelesen', () async {
      final roh = img.encodeJpg(img.Image(width: 8, height: 8));
      final exif = img.ExifData()
        ..imageIfd['Artist'] = img.IfdValueAscii.list(latin1.encode('Jörg'));
      final tags = await readExifFromBytes(img.injectJpgExif(roh, exif)!);
      expect(urheberAusExif(tags).urheber, 'Jörg');
    });
  });

  group('Auf vorhandene Fotos anwenden', () {
    Future<void> aufnahme(
      String id, {
      String? urheber,
      String? rechte,
      String? make,
      String? model,
      bool gesperrt = false,
    }) => db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: 'originals/$id.jpg',
            checksum: 'pruef-$id',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2017, 6, 1),
            importedAt: DateTime(2026),
            urheber: Value(urheber),
            rechte: Value(rechte),
            cameraMake: Value(make),
            cameraModel: Value(model),
            isLocked: Value(gesperrt),
          ),
        );

    Future<(String?, String?)> angaben(String id) async {
      final a = (await db.assetsByIds([id])).single;
      return (a.urheber, a.rechte);
    }

    test('füllt nur, was leer ist – und nichts Gesperrtes', () async {
      await aufnahme('leer');
      await aufnahme('eigen', urheber: 'Anna', rechte: '© Anna');
      await aufnahme('nur_rechte', rechte: 'CC BY 4.0');
      await aufnahme('gesperrt', gesperrt: true);
      await aufnahme('canon', make: 'Canon', model: 'Canon EOS R10');
      await vorlage('Max', '© {jahr} Max');
      await kameravorgabe('Lena', '© {jahr} Lena');

      expect(await db.fuehreAus(const UrhebervorlageAnwenden()), 2);
      expect(await angaben('leer'), ('Max', '© 2017 Max'));
      expect(await angaben('eigen'), ('Anna', '© Anna'));
      expect(await angaben('nur_rechte'), (null, 'CC BY 4.0'));
      expect(await angaben('gesperrt'), (null, null));
      expect(await angaben('canon'), ('Lena', '© 2017 Lena'));

      // Ein zweites Mal ändert nichts mehr.
      expect(await db.fuehreAus(const UrhebervorlageAnwenden()), 0);
    });

    test('ohne Vorlage geschieht nichts', () async {
      await aufnahme('leer');
      expect(await db.fuehreAus(const UrhebervorlageAnwenden()), 0);
      expect(await angaben('leer'), (null, null));
    });

    test('ein Gerät mit Server nimmt den Lauf nicht vorweg', () async {
      await aufnahme('leer');
      await vorlage('Max', '© {jahr} Max');
      db.umleitung = <T>(Befehl<T> b) => b.anwenden(db);
      addTearDown(() => db.umleitung = null);
      expect(await db.fuehreAus(const UrhebervorlageAnwenden()), 0);
      expect(await angaben('leer'), (null, null));
    });

    test('was die Dateien schon vor Schema 105 nannten, liest der Nachlauf '
        'zuerst ein', () async {
      final eigen = await importiere(
        'alt_eigen.jpg',
        jpeg(artist: 'Anna', copyright: '© Anna'),
      );
      final ohne = await importiere('alt_ohne.jpg', jpeg(farbe: 70));
      // Der Stand vor Schema 105: Niemand hat die Angaben gelesen.
      await db.customStatement(
        'UPDATE assets SET urheber = NULL, rechte = NULL',
      );
      await vorlage('Max', '© {jahr} Max');

      expect(await leseUrheberangabenNach(db, paths), 1);
      expect(await db.fuehreAus(const UrhebervorlageAnwenden()), 1);
      expect(await angaben(eigen.id), ('Anna', '© Anna'));
      expect((await angaben(ohne.id)).$1, 'Max');
    });
  });
}
