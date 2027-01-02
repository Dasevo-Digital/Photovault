import 'dart:math' as math;

import 'package:image/image.dart' as img;
import 'package:kern/services/objektivprofil.dart';
import 'package:test/test.dart';

/// Die Formeln der Objektivkorrektur (#792) an bekannten Werten – dieselben,
/// die Shader, Core Image und Browser rechnen.
void main() {
  group('Verzeichnung', () {
    test('neutral: jeder Punkt bleibt, Massstab 1', () {
      const p = Objektivprofil.neutral;
      expect(p.istNeutral, isTrue);
      expect(p.faktor(0.7), 1);
      expect(p.massstab(6000, 4000), 1);
      final q = p.quelle(123.5, 45.5, 6000, 4000, 1);
      expect((q.gruenX, q.gruenY, q.rotX, q.blauY), (123.5, 45.5, 123.5, 45.5));
      expect(q.aufhellung, 1);
    });

    test('ptlens in Lensfun-Einheiten, umgerechnet über das Mass', () {
      // a = 0,01, b = −0,04, c = 0: g(x) = 0,01x³ − 0,04x² + 1,03.
      const p = Objektivprofil(
        verzeichnung: [1.03, 0, -0.04, 0.01, 0],
        verzeichnungsmass: 2,
      );
      expect(p.faktor(0), closeTo(1.03, 1e-12));
      expect(p.faktor(0.5), closeTo(1, 1e-12)); // x = 1
      expect(p.faktor(1), closeTo(0.08 - 0.16 + 1.03, 1e-12)); // x = 2
    });

    test('Handregler: 12 % in der Ecke, zusätzlich zum Profil', () {
      const hand = Objektivprofil(handVerzeichnung: 1);
      expect(hand.faktor(1), closeTo(0.88, 1e-12));
      expect(hand.faktor(0), 1);
      const beides = Objektivprofil(
        verzeichnung: [1.02, 0, -0.02, 0, 0],
        handVerzeichnung: -0.5,
      );
      expect(beides.faktor(1), closeTo(1.0 * 1.06, 1e-12));
    });

    test('Massstab: der Rand des Ergebnisses trifft den Rand der Aufnahme', () {
      // Kissenförmig: die Ecken liegen weiter aussen, das Bild muss
      // hineinzoomen.
      const kissen = Objektivprofil(verzeichnung: [1, 0, 0.05, 0, 0]);
      final s = kissen.massstab(3000, 2000);
      expect(s, lessThan(1));
      // In der Ecke (r = 1) gilt s · g(s) = 1.
      expect(s * kissen.faktor(s), closeTo(1, 1e-6));
      // Tonnenförmig nach ptlens (g = 1 an der halben kurzen Seite, darüber
      // kleiner): nichts zu zoomen.
      const tonne = Objektivprofil(
        verzeichnung: [1.05, 0, -0.05, 0, 0],
        verzeichnungsmass: 1.8027756377319946, // √3,25 für 3:2
      );
      expect(tonne.massstab(3000, 2000), closeTo(1, 1e-9));
      // Mit dem Handregler gegen Tonne holt das Bild mehr vom Rand herein,
      // bis die Mitte der langen Kante anstösst.
      const hand = Objektivprofil(handVerzeichnung: 1);
      final sh = hand.massstab(3000, 2000);
      expect(sh, greaterThan(1));
      final innen = 2000 / math.sqrt(3000 * 3000 + 2000 * 2000);
      expect(sh * hand.faktor(sh * innen), closeTo(1, 1e-6));
    });

    test('quelle(): Mitte bleibt, Punkte wandern auf dem Strahl', () {
      const p = Objektivprofil(verzeichnung: [1, 0, 0.1, 0, 0]);
      const b = 400, h = 300;
      final s = p.massstab(b, h);
      final mitte = p.quelle(200, 150, b, h, s);
      expect((mitte.gruenX, mitte.gruenY), (200, 150));
      final ecke = p.quelle(400, 300, b, h, s);
      // Die Ecke holt ihre Farbe genau aus der Ecke der Aufnahme.
      expect(ecke.gruenX, closeTo(400, 1e-6));
      expect(ecke.gruenY, closeTo(300, 1e-6));
      // Auf dem Strahl durch die Mitte: Verhältnis bleibt 4:3.
      final q = p.quelle(300, 225, b, h, s);
      expect((q.gruenX - 200) / (q.gruenY - 150), closeTo(4 / 3, 1e-12));
    });
  });

  group('Farbquerfehler', () {
    test('Rot und Blau relativ zu Grün, poly3 und Handregler', () {
      const p = Objektivprofil(
        rot: [1.001, 0, 0.0001],
        blau: [0.999, 0.0002, 0],
        farbquerfehlermass: 2,
      );
      expect(p.faktorRot(0.5), closeTo(1.001 + 0.0001, 1e-12));
      expect(p.faktorBlau(0.5), closeTo(0.999 + 0.0002, 1e-12));
      const hand = Objektivprofil(handRot: 1, handBlau: -1);
      expect(hand.faktorRot(0.9), closeTo(1.001, 1e-12));
      expect(hand.faktorBlau(0.9), closeTo(0.999, 1e-12));
      final q = hand.quelle(350, 150, 400, 300, 1);
      expect(q.rotX - 200, closeTo((q.gruenX - 200) * 1.001, 1e-9));
      expect(q.blauX - 200, closeTo((q.gruenX - 200) * 0.999, 1e-9));
    });

    test('der Massstab lässt auch Rot nicht über den Rand', () {
      const p = Objektivprofil(handRot: 1);
      final s = p.massstab(3000, 2000);
      expect(s, closeTo(1 / 1.001, 1e-9));
    });
  });

  group('Randabdunklung', () {
    test('pa-Modell in halben Diagonalen der Kalibrierung', () {
      const p = Objektivprofil(
        randabdunklung: [-0.3, 0.1, -0.05],
        randabdunklungsmass: 0.5,
      );
      // y = 0,5: 1 − 0,3·0,25 + 0,1·0,0625 − 0,05·0,015625
      final d = 1 - 0.075 + 0.00625 - 0.00078125;
      expect(p.durchlass(1), closeTo(d, 1e-12));
      expect(p.aufhellung(1), closeTo(1 / d, 1e-12));
      expect(p.aufhellung(0), 1);
    });

    test('Handregler: eine Blende heller in der Ecke, gedeckelt', () {
      expect(
        const Objektivprofil(handRandabdunklung: 1).aufhellung(1),
        closeTo(2, 1e-12),
      );
      expect(
        const Objektivprofil(handRandabdunklung: -1).aufhellung(1),
        closeTo(1 / 1.5, 1e-12),
      );
      expect(
        const Objektivprofil(randabdunklung: [-0.99, 0, 0]).aufhellung(1),
        Objektivprofil.hoechsteAufhellung,
      );
    });
  });

  group('auf der CPU', () {
    test('hellt eine künstliche Randabdunklung genau wieder auf', () {
      const p = Objektivprofil(randabdunklung: [-0.4, 0, 0]);
      const b = 60, h = 40;
      final grau = srgbNachLinear(180 / 255);
      final bild = img.Image(width: b, height: h);
      final hd = math.sqrt(b * b + h * h) / 2;
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < b; x++) {
          final r =
              math.sqrt(
                math.pow(x + 0.5 - b / 2, 2) + math.pow(y + 0.5 - h / 2, 2),
              ) /
              hd;
          final v = (linearNachSrgb(grau * p.durchlass(r)) * 255).round();
          bild.setPixelRgb(x, y, v, v, v);
        }
      }
      final aus = wendeObjektivprofilAn(bild, p);
      for (final (x, y) in [(0, 0), (30, 20), (59, 39), (10, 30)]) {
        expect(
          aus.getPixel(x, y).r.toInt(),
          closeTo(180, 2),
          reason: '($x, $y)',
        );
      }
    });

    test('holt jeden Punkt von seiner Stelle, je Farbe', () {
      // Ein waagerechter Verlauf: der Wert verrät, von welchem x er kommt.
      const p = Objektivprofil(verzeichnung: [1, 0, 0.08, 0, 0], handRot: 1);
      const b = 256, h = 64;
      final bild = img.Image(width: b, height: h);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < b; x++) {
          bild.setPixelRgb(x, y, x, x, x);
        }
      }
      final aus = wendeObjektivprofilAn(bild, p);
      final s = p.massstab(b, h);
      for (final x in [10, 70, 128, 200, 245]) {
        final q = p.quelle(x + 0.5, 32.5, b, h, s);
        final px = aus.getPixel(x, 32);
        expect(px.g.toDouble(), closeTo(q.gruenX - 0.5, 0.51), reason: 'x=$x');
        expect(px.r.toDouble(), closeTo(q.rotX - 0.5, 0.51), reason: 'x=$x');
      }
      // Neutral: dasselbe Bild zurück, ohne Rechnung.
      expect(
        identical(wendeObjektivprofilAn(bild, Objektivprofil.neutral), bild),
        isTrue,
      );
    });
  });

  test('die Kanalwerte rechnen dasselbe wie die Klasse', () {
    const p = Objektivprofil(
      verzeichnung: [1.01, 0.002, -0.03, 0.015, 0.001],
      rot: [1.0008, 0.0001, -0.0002],
      blau: [0.9995, 0, 0.0003],
      randabdunklung: [-0.4, 0.05, -0.02],
      verzeichnungsmass: 1.8,
      farbquerfehlermass: 1.7,
      randabdunklungsmass: 0.9,
      handVerzeichnung: 0.3,
      handRandabdunklung: -0.4,
      handRot: 0.5,
      handBlau: -0.7,
    );
    final m = p.alsKanalwerte();
    double d(String k) => (m[k] as num).toDouble();
    List<double> l(String k) => (m[k] as List<double>);
    final v = l('verzeichnung'), rot = l('rot'), k = l('randabdunklung');
    for (final r in [0.0, 0.2, 0.55, 0.8, 1.0]) {
      final x = r * d('verzeichnungsmass');
      final g =
          (v[0] +
              v[1] * x +
              v[2] * x * x +
              v[3] * x * x * x +
              v[4] * x * x * x * x) *
          (1 - d('handVerzeichnung') * r * r);
      expect(g, closeTo(p.faktor(r), 1e-12));
      final rg = r * g;
      final t = rg * d('farbquerfehlermass');
      final fr = (rot[0] + rot[1] * t + rot[2] * t * t) * d('handRot');
      expect(fr, closeTo(p.faktorRot(rg), 1e-12));
      final y = rg * d('randabdunklungsmass');
      final y2 = y * y;
      final dl =
          (1 + k[0] * y2 + k[1] * y2 * y2 + k[2] * y2 * y2 * y2) *
          (1 - d('handRandabdunklung') * rg * rg);
      expect(
        1 / math.max(dl, 1 / d('hoechsteAufhellung')),
        closeTo(p.aufhellung(rg), 1e-12),
      );
    }
    expect(p.hatProfil, isTrue);
    expect(p == p.kopie(), isTrue);
    expect(
      p ==
          p.mitHandreglern(
            verzeichnung: 0.1,
            randabdunklung: 0,
            rot: 0,
            blau: 0,
          ),
      isFalse,
    );
  });
}
