import 'package:image/image.dart' as img;
import 'package:kern/services/face_postprocess.dart' show DetectedFace;
import 'package:kern/services/rote_augen.dart';
import 'package:test/test.dart';

/// Rote Augen entfernen (#616), an gemalten Gesichtern: Haut, zwei weisse
/// Augäpfel, darin eine rote Pupille mit weissem Glanzlicht.
void main() {
  const haut = (225, 180, 150);
  const weiss = (240, 240, 238);
  const rot = (205, 42, 36);

  /// Ein Gesicht mit Augen bei (60, 60) und (140, 60); Pupillenradius 7,
  /// Augapfel 14.
  img.Image gesicht({(int, int, int) pupille = rot}) {
    final bild = img.Image(width: 200, height: 140);
    img.fill(bild, color: img.ColorRgb8(haut.$1, haut.$2, haut.$3));
    for (final cx in [60, 140]) {
      img.fillCircle(
        bild,
        x: cx,
        y: 60,
        radius: 14,
        color: img.ColorRgb8(weiss.$1, weiss.$2, weiss.$3),
      );
      img.fillCircle(
        bild,
        x: cx,
        y: 60,
        radius: 7,
        color: img.ColorRgb8(pupille.$1, pupille.$2, pupille.$3),
      );
      // Das Glanzlicht.
      bild.setPixelRgb(cx + 2, 58, 255, 255, 255);
      bild.setPixelRgb(cx + 3, 58, 255, 255, 255);
    }
    return bild;
  }

  (int, int, int) farbe(img.Image b, int x, int y) {
    final p = b.getPixel(x, y);
    return (p.r.toInt(), p.g.toInt(), p.b.toInt());
  }

  const stellen = [Augenstelle(60, 60, 13), Augenstelle(140, 60, 13)];

  test('rote Pupille wird dunkel, Glanzlicht, Augapfel und Haut bleiben', () {
    final bild = gesicht();
    final e = entferneRoteAugen(bild, stellen);
    expect(e.korrigiert, everyElement(greaterThan(100)));
    for (final cx in [60, 140]) {
      for (final (dx, dy) in [(0, 0), (-4, 2), (3, 3), (-2, -4)]) {
        final (r, g, b) = farbe(e.bild, cx + dx, 60 + dy);
        expect(r, lessThan(60), reason: 'Pupille ($dx, $dy)');
        expect((r - g).abs(), lessThan(15));
        expect((r - b).abs(), lessThan(15));
      }
      expect(farbe(e.bild, cx + 2, 58), (255, 255, 255));
      expect(farbe(e.bild, cx + 11, 60), weiss);
      expect(farbe(e.bild, cx, 85), haut);
    }
    // Die Vorlage bleibt, wie sie war.
    expect(farbe(bild, 60, 60), rot);
  });

  test('ohne Kopie wird das Bild selbst geändert', () {
    final bild = gesicht();
    final e = entferneRoteAugen(bild, stellen, kopie: false);
    expect(identical(e.bild, bild), isTrue);
    expect(farbe(bild, 60, 60).$1, lessThan(60));
  });

  test('ohne rote Pupille bleibt alles, wie es ist', () {
    final bild = gesicht(pupille: (40, 30, 28));
    final e = entferneRoteAugen(bild, stellen);
    expect(e.korrigiert, [0, 0]);
    expect(farbe(e.bild, 60, 60), (40, 30, 28));
  });

  test('eine rote Fläche, die den Suchkreis füllt, ist keine Pupille', () {
    final bild = img.Image(width: 120, height: 120);
    img.fill(bild, color: img.ColorRgb8(200, 30, 30));
    final e = entferneRoteAugen(bild, const [Augenstelle(60, 60, 15)]);
    expect(e.korrigiert, [0]);
    expect(farbe(e.bild, 60, 60), (200, 30, 30));
  });

  test('Haut und Lippen zählen nicht als rot', () {
    expect(rotgrad(225, 180, 150), 0);
    expect(rotgrad(190, 95, 95), lessThan(0.6));
    expect(rotgrad(205, 42, 36), 1);
    expect(rotgrad(40, 5, 5), 0);
  });

  test('Augenstellen aus den Landmarken der Gesichtserkennung', () {
    final gesichter = [
      DetectedFace(
        0.2,
        0.2,
        0.5,
        0.5,
        0.9,
        landmarks: const [0.3, 0.4, 0.7, 0.4, 0.5, 0.5, 0.35, 0.6, 0.65, 0.6],
      ),
      DetectedFace(0.1, 0.1, 0.1, 0.1, 0.8),
    ];
    final s = augenstellenAus(gesichter, 200, 100);
    expect(s, hasLength(2));
    expect(s[0].x, closeTo(60, 1e-9));
    expect(s[0].y, closeTo(40, 1e-9));
    expect(s[1].x, closeTo(140, 1e-9));
    expect(s[0].radius, closeTo(80 * augenSuchradius, 1e-9));
  });

  test('gefundene Augen werden am gemalten Gesicht korrigiert', () {
    final bild = gesicht();
    final s = augenstellenAus(
      [
        DetectedFace(
          0.2,
          0.2,
          0.6,
          0.6,
          0.9,
          landmarks: const [0.3, 60 / 140, 0.7, 60 / 140],
        ),
      ],
      bild.width,
      bild.height,
    );
    final e = entferneRoteAugen(bild, s);
    expect(e.korrigiert, everyElement(greaterThan(100)));
    expect(farbe(e.bild, 140, 60).$1, lessThan(60));
  });

  test('ein Bild mit Alphakanal behält ihn', () {
    final bild = img.Image(width: 60, height: 60, numChannels: 4);
    img.fill(bild, color: img.ColorRgba8(225, 180, 150, 200));
    img.fillCircle(
      bild,
      x: 30,
      y: 30,
      radius: 6,
      color: img.ColorRgba8(205, 42, 36, 200),
    );
    final vorher = bild.getPixel(30, 30).a;
    final e = entferneRoteAugen(bild, const [Augenstelle(30, 30, 14)]);
    final p = e.bild.getPixel(30, 30);
    expect(p.r, lessThan(60));
    expect(p.a, vorher);
    expect(e.bild.numChannels, 4);
  });
}
