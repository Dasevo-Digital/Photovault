@TestOn('!windows')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:path/path.dart' as p;

/// **Gespeichert wurde unter Linux und Windows aus einem JPEG (#681).**
/// Das Ausgangsbild, aus dem der Entwickeln-Bildschirm dort speichert,
/// kam als JPEG in Qualität 90 aus der Umwandlung; starkes Aufhellen zog
/// dessen Blöcke und Abrisse heraus. Jetzt fragt das Speichern nach einem
/// PNG und fällt bei heif-dec auf ein JPEG in Qualität 100 zurück.
///
/// Vorgetäuschte Werkzeuge schreiben auf, womit sie gerufen werden. Ob die
/// echten im Flatpak und im Windows-Paket PNG schreiben, ist dort zu
/// prüfen (siehe werkzeuge_echt_test.dart).
void main() {
  late Directory temp;
  late File protokoll;

  /// Ein Bild mit Verlauf und harten Kanten: Ein JPEG trifft solche Werte
  /// nicht genau, ein verlustfreier Weg muss es.
  img.Image muster() {
    final b = img.Image(width: 64, height: 48);
    for (var y = 0; y < b.height; y++) {
      for (var x = 0; x < b.width; x++) {
        b.setPixelRgb(x, y, x * 4, (x + y).isEven ? 250 : 5, y * 5);
      }
    }
    return b;
  }

  /// Ein Skript, das seine Argumente notiert und danach [rumpf] ausführt.
  String werkzeug(String name, String rumpf) {
    final f = File(p.join(temp.path, name))
      ..writeAsStringSync('''#!/bin/sh
for a in "\$@"; do printf '%s\\n' "\$a"; done >> "${protokoll.path}"
echo --- >> "${protokoll.path}"
$rumpf
''');
    Process.runSync('chmod', ['+x', f.path]);
    return f.path;
  }

  List<List<String>> aufrufe() {
    final teile = <List<String>>[[]];
    for (final z in protokoll.readAsLinesSync()) {
      if (z == '---') {
        teile.add([]);
      } else {
        teile.last.add(z);
      }
    }
    return teile.where((t) => t.isNotEmpty).toList();
  }

  bool istPng(Uint8List b) =>
      b.length > 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E;

  /// Ob [b] genau die Punkte von [muster] trägt.
  void gleichDemMuster(Uint8List b) {
    final gelesen = img.decodeImage(b)!;
    final soll = muster();
    expect((gelesen.width, gelesen.height), (soll.width, soll.height));
    var abweichend = 0;
    for (var y = 0; y < soll.height; y++) {
      for (var x = 0; x < soll.width; x++) {
        final a = gelesen.getPixel(x, y), e = soll.getPixel(x, y);
        if (a.r != e.r || a.g != e.g || a.b != e.b) abweichend++;
      }
    }
    expect(abweichend, 0, reason: 'verlustfrei heisst: jeder Punkt gleich');
  }

  setUp(() {
    temp = Directory.systemTemp.createTempSync('pv_verlustfrei_');
    protokoll = File(p.join(temp.path, 'aufrufe.txt'))..writeAsStringSync('');
    File(
      p.join(temp.path, 'muster.tiff'),
    ).writeAsBytesSync(img.encodeTiff(muster()));
    File(
      p.join(temp.path, 'muster.png'),
    ).writeAsBytesSync(img.encodePng(muster()));
    File(
      p.join(temp.path, 'muster.jpg'),
    ).writeAsBytesSync(img.encodeJpg(muster(), quality: 100));
  });

  tearDown(() {
    DesktopImageTools.vergissWerkzeuge();
    temp.deleteSync(recursive: true);
  });

  /// dcraw_emu schreibt neben seine Eingabe (das letzte Argument) ein TIFF.
  String dcrawEmu() => werkzeug(
    'dcraw_emu',
    'for a in "\$@"; do letztes="\$a"; done\n'
        'cp "${temp.path}/muster.tiff" "\$letztes.tiff"',
  );

  /// heif-dec schreibt an das letzte Argument, nach dessen Endung; mit
  /// [ohnePng] kann es kein PNG, wie ein Bau ohne libpng.
  String heifDec({bool ohnePng = false}) => werkzeug('heif-dec', '''
for a in "\$@"; do letztes="\$a"; done
case "\$letztes" in
  *.png) ${ohnePng ? 'echo "PNG nicht unterstützt" >&2; exit 1' : 'cp "${temp.path}/muster.png" "\$letztes"'} ;;
  *) cp "${temp.path}/muster.jpg" "\$letztes" ;;
esac''');

  File roh(String name) =>
      File(p.join(temp.path, name))..writeAsBytesSync([1, 2, 3, 4]);

  group('ein RAW', () {
    test('kommt als PNG mit jedem Punkt des TIFF', () async {
      DesktopImageTools.stelleWerkzeuge({'dcraw_emu': dcrawEmu()});

      final r = await DesktopImageTools.verlustfreiesZwischenbild(
        roh('aufnahme.nef'),
        maxDimension: 4096,
        objektivkorrektur: false,
      );

      expect(istPng(r!), isTrue);
      gleichDemMuster(r);
    });

    test('die Vorschau bleibt beim JPEG', () async {
      DesktopImageTools.stelleWerkzeuge({'dcraw_emu': dcrawEmu()});

      final r = await DesktopImageTools.convertToJpeg(
        roh('aufnahme.nef'),
        objektivkorrektur: false,
      );

      expect(img.findFormatForData(r!), img.ImageFormat.jpg);
    });

    test('mit libvips: PNG statt JPEG, schnell gepackt', () async {
      DesktopImageTools.stelleWerkzeuge({
        'dcraw_emu': dcrawEmu(),
        // Legt das PNG an die Stelle hinter -o, ohne die eckigen Klammern.
        'vipsthumbnail': werkzeug(
          'vipsthumbnail',
          r'''
ziel=""; vorher=""
for a in "$@"; do
  if [ "$vorher" = "-o" ]; then ziel="${a%%[*}"; fi
  vorher="$a"
done
cp "'''
              '${temp.path}/muster.png'
              r'''" "$ziel"''',
        ),
      });

      final r = await DesktopImageTools.verlustfreiesZwischenbild(
        roh('aufnahme.nef'),
        maxDimension: 4096,
        objektivkorrektur: false,
      );

      expect(istPng(r!), isTrue);
      final vips = aufrufe().last;
      expect(vips.last, endsWith('aus.png[compression=1,keep=icc]'));
      expect(vips, contains('--no-rotate'));
    });
  });

  group('ein HEIC', () {
    test('heif-dec schreibt PNG', () async {
      DesktopImageTools.stelleWerkzeuge({'heif-dec': heifDec()});

      final r = await DesktopImageTools.verlustfreiesZwischenbild(
        roh('foto.heic'),
        maxDimension: 4096,
      );

      expect(istPng(r!), isTrue);
      gleichDemMuster(r);
      final a = aufrufe().single;
      expect(a.last, endsWith('.png'));
      expect(a, isNot(contains('-q')));
    });

    test('kann heif-dec kein PNG, dann JPEG in Qualität 100', () async {
      DesktopImageTools.stelleWerkzeuge({'heif-dec': heifDec(ohnePng: true)});

      final r = await DesktopImageTools.verlustfreiesZwischenbild(
        roh('foto.heic'),
        maxDimension: 4096,
      );

      expect(r, isNotNull);
      expect(istPng(r!), isTrue, reason: 'danach verlustfrei weiter');
      final a = aufrufe();
      expect(a, hasLength(2));
      expect(a.first.last, endsWith('.png'));
      expect(a.last, containsAllInOrder(['-q', '100']));
      expect(a.last.last, endsWith('.jpg'));
    });

    test('die Vorschau fragt wie bisher nach einem JPEG', () async {
      DesktopImageTools.stelleWerkzeuge({'heif-dec': heifDec()});

      final r = await DesktopImageTools.convertToJpeg(roh('foto.heic'));

      expect(img.findFormatForData(r!), img.ImageFormat.jpg);
      final a = aufrufe().single;
      expect(a.last, endsWith('.jpg'));
      expect(a, isNot(contains('-q')));
    });

    test('mehrere Bilder in der Datei: das erste PNG', () async {
      // heif-dec nummeriert dann: out-1.png, out-2.png.
      DesktopImageTools.stelleWerkzeuge({
        'heif-dec': werkzeug('heif-dec', '''
for a in "\$@"; do letztes="\$a"; done
stamm="\${letztes%.png}"
cp "${temp.path}/muster.png" "\$stamm-1.png"
cp "${temp.path}/muster.jpg" "\$stamm-2.png"'''),
      });

      final r = await DesktopImageTools.verlustfreiesZwischenbild(
        roh('serie.heic'),
        maxDimension: 4096,
      );

      gleichDemMuster(r!);
    });
  });
}
