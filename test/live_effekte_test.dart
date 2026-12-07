import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/services/live_effekte.dart';

/// Live-Effekte (#542): die Folge des Abprallers und das Mitteln der
/// Langzeitbelichtung, an kleinen erfundenen Bildern.
void main() {
  group('Abpraller', () {
    test('vorwärts, rückwärts, ohne doppelte Wendepunkte', () {
      expect(abprallerFolge(4, runden: 1), [0, 1, 2, 3, 2, 1]);
      expect(abprallerFolge(3), [0, 1, 2, 1, 0, 1, 2, 1]);
    });

    test('Randfälle', () {
      expect(abprallerFolge(0), isEmpty);
      expect(abprallerFolge(1), [0]);
      expect(abprallerFolge(2, runden: 1), [0, 1]);
    });
  });

  group('Langzeitbelichtung', () {
    img.Image flaeche(int grau, {int b = 16, int h = 12}) {
      final bild = img.Image(width: b, height: h);
      img.fill(bild, color: img.ColorRgb8(grau, grau, grau));
      return bild;
    }

    test('mittelt in linearem Licht, nicht in sRGB-Werten', () {
      final m = Langzeitbelichtung(flaeche(0), ausrichten: false)
        ..hinzu(flaeche(255));
      expect(m.anzahl, 2);
      final aus = m.ergebnis();
      expect(aus.width, 16);
      // Halb so viel Licht ist in sRGB 188, nicht 128.
      expect(aus.getPixel(5, 5).r, inInclusiveRange(186, 190));
    });

    test('was steht, bleibt; was sich bewegt, verwischt', () {
      // Ein gemustertes Bild; jedes Bild der Folge ist ein Fenster daraus,
      // wie aus der Hand ein paar Punkte versetzt, und darin wandert ein
      // weisses Quadrat.
      final zufall = math.Random(7);
      final gross = img.Image(width: 200, height: 160);
      for (var y = 0; y < gross.height; y++) {
        for (var x = 0; x < gross.width; x++) {
          final g = (zufall.nextInt(120) + 40 + 40 * math.sin(x / 9)).round();
          gross.setPixelRgb(x, y, g, g ~/ 2, 255 - g);
        }
      }
      const versatz = [(0, 0), (3, -2), (-4, 1), (2, 5), (-1, -3)];
      const fenster = (x: 20, y: 20, b: 160, h: 120);
      final bilder = <img.Image>[];
      for (var k = 0; k < versatz.length; k++) {
        final (ox, oy) = versatz[k];
        final bild = img.copyCrop(
          gross,
          x: fenster.x + ox,
          y: fenster.y + oy,
          width: fenster.b,
          height: fenster.h,
        );
        // Das Quadrat sitzt im Bild (nicht in der Szene) an wandernder
        // Stelle – mit dem Versatz verrechnet, damit es in der Szene
        // gleichmässig wandert.
        img.fillRect(
          bild,
          x1: 30 + k * 20 - ox,
          y1: 50 - oy,
          x2: 39 + k * 20 - ox,
          y2: 59 - oy,
          color: img.ColorRgb8(255, 255, 255),
        );
        bilder.add(bild);
      }

      for (var k = 1; k < bilder.length; k++) {
        final (ox, oy) = versatz[k];
        expect(schaetzeVerschiebung(bilder[0], bilder[k]), (
          -ox,
          -oy,
        ), reason: 'Bild $k');
      }

      final m = Langzeitbelichtung(bilder[0]);
      for (final b in bilder.skip(1)) {
        m.hinzu(b);
      }
      final aus = m.ergebnis();
      // Beschnitten auf den Bereich, den alle decken: 4 + 3 Punkte quer,
      // 3 + 5 hoch.
      expect((aus.width, aus.height), (160 - 7, 120 - 8));
      // Der Bezug liegt im Ergebnis um (3, 5) versetzt: Links fehlen die
      // drei Punkte, die Bild 1 dort nicht hat, oben die fünf von Bild 3.
      const x0 = 3, y0 = 5;
      // Der Hintergrund fern vom Quadrat ist das Bezugsbild.
      var abweichung = 0.0;
      var n = 0;
      for (var y = 80; y < 110; y++) {
        for (var x = 10; x < 140; x++) {
          final a = aus.getPixel(x - x0, y - y0);
          final b = bilder[0].getPixel(x, y);
          abweichung += (a.r - b.r).abs() + (a.g - b.g).abs();
          n++;
        }
      }
      expect(abweichung / n, lessThan(3), reason: 'ausgerichtet gemittelt');
      // Das Quadrat steht in jedem Bild woanders: im Mittel kein Weiss
      // mehr, aber ein Fünftel seines Lichts (linear) bleibt.
      final quadrat = aus.getPixel(34 - x0, 54 - y0);
      expect(quadrat.r, lessThan(250));
      expect(quadrat.r, greaterThan(120));
    });

    test('ohne Ausrichtung verwischt auch der Hintergrund', () {
      final gross = img.Image(width: 60, height: 40);
      for (var y = 0; y < 40; y++) {
        for (var x = 0; x < 60; x++) {
          final g = (x ~/ 3).isEven ? 230 : 20;
          gross.setPixelRgb(x, y, g, g, g);
        }
      }
      final a = img.copyCrop(gross, x: 10, y: 5, width: 40, height: 30);
      final b = img.copyCrop(gross, x: 13, y: 5, width: 40, height: 30);
      final roh = (Langzeitbelichtung(
        a,
        ausrichten: false,
      )..hinzu(b)).ergebnis();
      final gerichtet = (Langzeitbelichtung(a)..hinzu(b)).ergebnis();
      // Ausgerichtet: wieder harte Streifen; ungerichtet: Mischtöne.
      expect(gerichtet.width, 37);
      final werte = {
        for (var x = 0; x < gerichtet.width; x++) gerichtet.getPixel(x, 10).r,
      };
      expect(werte.every((w) => w < 30 || w > 220), isTrue);
      final gemischt = {
        for (var x = 0; x < roh.width; x++) roh.getPixel(x, 10).r,
      };
      expect(gemischt.any((w) => w > 60 && w < 200), isTrue);
    });

    test('aus JPEGs, mit dem mittleren Bild als Bezug', () {
      final jpegs = [
        for (final g in [40, 120, 200])
          Uint8List.fromList(img.encodeJpg(flaeche(g, b: 32, h: 24))),
      ];
      final aus = img.decodeJpg(langzeitbelichtungAusJpegs(jpegs)!)!;
      expect((aus.width, aus.height), (32, 24));
      final r = aus.getPixel(16, 12).r;
      // Linear gemittelt liegt es über dem sRGB-Mittel von 120.
      expect(r, greaterThan(130));
      expect(r, lessThan(160));
      expect(langzeitbelichtungAusJpegs(const []), isNull);
    });
  });
}
