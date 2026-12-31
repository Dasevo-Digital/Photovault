import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/abgleich/protokoll.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/pruefsumme.dart' show beiGanzemLesen;
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:kern/services/bearbeitung_speichern.dart';

/// Speichern aus dem Editor verliert kein Original mehr (#248) und lässt
/// in einer verbundenen Kopie nichts kaputt zurück (#250).
void main() {
  late Directory temp;
  late AppDatabase db;
  late StoragePaths pfade;
  late ImportService importe;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_bearbeitung_');
    db = AppDatabase(NativeDatabase.memory());
    pfade = await StoragePaths.forTesting(
      Directory(p.join(temp.path, 'library')),
    );
    importe = ImportService(db, pfade);
  });
  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  Uint8List bild(int breite, int hoehe, int farbe, {bool png = false}) {
    final b = img.Image(width: breite, height: hoehe);
    img.fill(b, color: img.ColorRgb8(farbe, 100, 200));
    return png ? img.encodePng(b) : img.encodeJpg(b);
  }

  /// Importiert wie der Rechner und gibt die Aufnahme zurück.
  Future<AssetData> aufnahme(String name, Uint8List bytes) async {
    final quelle = File(p.join(temp.path, 'eingang', name))
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);
    final r = await importe.importFile(quelle.path);
    expect(r.outcome, ImportOutcome.imported);
    return (await db.assetById(r.assetId!))!;
  }

  Future<List<String>> restImArbeitsordner() async {
    final d = Directory(p.join(pfade.root.path, '.bearbeitung'));
    if (!await d.exists()) return const [];
    return [
      for (final e in await d.list(recursive: true).toList())
        if (e is File && p.basename(e.path) != pvNeuGeraeumt) e.path,
    ];
  }

  test('JPEG: die Aufnahme trägt die Bearbeitung, das Original bleibt als '
      'Variante', () async {
    final altBytes = bild(300, 200, 10);
    final a = await aufnahme('IMG_0001.JPG', altBytes);
    final neu = bild(200, 300, 220);

    final e = await speichereBearbeitung(
      db: db,
      paths: pfade,
      asset: a,
      jpeg: neu,
    );

    final nachher = (await db.assetById(a.id))!;
    expect(nachher.checksum, sha256.convert(neu).toString());
    expect(await pfade.absolute(nachher.relativePath).readAsBytes(), neu);
    expect((nachher.widthPx, nachher.heightPx), (200, 300));
    expect(nachher.fileSizeBytes, neu.length);

    final original = (await db.assetById(e.original!))!;
    expect(original.checksum, a.checksum);
    expect(await pfade.absolute(original.relativePath).readAsBytes(), altBytes);
    expect(original.originalFileName, 'IMG_0001.JPG');
    expect(original.faceScanExcluded, isTrue);

    expect(istVariantenstapel(nachher.stackId), isTrue);
    expect(original.stackId, nachher.stackId);
    expect(nachher.isStackCover, isTrue);
    expect(original.isStackCover, isFalse);
    expect(await restImArbeitsordner(), isEmpty);
  });

  test('PNG: neue .jpg, das PNG bleibt unverändert als Variante', () async {
    final altBytes = bild(300, 200, 40, png: true);
    final a = await aufnahme('scan.png', altBytes);
    final neu = bild(300, 200, 90);

    final e = await speichereBearbeitung(
      db: db,
      paths: pfade,
      asset: a,
      jpeg: neu,
    );

    final nachher = (await db.assetById(a.id))!;
    expect(p.extension(nachher.relativePath), '.jpg');
    expect(await pfade.absolute(a.relativePath).exists(), isFalse);
    final original = (await db.assetById(e.original!))!;
    expect(p.extension(original.relativePath), '.png');
    expect(await pfade.absolute(original.relativePath).readAsBytes(), altBytes);
    expect(original.originalFileName, 'scan.png');
  });

  test('schon in einem Variantenstapel: das Original kommt dazu, die '
      'Hauptversion bleibt', () async {
    final a = await aufnahme('a.jpg', bild(300, 200, 1));
    final b = await aufnahme('b.jpg', bild(300, 200, 2));
    await db.fuehreAus(VariantenBilden('v1', [a.id, b.id], b.id));

    final e = await speichereBearbeitung(
      db: db,
      paths: pfade,
      asset: (await db.assetById(a.id))!,
      jpeg: bild(200, 300, 3),
    );

    final stapel = await db.assetsInStack(variantenstapelId('v1'));
    expect(stapel.map((x) => x.id), unorderedEquals([a.id, b.id, e.original]));
    expect(stapel.where((x) => x.isStackCover).single.id, b.id);
  });

  test('aus einem Formatstapel wird ein gewöhnlicher (#363)', () async {
    final a = await aufnahme('IMG_1.jpg', bild(300, 200, 1));
    final b = await aufnahme('IMG_1.png', bild(300, 200, 2, png: true));
    await db.fuehreAus(VariantenBilden('format-x', [a.id, b.id], a.id));

    final e = await speichereBearbeitung(
      db: db,
      paths: pfade,
      asset: (await db.assetById(a.id))!,
      jpeg: bild(200, 300, 3),
    );

    final stapel = (await db.assetById(a.id))!.stackId!;
    expect(istVariantenstapel(stapel), isTrue);
    expect(istFormatstapel(stapel), isFalse);
    expect(
      (await db.assetsInStack(stapel)).map((x) => x.id),
      unorderedEquals([a.id, b.id, e.original]),
    );
    await db.fuehreAus(const FormateStapelnSetzen(false));
    expect((await db.assetById(e.original!))!.stackId, stapel);
  });

  test('verbunden (#250): abgelehnt, und alles steht wie vorher', () async {
    final altBytes = bild(300, 200, 50, png: true);
    final a = await aufnahme('IMG_0002.PNG', altBytes);
    final vorher = await db.select(db.assets).get();
    final prot = Protokoll(db);
    await prot.richteEin(mitschreiben: 0);
    await prot.richteSchutzEin();

    await expectLater(
      speichereBearbeitung(
        db: db,
        paths: pfade,
        asset: a,
        jpeg: bild(300, 200, 60),
      ),
      throwsA(predicate((e) => '$e'.contains('pv_nur_ueber_server'))),
    );

    expect(await pfade.absolute(a.relativePath).readAsBytes(), altBytes);
    final neuPfad = pfade.originalRelativePath(a.fileCreatedAt, a.id, '.jpg');
    expect(await pfade.absolute(neuPfad).exists(), isFalse);
    expect(
      await File('${pfade.absolute(neuPfad).path}.pv-neu').exists(),
      isFalse,
    );
    expect(await db.select(db.assets).get(), vorher);
    expect(await restImArbeitsordner(), isEmpty);
  });

  test('Video (#750): die Zeitlupenfassung wird die Hauptdatei, der Clip '
      'bleibt als Variante', () async {
    final clip = Uint8List.fromList([0, 0, 0, 20, ...'ftypqt  '.codeUnits, 1]);
    final a = await aufnahme('IMG_0100.MOV', clip);
    expect(a.type, 'VIDEO');
    // Ein Zuschnitt der alten Datei passt nicht mehr zur neuen.
    final zuschnitt = 'trimmed/${a.id}.mp4';
    await pfade.absolute(zuschnitt).create(recursive: true);
    await (db.update(db.assets)..where((t) => t.id.equals(a.id))).write(
      AssetsCompanion(trimmedRelativePath: Value(zuschnitt)),
    );
    final zeitlupe = File(
      p.join(temp.path, 'eingang', 'IMG_0100_bearbeitet.mov'),
    )..writeAsBytesSync([0, 0, 0, 20, ...'ftypqt  '.codeUnits, 2, 3, 4]);
    // Wie am Server: die Aufnahmezeit als Zeit der Datei.
    zeitlupe.setLastModifiedSync(DateTime(2024, 5, 1));

    final e = await speichereBearbeitung(
      db: db,
      paths: pfade,
      asset: (await db.assetById(a.id))!,
      video: zeitlupe,
    );

    final nachher = (await db.assetById(a.id))!;
    final neu = zeitlupe.readAsBytesSync();
    expect(nachher.type, 'VIDEO');
    expect(nachher.checksum, sha256.convert(neu).toString());
    expect(p.extension(nachher.relativePath), '.mov');
    // Nicht unter dem Namen des Clips (#771).
    expect(p.basename(nachher.relativePath), '${a.id}-2.mov');
    expect(await pfade.absolute(nachher.relativePath).readAsBytes(), neu);
    expect(nachher.fileSizeBytes, neu.length);
    expect(nachher.trimmedRelativePath, isNull);
    // Neuer als jede leichte Fassung des Clips am Server.
    expect(
      pfade
          .absolute(nachher.relativePath)
          .lastModifiedSync()
          .isAfter(DateTime.now().subtract(const Duration(minutes: 5))),
      isTrue,
    );
    expect(await pfade.absolute(zuschnitt).exists(), isFalse);
    // Kopiert, nicht verschoben: Die Quelle räumt auf, wer sie anlegte.
    expect(zeitlupe.existsSync(), isTrue);

    final original = (await db.assetById(e.original!))!;
    expect(original.type, 'VIDEO');
    expect(original.checksum, a.checksum);
    expect(await pfade.absolute(original.relativePath).readAsBytes(), clip);
    expect(original.originalFileName, 'IMG_0100.MOV');
    expect(istVariantenstapel(nachher.stackId), isTrue);
    expect(original.stackId, nachher.stackId);
    expect(nachher.isStackCover, isTrue);
    expect(await restImArbeitsordner(), isEmpty);
  });

  test('Video (#750): nur über ein Video, und genau eine Quelle', () async {
    final foto = await aufnahme('IMG_0101.JPG', bild(300, 200, 50));
    final film = File(p.join(temp.path, 'eingang', 'film.mov'))
      ..createSync(recursive: true)
      ..writeAsBytesSync([9, 9, 9]);
    await expectLater(
      speichereBearbeitung(db: db, paths: pfade, asset: foto, video: film),
      throwsArgumentError,
    );
    await expectLater(
      speichereBearbeitung(db: db, paths: pfade, asset: foto),
      throwsArgumentError,
    );
    expect(await db.assetById(foto.id), foto);
    expect(await db.select(db.assets).get(), hasLength(1));
  });

  test('jede Bearbeitung unter neuem Namen, der Beipackzettel kommt mit '
      '(#771)', () async {
    final a = await aufnahme('IMG_0300.JPG', bild(300, 200, 80));
    expect(p.basename(a.relativePath), '${a.id}.jpg');
    final zettel = pfade.absolute(pfade.xmpSidecarPath(a.relativePath))
      ..writeAsStringSync('<x:xmpmeta/>');

    await speichereBearbeitung(
      db: db,
      paths: pfade,
      asset: a,
      jpeg: bild(200, 300, 90),
    );
    final erste = (await db.assetById(a.id))!;
    expect(p.basename(erste.relativePath), '${a.id}-2.jpg');
    expect(zettel.existsSync(), isFalse);
    expect(
      pfade
          .absolute(pfade.xmpSidecarPath(erste.relativePath))
          .readAsStringSync(),
      '<x:xmpmeta/>',
    );

    await speichereBearbeitung(
      db: db,
      paths: pfade,
      asset: erste,
      jpeg: bild(200, 300, 100),
    );
    final zweite = (await db.assetById(a.id))!;
    expect(p.basename(zweite.relativePath), '${a.id}-3.jpg');
    expect(await pfade.absolute(erste.relativePath).exists(), isFalse);
    expect(await db.select(db.assets).get(), hasLength(3));
  });

  group('Abbruch mitten im Tausch (#766)', () {
    tearDown(() => bearbeitungUnterbrechenNach = null);

    Uint8List film(List<int> rest) =>
        Uint8List.fromList([0, 0, 0, 20, ...'ftypqt  '.codeUnits, ...rest]);

    File fassung(String name, List<int> rest) =>
        File(p.join(temp.path, 'eingang', name))
          ..createSync(recursive: true)
          ..writeAsBytesSync(film(rest));

    test('nach dem Eintrag: beim Öffnen vorwärts, der Clip wird eine '
        'Variante', () async {
      final clip = film([1]);
      final a = await aufnahme('IMG_0200.MOV', clip);
      final zeitlupe = fassung('IMG_0200_bearbeitet.mov', [2, 3]);
      bearbeitungUnterbrechenNach = 'eingetragen';
      await expectLater(
        speichereBearbeitung(db: db, paths: pfade, asset: a, video: zeitlupe),
        throwsA(isA<BearbeitungUnterbrochen>()),
      );
      bearbeitungUnterbrechenNach = null;
      // Wie nach einem harten Ende: Das Original liegt nur noch im
      // Arbeitsordner.
      expect(await db.select(db.assets).get(), hasLength(1));
      expect(await restImArbeitsordner(), isNotEmpty);

      expect(await schliesseBearbeitungenAb(db: db, paths: pfade), 1);

      final nachher = (await db.assetById(a.id))!;
      final neu = zeitlupe.readAsBytesSync();
      expect(nachher.checksum, sha256.convert(neu).toString());
      expect(await pfade.absolute(nachher.relativePath).readAsBytes(), neu);
      final alle = await db.select(db.assets).get();
      expect(alle, hasLength(2));
      final dahinter = alle.singleWhere((x) => x.id != a.id);
      expect(dahinter.checksum, a.checksum);
      expect(await pfade.absolute(dahinter.relativePath).readAsBytes(), clip);
      expect(dahinter.originalFileName, 'IMG_0200.MOV');
      expect(dahinter.faceScanExcluded, isTrue);
      expect(istVariantenstapel(nachher.stackId), isTrue);
      expect(dahinter.stackId, nachher.stackId);
      expect(nachher.isStackCover, isTrue);
      expect(await restImArbeitsordner(), isEmpty);
      expect(
        await Directory(
          p.join(pfade.root.path, '.bearbeitung'),
        ).list().where((e) => e is Directory).toList(),
        isEmpty,
      );
      // Ein zweites Öffnen findet nichts mehr.
      expect(await schliesseBearbeitungenAb(db: db, paths: pfade), 0);
    });

    test('nach dem Import, vor dem Einordnen: vorwärts, ohne zweite '
        'Aufnahme', () async {
      final a = await aufnahme('IMG_0201.JPG', bild(300, 200, 20));
      bearbeitungUnterbrechenNach = 'importiert';
      await expectLater(
        speichereBearbeitung(
          db: db,
          paths: pfade,
          asset: a,
          jpeg: bild(200, 300, 30),
        ),
        throwsA(isA<BearbeitungUnterbrochen>()),
      );
      bearbeitungUnterbrechenNach = null;
      expect(await db.select(db.assets).get(), hasLength(2));

      expect(await schliesseBearbeitungenAb(db: db, paths: pfade), 1);
      final alle = await db.select(db.assets).get();
      expect(alle, hasLength(2));
      final nachher = alle.singleWhere((x) => x.id == a.id);
      final dahinter = alle.singleWhere((x) => x.id != a.id);
      expect(istVariantenstapel(nachher.stackId), isTrue);
      expect(dahinter.stackId, nachher.stackId);
      expect(dahinter.checksum, a.checksum);
      expect(await restImArbeitsordner(), isEmpty);
    });

    for (final schritt in ['journal', 'geparkt', 'getauscht']) {
      test('vor dem Eintrag ($schritt): beim Öffnen zurück, alles wie '
          'vorher', () async {
        final altBytes = bild(300, 200, 40);
        final a = await aufnahme('IMG_0202.JPG', altBytes);
        bearbeitungUnterbrechenNach = schritt;
        await expectLater(
          speichereBearbeitung(
            db: db,
            paths: pfade,
            asset: a,
            jpeg: bild(200, 300, 50),
          ),
          throwsA(isA<BearbeitungUnterbrochen>()),
        );
        bearbeitungUnterbrechenNach = null;

        expect(await schliesseBearbeitungenAb(db: db, paths: pfade), 1);
        expect(await db.assetById(a.id), a);
        expect(await db.select(db.assets).get(), hasLength(1));
        expect(await pfade.absolute(a.relativePath).readAsBytes(), altBytes);
        expect(await restImArbeitsordner(), isEmpty);
      });
    }

    test('ein Rest ohne Journal (bis 3.91): das Original kommt als eigene '
        'Aufnahme zurück, .pv-neu-Reste gehen', () async {
      final a = await aufnahme('IMG_0203.JPG', bild(300, 200, 60));
      final verloren = bild(300, 200, 70);
      File(p.join(pfade.root.path, '.bearbeitung', 'alt', 'IMG_0204.JPG'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(verloren);
      // Dasselbe wie eine Aufnahme der Bibliothek: nichts doppelt.
      File(p.join(pfade.root.path, '.bearbeitung', 'alt2', 'IMG_0203.JPG'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(pfade.absolute(a.relativePath).readAsBytesSync());
      final rest = File('${pfade.absolute(a.relativePath).path}.pv-neu')
        ..writeAsBytesSync([1, 2, 3]);

      expect(await schliesseBearbeitungenAb(db: db, paths: pfade), 2);
      final alle = await db.select(db.assets).get();
      expect(alle, hasLength(2));
      final gerettet = alle.singleWhere((x) => x.id != a.id);
      expect(gerettet.checksum, sha256.convert(verloren).toString());
      expect(gerettet.originalFileName, 'IMG_0204.JPG');
      expect(rest.existsSync(), isFalse);
      expect(await restImArbeitsordner(), isEmpty);
    });

    test('mit bekannter Prüfsumme wird die Fassung nicht noch einmal '
        'gelesen, und verschoben ist sie fort', () async {
      final a = await aufnahme('IMG_0205.MOV', film([5]));
      final zeitlupe = fassung('IMG_0205_bearbeitet.mov', [6, 7]);
      final bytes = zeitlupe.readAsBytesSync();
      final gelesen = <String>[];
      beiGanzemLesen = gelesen.add;
      addTearDown(() => beiGanzemLesen = null);
      await speichereBearbeitung(
        db: db,
        paths: pfade,
        asset: a,
        video: zeitlupe,
        pruefsumme: sha256.convert(bytes).toString(),
        verschieben: true,
      );
      expect(gelesen, isNot(contains(zeitlupe.path)));
      expect(zeitlupe.existsSync(), isFalse);
      final nachher = (await db.assetById(a.id))!;
      expect(await pfade.absolute(nachher.relativePath).readAsBytes(), bytes);
    });
  });

  test(
    'scheitert der Import des alten Originals, wird zurückgedreht',
    () async {
      final altBytes = bild(300, 200, 70);
      final a = await aufnahme('IMG_0003.JPG', altBytes);

      await expectLater(
        speichereBearbeitung(
          db: db,
          paths: pfade,
          asset: a,
          jpeg: bild(200, 300, 80),
          importe: _ScheiterndeImporte(db, pfade),
        ),
        throwsA(isA<StateError>()),
      );

      final nachher = (await db.assetById(a.id))!;
      expect(nachher, a);
      expect(await pfade.absolute(a.relativePath).readAsBytes(), altBytes);
      expect(await db.select(db.assets).get(), hasLength(1));
      expect(await restImArbeitsordner(), isEmpty);
    },
  );
}

class _ScheiterndeImporte extends ImportService {
  _ScheiterndeImporte(super.db, super.paths);

  @override
  Future<ImportResult> importFile(
    String filePath, {
    String? erwartetePruefsumme,
    ImportDateiangaben? erwarteteAngaben,
    Future<void> Function(String assetId)? beiEintrag,
    bool ausDerKamerarolle = false,
  }) async => ImportResult(filePath, ImportOutcome.failed, error: 'Probe');
}
