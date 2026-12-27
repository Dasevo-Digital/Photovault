import 'dart:math' as math;

import 'package:image/image.dart' as img;
import 'package:kern/services/negativ.dart';
import 'package:test/test.dart';

/// Filmnegative umkehren (#667). Die Negative hier entstehen wie auf dem
/// Film: Die Szene belichtet, je Blende wächst die Dichte um 0,6 × 0,3,
/// und über allem liegt der Träger – beim Farbfilm mit Orangemaske.
void main() {
  /// Lineare Helligkeit → Wert im Scan (sRGB).
  int kodiere(double l) {
    final v = l <= 0.0031308 ? l * 12.92 : 1.055 * math.pow(l, 1 / 2.4) - 0.055;
    return (v.clamp(0.0, 1.0) * 255).round();
  }

  double linear(int v) {
    final s = v / 255;
    return s <= 0.04045
        ? s / 12.92
        : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  const orange = (0.85, 0.48, 0.26); // lineare Durchlässigkeit des Trägers
  const grau = (0.6, 0.6, 0.6);

  /// Ein Negativ mit Filmrand: links ein Graukeil von Schwarz bis Weiss,
  /// in der Mitte eine Graukarte (18 %), rechts eine rote und eine blaue
  /// Fläche, aussen 6 % unbelichteter Film und ganz links die Perforation
  /// als blankes Licht.
  ({img.Image bild, List<int> karte, List<int> rot, List<int> blau}) negativ({
    (double, double, double) traeger = orange,
    bool perforation = true,
  }) {
    const breite = 600, hoehe = 400;
    final bild = img.Image(width: breite, height: hoehe);
    void setze(int x, int y, (double, double, double) szene) {
      // Dichte über dem Träger je Kanal; Szene 1/128 ist kaum belichtet.
      double d(double l) =>
          math.max(0, 0.6 * math.log(math.max(l, 1 / 128) * 128) / math.ln10);
      final t = (
        traeger.$1 * math.pow(10, -d(szene.$1)),
        traeger.$2 * math.pow(10, -d(szene.$2)),
        traeger.$3 * math.pow(10, -d(szene.$3)),
      );
      bild.setPixelRgb(x, y, kodiere(t.$1), kodiere(t.$2), kodiere(t.$3));
    }

    for (var y = 0; y < hoehe; y++) {
      for (var x = 0; x < breite; x++) {
        final rand = x < 36 || x >= breite - 36 || y < 24 || y >= hoehe - 24;
        if (rand) {
          // Unbelichteter Film; in der Perforation blankes Licht.
          final loch = perforation && x < 20 && (y ~/ 20).isEven;
          if (loch) {
            bild.setPixelRgb(x, y, 255, 255, 255);
          } else {
            setze(x, y, (0, 0, 0));
          }
        } else if (x < 260) {
          // Graukeil über sieben Blenden, von 1/128 bis 1.
          final s = (y - 24) / (hoehe - 49);
          final l = math.pow(2, -7 * (1 - s)).toDouble();
          setze(x, y, (l, l, l));
        } else if (x < 420) {
          setze(x, y, (0.18, 0.18, 0.18));
        } else if (y < 200) {
          setze(x, y, (0.5, 0.08, 0.06));
        } else {
          setze(x, y, (0.06, 0.1, 0.5));
        }
      }
    }
    List<int> lies(int x, int y) {
      final p = bild.getPixel(x, y);
      return [p.r.toInt(), p.g.toInt(), p.b.toInt()];
    }

    return (
      bild: bild,
      karte: lies(340, 200),
      rot: lies(500, 100),
      blau: lies(500, 300),
    );
  }

  List<int> farbe(img.Image b, int x, int y) {
    final p = b.getPixel(x, y);
    return [p.r.toInt(), p.g.toInt(), p.b.toInt()];
  }

  group('die Filmmaske', () {
    test('ist der unbelichtete Film, nicht das Licht der Perforation', () {
      final n = negativ();
      final m = bestimmeFilmmaske(n.bild);
      expect(m.r * 255, closeTo(kodiere(orange.$1), 2));
      expect(m.g * 255, closeTo(kodiere(orange.$2), 2));
      expect(m.b * 255, closeTo(kodiere(orange.$3), 2));
      expect(m.vermutlichSchwarzweiss, isFalse);
    });

    test('die Pipette nimmt die Farbe an der Stelle', () {
      final n = negativ();
      final m = filmmaskeBei(n.bild, 300, 10);
      expect(m.r * 255, closeTo(kodiere(orange.$1), 1));
      expect(m.b * 255, closeTo(kodiere(orange.$3), 1));
      final daneben = filmmaskeBei(n.bild, 340, 200);
      expect(daneben.r * 255, closeTo(n.karte[0], 1));
    });

    test('ein grauer Träger heisst: vermutlich Schwarzweissfilm', () {
      final n = negativ(traeger: grau);
      expect(bestimmeFilmmaske(n.bild).vermutlichSchwarzweiss, isTrue);
    });
  });

  group('umgekehrt', () {
    test('wird die Graukarte neutral und mittelgrau', () {
      final n = negativ();
      final e = Negativeinstellungen(maske: bestimmeFilmmaske(n.bild));
      final pos = kehreNegativUm(n.bild, e);
      final k = farbe(pos, 340, 200);
      expect((k[0] - k[1]).abs(), lessThanOrEqualTo(4), reason: '$k');
      expect((k[2] - k[1]).abs(), lessThanOrEqualTo(4), reason: '$k');
      // 18 % Grau liegt in sRGB bei 118.
      expect(k[1], inInclusiveRange(95, 140), reason: '$k');
    });

    test('bleibt der Keil in der Reihenfolge, von Schwarz bis Weiss', () {
      final n = negativ();
      final pos = kehreNegativUm(
        n.bild,
        Negativeinstellungen(maske: bestimmeFilmmaske(n.bild)),
      );
      var vorher = -1;
      for (var y = 30; y < 370; y += 20) {
        final g = farbe(pos, 100, y)[1];
        expect(g, greaterThanOrEqualTo(vorher), reason: 'Zeile $y');
        vorher = g;
      }
      expect(farbe(pos, 100, 26)[1], lessThan(20), reason: 'Schwarz');
      expect(farbe(pos, 100, 374)[1], greaterThan(235), reason: 'Weiss');
    });

    test('Rot wird rot und Blau blau – nicht das Gegenteil', () {
      final n = negativ();
      final pos = kehreNegativUm(
        n.bild,
        Negativeinstellungen(maske: bestimmeFilmmaske(n.bild)),
      );
      final rot = farbe(pos, 500, 100), blau = farbe(pos, 500, 300);
      expect(rot[0], greaterThan(rot[2] + 60), reason: '$rot');
      expect(blau[2], greaterThan(blau[0] + 60), reason: '$blau');
    });

    test('die Maske zählt: blankes Licht statt Filmrand gibt einen Stich', () {
      final n = negativ();
      // Die Pipette in der Perforation statt auf dem Film.
      final falsch = kehreNegativUm(
        n.bild,
        Negativeinstellungen(maske: filmmaskeBei(n.bild, 5, 5)),
      );
      final richtig = kehreNegativUm(
        n.bild,
        Negativeinstellungen(maske: filmmaskeBei(n.bild, 300, 10)),
      );
      // In den Schatten: Ohne die Orangemaske herausgerechnet bleiben sie
      // blau.
      int stich(img.Image b) {
        final s = farbe(b, 100, 80);
        return s[2] - s[0];
      }

      expect(stich(richtig).abs(), lessThanOrEqualTo(4));
      expect(stich(falsch), greaterThan(20));
    });

    test('Schwarzweiss: grau, mit derselben Abstufung', () {
      final n = negativ(traeger: grau);
      final e = Negativeinstellungen(
        maske: bestimmeFilmmaske(n.bild),
        schwarzweiss: true,
      );
      final pos = kehreNegativUm(n.bild, e);
      for (final (x, y) in [(100, 60), (340, 200), (500, 100), (500, 300)]) {
        final f = farbe(pos, x, y);
        expect(f[0], f[1]);
        expect(f[1], f[2]);
      }
      final k = farbe(pos, 340, 200)[0];
      expect(k, inInclusiveRange(95, 140));
      // Auch ein Farbnegativ lässt sich schwarzweiss umkehren.
      final farbig = negativ();
      final sw = kehreNegativUm(
        farbig.bild,
        Negativeinstellungen(
          maske: bestimmeFilmmaske(farbig.bild),
          schwarzweiss: true,
        ),
      );
      final g = farbe(sw, 340, 200);
      expect(g[0], g[2]);
    });

    test('die Regler verschieben Schwarz- und Weisspunkt', () {
      final n = negativ();
      final m = bestimmeFilmmaske(n.bild);
      final punkte = messeNegativpunkte(n.bild, m, schwarzweiss: false);
      int bei(Negativeinstellungen e, int y) =>
          farbe(kehreNegativUm(n.bild, e, punkte: punkte), 100, y)[1];
      final mitte = Negativeinstellungen(maske: m);
      expect(bei(mitte.copyWith(schwarz: 0.3), 120), lessThan(bei(mitte, 120)));
      expect(
        bei(mitte.copyWith(schwarz: -0.3), 30),
        greaterThan(bei(mitte, 30)),
      );
      expect(
        bei(mitte.copyWith(weiss: 0.3), 300),
        greaterThan(bei(mitte, 300)),
      );
      expect(bei(mitte.copyWith(weiss: -0.3), 360), lessThan(bei(mitte, 360)));
    });

    test('16 Bit wie 8 Bit, und die Vorschau trifft das volle Bild', () {
      final n = negativ(perforation: false);
      final e = Negativeinstellungen(maske: bestimmeFilmmaske(n.bild));
      final tief = n.bild.convert(format: img.Format.uint16);
      final a = kehreNegativUm(n.bild, e), b = kehreNegativUm(tief, e);
      for (final (x, y) in [(100, 60), (340, 200), (500, 100)]) {
        final fa = farbe(a, x, y), fb = farbe(b, x, y);
        for (var k = 0; k < 3; k++) {
          expect((fa[k] - fb[k]).abs(), lessThanOrEqualTo(3));
        }
      }
      // Die Punkte der verkleinerten Vorschau aufs volle Bild.
      final klein = img.copyResize(
        n.bild,
        width: 300,
        interpolation: img.Interpolation.average,
      );
      final punkte = messeNegativpunkte(klein, e.maske, schwarzweiss: false);
      final voll = kehreNegativUm(n.bild, e, punkte: punkte);
      final vorschau = kehreNegativUm(klein, e, punkte: punkte);
      final fv = farbe(voll, 340, 200), fk = farbe(vorschau, 170, 100);
      for (var k = 0; k < 3; k++) {
        expect((fv[k] - fk[k]).abs(), lessThanOrEqualTo(2));
      }
      expect(linear(fv[1]), closeTo(linear(fk[1]), 0.01));
    });
  });
}
