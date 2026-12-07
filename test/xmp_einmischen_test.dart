import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/xmp_einmischen.dart';
import 'package:kern/services/xmp_lesen.dart';
import 'package:kern/services/xmp_writer.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

/// Fremde Beilagen (darktable, Lightroom) bekommen die Angaben von Photo
/// Vault eingemischt, statt ersetzt zu werden (#532). Die Vorlagen unter
/// `test/fixtures/xmp/` haben den Aufbau echter Beilagen dieser Programme.
void main() {
  late AppDatabase db;
  late AssetData basis;

  String vorlage(String name) =>
      File(p.join('test', 'fixtures', 'xmp', name)).readAsStringSync();

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'a',
            originalFileName: 'IMG_1234.CR3',
            relativePath: 'originals/2024/05/a.cr3',
            checksum: 'c',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2024, 5, 3),
            importedAt: DateTime(2024, 5, 4),
          ),
        );
    basis = (await db.assetById('a'))!;
  });

  tearDown(() => db.close());

  const rdf = 'http://www.w3.org/1999/02/22-rdf-syntax-ns#';
  const darktable = 'http://darktable.sf.net/';

  /// Alles von darktable, ausser den Angaben, die Photo Vault einmischt –
  /// als Zeichenkette, damit jede Abweichung auffällt.
  String darktableTeil(String xmp) {
    final d = XmlDocument.parse(xmp).findAllElements('rdf:Description').first;
    final attribute = [
      for (final a in d.attributes)
        if (a.name.namespaceUri == darktable) '${a.name.qualified}=${a.value}',
    ];
    final elemente = [
      for (final e in d.childElements)
        if (e.name.namespaceUri == darktable &&
            e.name.qualified != 'darktable:colorlabels')
          e.toXmlString(),
    ];
    return [...attribute, ...elemente].join('\n');
  }

  List<String> liste(String xmp, String eigenschaft) => [
    for (final e in XmlDocument.parse(xmp).findAllElements(eigenschaft))
      for (final li in e.findAllElements('rdf:li')) li.innerText.trim(),
  ];

  group('darktable (wie darktable, IMG_1234.CR3.xmp)', () {
    test('Bearbeitung bleibt, Sterne, Farbe, Schlagwörter kommen dazu', () {
      final alt = vorlage('darktable_cr3.xmp');
      final paket = buildXmpPacket(
        basis.copyWith(
          rating: 4,
          colorLabel: const Value('blue'),
          description: const Value('Abendlicht am Hafen'),
        ),
        ['Hafen', 'Familie'],
      );

      final plan = planeXmpBeilage(alt, paket);

      expect(plan.ausgang, Beilagenausgang.eingemischt);
      final neu = plan.inhalt!;
      // Die Entwicklung ist Zeichen für Zeichen dieselbe – auch der Name
      // mit dem maskierten „&“.
      expect(darktableTeil(neu), darktableTeil(alt));
      expect(neu, contains('Belichtung &amp; Kontrast'));
      expect(neu, contains('darktable:params="d6e4f53fc5f3c240a2ad2b40'));
      expect(neu, startsWith('<?xml version="1.0" encoding="UTF-8"?>'));
      expect(neu, contains('x:xmptk="XMP Core 4.4.0-Exiv2"'));

      final d = XmlDocument.parse(neu).findAllElements('rdf:Description');
      expect(d.single.getAttribute('xmp:Rating'), '4');
      expect(d.single.getAttribute('xmp:Label'), 'Blue');
      // darktable liest seine eigene Farbmarke; sie folgt Photo Vault.
      expect(liste(neu, 'darktable:colorlabels'), ['3']);
      expect(liste(neu, 'dc:subject'), [
        'cr3',
        'darktable',
        'format',
        'Hafen',
        'Familie',
      ]);
      expect(liste(neu, 'lr:hierarchicalSubject'), [
        'darktable|format|cr3',
        'Orte|Hafen',
        'Familie',
      ]);

      // Photo Vault liest zurück, was es geschrieben hat.
      final gelesen = parseXmpContent(neu)!;
      expect(gelesen.rating, 4);
      expect(gelesen.colorLabel, 'blue');
      expect(gelesen.description, 'Abendlicht am Hafen');
      expect(gelesen.tags, ['Hafen', 'Familie']);

      // Ein zweiter Lauf ändert nichts mehr – auch nicht das
      // Änderungsdatum, an dem darktable fremde Änderungen erkennt.
      expect(planeXmpBeilage(neu, paket).ausgang, Beilagenausgang.unveraendert);
    });

    test('ohne eigene Sterne bleiben die von darktable', () {
      final alt = vorlage('darktable_cr3.xmp');
      final plan = planeXmpBeilage(alt, buildXmpPacket(basis, ['Hafen']));

      // Nichts, was Photo Vault weiss und darktable nicht: keine Änderung.
      expect(plan.ausgang, Beilagenausgang.unveraendert);
      expect(plan.inhalt, isNull);
    });

    test('Schlagwörter werden nur ergänzt, nie entfernt', () {
      final alt = vorlage('darktable_cr3.xmp');
      final neu = planeXmpBeilage(
        alt,
        buildXmpPacket(basis, ['Familie']),
      ).inhalt!;
      expect(liste(neu, 'dc:subject'), contains('Hafen'));
      expect(liste(neu, 'lr:hierarchicalSubject'), contains('Orte|Hafen'));
    });
  });

  group('Lightroom', () {
    test('Camera-Raw-Einstellungen und Verlauf bleiben', () {
      final alt = vorlage('lightroom_classic.xmp');
      final paket = buildXmpPacket(
        basis.copyWith(
          rating: 5,
          description: const Value('Hafen im Abendlicht'),
          latitude: const Value(53.5),
          longitude: const Value(9.95),
          cameraMake: const Value('Canon'),
          cameraModel: const Value('EOS R6'),
          focalLengthMm: const Value(50),
        ),
        ['Hafen'],
      );

      final plan = planeXmpBeilage(alt, paket);
      expect(plan.ausgang, Beilagenausgang.eingemischt);
      final neu = plan.inhalt!;
      final d = XmlDocument.parse(
        neu,
      ).findAllElements('rdf:Description').single;

      for (final a in XmlDocument.parse(
        alt,
      ).findAllElements('rdf:Description').single.attributes) {
        final n = a.name.qualified;
        if (n == 'xmp:Rating') continue;
        expect(d.getAttribute(n), a.value, reason: n);
      }
      for (final e in ['crs:ToneCurvePV2012', 'xmpMM:History']) {
        expect(
          d.findElements(e).single.toXmlString(),
          XmlDocument.parse(alt).findAllElements(e).single.toXmlString(),
        );
      }
      expect(d.getAttribute('xmp:Rating'), '5');
      // Photo Vault hat keine Farbmarke – die von Lightroom bleibt.
      expect(d.getAttribute('xmp:Label'), 'Red');
      // Kameraangaben nur, wo die Beilage nichts sagt.
      expect(d.getAttribute('tiff:Model'), 'Canon EOS R6');
      expect(d.getAttribute('exif:FocalLength'), '50/1');
      expect(d.getAttribute('exif:GPSLatitude'), startsWith('53,30.'));
      expect(liste(neu, 'dc:description'), ['Hafen im Abendlicht']);
      expect(liste(neu, 'dc:subject'), ['Hafen', 'Orte']);
      expect(liste(neu, 'lr:hierarchicalSubject'), ['Orte|Hafen']);
    });

    test('ältere Adobe-Dateien mit „xap:“ und mehreren Beschreibungen', () {
      final alt = vorlage('adobe_alt_xap.xmp');
      final neu = planeXmpBeilage(
        alt,
        buildXmpPacket(basis.copyWith(rating: 4), ['Strand']),
      ).inhalt!;
      final doc = XmlDocument.parse(neu);
      final d = doc.findAllElements('rdf:Description').toList();
      expect(d, hasLength(3));
      // Derselbe Namensraum, sein Präfix: kein zweites „xmp:“ daneben.
      expect(d.first.getAttribute('xap:Rating'), '4');
      expect(d.first.findElements('xap:Rating'), isEmpty);
      expect(neu, isNot(contains('xmlns:xmp=')));
      expect(
        d.first.findElements('xap:CreatorTool').single.innerText,
        'Adobe Photoshop Lightroom',
      );
      expect(liste(neu, 'dc:subject'), ['Urlaub', 'Strand']);
      expect(d.last.findElements('crs:Exposure').single.innerText, '+0.50');
      expect(neu, contains('<?xpacket end="w"?>'));
      expect(
        doc.findAllElements('rdf:li').every((e) => e.name.namespaceUri == rdf),
        isTrue,
      );
    });
  });

  group('eigene Beilagen', () {
    test('werden ganz ersetzt – auch Entferntes verschwindet', () {
      final alt = buildXmpPacket(
        basis.copyWith(rating: 3, description: const Value('alt')),
        ['weg'],
      );
      final paket = buildXmpPacket(basis, const []);

      final plan = planeXmpBeilage(alt, paket);
      expect(plan.ausgang, Beilagenausgang.ersetzt);
      expect(plan.inhalt, paket);
      expect(
        planeXmpBeilage(paket, paket).ausgang,
        Beilagenausgang.unveraendert,
      );
    });
  });

  group('unsicher', () {
    test('kein XML, kein RDF: unangetastet und gemeldet', () {
      final paket = buildXmpPacket(basis.copyWith(rating: 2), const []);
      for (final kaputt in [
        'kein xml',
        '<x:xmpmeta xmlns:x="adobe:ns:meta/"><a/></x:xmpmeta>',
        '<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF',
      ]) {
        final plan = planeXmpBeilage(kaputt, paket);
        expect(plan.ausgang, Beilagenausgang.uebersprungen, reason: kaputt);
        expect(plan.inhalt, isNull);
      }
      expect(planeXmpBeilage('  \n', paket).ausgang, Beilagenausgang.neu);
    });
  });

  group('schreibeXmpBeilage', () {
    late Directory ordner;
    setUp(() => ordner = Directory.systemTemp.createTempSync('pv_xmp_misch_'));
    tearDown(() => ordner.deleteSync(recursive: true));

    test(
      'mischt in die Datei ein und lässt keine Zwischendatei liegen',
      () async {
        final ziel = File(p.join(ordner.path, 'IMG_1234.CR3.xmp'))
          ..writeAsStringSync(vorlage('darktable_cr3.xmp'));
        final ausgang = await schreibeXmpBeilage(
          ziel,
          buildXmpPacket(basis.copyWith(rating: 5), const []),
        );
        expect(ausgang, Beilagenausgang.eingemischt);
        expect(ziel.readAsStringSync(), contains('darktable:history'));
        expect(ziel.readAsStringSync(), contains('xmp:Rating="5"'));
        expect(ordner.listSync().map((e) => p.basename(e.path)), [
          'IMG_1234.CR3.xmp',
        ]);
      },
    );

    test('kein UTF-8: unangetastet', () async {
      final bytes = [0x3c, 0x78, 0xff, 0xfe, 0x00, 0x3e];
      final ziel = File(p.join(ordner.path, 'IMG.xmp'))
        ..writeAsBytesSync(bytes);
      final ausgang = await schreibeXmpBeilage(
        ziel,
        buildXmpPacket(basis.copyWith(rating: 5), const []),
      );
      expect(ausgang, Beilagenausgang.uebersprungen);
      expect(ziel.readAsBytesSync(), bytes);
    });

    test('ohne Änderung bleibt auch das Änderungsdatum', () async {
      final paket = buildXmpPacket(basis.copyWith(rating: 1), const []);
      final ziel = File(p.join(ordner.path, 'IMG.xmp'))
        ..writeAsStringSync(paket);
      final damals = DateTime(2020, 1, 1);
      ziel.setLastModifiedSync(damals);
      expect(
        await schreibeXmpBeilage(ziel, paket),
        Beilagenausgang.unveraendert,
      );
      expect(ziel.lastModifiedSync(), damals);
    });

    test('neu, auch in einen noch fehlenden Ordner', () async {
      final ziel = File(p.join(ordner.path, 'unter', 'IMG.xmp'));
      final paket = buildXmpPacket(basis, const []);
      expect(await schreibeXmpBeilage(ziel, paket), Beilagenausgang.neu);
      expect(ziel.readAsStringSync(), paket);
    });
  });
}
