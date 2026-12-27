import 'package:photo_vault/services/library_location.dart';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:kern/db/database.dart';
import 'package:photo_vault/services/export_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/jpeg_icc.dart';
import 'package:kern/services/textstellen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Datenschutzexport verändert den Gesichtsbereich', () {
    final source = img.Image(width: 100, height: 100);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        source.setPixelRgb(x, y, x * 2, y * 2, (x + y) % 255);
      }
    }
    final before = Uint8List.fromList(img.encodeJpg(source, quality: 100));
    final result = verdeckeGesichter((
      bytes: before,
      boxen: const [(0.25, 0.25, 0.5, 0.5)],
    ));
    final decoded = img.decodeJpg(result)!;
    final original = img.decodeJpg(before)!;
    expect(decoded.getPixel(50, 50), isNot(original.getPixel(50, 50)));
    expect(result, isNotEmpty);
  });

  // #678: Seit #505 rechnet die Farbverwaltung bis 120 MP um, das Verdecken
  // prüfte weiter mit der Vorgabe von JpegIcc.masse (32 MP) und warf
  // darüber `pv_jpeg_masse`. Ein Export in voller Auflösung mit Verdecken
  // scheiterte, derselbe ohne ging durch.
  group('über 32 MP (#678)', () {
    test('ein Gesicht wird verwischt statt pv_jpeg_masse', () {
      // 6000 × 5400 = 32,4 MP, wie eine Kamera mit 45 MP nach einem
      // leichten Zuschnitt. Eine Fläche, gemustert nur im Gesicht, damit
      // Kodieren und Dekodieren in reinem Dart schnell gehen.
      const breite = 6000, hoehe = 5400;
      const box = (0.5, 0.5, 0.05, 0.05);
      final bild = img.Image(width: breite, height: hoehe)
        ..clear(img.ColorRgb8(90, 120, 150));
      final x0 = (box.$1 * breite).round(), y0 = (box.$2 * hoehe).round();
      final w = (box.$3 * breite).round(), h = (box.$4 * hoehe).round();
      for (var y = y0; y < y0 + h; y++) {
        for (var x = x0; x < x0 + w; x++) {
          final hell = ((x - x0) ~/ 4 + (y - y0) ~/ 4).isEven;
          bild.setPixelRgb(x, y, hell ? 255 : 0, hell ? 255 : 0, 0);
        }
      }
      final vorher = Uint8List.fromList(img.encodeJpg(bild, quality: 95));
      expect(
        () => JpegIcc.masse(vorher),
        throwsFormatException,
        reason: 'über der alten Grenze',
      );

      final nachher = img.decodeJpg(
        verdeckeGesichter((bytes: vorher, boxen: const [box])),
      )!;
      expect((nachher.width, nachher.height), (breite, hoehe));

      // Im Gesicht ist das Schachbrett verwischt: Die Punkte liegen
      // nicht mehr nahe Schwarz oder Weiss.
      var hart = 0, gezaehlt = 0;
      for (var y = y0 + h ~/ 4; y < y0 + 3 * h ~/ 4; y += 7) {
        for (var x = x0 + w ~/ 4; x < x0 + 3 * w ~/ 4; x += 7) {
          final r = nachher.getPixel(x, y).r;
          if (r < 40 || r > 215) hart++;
          gezaehlt++;
        }
      }
      expect(hart / gezaehlt, lessThan(0.1));
      // Ausserhalb bleibt die Fläche.
      final aussen = nachher.getPixel(100, 100);
      expect(aussen.b, closeTo(150, 6));
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('über der gemeinsamen Grenze bleibt es bei pv_jpeg_masse', () {
      // Nur der Kopf zählt: Ein JPEG, dessen Rahmen mehr Pixel ansagt,
      // als Farbumrechnung und Wasserzeichen nehmen.
      final klein = Uint8List.fromList(
        img.encodeJpg(img.Image(width: 8, height: 8)),
      );
      final gross = _mitMassen(klein, breite: 12000, hoehe: 10001);
      expect(verdeckenHoechstensPixel, 120000000);
      expect(
        () => verdeckeGesichter((bytes: gross, boxen: const [])),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'pv_jpeg_masse',
          ),
        ),
      );
    });
  });

  // #678: Der Radius war bei 40 gedeckelt (sigma ≈ 27 px). Ein Gesicht in
  // voller Auflösung einer grossen Kamera behielt Augen, Nase und Mund.
  group('Verwischen wächst mit dem Ausschnitt (#678)', () {
    test('ein Gesicht von 2500 px ist danach glatt', () {
      // Acht Felder über den Ausschnitt, so gross wie Augen oder Mund.
      final vorher = _schachbrett(2500, 2500, felder: 8);
      final streuungVorher = _streuungInDerMitte(vorher);
      final nachher = verwischterAusschnitt(vorher.clone());

      expect((nachher.width, nachher.height), (2500, 2500));
      expect(streuungVorher, greaterThan(100));
      expect(
        _streuungInDerMitte(nachher) / streuungVorher,
        lessThan(0.1),
        reason: 'Mit sigma 27 px blieben über 90 % der Streuung.',
      );
      expect(
        _groessterSprung(nachher),
        lessThan(3),
        reason: 'Keine harten Übergänge mehr zwischen Nachbarpixeln.',
      );
    }, timeout: const Timeout(Duration(minutes: 1)));

    test('kleine Ausschnitte werden nicht schwächer verdeckt als bisher', () {
      for (final (breite, hoehe) in const [
        (24, 24),
        (40, 60),
        (64, 64),
        (65, 65),
        (100, 80),
        (60, 120),
        (300, 300),
      ]) {
        final vorher = _schachbrett(breite, hoehe, felder: 8);
        final bisher = img.gaussianBlur(
          vorher.clone(),
          radius: (breite ~/ 10).clamp(8, 40),
        );
        final jetzt = verwischterAusschnitt(vorher.clone());
        expect((jetzt.width, jetzt.height), (breite, hoehe));
        expect(
          _streuungInDerMitte(jetzt),
          lessThanOrEqualTo(_streuungInDerMitte(bisher) + 0.5),
          reason: '$breite × $hoehe',
        );
      }
    });
  });

  test('nur kennzeichentypische OCR-Zeilen werden ausgewählt', () {
    final json = textstellenNachJson(const [
      Textstelle(text: 'B AB 1234', links: .1, oben: .2, breite: .4, hoehe: .1),
      Textstelle(text: 'SOMMER', links: .1, oben: .5, breite: .4, hoehe: .1),
      Textstelle(text: 'A1', links: .1, oben: .7, breite: .4, hoehe: .1),
    ]);
    expect(kennzeichenBoxen(json), [(0.1, 0.2, 0.4, 0.1)]);
  });

  /// **Der Datenschutzexport verspricht etwas – und muss es halten.**
  ///
  /// „JPEG bis 2048 Pixel, ohne EXIF, GPS oder XMP" steht in der Auswahl.
  /// Erreicht wird das durch **Neurendern**; was sich nicht rendern lässt,
  /// kann diesen Weg nicht gehen. Vorher fiel genau das auf den Zweig
  /// „dann eben die Originaldatei kopieren" zurück, und ein Video ging
  /// bitgleich mit Ort, Gerät und Zeit hinaus. Der Satz „ein Export soll
  /// nichts auslassen" stimmt für eine Grössenvorgabe und kehrt sich bei
  /// einer Zusage um.
  group('Datenschutzexport hält seine Zusage', () {
    late Directory wurzel;
    late AppDatabase db;
    late StoragePaths paths;
    late Directory ziel;

    setUp(() async {
      wurzel = Directory.systemTemp.createTempSync('pv_datenschutz_');
      LibraryLocation.nutzeFuerTests(anker: wurzel);
      db = AppDatabase(NativeDatabase.memory());
      paths = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'library')),
      );
      ziel = Directory(p.join(wurzel.path, 'aus'))..createSync();
    });

    tearDown(() async {
      LibraryLocation.zuruecksetzenFuerTests();
      await db.close();
      wurzel.deleteSync(recursive: true);
    });

    Future<AssetData> aufnahme(String id, String name, String typ) async {
      final relativ = 'originals/$id${p.extension(name)}';
      final datei = paths.absolute(relativ);
      await datei.parent.create(recursive: true);
      datei.writeAsBytesSync(List<int>.generate(2048, (i) => i % 251));
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: name,
              relativePath: relativ,
              checksum: 'c_$id',
              type: typ,
              fileCreatedAt: DateTime(2026, 5, 1),
              importedAt: DateTime(2026, 5, 2),
            ),
          );
      return (db.select(db.assets)..where((t) => t.id.equals(id))).getSingle();
    }

    test('ein Video wird ausgelassen statt unverändert ausgeliefert', () async {
      final video = await aufnahme('v1', 'strand.mp4', 'VIDEO');

      await expectLater(
        ExportService(
          paths,
        ).exportAsset(video, ziel.path, vorgabe: Exportvorgabe.datenschutz()),
        throwsA(
          isA<DatenschutzNichtMoeglich>().having(
            (e) => e.dateiname,
            'dateiname',
            'strand.mp4',
          ),
        ),
      );
      expect(
        ziel.listSync(),
        isEmpty,
        reason: 'Am Zielort darf nichts liegen – auch keine halbe Kopie.',
      );
    });

    test(
      'das JPEG trägt keinen EXIF- und keinen IPTC-Block (BEA-139)',
      () async {
        // Wie ImageIO unter macOS: Beim Kodieren entstehen ein EXIF-Block
        // mit Farbraum und Bildmassen und ein leerer Photoshop/IPTC-Block.
        final exif = img.ExifData();
        exif.exifIfd['ColorSpace'] = img.IfdValueShort(1);
        exif.exifIfd['PixelXDimension'] = img.IfdValueShort(64);
        final mitExif = img.injectJpgExif(
          Uint8List.fromList(img.encodeJpg(img.Image(width: 64, height: 32))),
          exif,
        )!;
        final iptc = [
          0xFF,
          0xED,
          0x00,
          0x10,
          ...'Photoshop 3.0\u0000'.codeUnits,
        ];
        final gewandelt = Uint8List.fromList([
          ...mitExif.sublist(0, 2),
          ...iptc,
          ...mitExif.sublist(2),
        ]);
        const kanal = MethodChannel('photo_vault/image_convert');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              kanal,
              (aufruf) async =>
                  aufruf.method == 'convertToJpeg' ? gewandelt : null,
            );
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(kanal, null),
        );
        final foto = await aufnahme('f1', 'strand.jpg', 'IMAGE');

        final name = await ExportService(
          paths,
        ).exportAsset(foto, ziel.path, vorgabe: Exportvorgabe.datenschutz());

        final daten = File(p.join(ziel.path, name)).readAsBytesSync();
        final marken = <int>[];
        var i = 2;
        while (i + 4 <= daten.length && daten[i] == 0xFF) {
          final marke = daten[i + 1];
          if (marke == 0xDA) break;
          marken.add(marke);
          i += 2 + ((daten[i + 2] << 8) | daten[i + 3]);
        }
        expect(marken, isNot(contains(0xE1)), reason: 'kein EXIF/XMP');
        expect(marken, isNot(contains(0xED)), reason: 'kein IPTC');
        expect(img.decodeJpg(daten), isNotNull, reason: 'ein gültiges JPEG');
      },
      // Unter Linux und Windows wandeln Werkzeuge, nicht der native Kanal.
      skip: !Platform.isMacOS,
    );

    test(
      'die Gegenprobe: eine Grössenvorgabe kopiert dasselbe Video sehr wohl',
      () async {
        final video = await aufnahme('v2', 'strand.mp4', 'VIDEO');

        final name = await ExportService(paths).exportAsset(
          video,
          ziel.path,
          vorgabe: const Exportvorgabe(nachJpeg: true, maxKante: 2048),
        );

        final ergebnis = File(p.join(ziel.path, name));
        expect(ergebnis.existsSync(), isTrue);
        expect(
          ergebnis.readAsBytesSync(),
          paths.absolute(video.relativePath).readAsBytesSync(),
          reason:
              'Ohne Datenschutzvorgabe bleibt „nichts auslassen" richtig: '
              'Ein Video, das keine Grössenvorgabe annehmen kann, geht '
              'unverändert mit.',
        );
      },
    );
  });
}

/// Schwarz-weisses Schachbrett mit [felder] Feldern je Richtung.
img.Image _schachbrett(int breite, int hoehe, {required int felder}) {
  final bild = img.Image(width: breite, height: hoehe);
  for (var y = 0; y < hoehe; y++) {
    for (var x = 0; x < breite; x++) {
      final hell = (x * felder ~/ breite + y * felder ~/ hoehe).isEven;
      final wert = hell ? 255 : 0;
      bild.setPixelRgb(x, y, wert, wert, wert);
    }
  }
  return bild;
}

/// Standardabweichung des Rotkanals in der mittleren Hälfte von [bild]
/// (die Ränder verwischen gegen den Rand und zählen nicht).
double _streuungInDerMitte(img.Image bild) {
  var summe = 0.0, quadrate = 0.0, n = 0;
  final schritt = bild.width > 400 ? 5 : 1;
  for (var y = bild.height ~/ 4; y < 3 * bild.height ~/ 4; y += schritt) {
    for (var x = bild.width ~/ 4; x < 3 * bild.width ~/ 4; x += schritt) {
      final r = bild.getPixel(x, y).r.toDouble();
      summe += r;
      quadrate += r * r;
      n++;
    }
  }
  final mittel = summe / n;
  return math.sqrt(math.max(0, quadrate / n - mittel * mittel));
}

/// Grösster Helligkeitssprung zwischen waagrechten Nachbarn in der Mitte.
double _groessterSprung(img.Image bild) {
  var groesster = 0.0;
  final y = bild.height ~/ 2;
  for (var x = bild.width ~/ 4; x < 3 * bild.width ~/ 4; x++) {
    final d = (bild.getPixel(x + 1, y).r - bild.getPixel(x, y).r).abs();
    if (d > groesster) groesster = d.toDouble();
  }
  return groesster;
}

/// [jpeg] mit anderen Massen im ersten Bildrahmen (SOF) – für die Prüfung
/// der Grenze, ohne ein Bild dieser Grösse zu kodieren.
Uint8List _mitMassen(
  Uint8List jpeg, {
  required int breite,
  required int hoehe,
}) {
  final aus = Uint8List.fromList(jpeg);
  var i = 2;
  while (i + 9 < aus.length) {
    final marker = aus[i + 1];
    final laenge = (aus[i + 2] << 8) | aus[i + 3];
    if (marker >= 0xC0 &&
        marker <= 0xCF &&
        ![0xC4, 0xC8, 0xCC].contains(marker)) {
      aus[i + 5] = hoehe >> 8;
      aus[i + 6] = hoehe & 255;
      aus[i + 7] = breite >> 8;
      aus[i + 8] = breite & 255;
      return aus;
    }
    i += 2 + laenge;
  }
  throw StateError('kein Bildrahmen');
}
