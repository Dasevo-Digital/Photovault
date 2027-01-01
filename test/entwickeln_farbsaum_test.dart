import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/develop_nachbarn.dart';
import 'package:photo_vault/services/develop_render.dart';
import 'package:photo_vault/services/native_image_converter.dart';

/// Farbsaum entfernen (#670) auf dem Shader-Weg von Linux, Windows und
/// Handy: Säume an harten Kanten verlieren ihre Farbe, violette und grüne
/// Flächen fern von Kanten bleiben.
void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('pv_saum_'));
  tearDown(() => temp.deleteSync(recursive: true));

  const violett = (140, 50, 190), gruen = (60, 170, 50);

  /// 1600 Punkte breit (Abstand der Nachbarn 2). Weiss mit zwei schwarzen
  /// Balken; am linken Rand des ersten ein violetter Saum, am linken des
  /// zweiten ein grüner, je zwei Punkte breit. Rechts je eine grosse
  /// violette und grüne Fläche ohne Kante in der Nähe.
  File saumbild() {
    final bild = img.Image(width: 1600, height: 300);
    for (var y = 0; y < 300; y++) {
      for (var x = 0; x < 1600; x++) {
        var c = (255, 255, 255);
        if ((x >= 300 && x < 400) || (x >= 700 && x < 800)) c = (0, 0, 0);
        if (x >= 298 && x < 300) c = violett;
        if (x >= 698 && x < 700) c = gruen;
        if (x >= 1000 && x < 1250) c = violett;
        if (x >= 1300 && x < 1550) c = gruen;
        bild.setPixelRgb(x, y, c.$1, c.$2, c.$3);
      }
    }
    return File(p.join(temp.path, 'saum.png'))
      ..writeAsBytesSync(img.encodePng(bild));
  }

  Future<img.Image> rendere(File f, DevelopAdjustments a) async =>
      img.decodeJpg(
        (await DevelopRender.rendere(f, adjustments: a, quality: 100))!,
      )!;

  int buntheit(img.Image b, int x) {
    final px = b.getPixel(x, 150);
    final k = [px.r.toInt(), px.g.toInt(), px.b.toInt()];
    return k.reduce(math.max) - k.reduce(math.min);
  }

  test('violetter Saum an der Kante wird grau, die Fläche bleibt', () async {
    final f = saumbild();
    final ohne = await rendere(f, const DevelopAdjustments());
    final mit = await rendere(f, const DevelopAdjustments(defringePurple: 1));
    expect(buntheit(ohne, 299), greaterThan(100));
    expect(buntheit(mit, 299), lessThan(25));
    expect(buntheit(mit, 298), lessThan(25));
    // Die violette Fläche fern der Kante und der grüne Saum bleiben.
    expect(buntheit(mit, 1125), closeTo(buntheit(ohne, 1125), 4));
    expect(buntheit(mit, 699), closeTo(buntheit(ohne, 699), 4));
  });

  test('grüner Saum an der Kante wird grau, die Fläche bleibt', () async {
    final f = saumbild();
    final ohne = await rendere(f, const DevelopAdjustments());
    final mit = await rendere(f, const DevelopAdjustments(defringeGreen: 1));
    expect(buntheit(ohne, 699), greaterThan(100));
    expect(buntheit(mit, 699), lessThan(25));
    expect(buntheit(mit, 1425), closeTo(buntheit(ohne, 1425), 4));
    expect(buntheit(mit, 299), closeTo(buntheit(ohne, 299), 4));
  });

  test('halbe Stärke nimmt etwa die Hälfte der Farbe', () async {
    final f = saumbild();
    final ohne = buntheit(await rendere(f, const DevelopAdjustments()), 299);
    final halb = buntheit(
      await rendere(f, const DevelopAdjustments(defringePurple: 0.5)),
      299,
    );
    expect(halb / ohne, closeTo(0.5, 0.15));
  });

  test('Abstand der Nachbarn in ganzen Punkten, mit dem Bild wachsend', () {
    expect(saumAbstand(800, 600), 1);
    expect(saumAbstand(1600, 1067), 2);
    expect(saumAbstand(6000, 4000), 6);
    expect(
      brauchtNachbarn(const DevelopAdjustments(defringeGreen: 0.2)),
      isTrue,
    );
    final m = const DevelopAdjustments(
      defringePurple: 0.3,
      defringeGreen: 0.6,
    ).toChannelMap();
    expect((m['defringePurple'], m['defringeGreen']), (0.3, 0.6));
  });
}
