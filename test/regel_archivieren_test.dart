import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/import_plan.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/regel_anwenden.dart';
import 'package:kern/services/search_filters.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/state/library_state.dart';

/// #722: Regeln, die Bildschirmfotos und Empfangenes ins Archiv legen, und
/// die Zeitleiste ohne Empfangenes – mit derselben Erkennung wie der
/// Suchfilter „empfangen“.
void main() {
  late AppDatabase db;
  late Directory temp;
  late StoragePaths pfade;
  late ImportService importe;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_regel_archiv_');
    db = AppDatabase(NativeDatabase.memory());
    pfade = await StoragePaths.forTesting(
      Directory(p.join(temp.path, 'bibliothek')),
    );
    importe = ImportService(db, pfade);
  });
  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  Future<void> aufnahme(
    String id,
    String name, {
    String? hersteller,
    String typ = 'IMAGE',
  }) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: name,
          relativePath: 'originals/$name',
          checksum: 'p-$id',
          type: typ,
          fileCreatedAt: DateTime(2026, 6, 1),
          importedAt: DateTime(2026, 6, 1),
          cameraMake: Value(hersteller),
        ),
      );

  Future<AutomationRuleData> regel({
    bool archivieren = true,
    bool favorit = false,
    String? album,
  }) async {
    await db.fuehreAus(
      RegelSpeichern(
        AutomationRulesCompanion.insert(
          id: 'r',
          name: 'Empfangenes',
          triggerType: 'herkunft',
          aiTagTerm: Value(Aufnahmeherkunft.empfangen.name),
          autoFavorite: Value(favorit),
          autoArchive: Value(archivieren),
          targetAlbumId: Value(album),
        ),
      ),
    );
    return (await db.allAutomationRules()).single;
  }

  /// Kamerafoto, Boten-Bild, Bildschirmfoto, Bild ohne Kameradaten.
  Future<void> vier() async {
    await aufnahme('kamera', 'IMG_0001.HEIC', hersteller: 'Apple');
    await aufnahme('bote', 'IMG-20241224-WA0003.jpg', hersteller: 'Apple');
    await aufnahme('bild', 'Screenshot_20241224-101500.png');
    await aufnahme('meme', 'IMG_0002.PNG');
  }

  Future<bool> archiviert(String id) async =>
      (await db.assetById(id))!.isArchived;

  test('die Regel greift beim Import nur mit bekannter Herkunft', () async {
    await vier();
    final library = LibraryState()
      ..db = db
      ..paths = pfade;
    await regel();
    for (final a in await db.select(db.assets).get()) {
      await library.applyAutomationRules(
        a.id,
        fileCreatedAt: a.fileCreatedAt,
        herkunft: herkunftVon(
          hersteller: a.cameraMake,
          dateiname: a.originalFileName,
          istVideo: a.type == 'VIDEO',
        ),
      );
    }
    expect(await archiviert('kamera'), isFalse);
    expect(await archiviert('bote'), isTrue);
    expect(await archiviert('bild'), isTrue);
    expect(await archiviert('meme'), isTrue);

    // Zurückgeholt, dann kommt die Bilderkennung: Sie kennt die Herkunft
    // nicht und legt nichts wieder ins Archiv.
    await db.fuehreAus(const ArchivSetzen(['meme'], false));
    await library.applyAutomationRules('meme', aiTags: const ['Text']);
    expect(await archiviert('meme'), isFalse);
  });

  test('derselbe Befund wie der Suchfilter „empfangen“', () async {
    await vier();
    final suche = await db.searchAssets(
      const SearchFilters(herkunft: Aufnahmeherkunft.empfangen),
    );
    final treffer = await regelTreffer(db, await regel());
    expect(treffer.toSet(), {for (final a in suche) a.id});
    expect(treffer.toSet(), {'bote', 'bild', 'meme'});
  });

  test('auf Vorhandenes anwenden und genau das zurücknehmen', () async {
    await vier();
    await db.fuehreAus(AlbumAnlegen('al', 'Empfangen', DateTime(2026)));
    await db.fuehreAus(const AlbumFuellen('al', ['bote']));
    await db.fuehreAus(const ArchivSetzen(['bild'], true));
    await db.fuehreAus(const FavoritSetzen(['meme'], true));
    final r = await regel(favorit: true, album: 'al');
    await db.fuehreAus(const SchlagwortAnheften(['bote'], 'Empfangen'));
    final tag = (await db.alleTags()).single;
    await db.fuehreAus(RegelSchlagwoerterSetzen('r', [tag.id]));

    final treffer = await regelTreffer(db, r);
    final rueckweg = await regelRueckweg(db, r, treffer);
    expect(await regelAnwenden(db, r, treffer: treffer), 3);
    for (final id in ['bote', 'bild', 'meme']) {
      expect(await archiviert(id), isTrue, reason: id);
    }
    expect(await archiviert('kamera'), isFalse);

    for (final b in rueckweg) {
      await db.fuehreAus(b);
    }
    // Was vorher schon so war, bleibt so.
    expect(await archiviert('bote'), isFalse);
    expect(await archiviert('bild'), isTrue);
    expect(await archiviert('meme'), isFalse);
    expect((await db.assetById('meme'))!.isFavorite, isTrue);
    expect((await db.assetById('bote'))!.isFavorite, isFalse);
    expect((await db.assetsInAlbumOnce('al')).map((a) => a.id), ['bote']);
    expect(await db.allTagNamesByAssetId(), {
      'bote': ['Empfangen'],
    });
  });

  test('der Plan vor dem Import sagt es, und Übernehmen archiviert', () async {
    await regel();
    File datei(String name, {String? hersteller}) {
      final bild = img.Image(width: 16, height: 12)
        ..clear(img.ColorRgb8(name.length * 7, 90, 120));
      if (hersteller != null) {
        bild.exif.imageIfd['Make'] = hersteller;
        bild.exif.imageIfd['Model'] = 'T1';
      }
      return File(p.join(temp.path, 'quelle', name))
        ..createSync(recursive: true)
        ..writeAsBytesSync(img.encodeJpg(bild));
    }

    final bote = datei('IMG-20241224-WA0003.jpg');
    final kamera = datei('DSCF0001.jpg', hersteller: 'Testkamera');
    final dienst = ImportPlanDienst(db, importe);
    final plan = await dienst.erstelle([bote.path, kamera.path]);
    final nachPfad = plan.nachPfad;
    expect(nachPfad[bote.path]!.archivieren, isTrue);
    expect(nachPfad[bote.path]!.regeln, ['Empfangenes']);
    expect(nachPfad[kamera.path]!.archivieren, isFalse);

    for (final e in plan.eintraege) {
      final r = await importe.importFile(
        e.pfad,
        erwarteteAngaben: e.angaben,
        beiEintrag: (id) => dienst.uebernehme(plan, e, id),
      );
      expect(r.outcome, ImportOutcome.imported);
      expect(await archiviert(r.assetId!), e.pfad == bote.path);
    }
  });

  test('Videos ohne Hersteller bleiben, Videos aus Messengern nicht', () async {
    // Viele Kameras schreiben den Hersteller nicht dorthin, wo die App ihn
    // liest. Sonst landeten eigene Videos still im Archiv.
    await aufnahme('film', 'MVI_0001.MOV', typ: 'VIDEO');
    await aufnahme('botenfilm', 'VID-20241224-WA0001.mp4', typ: 'VIDEO');
    final library = LibraryState()
      ..db = db
      ..paths = pfade;
    final r = await regel();
    expect(await regelTreffer(db, r), ['botenfilm']);
    final suche = await db.searchAssets(
      const SearchFilters(herkunft: Aufnahmeherkunft.empfangen),
    );
    expect(suche.map((a) => a.id), ['botenfilm']);
    expect(
      (await db.watchRasterzeilen(ohneEmpfangene: true).first).map((z) => z.id),
      ['film'],
    );
    for (final a in await db.select(db.assets).get()) {
      await library.applyAutomationRules(
        a.id,
        fileCreatedAt: a.fileCreatedAt,
        herkunft: herkunftVon(
          hersteller: a.cameraMake,
          dateiname: a.originalFileName,
          istVideo: a.type == 'VIDEO',
        ),
      );
    }
    expect(await archiviert('film'), isFalse);
    expect(await archiviert('botenfilm'), isTrue);

    // Der Plan vor dem Import urteilt genauso.
    File video(String name) => File(p.join(temp.path, 'quelle', name))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.generate(4096, (i) => (i * 7) % 251));
    final eigen = video('MVI_0002.MOV');
    final bote = video('VID-20241224-WA0002.mp4');
    final plan = await ImportPlanDienst(
      db,
      importe,
    ).erstelle([eigen.path, bote.path]);
    expect(plan.nachPfad[eigen.path]!.archivieren, isFalse);
    expect(plan.nachPfad[bote.path]!.archivieren, isTrue);
  });

  test('Bildschirmaufnahmen kommen ins Archiv, Kameravideos nicht', () async {
    // #744: Videos zählen nur über den Namen als empfangen; die Namen von
    // Bildschirmaufnahmen fehlten.
    await regel();
    File video(String name) => File(p.join(temp.path, 'quelle', name))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.generate(4096, (i) => (i * 11) % 251));
    final iphone = video('RPReplay_Final1715508900.MP4');
    final ios18 = video('ScreenRecording_05-12-2024 10-15-00_1.MP4');
    final android = video('Screen_Recording_20240512-101500_Chrome.mp4');
    final eigen = video('IMG_0003.MOV');
    final plan = await ImportPlanDienst(
      db,
      importe,
    ).erstelle([iphone.path, ios18.path, android.path, eigen.path]);
    expect(plan.nachPfad[iphone.path]!.archivieren, isTrue);
    expect(plan.nachPfad[ios18.path]!.archivieren, isTrue);
    expect(plan.nachPfad[android.path]!.archivieren, isTrue);
    expect(plan.nachPfad[eigen.path]!.archivieren, isFalse);

    await aufnahme('aufnahme', 'RPReplay_Final1715508900.MP4', typ: 'VIDEO');
    await aufnahme('film', 'IMG_0003.MOV', typ: 'VIDEO', hersteller: 'Apple');
    expect(await regelTreffer(db, await regel()), ['aufnahme']);
  });

  test('die Zeitleiste ohne Empfangenes – Raster und Liste', () async {
    await vier();
    expect(await db.zeitleisteOhneEmpfangeneWert(), isFalse);
    await db.setzeZeitleisteOhneEmpfangene(true);
    expect(await db.zeitleisteOhneEmpfangeneWert(), isTrue);

    final raster = await db.watchRasterzeilen(ohneEmpfangene: true).first;
    expect(raster.map((z) => z.id), ['kamera']);
    final liste = await db.watchTimeline(ohneEmpfangene: true).first;
    expect(liste.map((a) => a.id), ['kamera']);
    expect(await db.watchRasterzeilen().first, hasLength(4));
    // Der ganze Monat für die Überschrift, mit demselben Filter.
    expect(
      (await db.aufnahmenImMonat(
        2026,
        6,
        ohneEmpfangene: true,
      )).map((a) => a.id),
      ['kamera'],
    );
    expect(await db.aufnahmenImMonat(2026, 6), hasLength(4));
    expect(await db.empfangeneUnter(['kamera', 'bote', 'bild', 'meme']), {
      'bote',
      'bild',
      'meme',
    });
    // Archiv und Favoriten zeigen weiter alles, was dort liegt.
    await db.fuehreAus(const FavoritSetzen(['meme'], true));
    expect(
      (await db
              .watchRasterzeilen(favoritesOnly: true, ohneEmpfangene: true)
              .first)
          .map((z) => z.id),
      ['meme'],
    );
  });
}
