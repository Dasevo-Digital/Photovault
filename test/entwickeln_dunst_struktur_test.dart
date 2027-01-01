import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/develop_nachbarn.dart';
import 'package:photo_vault/services/develop_render.dart';
import 'package:photo_vault/services/native_image_converter.dart';

/// Dunst entfernen und Struktur (#663) auf dem Shader-Weg von Linux,
/// Windows und Handy – im Testprozess gerechnet wie die übrigen Regler in
/// develop_render_test.dart.
void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('pv_dunst_'));
  tearDown(() => temp.deleteSync(recursive: true));

  double zuSrgb(double c) =>
      c <= 0.0031308 ? c * 12.92 : 1.055 * math.pow(c, 1 / 2.4) - 0.055;

  /// Oben Himmel, darunter verschleierte Ferne, unten klarer Vordergrund –
  /// je mit derselben dunklen Textur, wie bei der Dunstkarte im Kern.
  File dunstbild() {
    const breite = 320, hoehe = 240;
    const licht = (0.85, 0.87, 0.9);
    final bild = img.Image(width: breite, height: hoehe);
    for (var y = 0; y < hoehe; y++) {
      final t = y < 40 ? 0.05 : (y < 130 ? 0.4 : 0.95);
      for (var x = 0; x < breite; x++) {
        final feld = ((x ~/ 4) + (y ~/ 4)).isEven;
        final j = feld ? (0.08, 0.3, 0.04) : (0.4, 0.22, 0.06);
        int k(double jw, double a) =>
            (zuSrgb(jw * t + a * (1 - t)) * 255).round().clamp(0, 255);
        bild.setPixelRgb(
          x,
          y,
          k(j.$1, licht.$1),
          k(j.$2, licht.$2),
          k(j.$3, licht.$3),
        );
      }
    }
    return File(p.join(temp.path, 'dunst.png'))
      ..writeAsBytesSync(img.encodePng(bild));
  }

  Future<img.Image> rendere(File f, DevelopAdjustments a) async =>
      img.decodeJpg(
        (await DevelopRender.rendere(f, adjustments: a, quality: 100))!,
      )!;

  /// Mittel und Streuung der Helligkeit in einem Rechteck.
  ({double mittel, double streuung}) werte(
    img.Image b,
    int x0,
    int y0,
    int x1,
    int y1,
  ) {
    final l = [
      for (var y = y0; y < y1; y++)
        for (var x = x0; x < x1; x++) b.getPixel(x, y).luminance.toDouble(),
    ];
    final m = l.reduce((a, b) => a + b) / l.length;
    final v = l.map((x) => (x - m) * (x - m)).reduce((a, b) => a + b);
    return (mittel: m, streuung: math.sqrt(v / l.length));
  }

  test(
    'Dunst entfernen hebt den Kontrast in der Ferne, Nebel senkt ihn',
    () async {
      final f = dunstbild();
      final ohne = werte(
        await rendere(f, const DevelopAdjustments()),
        40,
        60,
        280,
        120,
      );
      final weg = werte(
        await rendere(f, const DevelopAdjustments(dehaze: 0.8)),
        40,
        60,
        280,
        120,
      );
      final nebel = werte(
        await rendere(f, const DevelopAdjustments(dehaze: -0.8)),
        40,
        60,
        280,
        120,
      );
      expect(weg.streuung, greaterThan(ohne.streuung * 1.5));
      // Entfernter Dunst macht die Ferne dunkler, Nebel heller.
      expect(weg.mittel, lessThan(ohne.mittel - 10));
      expect(nebel.streuung, lessThan(ohne.streuung * 0.8));
      expect(nebel.mittel, greaterThan(ohne.mittel + 5));
    },
  );

  test(
    'der klare Vordergrund ändert sich viel weniger als die Ferne',
    () async {
      final f = dunstbild();
      final ohne = await rendere(f, const DevelopAdjustments());
      final weg = await rendere(f, const DevelopAdjustments(dehaze: 0.8));
      double ferne(img.Image b) => werte(b, 40, 60, 280, 120).mittel;
      double vorne(img.Image b) => werte(b, 40, 160, 280, 230).mittel;
      final inDerFerne = ferne(ohne) - ferne(weg);
      final imVordergrund = vorne(ohne) - vorne(weg);
      expect(inDerFerne, greaterThan(20));
      expect(imVordergrund, lessThan(inDerFerne * 0.6));
    },
  );

  test('an der Grenze zwischen Ferne und Vordergrund kein Saum', () async {
    // Das Minimum über das Fenster allein trüge den Vordergrund in die
    // Ferne hinein: Über der Grenze stünde ein Band mit halb entferntem
    // Dunst. Die Öffnung und der Führungsfilter halten die Kante.
    final f = dunstbild();
    final b = await rendere(f, const DevelopAdjustments(dehaze: 0.8));
    final kurzDavor = werte(b, 40, 122, 280, 128).mittel;
    final mitten = werte(b, 40, 80, 280, 110).mittel;
    expect(kurzDavor, closeTo(mitten, 5));
  });

  /// Feine Textur (Rauschen mit σ 10 Stufen) auf mittlerem Grau, darüber
  /// eine harte Kante.
  File strukturbild() {
    final bild = img.Image(width: 320, height: 200);
    final z = math.Random(663);
    for (var y = 0; y < 200; y++) {
      for (var x = 0; x < 320; x++) {
        final grund = x < 160 ? 110 : 150;
        final w = (grund + (z.nextDouble() - 0.5) * 35).round().clamp(0, 255);
        bild.setPixelRgb(x, y, w, w, w);
      }
    }
    return File(p.join(temp.path, 'struktur.png'))
      ..writeAsBytesSync(img.encodePng(bild));
  }

  test('Struktur hebt feine Struktur, negativ glättet sie', () async {
    final f = strukturbild();
    double streuung(img.Image b) => werte(b, 20, 20, 140, 180).streuung;
    final ohne = streuung(await rendere(f, const DevelopAdjustments()));
    final mehr = streuung(
      await rendere(f, const DevelopAdjustments(structure: 0.8)),
    );
    final weniger = streuung(
      await rendere(f, const DevelopAdjustments(structure: -0.8)),
    );
    expect(mehr, greaterThan(ohne * 1.2));
    expect(weniger, lessThan(ohne * 0.8));
  });

  test('Struktur liegt zwischen Schärfe und Klarheit', () {
    expect(strukturSigma(1600, 1067), 5);
    expect(strukturSigma(4096, 2731), closeTo(12.8, 1e-9));
    expect(strukturSigma(1600, 1067), greaterThan(schaerfeSigma));
    expect(strukturSigma(1600, 1067), lessThan(klarheitSigma(1600, 1067)));
    expect(strukturStaerke(1), 1.5);
    expect(strukturStaerke(-1), -0.75);
  });

  test('beide verlangen die Nachbarstufen', () {
    expect(brauchtNachbarn(const DevelopAdjustments(dehaze: 0.1)), isTrue);
    expect(brauchtNachbarn(const DevelopAdjustments(dehaze: -0.1)), isTrue);
    expect(brauchtNachbarn(const DevelopAdjustments(structure: 0.1)), isTrue);
  });

  test('beide gehen über den Kanal an Core Image', () {
    final m = const DevelopAdjustments(
      dehaze: 0.3,
      structure: -0.4,
    ).toChannelMap();
    expect(m['dehaze'], 0.3);
    expect(m['structure'], -0.4);
    // Masken tragen sie genauso.
    final maske = const MaskAdjustmentLayer(
      maskFilePath: '/x.png',
      adjustments: DevelopAdjustments(dehaze: 0.5, structure: 0.2),
    ).toChannelMap();
    expect((maske['dehaze'], maske['structure']), (0.5, 0.2));
  });
}
