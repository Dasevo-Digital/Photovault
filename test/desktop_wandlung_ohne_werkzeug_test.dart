import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:kern/services/platform/desktop_image_tools.dart';

/// Die Bildwandlung unter Linux und Windows für das, was Dart selbst
/// liest – JPEG, PNG und Verwandte.
///
/// Bis hierher ging auch ein JPEG an dcraw_emu, und das lehnt es ab. Die
/// Wandlung lieferte nichts; der Export in kleinerer Grösse kopierte das
/// Original, der Datenschutzexport scheiterte an jedem gewöhnlichen Foto.
/// Der Weg braucht kein Werkzeug und läuft deshalb auf jeder Plattform.
void main() {
  late Directory temp;
  setUp(() {
    temp = Directory.systemTemp.createTempSync('pv_dartwandlung_');
    // Ohne jedes Werkzeug, auch ohne libvips (#274): Hier geht es um den
    // Weg über Dart, der überall läuft.
    DesktopImageTools.stelleWerkzeuge({});
  });
  tearDown(() {
    DesktopImageTools.vergissWerkzeuge();
    temp.deleteSync(recursive: true);
  });

  /// Gespeichert quer, links rot und rechts blau – laut EXIF um 90° im
  /// Uhrzeigersinn zu drehen, mit Aufnahmeort.
  img.Image vorlage() {
    final bild = img.Image(width: 300, height: 200);
    for (var y = 0; y < 200; y++) {
      for (var x = 0; x < 300; x++) {
        bild.setPixelRgb(x, y, x < 150 ? 220 : 0, 0, x < 150 ? 0 : 220);
      }
    }
    bild.exif.imageIfd.orientation = 6;
    bild.exif.gpsIfd.gpsLatitude = 52.370216;
    bild.exif.gpsIfd.gpsLongitude = 9.735603;
    return bild;
  }

  test(
    'ein JPEG wird gedreht, verkleinert und verliert seinen Anhang',
    () async {
      final datei = File(p.join(temp.path, 'a.jpg'))
        ..writeAsBytesSync(img.encodeJpg(vorlage(), quality: 95));
      final aus = await DesktopImageTools.convertToJpeg(
        datei,
        maxDimension: 150,
      );
      expect(aus, isNotNull);
      final bild = img.decodeJpg(aus!)!;
      expect(
        [bild.width, bild.height],
        [100, 150],
        reason: 'hoch, verkleinert',
      );
      // Gedreht um 90° im Uhrzeigersinn: Was links war, ist jetzt oben.
      final oben = bild.getPixel(50, 20);
      final unten = bild.getPixel(50, 130);
      expect(oben.r, greaterThan(150), reason: 'rot oben');
      expect(unten.b, greaterThan(150), reason: 'blau unten');
      expect(bild.exif.gpsIfd.gpsLatitude, isNull);
      expect(bild.exif.imageIfd.orientation ?? 1, 1);
    },
  );

  test('ein PNG wird ein JPEG', () async {
    final datei = File(p.join(temp.path, 'b.png'))
      ..writeAsBytesSync(img.encodePng(img.Image(width: 400, height: 300)));
    final aus = await DesktopImageTools.convertToJpeg(datei, maxDimension: 200);
    final bild = img.decodeJpg(aus!)!;
    expect([bild.width, bild.height], [200, 150]);
  });

  test(
    'was sich nicht lesen lässt, ergibt nichts statt eines Fehlers',
    () async {
      final datei = File(p.join(temp.path, 'kaputt.jpg'))
        ..writeAsBytesSync([0xFF, 0xD8, 0, 1, 2, 3]);
      expect(
        await DesktopImageTools.convertToJpeg(datei, maxDimension: 200),
        isNull,
      );
    },
  );

  /// #523: Das Telefon schickte ein HEIC unter dem Namen `IMG_6549.DNG`.
  /// Nach der Endung ging es an dcraw_emu, und es entstand keine Vorschau.
  test('ein JPEG unter einem RAW-Namen wird trotzdem gewandelt', () async {
    final datei = File(p.join(temp.path, 'IMG_0001.DNG'))
      ..writeAsBytesSync(img.encodeJpg(img.Image(width: 400, height: 300)));
    final aus = await DesktopImageTools.convertToJpeg(datei, maxDimension: 200);
    expect(aus, isNotNull, reason: 'ohne dcraw_emu, über Dart');
    final bild = img.decodeJpg(aus!)!;
    expect([bild.width, bild.height], [200, 150]);
  });

  test(
    'ein HEIC unter einem RAW-Namen geht an heif-dec, nicht an dcraw_emu',
    () async {
      final aufrufe = File(p.join(temp.path, 'aufrufe'));
      final jpeg = File(p.join(temp.path, 'gewandelt.jpg'))
        ..writeAsBytesSync(img.encodeJpg(img.Image(width: 400, height: 300)));
      Process.runSync('chmod', [
        '+x',
        _werkzeug(temp, 'heif-dec', aufrufe, jpeg),
      ]);
      Process.runSync('chmod', [
        '+x',
        _werkzeug(temp, 'dcraw_emu', aufrufe, null),
      ]);
      DesktopImageTools.stelleWerkzeuge({
        'heif-dec': p.join(temp.path, 'heif-dec'),
        'dcraw_emu': p.join(temp.path, 'dcraw_emu'),
      });
      // Der Anfang einer HEIC-Datei des iPhones: Kastenlänge, `ftyp`, `heic`.
      final datei = File(p.join(temp.path, 'IMG_6549.DNG'))
        ..writeAsBytesSync([
          0,
          0,
          0,
          0x24,
          ...'ftypheic'.codeUnits,
          ...List.filled(64, 0),
        ]);
      final aus = await DesktopImageTools.convertToJpeg(
        datei,
        maxDimension: 200,
      );
      expect(aufrufe.readAsLinesSync(), ['heif-dec']);
      expect(aus, isNotNull);
      final bild = img.decodeJpg(aus!)!;
      expect([bild.width, bild.height], [200, 150]);
    },
    skip: Platform.isWindows ? 'Shell-Skript als Werkzeug' : false,
  );
}

/// Ein Werkzeug als Shell-Skript: Es schreibt seinen Namen in [aufrufe] und
/// legt [ergebnis] dort ab, wohin heif-dec sein Bild schreiben würde (das
/// zweite Argument). Ohne [ergebnis] scheitert es.
String _werkzeug(Directory ort, String name, File aufrufe, File? ergebnis) {
  final skript = File(p.join(ort.path, name))
    ..writeAsStringSync(
      ergebnis == null
          ? '#!/bin/sh\necho $name >> "${aufrufe.path}"\nexit 1\n'
          : '#!/bin/sh\necho $name >> "${aufrufe.path}"\n'
                'cp "${ergebnis.path}" "\$2"\n',
    );
  return skript.path;
}
