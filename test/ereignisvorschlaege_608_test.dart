import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/ereignisvorschlaege.dart';

Float32List v(List<double> w) => Float32List.fromList(w);

void main() {
  // Vier Richtungen: Taufe, Einschulung, Hochzeit, Alltag.
  final ereignisse = {
    Vorschlagsereignis.taufe: v([1, 0, 0, 0]),
    Vorschlagsereignis.einschulung: v([0, 1, 0, 0]),
    Vorschlagsereignis.hochzeit: v([0, 0, 1, 0]),
  };
  final kontraste = [
    v([0, 0, 0, 1]),
  ];

  group('Ereignisvorschläge (#608)', () {
    test('Alter, Bildinhalt und mindestens zwei Fotos am Tag', () {
      final geburt = DateTime(2015, 5, 10);
      final vorschlaege = ereignisvorschlaege(
        fotos: [
          // Taufe mit einem Jahr: zwei Fotos am selben Tag.
          (
            id: 't1',
            datum: DateTime(2016, 6, 1, 10),
            vektor: v([1, 0, 0, 0.1]),
          ),
          (
            id: 't2',
            datum: DateTime(2016, 6, 1, 11),
            vektor: v([1, 0, 0, 0.2]),
          ),
          // Einschulung mit sechs.
          (id: 'e1', datum: DateTime(2021, 9, 7, 8), vektor: v([0, 1, 0, 0.1])),
          (id: 'e2', datum: DateTime(2021, 9, 7, 9), vektor: v([0, 1, 0, 0])),
          // „Hochzeit“ mit zehn: passt nicht zum Alter.
          (id: 'h1', datum: DateTime(2025, 7, 1), vektor: v([0, 0, 1, 0])),
          (id: 'h2', datum: DateTime(2025, 7, 1), vektor: v([0, 0, 1, 0])),
          // Ein einzelnes Einschulungsfoto an einem anderen Tag zählt nicht.
          (id: 'e3', datum: DateTime(2021, 9, 20), vektor: v([0, 1, 0, 0])),
          // Alltag.
          (id: 'a1', datum: DateTime(2020, 1, 1), vektor: v([0, 0, 0, 1])),
        ],
        geburt: geburt,
        ereignisse: ereignisse,
        kontraste: kontraste,
      );
      expect(
        [for (final x in vorschlaege) (x.art, x.tag)],
        [
          (Vorschlagsereignis.taufe, DateTime(2016, 6, 1)),
          (Vorschlagsereignis.einschulung, DateTime(2021, 9, 7)),
        ],
      );
      expect(vorschlaege.first.fotoIds, ['t1', 't2']);
    });

    test('ohne Geburtsdatum nur die Hochzeit; Eingetragenes nicht', () {
      final fotos = [
        (id: 'h1', datum: DateTime(2010, 8, 14), vektor: v([0, 0, 1, 0])),
        (id: 'h2', datum: DateTime(2010, 8, 14), vektor: v([0, 0, 1, 0.1])),
        (id: 't1', datum: DateTime(2016, 6, 1), vektor: v([1, 0, 0, 0])),
        (id: 't2', datum: DateTime(2016, 6, 1), vektor: v([1, 0, 0, 0])),
      ];
      final ohne = ereignisvorschlaege(
        fotos: fotos,
        geburt: null,
        ereignisse: ereignisse,
        kontraste: kontraste,
      );
      expect([for (final x in ohne) x.art], [Vorschlagsereignis.hochzeit]);
      final schonDa = ereignisvorschlaege(
        fotos: fotos,
        geburt: null,
        ereignisse: ereignisse,
        kontraste: kontraste,
        vorhanden: [DateTime(2010, 8, 13)],
      );
      expect(schonDa, isEmpty);
    });
  });

  test('Fotos der Person an einem Tag, ohne geschätzte', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.createPerson(PeopleCompanion.insert(id: 'anna', name: 'Anna'));
    for (final (id, zeit, geschaetzt) in [
      ('a', DateTime(2010, 8, 14, 12), false),
      ('b', DateTime(2010, 8, 14, 23, 30), false),
      ('c', DateTime(2010, 8, 15, 0, 30), false),
      ('d', DateTime(2010, 8, 14, 12), true),
    ]) {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: id,
              type: 'IMAGE',
              fileCreatedAt: zeit,
              importedAt: DateTime(2026),
              datumGeschaetzt: Value(geschaetzt),
            ),
          );
      await db
          .into(db.faces)
          .insert(
            FacesCompanion.insert(
              id: 'f$id',
              assetId: id,
              personId: const Value('anna'),
              boxX: 0.1,
              boxY: 0.1,
              boxW: 0.1,
              boxH: 0.1,
            ),
          );
    }
    final fotos = await db.fotosDerPersonAmTag('anna', DateTime(2010, 8, 14));
    expect([for (final a in fotos) a.id], ['a', 'b']);

    // Ein Scan trägt den Tag des Scannens, nicht der Aufnahme (#617).
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'scan',
            originalFileName: 'scan.jpg',
            relativePath: 'originals/scan.jpg',
            checksum: 'scan',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2010, 8, 14, 13),
            importedAt: DateTime(2026),
            cameraMake: const Value('EPSON'),
            cameraModel: const Value('Perfection V600'),
          ),
        );
    await db
        .into(db.faces)
        .insert(
          FacesCompanion.insert(
            id: 'fscan',
            assetId: 'scan',
            personId: const Value('anna'),
            boxX: 0.1,
            boxY: 0.1,
            boxW: 0.1,
            boxH: 0.1,
          ),
        );
    final ohneScan = await db.fotosDerPersonAmTag(
      'anna',
      DateTime(2010, 8, 14),
    );
    expect([for (final a in ohneScan) a.id], ['a', 'b']);
  });

  test('am Gerät erkannte Scanner (#617)', () {
    expect(vomScanner('Canon', 'CanoScan 9000F'), isTrue);
    expect(vomScanner('FUJITSU', 'ScanSnap iX1600'), isTrue);
    expect(vomScanner('EPSON', 'Perfection V850'), isTrue);
    expect(vomScanner('SEIKO EPSON CORP.', 'GT-X980'), isTrue);
    expect(vomScanner('Apple', 'iPhone 15 Pro'), isFalse);
    expect(vomScanner(null, null), isFalse);
  });
}
