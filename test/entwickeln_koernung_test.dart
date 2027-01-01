import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/automasken.dart';
import 'package:photo_vault/services/develop_nachbarn.dart';
import 'package:photo_vault/services/develop_render.dart';
import 'package:photo_vault/services/native_image_converter.dart';

import 'hilfen/entwickeln_tafel.dart';

/// Körnung und Color Key (#616) auf dem Shader-Weg von Linux, Windows und
/// Handy.
void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('pv_korn_'));
  tearDown(() => temp.deleteSync(recursive: true));

  File speichere(String name, img.Image bild) =>
      File(p.join(temp.path, name))..writeAsBytesSync(img.encodePng(bild));

  /// Drei Felder Grau: dunkel, mittel, hell. 1600 Punkte breit, damit ein
  /// Korn genau einen Punkt misst.
  File graufelder() {
    final bild = img.Image(width: 1600, height: 160);
    for (var y = 0; y < 160; y++) {
      for (var x = 0; x < 1600; x++) {
        final w = x < 533 ? 30 : (x < 1066 ? 128 : 225);
        bild.setPixelRgb(x, y, w, w, w);
      }
    }
    return speichere('grau.png', bild);
  }

  Future<img.Image> rendere(
    File f,
    DevelopAdjustments a, {
    List<MaskAdjustmentLayer> masks = const [],
  }) async => img.decodePng(
    img.encodePng(
      img.decodeJpg(
        (await DevelopRender.rendere(
          f,
          adjustments: a,
          masks: masks,
          quality: 100,
        ))!,
      )!,
    ),
  )!;

  ({double mittel, double streuung}) werte(img.Image b, int x0, int x1) {
    final l = [
      for (var y = 10; y < 150; y++)
        for (var x = x0; x < x1; x++) b.getPixel(x, y).luminance.toDouble(),
    ];
    final m = l.reduce((a, b) => a + b) / l.length;
    final v = l.map((x) => (x - m) * (x - m)).reduce((a, b) => a + b);
    return (mittel: m, streuung: math.sqrt(v / l.length));
  }

  test('Körnung streut die Helligkeit, am meisten in den Mitteltönen, '
      'und lässt den Mittelwert stehen', () async {
    final f = graufelder();
    final ohne = await rendere(f, const DevelopAdjustments());
    final mit = await rendere(f, const DevelopAdjustments(grain: 1));
    final dunkel = werte(mit, 50, 480), mitte = werte(mit, 600, 1000);
    final hell = werte(mit, 1120, 1550);
    expect(werte(ohne, 600, 1000).streuung, lessThan(1));
    expect(mitte.streuung, greaterThan(8));
    expect(mitte.streuung, greaterThan(dunkel.streuung * 1.5));
    expect(mitte.streuung, greaterThan(hell.streuung * 1.5));
    expect(mitte.mittel, closeTo(werte(ohne, 600, 1000).mittel, 1.5));
  });

  test('halbe Körnung streut halb so stark', () async {
    final f = graufelder();
    final ganz = werte(
      await rendere(f, const DevelopAdjustments(grain: 1)),
      600,
      1000,
    );
    final halb = werte(
      await rendere(f, const DevelopAdjustments(grain: 0.5)),
      600,
      1000,
    );
    expect(halb.streuung / ganz.streuung, closeTo(0.5, 0.1));
  });

  test('das Korn ist bei jedem Rendern dasselbe', () async {
    final f = graufelder();
    final a = await rendere(f, const DevelopAdjustments(grain: 0.7));
    final b = await rendere(f, const DevelopAdjustments(grain: 0.7));
    expect(a.getBytes(), b.getBytes());
  });

  test('ein Korn misst ein 1600stel der langen Seite', () {
    expect(kornZelle(1600, 1067), 1);
    expect(kornZelle(4000, 6000), 3.75);
    expect(brauchtNachbarn(const DevelopAdjustments(grain: 0.1)), isTrue);
    expect(const DevelopAdjustments(grain: 0.4).toChannelMap()['grain'], 0.4);
  });

  test('Color Key mit Maske: wo die Maske deckt, ist das Bild grau', () async {
    // Links Rot, rechts Grün; die Maske deckt die linke Hälfte.
    final bild = img.Image(width: 400, height: 250);
    for (var y = 0; y < 250; y++) {
      for (var x = 0; x < 400; x++) {
        if (x < 200) {
          bild.setPixelRgb(x, y, 200, 40, 40);
        } else {
          bild.setPixelRgb(x, y, 40, 180, 60);
        }
      }
    }
    final f = speichere('farbe.png', bild);
    final maske = speichere('maske.png', entwickelnTafelMaske());
    final b = await rendere(
      f,
      const DevelopAdjustments(),
      masks: [
        MaskAdjustmentLayer(
          maskFilePath: maske.path,
          adjustments: maskenregler(colorKeyRegler),
        ),
      ],
    );
    int buntheit(int x, int y) {
      final px = b.getPixel(x, y);
      final k = [px.r.toInt(), px.g.toInt(), px.b.toInt()];
      return k.reduce(math.max) - k.reduce(math.min);
    }

    expect(buntheit(60, 120), lessThan(6));
    expect(buntheit(340, 120), greaterThan(100));
    // Die Sättigung geht als Farbwürfel auch an Core Image.
    expect(
      MaskAdjustmentLayer(
        maskFilePath: maske.path,
        adjustments: maskenregler(colorKeyRegler),
      ).toChannelMap(),
      contains('colorCube'),
    );
  });
}
