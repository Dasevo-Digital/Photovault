import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/auswertung/auswertungen.dart';
import 'package:kern/auswertung/modelle.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/bildnachlauf.dart';
import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

/// Ein Foto, das sich nicht lesen lässt, hält die Auswertung nicht bei
/// jedem Lauf auf (#523).
///
/// Am Server lag `IMG_6549.DNG`, in Wahrheit ein HEIC. Der Wandler ging
/// nach der Endung an dcraw_emu und scheiterte; ohne Vorschau versuchten
/// Bildbeschreibung und Schlagwörter das Foto danach bei jeder Auswertung
/// erneut, 27 Mal in einer Woche, und scheiterten jedes Mal gleich.
void main() {
  late Directory ordner;
  late AppDatabase db;
  late StoragePaths paths;

  setUp(() async {
    ordner = Directory.systemTemp.createTempSync('pv_nichtlesbar_');
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(ordner);
  });

  tearDown(() async {
    await db.close();
    await ordner.delete(recursive: true);
  });

  /// Eine Aufnahme ohne Miniatur, deren Original [bytes] enthält.
  Future<AssetData> aufnahme(
    String id,
    List<int> bytes, {
    String endung = 'dng',
    bool gesperrt = false,
    String? miniatur,
  }) async {
    final relativ = 'originals/$id.$endung';
    await db.insertAsset(
      AssetsCompanion.insert(
        id: id,
        originalFileName: 'IMG_6549.${endung.toUpperCase()}',
        relativePath: relativ,
        thumbnailRelativePath: Value(miniatur),
        type: 'IMAGE',
        dateiformat: Value(endung),
        isLocked: Value(gesperrt),
        fileCreatedAt: DateTime(2026, 4, 23),
        checksum: id,
        importedAt: DateTime(2026, 11, 30),
      ),
    );
    final datei = paths.absolute(relativ);
    await datei.parent.create(recursive: true);
    await datei.writeAsBytes(bytes);
    return (await db.assetById(id))!;
  }

  /// Der Anfang einer HEIC-Datei des iPhones: Kastenlänge, `ftyp`, `heic`.
  final heic = [0, 0, 0, 0x24, ...'ftypheic'.codeUnits, ...List.filled(64, 0)];

  Future<Set<String>> offen() async => {
    for (final a in await db.assetsForCaptionBackfill()) 'beschreibung:${a.id}',
    for (final a in await db.assetsForAiTagging(onlyUntagged: true))
      'schlagwoerter:${a.id}',
    for (final a in await db.assetsForFaceScan(onlyNew: true))
      'gesichter:${a.id}',
    for (final a in await db.assetsForOcrBackfill()) 'text:${a.id}',
    for (final a in await db.assetsForEmbeddingBackfill()) 'clip:${a.id}',
  };

  group('Der Vermerk', () {
    test('nimmt die Aufnahme aus jeder Stufe, bis eine neue Vorschau '
        'entsteht', () async {
      await aufnahme('a', heic);
      expect(await offen(), hasLength(5));

      await db.vermerkeNichtDekodierbar(
        'a',
        pfad: 'originals/a.dng',
        geraet: 'Server (Linux)',
      );
      expect(await offen(), isEmpty);

      await db.updateThumbnailInfo(
        'a',
        thumbnailRelativePath: 'thumbnails/a-2.jpg',
        previewRelativePath: 'previews/a-2.jpg',
      );
      expect(await offen(), hasLength(5));
    });

    test('bleibt bei einer Änderung nur der Masse', () async {
      await aufnahme('a', heic);
      await db.vermerkeNichtDekodierbar('a', pfad: 'x', geraet: 'g');
      await db.updateThumbnailInfo('a', widthPx: 10, heightPx: 10);
      expect(await offen(), isEmpty);
    });
  });

  group('decodeAsset', () {
    late Auswertungen auswertungen;
    setUp(
      () =>
          auswertungen = Auswertungen(db: db, paths: paths, modelle: Modelle()),
    );

    test('vermerkt, was sich lesen, aber nicht dekodieren lässt', () async {
      final a = await aufnahme('a', heic);
      expect(await auswertungen.decodeAsset(a), isNull);
      expect(await offen(), isEmpty);
    });

    test('vermerkt nichts, wenn die Datei fehlt', () async {
      final a = await aufnahme('a', heic);
      await paths.absolute(a.relativePath).delete();
      expect(await auswertungen.decodeAsset(a), isNull);
      expect(await offen(), hasLength(5), reason: 'nur gerade nicht da');
    });

    test('vermerkt nichts, wenn das Bild sich lesen lässt', () async {
      final a = await aufnahme(
        'a',
        img.encodeJpg(img.Image(width: 8, height: 8)),
        endung: 'jpg',
      );
      expect(await auswertungen.decodeAsset(a), isNotNull);
      expect(await offen(), hasLength(5));
    });
  });

  group('Der Nachlauf für fehlende Vorschauen', () {
    late _Wandler wandler;
    late ImportService importe;
    setUp(() {
      wandler = _Wandler();
      importe = ImportService(db, paths, bildwerkzeuge: wandler);
    });

    test('holt Miniatur und Vorschau nach und berichtigt das Format', () async {
      await aufnahme('a', heic);
      await db.vermerkeNichtDekodierbar('a', pfad: 'x', geraet: 'g');

      expect(await ergaenzeFehlendeVorschauen(db, paths, importe), 1);

      final a = (await db.assetById('a'))!;
      expect(a.thumbnailRelativePath, isNotNull);
      expect(a.previewRelativePath, isNotNull);
      expect(await paths.absolute(a.thumbnailRelativePath!).exists(), isTrue);
      expect([a.widthPx, a.heightPx], [400, 300]);
      expect(a.dateiformat, 'heic', reason: 'die Bytes, nicht der Name');
      expect(await offen(), hasLength(5), reason: 'wieder auswertbar');
    });

    test(
      'lässt Gesperrte, Vorhandene und Gescheiterte, wie sie sind',
      () async {
        await aufnahme('gesperrt', heic, gesperrt: true);
        await aufnahme('fertig', heic, miniatur: 'thumbnails/fertig.jpg');
        await aufnahme('kaputt', heic);
        wandler.scheitert = true;

        expect(await ergaenzeFehlendeVorschauen(db, paths, importe), 0);
        expect(wandler.aufrufe, ['kaputt.dng']);
        final kaputt = (await db.assetById('kaputt'))!;
        expect(kaputt.thumbnailRelativePath, isNull);
        expect(kaputt.dateiformat, 'dng');
      },
    );
  });
}

/// Wandelt alles in ein Bild mit 400 × 300 und merkt sich die Aufrufe.
class _Wandler extends KeineBildwerkzeuge {
  final aufrufe = <String>[];
  var scheitert = false;

  @override
  Future<Uint8List?> convertToJpegBytes(
    File file, {
    int? maxDimension = 2048,
    double quality = 0.9,
    bool objektivkorrektur = true,
  }) async {
    aufrufe.add(p.basename(file.path));
    if (scheitert) return null;
    return img.encodeJpg(img.Image(width: 400, height: 300));
  }
}
