import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/dateikopf.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault/services/native_image_converter.dart';
import 'package:farbverwaltung/farbverwaltung.dart';
import 'package:kern/services/jpeg_icc.dart';
import 'package:path/path.dart' as p;

/// Der echte Wandler der Rechner unter Linux und Windows, der sich merkt,
/// wie gross er verkleinern sollte.
class _Zaehlend extends WerkzeugBildwerkzeuge {
  final kanten = <int?>[];

  @override
  Future<Uint8List?> convertToJpegBytes(
    File file, {
    int? maxDimension = 2048,
    double quality = 0.9,
    bool objektivkorrektur = true,
  }) {
    kanten.add(maxDimension);
    return super.convertToJpegBytes(
      file,
      maxDimension: maxDimension,
      quality: quality,
      objektivkorrektur: objektivkorrektur,
    );
  }
}

/// Ein Wandler, der es versucht und scheitert.
class _Scheitert extends KeineBildwerkzeuge {
  var versuche = 0;

  @override
  Future<Uint8List?> convertToJpegBytes(
    File file, {
    int? maxDimension = 2048,
    double quality = 0.9,
    bool objektivkorrektur = true,
  }) async {
    versuche++;
    return null;
  }
}

/// Die Miniatur eines JPEG kam am Rechner aus Dart, das dafür das ganze
/// Original dekodierte (#675): 340 ms bei 12, 640 ms bei 24 und 1,15 s bei
/// 45 Megapixeln. Jetzt macht sie der Wandler (ImageIO, libvips), und sie
/// muss so aussehen wie bisher: gleich gross, nach dem EXIF gedreht, mit
/// dem Farbprofil und ohne die übrigen Angaben.
void main() {
  late Directory ordner;
  late AppDatabase db;
  late StoragePaths paths;

  setUp(() async {
    ordner = Directory.systemTemp.createTempSync('pv_miniatur_rechner_');
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(
      Directory(p.join(ordner.path, 'lib')),
    );
    // Ohne Werkzeuge: Der Wandler rechnet dann selbst in Dart – derselbe
    // Weg wie unter Linux und Windows ohne libvips.
    DesktopImageTools.stelleWerkzeuge({});
  });

  tearDown(() async {
    DesktopImageTools.vergissWerkzeuge();
    await db.close();
    await ordner.delete(recursive: true);
  });

  final profil = Uint8List.fromList(List<int>.generate(538, (i) => i % 256));

  /// Quer gespeichert, links rot und rechts blau, mit Farbprofil,
  /// Aufnahmeort und der Lage [lage].
  File foto(String name, int lage) {
    final bild = img.Image(width: 1600, height: 1000);
    img.fillRect(
      bild,
      x1: 0,
      y1: 0,
      x2: 799,
      y2: 999,
      color: img.ColorRgb8(255, 0, 0),
    );
    img.fillRect(
      bild,
      x1: 800,
      y1: 0,
      x2: 1599,
      y2: 999,
      color: img.ColorRgb8(0, 0, 255),
    );
    bild.exif.imageIfd.orientation = lage;
    bild.exif.gpsIfd.gpsLatitude = 52.370216;
    bild.exif.gpsIfd.gpsLongitude = 9.735603;
    bild.iccProfile = img.IccProfile(
      'ICC_PROFILE',
      img.IccProfileCompression.none,
      profil,
    );
    return File(p.join(ordner.path, name))
      ..writeAsBytesSync(img.encodeJpg(bild, quality: 90));
  }

  ({int breite, int hoehe, String oben, String unten, List<int>? icc, bool ort})
  miniatur(ThumbnailResult r) {
    final roh = paths.absolute(r.thumbnailRelativePath!).readAsBytesSync();
    expect(jpegExifLage(roh) ?? 1, 1, reason: 'kein Betrachter dreht nach');
    final m = img.decodeJpg(roh)!;
    String farbe(img.Pixel px) => px.r > 200 && px.b < 60
        ? 'rot'
        : px.b > 200 && px.r < 60
        ? 'blau'
        : 'anders';
    return (
      breite: m.width,
      hoehe: m.height,
      oben: farbe(m.getPixel(m.width ~/ 2, m.height ~/ 8)),
      unten: farbe(m.getPixel(m.width ~/ 2, m.height * 7 ~/ 8)),
      icc: m.iccProfile?.decompressed(),
      ort: m.exif.gpsIfd.gpsLatitude != null,
    );
  }

  for (final (lage, oben, unten) in [(6, 'rot', 'blau'), (8, 'blau', 'rot')]) {
    test(
      'Lage $lage: über den Wandler, und sie sieht aus wie bisher',
      () async {
        final datei = foto('lage$lage.jpg', lage);
        final wandler = _Zaehlend();
        final neu = await ImportService(
          db,
          paths,
          bildwerkzeuge: wandler,
        ).generateThumbnailAndPreview(datei, 'neu$lage', '.jpg');
        // Der bisherige Weg: Dart dekodiert das ganze Original.
        final bisher = await ImportService(
          db,
          paths,
          bildwerkzeuge: const KeineBildwerkzeuge(),
        ).generateThumbnailAndPreview(datei, 'bisher$lage', '.jpg');

        expect(wandler.kanten, [miniaturKante], reason: 'bisher nie gefragt');
        expect(neu.previewRelativePath, isNull, reason: 'am Rechner keine');
        // Die Masse des Originals, nach seiner Lage gedreht.
        expect([neu.width, neu.height], [1000, 1600]);
        expect([neu.width, neu.height], [bisher.width, bisher.height]);

        final a = miniatur(neu), b = miniatur(bisher);
        expect([a.breite, a.hoehe], [250, miniaturKante]);
        expect([a.breite, a.hoehe], [b.breite, b.hoehe]);
        expect([a.oben, a.unten], [oben, unten]);
        expect([a.oben, a.unten], [b.oben, b.unten]);
        expect(a.icc, profil, reason: 'sonst sähe das Raster andere Farben');
        expect(a.icc, b.icc);
        expect([a.ort, b.ort], [false, false], reason: 'den Ort trägt die DB');
      },
    );
  }

  test('scheitert der Wandler, rechnet Dart wie bisher', () async {
    final datei = foto('scheitert.jpg', 6);
    final wandler = _Scheitert();
    final r = await ImportService(
      db,
      paths,
      bildwerkzeuge: wandler,
    ).generateThumbnailAndPreview(datei, 'x', '.jpg');
    expect(wandler.versuche, 1);
    expect([r.width, r.height], [1000, 1600]);
    final m = miniatur(r);
    expect([m.breite, m.hoehe, m.oben], [250, miniaturKante, 'rot']);
  });

  /// **Ohne libvips verkleinert der Dekoder der Oberfläche** (#683). Unter
  /// Linux und Windows fehlt `vipsthumbnail` im Paket, und der Wandler
  /// dekodierte in Dart wieder das ganze Original. Der Dekoder liest ein
  /// JPEG gleich verkleinert; die Miniatur muss so aussehen wie die aus
  /// Dart.
  ///
  /// Welcher Weg es war, sagt [AppBildwerkzeuge.vomDekoderFuerTests]
  /// (#690). Am Ergebnis allein lässt es sich nicht ablesen: Am Mac gibt
  /// es im Prüfstand keinen Kanal, der bisherige Weg liefert `null`; unter
  /// Linux und Windows rechnet er in Dart und liefert ein Bild.
  group('ohne libvips über den Dekoder (#683)', () {
    setUp(() {
      AppBildwerkzeuge.jpegUeberDekoderFuerTests = true;
      AppBildwerkzeuge.vomDekoderFuerTests = 0;
    });
    tearDown(() => AppBildwerkzeuge.jpegUeberDekoderFuerTests = null);

    /// Was der bisherige Weg aus [datei] macht – ohne den Dekoder.
    Future<Uint8List?> bisherigerWeg(File datei) =>
        NativeImageConverter.convertToJpegBytes(
          datei,
          maxDimension: miniaturKante,
        );

    /// Wie [foto], das Farbprofil aber so in Teilen abgelegt, wie Kameras
    /// es schreiben (`package:image` lässt Nummer und Anzahl weg).
    File kamerafoto(String name, int lage) {
      final roh = foto(name, lage);
      final bild = img.decodeJpg(roh.readAsBytesSync())!..iccProfile = null;
      return roh..writeAsBytesSync(
        JpegIcc.schreiben(
          Uint8List.fromList(img.encodeJpg(bild, quality: 90)),
          profil,
        ),
      );
    }

    for (final (lage, oben, unten) in [
      (1, 'rot', 'rot'),
      (6, 'rot', 'blau'),
      (8, 'blau', 'rot'),
    ]) {
      test('Lage $lage: gleich gross, gleich gedreht, mit Profil', () async {
        final datei = kamerafoto('dekoder$lage.jpg', lage);
        final direkt = await const AppBildwerkzeuge().convertToJpegBytes(
          datei,
          maxDimension: miniaturKante,
          quality: 0.8,
        );
        expect(direkt, isNotNull, reason: 'der Dekoderweg');
        expect(AppBildwerkzeuge.vomDekoderFuerTests, 1);

        final neu = await ImportService(
          db,
          paths,
          bildwerkzeuge: const AppBildwerkzeuge(),
        ).generateThumbnailAndPreview(datei, 'neu$lage', '.jpg');
        final bisher = await ImportService(
          db,
          paths,
          bildwerkzeuge: const KeineBildwerkzeuge(),
        ).generateThumbnailAndPreview(datei, 'bisher$lage', '.jpg');

        final roh = paths
            .absolute(neu.thumbnailRelativePath!)
            .readAsBytesSync();
        expect(roh, direkt, reason: 'der Import nahm den Dekoderweg');
        expect([neu.width, neu.height], [bisher.width, bisher.height]);
        final a = miniatur(neu), b = miniatur(bisher);
        expect([a.breite, a.hoehe], [b.breite, b.hoehe]);
        if (lage != 1) expect([a.oben, a.unten], [oben, unten]);
        expect([a.oben, a.unten], [b.oben, b.unten]);
        expect(JpegIcc.lesen(roh), profil, reason: 'sonst andere Farben');
        expect(a.ort, isFalse, reason: 'den Ort trägt die DB');
      });
    }

    test(
      'die Punkte kommen ohne Umrechnung, das Profil gilt für sie',
      () async {
        // Rechnete der Dekoder in sRGB um, gehörte das Profil des Originals
        // nicht mehr zur Miniatur. Ein echtes Display-P3-Profil und ein
        // Farbton, den sRGB anders schreibt, zeigen es.
        final p3 = Farbengine.standard(Standardfarbraum.displayP3);
        final bild = img.Image(width: 1600, height: 1200)
          ..clear(img.ColorRgb8(200, 100, 50));
        final datei = File(p.join(ordner.path, 'ton.jpg'))
          ..writeAsBytesSync(
            JpegIcc.schreiben(
              Uint8List.fromList(img.encodeJpg(bild, quality: 95)),
              p3,
            ),
          );

        final jpeg = await const AppBildwerkzeuge().convertToJpegBytes(
          datei,
          maxDimension: miniaturKante,
          quality: 0.8,
        );

        final m = img.decodeJpg(jpeg!)!;
        expect((m.width, m.height), (miniaturKante, 300));
        final px = m.getPixel(200, 150);
        expect(px.r, closeTo(200, 4));
        expect(px.g, closeTo(100, 4));
        expect(px.b, closeTo(50, 4));
        expect(JpegIcc.lesen(jpeg), p3);
      },
    );

    test('ist libvips da, nimmt der Dekoder es ihm nicht ab', () async {
      final vips = File(p.join(ordner.path, 'vipsthumbnail'))
        ..writeAsStringSync('#!/bin/sh\necho gefragt >> "\$0.log"\nexit 1\n');
      Process.runSync('chmod', ['+x', vips.path]);
      DesktopImageTools.stelleWerkzeuge({'vipsthumbnail': vips.path});

      final datei = kamerafoto('vips.jpg', 1);
      final r = await const AppBildwerkzeuge().convertToJpegBytes(
        datei,
        maxDimension: miniaturKante,
      );

      // Der Dekoder kam nicht dran; es blieb beim bisherigen Weg. Der fragt
      // unter Linux libvips selbst (das hier scheitert, dann rechnet Dart),
      // am Mac im Prüfstand nichts.
      expect(AppBildwerkzeuge.vomDekoderFuerTests, 0);
      expect(r, await bisherigerWeg(datei));
    }, testOn: '!windows');

    test('was kein JPEG ist, nimmt den bisherigen Weg', () async {
      final png = File(p.join(ordner.path, 'bild.png'))
        ..writeAsBytesSync(img.encodePng(img.Image(width: 800, height: 600)));
      final r = await const AppBildwerkzeuge().convertToJpegBytes(
        png,
        maxDimension: miniaturKante,
      );
      expect(AppBildwerkzeuge.vomDekoderFuerTests, 0);
      expect(r, await bisherigerWeg(png));
    });

    test('ein kleines JPEG wird nicht vergrössert', () async {
      final klein = File(p.join(ordner.path, 'klein.jpg'))
        ..writeAsBytesSync(img.encodeJpg(img.Image(width: 300, height: 200)));
      final r = await const AppBildwerkzeuge().convertToJpegBytes(
        klein,
        maxDimension: miniaturKante,
      );
      expect(AppBildwerkzeuge.vomDekoderFuerTests, 0, reason: 'nicht über ihn');
      expect(r, await bisherigerWeg(klein));
    });
  });

  test('am Server bleibt es beim Ansichtsbild (#379)', () async {
    final datei = foto('server.jpg', 1);
    final wandler = _Zaehlend();
    await ImportService(
      db,
      paths,
      bildwerkzeuge: wandler,
      ansichtsbilder: true,
    ).generateThumbnailAndPreview(datei, 's', '.jpg');
    // Zu klein für ein Ansichtsbild – und am Server keine Miniatur über
    // den Wandler.
    expect(wandler.kanten, isEmpty);
  });
}
