import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/beilagenangaben.dart';
import 'package:kern/services/import_plan.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/import_plan_screen.dart';
import 'package:photo_vault/services/lightroom_katalog.dart';
import 'package:photo_vault/services/umzugsquelle.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:sqlite3/sqlite3.dart' as roh;

/// Die Tabellen eines Lightroom-Classic-Katalogs, soweit der Umzug sie
/// liest, mit den Spalten, die veröffentlichte Beschreibungen nennen.
/// Erzeugt im Test – nie ein Katalog aus Lightroom.
const _schema = '''
CREATE TABLE Adobe_variablesTable (id_local INTEGER PRIMARY KEY, id_global UNIQUE NOT NULL, name, type, value NOT NULL DEFAULT '');
CREATE TABLE AgLibraryRootFolder (id_local INTEGER PRIMARY KEY, id_global UNIQUE NOT NULL, absolutePath UNIQUE NOT NULL DEFAULT '', name NOT NULL DEFAULT '', relativePathFromCatalog);
CREATE TABLE AgLibraryFolder (id_local INTEGER PRIMARY KEY, id_global UNIQUE NOT NULL, parentId INTEGER, pathFromRoot NOT NULL DEFAULT '', rootFolder INTEGER NOT NULL DEFAULT 0, visibility INTEGER);
CREATE TABLE AgLibraryFile (id_local INTEGER PRIMARY KEY, id_global UNIQUE NOT NULL, baseName NOT NULL DEFAULT '', extension NOT NULL DEFAULT '', folder INTEGER NOT NULL DEFAULT 0, idx_filename NOT NULL DEFAULT '', originalFilename NOT NULL DEFAULT '', sidecarExtensions);
CREATE TABLE Adobe_images (id_local INTEGER PRIMARY KEY, id_global UNIQUE NOT NULL, captureTime, colorLabels NOT NULL DEFAULT '', copyName, fileFormat NOT NULL DEFAULT 'unset', masterImage INTEGER, orientation, pick NOT NULL DEFAULT 0, rating, rootFile INTEGER NOT NULL DEFAULT 0, touchCount NOT NULL DEFAULT 0, touchTime NOT NULL DEFAULT 0);
CREATE TABLE AgLibraryKeyword (id_local INTEGER PRIMARY KEY, id_global UNIQUE NOT NULL, dateCreated NOT NULL DEFAULT '', genealogy NOT NULL DEFAULT '', imageCountCache DEFAULT -1, includeOnExport INTEGER NOT NULL DEFAULT 1, includeParents INTEGER NOT NULL DEFAULT 1, includeSynonyms INTEGER NOT NULL DEFAULT 1, keywordType, lastApplied, lc_name, name, parent INTEGER);
CREATE TABLE AgLibraryKeywordImage (id_local INTEGER PRIMARY KEY, image INTEGER NOT NULL DEFAULT 0, tag INTEGER NOT NULL DEFAULT 0);
CREATE TABLE AgLibraryCollection (id_local INTEGER PRIMARY KEY, creationId NOT NULL DEFAULT '', genealogy NOT NULL DEFAULT '', imageCount, name NOT NULL DEFAULT '', parent INTEGER, systemOnly NOT NULL DEFAULT '');
CREATE TABLE AgLibraryCollectionImage (id_local INTEGER PRIMARY KEY, collection INTEGER NOT NULL DEFAULT 0, image INTEGER NOT NULL DEFAULT 0, pick NOT NULL DEFAULT 0, positionInCollection);
CREATE TABLE AgLibraryIPTC (id_local INTEGER PRIMARY KEY, altTextAccessibility, caption, copyright, extDescrAccessibility, image INTEGER NOT NULL DEFAULT 0);
CREATE TABLE Adobe_AdditionalMetadata (id_local INTEGER PRIMARY KEY, id_global UNIQUE NOT NULL, image INTEGER, xmp NOT NULL DEFAULT '');
''';

const _xmpText =
    '<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF '
    'xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"><rdf:Description '
    'xmlns:exif="http://ns.adobe.com/exif/1.0/" '
    'exif:GPSLatitude="41,53.5N" exif:GPSLongitude="12,29.25E"/>'
    '</rdf:RDF></x:xmpmeta>';

const _xmpElemente =
    '<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF '
    'xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"><rdf:Description '
    'xmlns:exif="http://ns.adobe.com/exif/1.0/">'
    '<exif:GPSLatitude>48,8,0N</exif:GPSLatitude>'
    '<exif:GPSLongitude>11,34,30E</exif:GPSLongitude>'
    '</rdf:Description></rdf:RDF></x:xmpmeta>';

/// Wie Lightroom Classic ab 13 das XMP ablegt: vier Bytes Länge, dann zlib.
Uint8List _gepackt(String text) {
  final bytes = utf8.encode(text);
  final kopf = ByteData(4)..setUint32(0, bytes.length);
  return Uint8List.fromList([
    ...kopf.buffer.asUint8List(),
    ...ZLibEncoder().convert(bytes),
  ]);
}

void main() {
  late Directory temp;
  late String fotos;
  late String katalog;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_lightroom_test_');
    fotos = p.join(temp.path, 'Bilder');
    for (final (pfad, bytes) in [
      ('2019/Rom/a.jpg', [1, 2, 3]),
      ('2019/Rom/b.jpg', [4, 5, 6]),
      ('2020/c.jpg', [7, 8, 9]),
      ('2020/film.xyz', [0]),
    ]) {
      final f = File(p.joinAll([fotos, ...pfad.split('/')]));
      await f.parent.create(recursive: true);
      await f.writeAsBytes(bytes);
    }
    katalog = p.join(temp.path, 'Katalog', 'Lightroom Catalog.lrcat');
    await Directory(p.dirname(katalog)).create();
    final db = roh.sqlite3.open(katalog);
    try {
      db.execute(_schema);
      db.execute(
        'INSERT INTO Adobe_variablesTable (id_global, name, value) '
        "VALUES ('v1', 'Adobe_DBVersion', '1300025')",
      );
      db.execute(
        'INSERT INTO AgLibraryRootFolder '
        '(id_local, id_global, absolutePath, name, relativePathFromCatalog) '
        "VALUES (1, 'r1', ?, 'Bilder', '../Bilder/')",
        ['$fotos/'],
      );
      db.execute('''
        INSERT INTO AgLibraryFolder (id_local, id_global, pathFromRoot, rootFolder) VALUES
          (1, 'o1', '', 1), (2, 'o2', '2019/Rom/', 1), (3, 'o3', '2020/', 1),
          (4, 'o4', '../ausserhalb/', 1);
        INSERT INTO AgLibraryFile (id_local, id_global, baseName, extension, folder, idx_filename) VALUES
          (1, 'f1', 'a', 'jpg', 2, 'a.jpg'), (2, 'f2', 'b', 'jpg', 2, 'b.jpg'),
          (3, 'f3', 'c', 'jpg', 3, ''), (4, 'f4', 'fehlt', 'jpg', 3, 'fehlt.jpg'),
          (5, 'f5', 'film', 'xyz', 3, 'film.xyz'), (6, 'f6', 'x', 'jpg', 4, 'x.jpg');
        INSERT INTO Adobe_images (id_local, id_global, rootFile, rating, pick, colorLabels, masterImage, copyName) VALUES
          (10, 'i10', 1, 4, 1.0, 'Red', NULL, NULL),
          (11, 'i11', 2, 0, -1.0, 'Freigegeben', NULL, NULL),
          (12, 'i12', 3, NULL, 0, '', NULL, NULL),
          (13, 'i13', 4, 2, 0, 'Gelb', NULL, NULL),
          (14, 'i14', 1, 1, -1.0, 'Blue', 10, 'Schwarzweiss'),
          (15, 'i15', 99, 5, 0, '', NULL, NULL),
          (16, 'i16', 5, 3, 0, '', NULL, NULL),
          (17, 'i17', 6, 3, 0, '', NULL, NULL);
        INSERT INTO AgLibraryKeyword (id_local, id_global, name, parent, includeOnExport, includeParents, keywordType) VALUES
          (1, 'k1', NULL, NULL, 1, 1, NULL),
          (2, 'k2', 'Orte', 1, 1, 1, NULL),
          (3, 'k3', 'Italien', 2, 1, 1, NULL),
          (4, 'k4', 'Rom', 3, 1, 1, NULL),
          (5, 'k5', 'Privat', 1, 0, 1, NULL),
          (6, 'k6', 'Geheim', 5, 1, 1, NULL),
          (7, 'k7', 'Nur Blatt', 2, 1, 0, NULL),
          (8, 'k8', 'Oma', 1, 1, 1, 'person');
        INSERT INTO AgLibraryKeywordImage (image, tag) VALUES
          (10, 4), (11, 6), (12, 7), (14, 8);
        INSERT INTO AgLibraryIPTC (image, caption) VALUES
          (10, 'Am Forum'), (14, 'Beschreibung der Kopie');
        INSERT INTO AgLibraryCollection (id_local, name, creationId, parent, systemOnly) VALUES
          (20, 'Reisen', 'com.adobe.ag.library.group', NULL, 0),
          (21, 'Italien', 'com.adobe.ag.library.group', 20, 0),
          (22, 'Rom', 'com.adobe.ag.library.collection', 21, 0),
          (23, 'Best', 'com.adobe.ag.library.collection', NULL, 0),
          (24, 'Best', 'com.adobe.ag.library.collection', 20, 0),
          (25, 'Fünf Sterne', 'com.adobe.ag.library.smart_collection', NULL, 0),
          (26, 'quick collection', 'com.adobe.ag.library.collection', NULL, 1),
          (27, 'Fotobuch', 'com.adobe.ag.layout.book', NULL, 0),
          (28, 'Leer', 'com.adobe.ag.library.collection', NULL, 0);
        INSERT INTO AgLibraryCollectionImage (collection, image) VALUES
          (22, 10), (22, 11), (22, 13), (23, 12), (24, 14), (26, 12), (27, 12);
      ''');
      db.execute(
        'INSERT INTO Adobe_AdditionalMetadata (id_global, image, xmp) '
        "VALUES ('m10', 10, ?), ('m12', 12, ?)",
        [_xmpText, _gepackt(_xmpElemente)],
      );
    } finally {
      db.close();
    }
  });
  tearDown(() async {
    await temp.delete(recursive: true);
  });

  Future<String> pruefsumme(String pfad) async =>
      sha256.convert(await File(pfad).readAsBytes()).toString();

  test(
    'liest Fotos, Sterne, Farben, Flaggen, Schlagwörter, Beschreibung, '
    'Ort und Sammlungen aus einer Kopie – das Original bleibt unverändert',
    () async {
      final vorher = await pruefsumme(katalog);
      final geaendert = await File(katalog).lastModified();
      final k = await Umzugsquelle.leseLightroom(katalog);
      expect(await pruefsumme(katalog), vorher);
      expect(await File(katalog).lastModified(), geaendert);
      // SQLite legt neben dem Original nichts an.
      expect(
        Directory(p.dirname(katalog)).listSync().map((e) => p.basename(e.path)),
        ['Lightroom Catalog.lrcat'],
      );

      expect(k.version, '1300025');
      expect(k.wurzeln.single.name, 'Bilder');
      // 15 hat keinen Datei-Eintrag, 17 liegt ausserhalb des Stammordners.
      expect(k.ohneDatei, 2);
      expect(k.virtuelleKopien, 1);
      expect(k.intelligenteSammlungen, 1);
      expect(k.sonstigeSammlungen, 1);
      expect(k.unbekannteFarben, {'Freigegeben': 1});
      final je = {for (final f in k.fotos) f.id: f};
      expect(je.keys.toSet(), {10, 11, 12, 13, 16});

      final a = je[10]!;
      expect(a.teile, ['2019', 'Rom', 'a.jpg']);
      expect(a.sterne, 4);
      expect(a.farbe, 'red');
      expect(a.markiert, isTrue);
      expect(a.abgelehnt, isFalse);
      // Das Original zählt, nicht die Kopie mit Blau und Ablehnung.
      expect(a.beschreibung, 'Am Forum');
      // Wie im Export: Rom mit seinen Oberbegriffen, dazu Oma von der Kopie.
      expect(a.schlagwoerter.toSet(), {'Rom', 'Italien', 'Orte', 'Oma'});
      expect(a.breite, closeTo(41.891667, 1e-6));
      expect(a.laenge, closeTo(12.4875, 1e-6));

      final b = je[11]!;
      expect(b.abgelehnt, isTrue);
      expect(b.sterne, isNull);
      expect(b.farbe, isNull);
      // „Privat“ ist nicht für den Export bestimmt.
      expect(b.schlagwoerter, ['Geheim']);

      final c = je[12]!;
      expect(c.teile, ['2020', 'c.jpg'], reason: 'Grundname und Endung');
      expect(c.schlagwoerter, ['Nur Blatt']);
      expect(c.breite, closeTo(48.133333, 1e-6));
      expect(c.laenge, closeTo(11.575, 1e-6));
      expect(je[13]!.farbe, 'yellow');

      final sammlungen = {for (final s in k.sammlungen) s.id: s};
      expect(sammlungen.keys.toSet(), {22, 23, 24});
      expect(sammlungen[22]!.album, 'Rom');
      expect(sammlungen[22]!.ordner, 'Reisen / Italien');
      expect(sammlungen[22]!.fotos, 3);
      expect(sammlungen[23]!.album, 'Best');
      expect(sammlungen[23]!.ordner, isNull);
      expect(sammlungen[24]!.album, 'Best (Reisen)');
      expect(sammlungen[24]!.ordner, 'Reisen');
      // Die Kopie bringt ihr Foto in ihre Sammlung.
      expect(a.sammlungen.toSet(), {22, 24});
    },
  );

  test('ordnet die Dateien zu und zählt je Sammlung', () async {
    final k = await Umzugsquelle.leseLightroom(katalog);
    final q = await Umzugsquelle.ausLightroom(k, {1: fotos});
    addTearDown(q.schliesse);
    String pfad(String s) => p.joinAll([fotos, ...s.split('/')]);
    expect(q.dateien.toSet(), {
      pfad('2019/Rom/a.jpg'),
      pfad('2019/Rom/b.jpg'),
      pfad('2020/c.jpg'),
    });
    final lr = q.lightroom!;
    expect(lr.fotos, 5);
    expect(lr.gefunden, 3);
    expect(lr.fehlen, 1);
    expect(lr.nichtUnterstuetzt, 1);
    expect(lr.kopien, 1);
    final zahlen = {
      for (final s in lr.sammlungen) s.album: (s.gefunden, s.imKatalog),
    };
    expect(zahlen, {'Rom': (2, 3), 'Best': (1, 1), 'Best (Reisen)': (1, 1)});
    expect(q.markiert, {pfad('2019/Rom/a.jpg')});
    expect(q.abgewaehlt, {pfad('2019/Rom/b.jpg')});

    final a = q.beilagen[pfad('2019/Rom/a.jpg')]!;
    expect(a.alben.toSet(), {'Rom', 'Best (Reisen)'});
    expect(a.albumOrdner, {
      'Rom': 'Reisen / Italien',
      'Best (Reisen)': 'Reisen',
    });
    expect(a.sterne, 4);
    expect(a.favorit, isFalse, reason: 'Favoriten entscheidet der Plan');
    // Geht so, wie es der Server liest.
    final zurueck = Beilagenangaben.ausText(a.alsText())!;
    expect(zurueck.albumOrdner, a.albumOrdner);
    expect(q.beilagen[pfad('2019/Rom/b.jpg')]!.abgelehnt, isTrue);
  });

  // #661: Ist „JPEG neben Rohdateien als separate Fotos behandeln“ aus,
  // führt Lightroom RAW und JPEG als ein Foto, das JPEG nur in
  // `sidecarExtensions`. Es fiel still weg.
  group('RAW+JPEG als ein Foto', () {
    late String ordner;
    setUp(() async {
      ordner = p.join(fotos, '2022');
      await Directory(ordner).create();
      for (final (name, bytes) in [
        ('IMG_5.CR2', [41]),
        ('IMG_5.JPG', [42]),
        ('IMG_6.NEF', [43]),
        ('IMG_6.xmp', [44]),
      ]) {
        await File(p.join(ordner, name)).writeAsBytes(bytes);
      }
      roh.sqlite3.open(katalog)
        ..execute('''
          INSERT INTO AgLibraryFolder (id_local, id_global, pathFromRoot, rootFolder) VALUES
            (6, 'o6', '2022/', 1);
          INSERT INTO AgLibraryFile (id_local, id_global, baseName, extension, folder, idx_filename, sidecarExtensions) VALUES
            (9, 'f9', 'IMG_5', 'CR2', 6, 'IMG_5.CR2', 'JPG,xmp'),
            (10, 'f10', 'IMG_6', 'NEF', 6, 'IMG_6.NEF', 'xmp,JPG');
          INSERT INTO Adobe_images (id_local, id_global, rootFile, rating, pick, colorLabels) VALUES
            (20, 'i20', 9, 3, 1, 'Green'), (21, 'i21', 10, 2, -1, '');
          INSERT INTO AgLibraryCollectionImage (collection, image) VALUES (23, 20);
        ''')
        ..close();
    });

    test(
      'das JPEG kommt mit denselben Angaben mit und zählt in der Bilanz',
      () async {
        final k = await Umzugsquelle.leseLightroom(katalog);
        final je = {for (final f in k.fotos) f.id: f};
        expect(je[20]!.begleiter, ['IMG_5.JPG']);
        expect(je[21]!.begleiter, [
          'IMG_6.JPG',
        ], reason: 'das XMP ist kein Bild');
        expect(je[10]!.begleiter, isEmpty);

        final q = await Umzugsquelle.ausLightroom(k, {1: fotos});
        final raw = p.join(ordner, 'IMG_5.CR2'),
            jpg = p.join(ordner, 'IMG_5.JPG');
        expect(q.dateien, containsAll([raw, jpg, p.join(ordner, 'IMG_6.NEF')]));
        expect(q.dateien.where((d) => d.endsWith('.xmp')), isEmpty);
        expect(q.beilagen[jpg]!.alsMap(), q.beilagen[raw]!.alsMap());
        expect(q.beilagen[jpg]!.sterne, 3);
        expect(q.beilagen[jpg]!.farbe, 'green');
        expect(q.beilagen[jpg]!.alben, ['Best']);
        expect(q.markiert, containsAll([raw, jpg]));
        expect(q.abgewaehlt, contains(p.join(ordner, 'IMG_6.NEF')));

        final lr = q.lightroom!;
        expect(lr.fotos, 7);
        expect(lr.gefunden, 6, reason: 'drei wie bisher, zwei RAW, ein JPEG');
        expect(lr.begleiter, 1);
        expect(lr.fehlen, 2, reason: 'fehlt.jpg und das JPEG zu IMG_6');
        // Je Foto einmal: c.jpg und das Paar.
        final best = lr.sammlungen.firstWhere((s) => s.album == 'Best');
        expect((best.gefunden, best.imKatalog), (2, 2));
      },
    );

    test('in einem Stapel liegt das JPEG vor seiner Rohdatei; das Paar '
        'allein ist kein Stapel', () async {
      await File(p.join(ordner, 'IMG_7.CR2')).writeAsBytes([45]);
      await File(p.join(ordner, 'IMG_7.JPG')).writeAsBytes([46]);
      // 40: das Paar IMG_5 über c.jpg. 41: IMG_6, darunter fehlt.jpg.
      // 42: das Paar IMG_7 über film.xyz, das nicht mitkommt.
      roh.sqlite3.open(katalog)
        ..execute('''
          INSERT INTO AgLibraryFile (id_local, id_global, baseName, extension, folder, idx_filename, sidecarExtensions) VALUES
            (11, 'f11', 'IMG_7', 'CR2', 6, 'IMG_7.CR2', 'JPG');
          INSERT INTO Adobe_images (id_local, id_global, rootFile, rating, pick, colorLabels) VALUES
            (22, 'i22', 11, 0, 0, '');
          CREATE TABLE AgLibraryFolderStackImage (id_local INTEGER PRIMARY KEY, collapsed INTEGER NOT NULL DEFAULT 0, image INTEGER NOT NULL DEFAULT 0, position NOT NULL DEFAULT '', stack INTEGER NOT NULL DEFAULT 0);
          INSERT INTO AgLibraryFolderStackImage (image, position, stack) VALUES
            (20, '1', 40), (12, '2', 40),
            (21, '1', 41), (13, '2', 41),
            (22, '1', 42), (16, '2', 42);
        ''')
        ..close();
      final k = await Umzugsquelle.leseLightroom(katalog);
      final q = await Umzugsquelle.ausLightroom(k, {1: fotos});
      String summe(String name) => sha256
          .convert(File(p.join(ordner, name)).readAsBytesSync())
          .toString();
      final raw = q.beilagen[p.join(ordner, 'IMG_5.CR2')]!.stapel!;
      final jpg = q.beilagen[p.join(ordner, 'IMG_5.JPG')]!.stapel!;
      final c = q.beilagen[p.join(fotos, '2020', 'c.jpg')]!.stapel!;
      expect({raw.id, jpg.id, c.id}, hasLength(1));
      expect(raw.titel, summe('IMG_5.JPG'));
      expect(raw.mitglieder, contains(summe('IMG_5.JPG')));
      expect(q.beilagen[p.join(ordner, 'IMG_6.NEF')]!.stapel, isNull);
      // Zwei Dateien, aber nur ein Foto aus Lightroom.
      expect(q.beilagen[p.join(ordner, 'IMG_7.CR2')]?.stapel, isNull);
      expect(q.beilagen[p.join(ordner, 'IMG_7.JPG')]?.stapel, isNull);
      expect(q.lightroom!.stapel, 1);
    });
  });

  // #661: Der Dateiname wurde getrimmt. ` IMG_1.jpg` und `IMG_1.jpg` im
  // selben Ordner waren dann eine Datei, und die mit Leerzeichen fehlte.
  test('Dateinamen bleiben, wie sie im Katalog stehen', () async {
    final ordner = p.join(fotos, '2021');
    await Directory(ordner).create();
    await File(p.join(ordner, ' IMG_1.jpg')).writeAsBytes([31]);
    await File(p.join(ordner, 'IMG_1.jpg')).writeAsBytes([32]);
    roh.sqlite3.open(katalog)
      ..execute('''
        INSERT INTO AgLibraryFolder (id_local, id_global, pathFromRoot, rootFolder) VALUES
          (5, 'o5', '2021/', 1);
        INSERT INTO AgLibraryFile (id_local, id_global, baseName, extension, folder, idx_filename) VALUES
          (7, 'f7', ' IMG_1', 'jpg', 5, ' IMG_1.jpg'),
          (8, 'f8', 'IMG_1', 'jpg', 5, 'IMG_1.jpg');
        INSERT INTO Adobe_images (id_local, id_global, rootFile, rating, pick, colorLabels) VALUES
          (18, 'i18', 7, 1, 0, ''), (19, 'i19', 8, 5, 0, '');
      ''')
      ..close();
    final k = await Umzugsquelle.leseLightroom(katalog);
    final je = {for (final f in k.fotos) f.id: f};
    expect(je[18]!.teile, ['2021', ' IMG_1.jpg']);
    expect(je[19]!.teile, ['2021', 'IMG_1.jpg']);
    final q = await Umzugsquelle.ausLightroom(k, {1: fotos});
    expect(q.beilagen[p.join(ordner, ' IMG_1.jpg')]!.sterne, 1);
    expect(q.beilagen[p.join(ordner, 'IMG_1.jpg')]!.sterne, 5);
    expect(q.lightroom!.fehlen, 1, reason: 'nur fehlt.jpg wie bisher');
  });

  test('findet einen verschobenen Stammordner neben dem Katalog', () async {
    final k = await Umzugsquelle.leseLightroom(katalog);
    final w = k.wurzeln.single;
    expect(await w.vermuteterOrt(katalog), '$fotos/');
    // Liegt der alte Ort nicht mehr vor, hilft der Weg vom Katalog aus.
    final anders = LightroomWurzel(
      id: w.id,
      name: w.name,
      absolut: p.join(temp.path, 'gibt es nicht'),
      relativ: w.relativ,
    );
    expect(await anders.vermuteterOrt(katalog), fotos);
    final weg = LightroomWurzel(
      id: w.id,
      name: w.name,
      absolut: p.join(temp.path, 'gibt es nicht'),
    );
    expect(await weg.vermuteterOrt(katalog), isNull);
    final q = await Umzugsquelle.ausLightroom(k, {});
    expect(q.dateien, isEmpty);
    expect(q.lightroom!.uebersprungeneOrdner, ['Bilder']);
    expect(q.lightroom!.fehlen, 5);
  });

  test('liest festgeschriebene Änderungen aus dem WAL mit', () async {
    final offen = roh.sqlite3.open(katalog);
    addTearDown(offen.close);
    offen.execute('PRAGMA journal_mode = WAL');
    offen.execute('PRAGMA wal_autocheckpoint = 0');
    offen.execute('UPDATE Adobe_images SET rating = 5 WHERE id_local = 12');
    expect(File('$katalog-wal').existsSync(), isTrue);
    final vorher = await pruefsumme(katalog);
    final walVorher = await pruefsumme('$katalog-wal');
    final k = await Umzugsquelle.leseLightroom(katalog);
    expect(k.fotos.firstWhere((f) => f.id == 12).sterne, 5);
    expect(await pruefsumme(katalog), vorher);
    expect(await pruefsumme('$katalog-wal'), walVorher);
  });

  test('verweigert einen Katalog, den Lightroom geöffnet hat', () async {
    await File('$katalog.lock').writeAsString('');
    await expectLater(
      Umzugsquelle.leseLightroom(katalog),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'Grund',
          'pv_lightroom_geoeffnet',
        ),
      ),
    );
  });

  // #661: Unter macOS gibt die Dateiwahl nur den Katalog frei. `typeSync`
  // meldet ein gesperrtes WAL wie ein fehlendes, und ein lesbares, aber
  // gesperrtes WAL scheiterte beim Kopieren mit der allgemeinen Meldung.
  group('Dateien neben dem Katalog (#661)', () {
    Future<void> sperre(String pfad) async {
      await Process.run('chmod', ['000', pfad]);
      addTearDown(() => Process.run('chmod', ['700', pfad]));
    }

    // Als root wirkt chmod nicht; dann gibt es nichts zu prüfen.
    Future<bool> wirktChmod() async {
      final probe = File(p.join(temp.path, 'probe'))..writeAsStringSync('x');
      await sperre(probe.path);
      try {
        probe.readAsStringSync();
        return false;
      } on FileSystemException {
        return true;
      }
    }

    test('unterscheidet „nicht da“ von „nicht zu sehen“', () async {
      if (!await wirktChmod()) return;
      final zu = Directory(p.join(temp.path, 'zu'))..createSync();
      File(p.join(zu.path, 'k.lrcat-wal')).writeAsStringSync('');
      expect(lightroomNebendatei('$katalog-wal'), Nebendatei.fehlt);
      expect(lightroomNebendatei(katalog), Nebendatei.vorhanden);
      await Process.run('chmod', ['000', zu.path]);
      try {
        expect(
          FileSystemEntity.typeSync(p.join(zu.path, 'k.lrcat-wal')),
          FileSystemEntityType.notFound,
          reason: 'So sah ein gesperrtes WAL bisher aus.',
        );
        expect(
          lightroomNebendatei(p.join(zu.path, 'k.lrcat-wal')),
          Nebendatei.unklar,
        );
      } finally {
        // Sonst lässt sich der Ordner beim Aufräumen nicht leeren.
        await Process.run('chmod', ['700', zu.path]);
      }
    }, skip: Platform.isWindows);

    test('ein WAL, das sich nicht lesen lässt, ist ein eigener Fehler, '
        'kein Lesen ohne WAL', () async {
      if (!await wirktChmod()) return;
      final offen = roh.sqlite3.open(katalog);
      addTearDown(offen.close);
      offen.execute('PRAGMA journal_mode = WAL');
      offen.execute('PRAGMA wal_autocheckpoint = 0');
      offen.execute('UPDATE Adobe_images SET rating = 5 WHERE id_local = 12');
      await sperre('$katalog-wal');
      await expectLater(
        Umzugsquelle.leseLightroom(katalog),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'Grund',
            'pv_lightroom_zugriff',
          ),
        ),
      );
    }, skip: Platform.isWindows);

    test('eine Sperre, die sich nicht lesen lässt, heisst trotzdem: '
        'Lightroom hat den Katalog offen', () async {
      if (!await wirktChmod()) return;
      await File('$katalog.lock').writeAsString('');
      await sperre('$katalog.lock');
      await expectLater(
        Umzugsquelle.leseLightroom(katalog),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'Grund',
            'pv_lightroom_geoeffnet',
          ),
        ),
      );
    }, skip: Platform.isWindows);
  });

  test('verweigert Dateien, die kein Katalog sind', () async {
    final keine = p.join(temp.path, 'keiner.lrcat');
    await File(keine).writeAsString('kein SQLite');
    final leer = p.join(temp.path, 'leer.lrcat');
    roh.sqlite3.open(leer)
      ..execute('CREATE TABLE x (y)')
      ..close();
    for (final f in [keine, leer]) {
      await expectLater(
        Umzugsquelle.leseLightroom(f),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'Grund',
            'pv_lightroom_katalog',
          ),
        ),
      );
    }
  });

  test('gepacktes XMP mit falscher Länge wird verworfen', () {
    final g = _gepackt(_xmpElemente);
    expect(lightroomXmp(g), _xmpElemente);
    final falsch = Uint8List.fromList(g)..[3] = g[3] + 1;
    expect(lightroomXmp(falsch), isNull);
    expect(xmpKoordinate('48,8.5S', breite: true), closeTo(-48.141667, 1e-6));
    expect(xmpKoordinate('48,8.5E', breite: true), isNull);
    expect(xmpKoordinate('200,0.0E', breite: false), isNull);
    expect(lightroomFarbe(' Grün '), 'green');
    expect(lightroomFarbe('Lila'), 'purple');
    expect(lightroomFarbe('Abgabe'), isNull);
  });

  group('in der Bibliothek', () {
    late AppDatabase db;
    late ImportService importe;
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      importe = ImportService(
        db,
        await StoragePaths.forTesting(Directory(p.join(temp.path, 'ziel'))),
      );
    });
    tearDown(() => db.close());

    test('Sammlungen werden Alben in Albenordnern', () async {
      final k = await Umzugsquelle.leseLightroom(katalog);
      final q = await Umzugsquelle.ausLightroom(k, {1: fotos});
      final dienst = ImportPlanDienst(db, importe);
      final plan = await dienst.erstelle(q.dateien);
      q.verbindeDubletten(plan);
      for (final e in plan.eintraege.where((e) => e.art == ImportPlanArt.neu)) {
        final b = q.beilagen[e.pfad] ?? const Beilagenangaben();
        await importe.importFile(
          e.pfad,
          erwarteteAngaben: e.angaben,
          beiEintrag: (id) => dienst.uebernehme(plan, e.mitBeilage(b), id),
        );
      }
      final ordner = {
        for (final o in await db.select(db.albumOrdner).get()) o.id: o.name,
      };
      expect(ordner.values.toSet(), {'Reisen / Italien', 'Reisen'});
      final alben = {
        for (final a in await db.select(db.albums).get())
          a.name: ordner[a.ordnerId],
      };
      expect(alben, {
        'Rom': 'Reisen / Italien',
        'Best': null,
        'Best (Reisen)': 'Reisen',
      });
      final rom = (await db.select(db.albums).get()).firstWhere(
        (a) => a.name == 'Rom',
      );
      final inRom = await (db.select(
        db.albumAssets,
      )..where((t) => t.albumId.equals(rom.id))).get();
      expect(inRom.length, 2);
      final a = (await db.select(db.assets).get()).firstWhere(
        (x) => x.originalFileName == 'a.jpg',
      );
      expect(a.rating, 4);
      expect(a.colorLabel, 'red');
      expect(a.description, 'Am Forum');
      expect(a.latitude, closeTo(41.891667, 1e-6));
      expect(a.isFavorite, isFalse);
    });

    // Die Fotos kommen einzeln an, auf dem Server womöglich in anderer
    // Reihenfolge: Das Ergebnis darf davon nicht abhängen.
    for (final rueckwaerts in [false, true]) {
      test('Stapel bleiben Stapel, oben das oberste '
          '(${rueckwaerts ? 'unten zuerst' : 'oben zuerst'})', () async {
        roh.sqlite3.open(katalog)
          ..execute('''
            CREATE TABLE AgLibraryFolderStack (id_local INTEGER PRIMARY KEY, id_global UNIQUE NOT NULL, collapsed INTEGER NOT NULL DEFAULT 0, text NOT NULL DEFAULT '');
            CREATE TABLE AgLibraryFolderStackImage (id_local INTEGER PRIMARY KEY, collapsed INTEGER NOT NULL DEFAULT 0, image INTEGER NOT NULL DEFAULT 0, position NOT NULL DEFAULT '', stack INTEGER NOT NULL DEFAULT 0);
            INSERT INTO AgLibraryFolderStack (id_local, id_global) VALUES (30, 's30'), (31, 's31'), (32, 's32');
            INSERT INTO AgLibraryFolderStackImage (image, position, stack) VALUES
              (10, '2', 30), (14, '3', 30), (12, '1', 30),
              (11, '1', 31), (13, '2', 31),
              (16, '1', 0);
          ''')
          ..close();
        final k = await Umzugsquelle.leseLightroom(katalog);
        // 31 hat zwei Fotos im Katalog, aber nur eine Datei.
        expect(k.stapel, 2);
        final q = await Umzugsquelle.ausLightroom(k, {1: fotos});
        expect(q.lightroom!.stapel, 1);
        String pfad(String s) => p.joinAll([fotos, ...s.split('/')]);
        final sa = q.beilagen[pfad('2019/Rom/a.jpg')]!.stapel!;
        final sc = q.beilagen[pfad('2020/c.jpg')]!.stapel!;
        expect(sa.id, sc.id);
        expect(sa.titel, sc.titel);
        // c.jpg liegt oben und nennt a.jpg, a.jpg nennt das Titelbild.
        expect(sc.mitglieder, hasLength(1));
        expect(sc.mitglieder.single, isNot(sc.titel));
        expect(sa.mitglieder, [sc.titel]);
        expect(q.beilagen[pfad('2019/Rom/b.jpg')]!.stapel, isNull);
        expect(
          Beilagenangaben.ausText(
            q.beilagen[pfad('2019/Rom/a.jpg')]!.alsText(),
          )!.stapel!.alsMap(),
          sa.alsMap(),
        );

        final dienst = ImportPlanDienst(db, importe);
        final plan = await dienst.erstelle(q.dateien);
        var neu = plan.eintraege.where((e) => e.art == ImportPlanArt.neu);
        if (rueckwaerts) neu = neu.toList().reversed;
        for (final e in neu) {
          final b = q.beilagen[e.pfad] ?? const Beilagenangaben();
          await importe.importFile(
            e.pfad,
            erwarteteAngaben: e.angaben,
            beiEintrag: (id) => dienst.uebernehme(plan, e.mitBeilage(b), id),
          );
        }
        final je = {
          for (final x in await db.select(db.assets).get())
            x.originalFileName: x,
        };
        final a = je['a.jpg']!, c = je['c.jpg']!;
        expect(c.stackId, sc.id);
        expect(a.stackId, sc.id);
        expect(c.isStackCover, isTrue);
        expect(a.isStackCover, isFalse);
        expect(c.stackSize, 2);
        expect(je['b.jpg']!.stackId, isNull);
        // Was a.jpg in Lightroom trug, trägt jetzt das Titelbild – wie bei
        // jedem Stapeln; sonst verschwände es aus seinen Alben.
        expect(c.rating, 4);
        Future<Set<String>> albenVon(String id) async {
          final namen = {
            for (final x in await db.select(db.albums).get()) x.id: x.name,
          };
          return {
            for (final z in await (db.select(
              db.albumAssets,
            )..where((t) => t.assetId.equals(id))).get())
              namen[z.albumId]!,
          };
        }

        expect(await albenVon(c.id), {'Best', 'Rom', 'Best (Reisen)'});
        expect(await albenVon(a.id), isEmpty);
      });
    }

    test('wer schon in einem anderen Stapel liegt, bleibt dort', () async {
      final ids = <String>[];
      for (final (name, bytes) in [
        ('x.jpg', [21]),
        ('y.jpg', [22]),
        ('z.jpg', [23]),
      ]) {
        final f = File(p.join(temp.path, name));
        await f.writeAsBytes(bytes);
        ids.add((await importe.importFile(f.path)).assetId!);
      }
      await db.fuehreAus(
        SerieBilden('11111111-1111-1111-1111-111111111111', [
          ids[0],
          ids[1],
        ], ids[0]),
      );
      final summen = {
        for (final x in await db.select(db.assets).get()) x.id: x.checksum,
      };
      final s = Stapelangabe(
        id: '22222222-2222-2222-2222-222222222222',
        titel: summen[ids[2]],
        mitglieder: [summen[ids[1]]!],
      );
      await Beilagenangaben(stapel: s).wendeAn(db, ids[2]);
      expect((await db.assetById(ids[2]))!.stackId, isNull);
      expect(
        (await db.assetById(ids[1]))!.stackId,
        '11111111-1111-1111-1111-111111111111',
      );
    });

    test('ein bestehendes Album bleibt in seinem Ordner', () async {
      await db.fuehreAus(AlbumAnlegen('alt', 'Rom', DateTime(2026)));
      const b = Beilagenangaben(
        alben: ['Rom', 'Neu'],
        albumOrdner: {'Rom': 'Reisen', 'Neu': 'Reisen'},
      );
      final f = File(p.join(temp.path, 'x.jpg'));
      await f.writeAsBytes([9, 9, 9]);
      final id = (await importe.importFile(f.path)).assetId!;
      await b.wendeAn(db, id);
      // Zweimal: Der Ordner entsteht nur einmal.
      await const Beilagenangaben(
        alben: ['Zweites'],
        albumOrdner: {'Zweites': 'Reisen'},
      ).wendeAn(db, id);
      final alben = {
        for (final a in await db.select(db.albums).get()) a.name: a.ordnerId,
      };
      expect(alben['Rom'], isNull);
      expect(alben['Neu'], isNotNull);
      expect(alben['Zweites'], alben['Neu']);
      expect((await db.select(db.albumOrdner).get()).length, 1);
    });
  });

  test('Stapelangaben werden geprüft', () {
    final summe = 'a' * 64;
    expect(Stapelangabe.aus({'id': 'kein-uuid', 'titel': summe}), isNull);
    expect(
      Stapelangabe.aus({
        'id': '22222222-2222-2222-2222-222222222222',
        'mitglieder': ['zu kurz', 5],
      }),
      isNull,
    );
    final viele = Stapelangabe.aus({
      'id': '22222222-2222-2222-2222-222222222222',
      'titel': 'b' * 64,
      'mitglieder': [
        for (var i = 0; i < 30; i++) i.toRadixString(16).padLeft(64, '0'),
      ],
    })!;
    expect(viele.mitglieder.length, Stapelangabe.hoechstensMitglieder);
    // Fehlt der Platz, gehen Beschreibung, Urheber und Ordner vor dem Stapel.
    final b = Beilagenangaben(
      beschreibung: 'x' * 3000,
      urheber: 'u' * 900,
      stapel: viele,
    );
    final zurueck = Beilagenangaben.ausText(b.alsText())!;
    expect(zurueck.beschreibung, isNull);
    expect(zurueck.stapel!.alsMap(), viele.alsMap());
  });

  test('Albenordner fallen beim Hochladen zuletzt weg', () {
    final b = Beilagenangaben(
      sterne: 3,
      beschreibung: 'x' * 3000,
      alben: const ['Rom'],
      albumOrdner: {'Rom': 'o' * 200},
      urheber: 'u' * 900,
    );
    final text = Beilagenangaben.ausText(b.alsText())!;
    expect(text.beschreibung, isNull);
    expect(text.albumOrdner, {'Rom': 'o' * 200});
    final eng = Beilagenangaben(
      alben: [for (var i = 0; i < 18; i++) 'Album $i ${'a' * 150}'],
      albumOrdner: {
        for (var i = 0; i < 18; i++) 'Album $i ${'a' * 150}': 'Ordner $i',
      },
    );
    final kurz = Beilagenangaben.ausText(eng.alsText())!;
    expect(kurz.alben.length, 18);
    expect(kurz.albumOrdner, isEmpty);
    // Ein Ordner für ein Album, das die Beilage nicht nennt, zählt nicht.
    expect(
      Beilagenangaben.aus({
        'alben': ['A'],
        'albumOrdner': {'A': 'O', 'B': 'P', 'C': 5},
      })!.albumOrdner,
      {'A': 'O'},
    );
  });

  group('im Plan', () {
    late AppDatabase db;
    late StoragePaths pfade;
    late ImportService importe;
    late Umzugsquelle q;
    late String regelstand;
    // Gelesen vor dem Widgettest: Isolate und Dateien brauchen echte Zeit.
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      pfade = await StoragePaths.forTesting(
        Directory(p.join(temp.path, 'bibliothek')),
      );
      importe = ImportService(db, pfade);
      final k = await Umzugsquelle.leseLightroom(katalog);
      q = await Umzugsquelle.ausLightroom(k, {1: fotos});
      regelstand = await ImportPlanDienst(db, importe).aktuellerRegelstand();
    });
    tearDown(() => db.close());

    testWidgets('zeigt die Sammlungen, wählt Abgelehntes ab und macht '
        'Markiertes auf Wunsch zum Favoriten', (t) async {
      final plan = ImportPlan(
        eintraege: [
          for (final d in q.dateien)
            ImportPlanEintrag(
              pfad: d,
              art: ImportPlanArt.neu,
              angaben: ImportDateiangaben(
                pfad: d,
                pruefsumme: d,
                bytes: 3,
                datum: DateTime.utc(2019, 5, 1),
                datumGeschaetzt: false,
                istBild: true,
              ),
            ),
        ],
        regelstand: regelstand,
        am: DateTime.utc(2026),
        spaetereRegeln: 0,
      );
      final library = LibraryState()
        ..db = db
        ..paths = pfade
        ..importService = importe;
      ImportPlan? ergebnis;
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          supportedLocales: AppTexte.supportedLocales,
          localizationsDelegates: AppTexte.localizationsDelegates,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                ergebnis = await Navigator.push<ImportPlan>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ImportPlanScreen(
                      library: library,
                      dateien: q.dateien,
                      umzug: q,
                      dienst: _FesterPlan(db, importe, plan),
                    ),
                  ),
                );
              },
              child: const Text('öffnen'),
            ),
          ),
        ),
      );
      t.view.physicalSize = const Size(1000, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.tap(find.text('öffnen'));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 300));
      }
      expect(
        find.text('Katalog: 5 Fotos, 3 Dateien gefunden, 1 fehlen.'),
        findsOneWidget,
      );
      // Zugeklappt, bis man die Einzelheiten sehen will.
      expect(find.text('Best: 1 von 1 Fotos'), findsNothing);
      await t.tap(find.text('3 Sammlungen und Einzelheiten'));
      await t.pump(const Duration(seconds: 1));
      expect(
        find.text('Reisen / Italien › Rom: 2 von 3 Fotos'),
        findsOneWidget,
      );
      expect(find.text('Best: 1 von 1 Fotos'), findsOneWidget);
      expect(find.textContaining('1 intelligente Sammlungen'), findsOneWidget);
      expect(find.textContaining('Freigegeben (1)'), findsOneWidget);
      // b.jpg ist in Lightroom abgelehnt: zwei von drei vorgewählt.
      expect(find.text('2 Dateien importieren'), findsOneWidget);
      expect(
        find.textContaining(
          'abgelehnt – nicht vorgewählt',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      await t.tap(find.text('Markierte Fotos als Favoriten übernehmen'));
      await t.pump();
      await t.tap(find.text('2 Dateien importieren'));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 300));
      }
      final e = {for (final x in ergebnis!.eintraege) p.basename(x.pfad): x};
      expect(e.keys.toSet(), {'a.jpg', 'c.jpg'});
      expect(e['a.jpg']!.beilage!.favorit, isTrue);
      expect(e['a.jpg']!.beilage!.alben.toSet(), {'Rom', 'Best (Reisen)'});
      expect(e['c.jpg']!.beilage!.favorit, isFalse);
      expect(ergebnis!.umzug, isTrue);
      await t.pumpWidget(const SizedBox.shrink());
      library.dispose();
    });
  });
}

/// Ein Plan, der schon feststeht – ohne eine Datei zu lesen.
class _FesterPlan extends ImportPlanDienst {
  _FesterPlan(super.db, super.importe, this.plan);
  final ImportPlan plan;

  @override
  Future<ImportPlan> erstelle(
    List<String> dateien, {
    bool Function()? abgebrochen,
    void Function(int fertig, int gesamt)? fortschritt,
    Map<String, String>? pruefsummen,
  }) async => plan;
}
