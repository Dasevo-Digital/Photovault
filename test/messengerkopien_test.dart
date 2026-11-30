import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/auswertung/auswertungen.dart';
import 'package:kern/auswertung/kopienstapeln.dart';
import 'package:kern/auswertung/modelle.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/messengerkopien.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

/// Messenger-Kopien unter ihr Original (#513): verkleinerte JPEGs ohne
/// Kamera, Ort und Aufnahmezeit, die ein Messenger unter einem Zufallsnamen
/// ablegt. Der Formatstapel erkennt sie nicht, weil Name und Zeit nichts
/// gemeinsam haben; erkannt wird am Bildinhalt.

/// Ein Testbild mit Struktur: Verlauf, Wellen und ein heller Block. Mit
/// [gespiegelt] dieselben Zutaten an anderer Stelle – wie ein zweites Foto
/// derselben Szene.
img.Image muster(int breite, int hoehe, {bool gespiegelt = false}) {
  final bild = img.Image(width: breite, height: hoehe);
  for (var y = 0; y < hoehe; y++) {
    for (var x = 0; x < breite; x++) {
      final u = (gespiegelt ? breite - 1 - x : x) / breite;
      final v = y / hoehe;
      var w =
          0.4 * u +
          0.3 * v +
          0.15 * math.sin(u * 17) * math.cos(v * 11) +
          (u > 0.55 && u < 0.8 && v > 0.2 && v < 0.5 ? 0.35 : 0);
      w = w.clamp(0, 1);
      bild.setPixelRgb(
        x,
        y,
        (w * 255).round(),
        (w * 200 + 30).round().clamp(0, 255),
        ((1 - w) * 180).round(),
      );
    }
  }
  return bild;
}

/// Was ein Messenger daraus macht: halb so gross, stärker komprimiert und
/// etwas heller (ein HDR-Foto wird dabei abgeflacht).
img.Image messengerfassung(img.Image original) {
  final klein = img.copyResize(
    original,
    width: original.width ~/ 2,
    height: original.height ~/ 2,
  );
  final heller = img.adjustColor(klein, brightness: 1.1, contrast: 0.95);
  return img.decodeJpg(img.encodeJpg(heller, quality: 55))!;
}

/// Ein normierter Vektor in Richtung [winkel] (Bogenmass) zur ersten Achse:
/// Das Skalarprodukt zweier solcher Vektoren ist der Kosinus des
/// Winkelunterschieds.
Float32List vektor(double winkel, {int dim = 8}) {
  final v = Float32List(dim);
  v[0] = math.cos(winkel);
  v[1] = math.sin(winkel);
  return v;
}

/// Der Winkel zur ersten Achse, der die Ähnlichkeit [s] ergibt.
double fuer(double s) => math.acos(s);

void main() {
  group('Regeln', () {
    test('die Masse passen: gleiches Seitenverhältnis in gleicher Lage, '
        'nicht grösser', () {
      expect(kopieMassePassen(1536, 2048, 3024, 4032), isTrue);
      expect(
        kopieMassePassen(2062, 3664, 2062, 3664),
        isTrue,
        reason: 'gleich',
      );
      expect(
        kopieMassePassen(4032, 5376, 3024, 4032),
        isFalse,
        reason: 'grösser',
      );
      expect(kopieMassePassen(1600, 900, 3024, 4032), isFalse, reason: '16:9');
      expect(
        kopieMassePassen(2048, 1536, 3024, 4032),
        isFalse,
        reason: 'quer neben hoch',
      );
      expect(kopieMassePassen(0, 10, 3024, 4032), isFalse);
    });

    test('die Vorauswahl nimmt die ähnlichsten passenden Originale ab der '
        'Schwelle, höchstens drei', () {
      final kopie = (id: 'k', breite: 1536, hoehe: 2048, vektor: vektor(0));
      final originale = [
        for (final (id, s) in [
          ('a', 0.99),
          ('b', 0.95),
          ('c', 0.93),
          ('d', 0.91),
          ('e', 0.89),
        ])
          (id: id, breite: 3024, hoehe: 4032, vektor: vektor(fuer(s))),
        // Ähnlich, aber 16:9: fällt heraus.
        (id: 'quer', breite: 3840, hoehe: 2160, vektor: vektor(0)),
      ];
      final paare = kopiepaare(Kopiesuche([kopie], originale));
      expect([for (final p in paare) p.original], ['a', 'b', 'c']);
      expect(paare.first.aehnlichkeit, closeTo(0.99, 1e-6));
    });

    test('ein verdorbener Vektor ergibt keinen Treffer', () {
      final kaputt = Float32List(8)..[0] = double.nan;
      final paare = kopiepaare(
        Kopiesuche(
          [(id: 'k', breite: 100, hoehe: 100, vektor: kaputt)],
          [(id: 'o', breite: 200, hoehe: 200, vektor: vektor(0))],
        ),
      );
      expect(paare, isEmpty);
    });

    test('der Pixelabdruck erkennt die Messengerfassung und trennt ein '
        'anderes Foto derselben Szene', () {
      final original = muster(400, 300);
      final kopie = messengerfassung(original);
      final anderes = muster(400, 300, gespiegelt: true);
      final a = pixelabdruck(original)!;
      final k = pixelabdruck(kopie)!;
      final x = pixelabdruck(anderes)!;
      expect(pixelaehnlichkeit(a, k), greaterThanOrEqualTo(kopiePixelSchwelle));
      expect(pixelaehnlichkeit(a, x), lessThan(kopiePixelSchwelle));
      expect(pixelaehnlichkeit(a, a), closeTo(1, 1e-9));
    });

    test('eine Schwarzweiss-Fassung ist keine Kopie, die Messengerfassung '
        'behält die Farbe', () {
      final original = muster(400, 300);
      final grau = img.grayscale(original.clone());
      // Für den Pixelabdruck ist sie dasselbe Bild …
      expect(
        pixelaehnlichkeit(pixelabdruck(original)!, pixelabdruck(grau)!),
        greaterThanOrEqualTo(kopiePixelSchwelle),
      );
      // … erst die Farbe trennt sie.
      expect(
        kopieFarbeErhalten(farbigkeit(grau), farbigkeit(original)),
        isFalse,
      );
      expect(
        kopieFarbeErhalten(
          farbigkeit(messengerfassung(original)),
          farbigkeit(original),
        ),
        isTrue,
      );
      expect(kopieFarbeErhalten(0, 0.005), isTrue, reason: 'graues Original');
    });

    test('ein einfarbiges Bild hat keinen Abdruck', () {
      final grau = img.Image(width: 50, height: 50)
        ..clear(img.ColorRgb8(128, 128, 128));
      expect(pixelabdruck(grau), isNull);
    });
  });

  group('Stapeln', () {
    late Directory temp;
    late AppDatabase db;
    late StoragePaths pfade;

    setUp(() async {
      temp = Directory.systemTemp.createTempSync('pv_kopien_');
      db = AppDatabase(NativeDatabase.memory());
      pfade = await StoragePaths.forTesting(
        Directory(p.join(temp.path, 'lib')),
      );
      await db.setzeFormateStapeln(true);
    });

    tearDown(() async {
      await db.close();
      temp.deleteSync(recursive: true);
    });

    final zeit = DateTime(2026, 11, 30, 10, 42, 32);

    /// Ein Bild; mit [bild] samt Miniatur auf der Platte.
    Future<void> lege(
      String id, {
      String? name,
      String? kamera,
      double? breite,
      int w = 3024,
      int h = 4032,
      img.Image? bild,
      Float32List? einbettung,
      bool favorit = false,
      int sterne = 0,
      bool archiv = false,
      String? stapel,
      bool titel = false,
    }) async {
      String? miniatur;
      if (bild != null) {
        miniatur = 'thumbnails/$id.jpg';
        final datei = pfade.absolute(miniatur);
        await datei.parent.create(recursive: true);
        await datei.writeAsBytes(img.encodeJpg(bild, quality: 90));
      }
      await db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: name ?? '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: id,
          type: 'IMAGE',
          fileCreatedAt: zeit,
          importedAt: zeit,
          cameraModel: Value(kamera),
          latitude: Value(breite),
          longitude: Value(breite == null ? null : 7.1),
          widthPx: Value(w),
          heightPx: Value(h),
          thumbnailRelativePath: Value(miniatur),
          isFavorite: Value(favorit),
          rating: Value(sterne),
          isArchived: Value(archiv),
          stackId: Value(stapel),
          isStackCover: Value(titel),
        ),
      );
      if (einbettung != null) await db.saveEmbedding(id, einbettung);
    }

    Future<AssetData> holen(String id) async => (await db.assetById(id))!;

    Future<Set<String>> sichtbar() async => {
      for (final z
          in await db
              .customSelect('SELECT id FROM assets WHERE $rasterSichtbar')
              .get())
        z.read<String>('id'),
    };

    test('die Kopie liegt verdeckt unter dem Original, ihre Angaben ziehen '
        'um', () async {
      await lege('heic', kamera: 'iPhone 14');
      await lege('jpg', w: 1536, h: 2048, favorit: true, sterne: 4);
      await db.createAlbum(
        AlbumsCompanion.insert(
          id: 'urlaub',
          name: 'Urlaub',
          createdAt: DateTime(2026),
        ),
      );
      await db.addAssetsToAlbum('urlaub', ['jpg']);

      expect(await db.stapleKopien([(kopie: 'jpg', original: 'heic')]), 1);
      final original = await holen('heic');
      final kopie = await holen('jpg');
      expect(istKopienstapel(original.stackId), isTrue);
      expect(kopie.stackId, original.stackId);
      expect(original.isStackCover, isTrue);
      expect(await sichtbar(), {'heic'});
      expect(original.isFavorite, isTrue);
      expect(original.rating, 4);
      expect(kopie.isFavorite, isFalse, reason: 'verschoben, nicht kopiert');
      expect(
        [for (final a in await db.albumAufnahmen('urlaub')) a.id],
        ['heic'],
        reason: 'das Album zeigt weiter das Foto',
      );

      // Ein zweiter Lauf ändert nichts.
      expect(await db.stapleKopien([(kopie: 'jpg', original: 'heic')]), 0);
    });

    test('Kamera, Ort oder grössere Masse machen keine Kopie', () async {
      await lege('heic', kamera: 'iPhone 14');
      await lege('mitKamera', w: 1536, h: 2048, kamera: 'Pixel 8');
      await lege('mitOrt', w: 1536, h: 2048, breite: 50.7);
      await lege('groesser', w: 4032, h: 5376);
      expect(
        await db.stapleKopien([
          (kopie: 'mitKamera', original: 'heic'),
          (kopie: 'mitOrt', original: 'heic'),
          (kopie: 'groesser', original: 'heic'),
        ]),
        0,
      );
      expect(
        {for (final k in await db.kopiekandidaten()) k.id},
        {'groesser'},
        reason: 'nur ohne Kamera und Ort',
      );
    });

    test('von Hand aufgelöst, kommt die Kopie nicht wieder', () async {
      await lege('heic', kamera: 'iPhone 14');
      await lege('jpg', w: 1536, h: 2048);
      await db.stapleKopien([(kopie: 'jpg', original: 'heic')]);
      final stapel = (await holen('heic')).stackId!;

      await db.fuehreAus(VariantenAufloesen(stapel));
      expect(await sichtbar(), {'heic', 'jpg'});
      expect(await db.kopiekandidaten(), isEmpty);
      expect(await db.stapleKopien([(kopie: 'jpg', original: 'heic')]), 0);
    });

    test('Ausschalten zeigt Kopien und Gäste wieder einzeln', () async {
      // Ein Original frei, eines in einer Serie.
      await lege('heic', kamera: 'iPhone 14');
      await lege('jpg', w: 1536, h: 2048);
      await lege('s1', kamera: 'iPhone 14', stapel: 'serie-1', titel: true);
      await lege('s2', kamera: 'iPhone 14', stapel: 'serie-1');
      await db.createStack('serie-1', ['s1', 's2'], 's1');
      await lege('s2kopie', w: 1536, h: 2048);

      expect(
        await db.stapleKopien([
          (kopie: 'jpg', original: 'heic'),
          (kopie: 's2kopie', original: 's2'),
        ]),
        2,
      );
      expect((await holen('s2kopie')).stackId, 'serie-1');
      expect(await sichtbar(), {'heic', 's1'});

      await db.fuehreAus(const FormateStapelnSetzen(false));
      expect(await sichtbar(), {'heic', 'jpg', 's1', 's2kopie'});
      expect((await holen('s2')).stackId, 'serie-1', reason: 'Serie bleibt');
    });

    test('in eine Serie nur ohne eigene Angaben', () async {
      await lege('s1', kamera: 'iPhone 14', stapel: 'serie-1', titel: true);
      await lege('s2', kamera: 'iPhone 14', stapel: 'serie-1');
      await db.createStack('serie-1', ['s1', 's2'], 's1');
      await lege('kopie', w: 1536, h: 2048, sterne: 3);
      expect(await db.stapleKopien([(kopie: 'kopie', original: 's2')]), 0);
      expect((await holen('kopie')).stackId, isNull);
    });

    test(
      'liegt das Original in einem Formatstapel, kommt die Kopie dazu',
      () async {
        await lege('raw', name: 'IMG_1.DNG', kamera: 'iPhone 17 Pro');
        await lege('heic', name: 'IMG_1.HEIC', kamera: 'iPhone 17 Pro');
        final stapel = variantenstapelId('format-1');
        await db.createStack(stapel, ['raw', 'heic'], 'heic');
        await lege('jpg', w: 1536, h: 2048, favorit: true);

        expect(await db.stapleKopien([(kopie: 'jpg', original: 'raw')]), 1);
        expect((await holen('jpg')).stackId, stapel);
        expect((await holen('heic')).isFavorite, isTrue, reason: 'Titelbild');
        expect(await sichtbar(), {'heic'});
      },
    );

    test('Archiv: sichtbar bleibt, was eines von beiden zeigte', () async {
      await lege('heic', kamera: 'iPhone 14', archiv: true);
      await lege('jpg', w: 1536, h: 2048);
      await db.stapleKopien([(kopie: 'jpg', original: 'heic')]);
      expect((await holen('heic')).isArchived, isFalse);
    });

    test('die Datierung lässt verdeckte Kopien aus', () async {
      await lege('heic', kamera: 'iPhone 14', einbettung: vektor(0));
      await lege('jpg', w: 1536, h: 2048, einbettung: vektor(0));
      await (db.update(db.assets)..where((t) => t.id.equals('jpg'))).write(
        const AssetsCompanion(datumGeschaetzt: Value(true)),
      );
      expect(
        [for (final k in await db.datierungskandidaten()) k.asset.id],
        ['jpg'],
      );
      await db.stapleKopien([(kopie: 'jpg', original: 'heic')]);
      expect(await db.datierungskandidaten(), isEmpty);
    });

    group('Erkennen mit Miniaturen', () {
      late img.Image original;

      setUp(() async {
        original = muster(300, 400);
        await lege(
          'heic',
          name: '80000000001__0A1B2C3D.HEIC',
          kamera: 'iPhone 14',
          bild: original,
          einbettung: vektor(fuer(0.95)),
        );
        // Ein zweites Foto derselben Szene, nach der Einbettung sogar
        // näher an der Kopie als das Original.
        await lege(
          'serienbild',
          kamera: 'iPhone 14',
          bild: muster(300, 400, gespiegelt: true),
          einbettung: vektor(fuer(0.97)),
        );
      });

      Future<void> legeKopie() => lege(
        'kopie',
        name: '5f0c2e7a-1b3d-4c8e-9a6f-2d4b7e1c0a93.jpg',
        w: 1536,
        h: 2048,
        bild: messengerfassung(original),
        einbettung: vektor(0),
      );

      test('über die ganze Bibliothek: die Kopie kommt zum Original, nicht '
          'zum ähnlicheren Serienbild', () async {
        await legeKopie();
        expect(await stapleMessengerKopien(db, pfade), 1);
        expect((await holen('kopie')).stackId, (await holen('heic')).stackId);
        expect((await holen('serienbild')).stackId, isNull);
        expect(await sichtbar(), {'heic', 'serienbild'});
      });

      test('nur für neue Einbettungen, auch wenn das Original nach der '
          'Kopie kommt', () async {
        await legeKopie();
        expect(await stapleMessengerKopien(db, pfade, nur: {'serienbild'}), 0);
        expect(await stapleMessengerKopien(db, pfade, nur: {'heic'}), 1);
      });

      test(
        'die Auswertung prüft, was eine neue Einbettung bekommen hat',
        () async {
          db.nimmNeueEinbettungen();
          await legeKopie();
          expect(db.nimmNeueEinbettungen(), {'kopie'});
          await db.saveEmbedding('kopie', vektor(0));
          final auswertungen = Auswertungen(
            db: db,
            paths: pfade,
            modelle: Modelle(),
          );
          await auswertungen.kopienNachpruefen();
          expect((await holen('kopie')).stackId, isNotNull);
          expect(db.nimmNeueEinbettungen(), isEmpty);
        },
      );

      test('ausgeschaltet oder verbunden wird nichts gestapelt', () async {
        await legeKopie();
        await db.setzeFormateStapeln(false);
        expect(await stapleMessengerKopien(db, pfade), 0);
        await db.setzeFormateStapeln(true);
        db.umleitung = <T>(Befehl<T> b) => b.anwenden(db);
        expect(await stapleMessengerKopien(db, pfade), 0);
        db.umleitung = null;
        expect(await stapleMessengerKopien(db, pfade), 1);
      });

      test(
        'eine Schwarzweiss-Fassung kommt nicht unter das Farbfoto',
        () async {
          await lege(
            'grau',
            w: 1536,
            h: 2048,
            bild: img.grayscale(original.clone()),
            einbettung: vektor(0),
          );
          expect(await stapleMessengerKopien(db, pfade), 0);
        },
      );

      test(
        'ohne Miniatur und ohne lesbare Datei bleibt alles, wie es ist',
        () async {
          await legeKopie();
          await pfade.absolute('thumbnails/heic.jpg').delete();
          expect(await stapleMessengerKopien(db, pfade), 0);
        },
      );
    });
  });
}
