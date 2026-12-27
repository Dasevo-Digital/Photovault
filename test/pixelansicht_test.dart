import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/services/bildzuschnitt.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/develop_render.dart';
import 'package:photo_vault/services/native_image_converter.dart';
import 'package:photo_vault/services/pixelansicht.dart';

/// **Die Ansicht in echter Pixelgrösse (#662).** Die Lupe vergrösserte nur
/// die gezeichnete Vorschau; Schärfe und Rauschen liessen sich vor dem
/// Speichern nicht beurteilen. Gerechnet wird jetzt der sichtbare
/// Ausschnitt des gespeicherten Bildes, aus dem Original.
void main() {
  group('der Ausschnitt', () {
    test('liegt im gespeicherten Bild, nicht im Sensor', () {
      final bild = gespeichertesBild(
        Bildzuschnitt.ganz,
        breite: 6000,
        hoehe: 4000,
      );
      expect(bild.breite, 4096);
      expect(bild.hoehe, closeTo(2730.67, 0.01));

      final a = pixelausschnitt(
        zuschnitt: Bildzuschnitt.ganz,
        breite: 6000,
        hoehe: 4000,
        sichtfeld: const Size(1000, 800),
        mitte: const Offset(0.5, 0.5),
      )!;
      expect((a.breite, a.hoehe, a.kante), (1000, 800, 1000));
      // Das ganze Bild wird so gross gerechnet wie beim Speichern – erst
      // dann trifft der Ausschnitt dieselben Punkte.
      expect(
        kanteVorZuschnitt(a.zuschnitt, 6000, 4000, a.kante),
        kanteVorZuschnitt(Bildzuschnitt.ganz, 6000, 4000, 4096),
      );
      final punkte = ausschnittInPunkten(a.zuschnitt, 4096, 2731);
      expect(punkte.x, 1548);
      expect(punkte.breite, 1000);
    });

    test('ein kleines Bild zeigt seine eigenen Punkte', () {
      final a = pixelausschnitt(
        zuschnitt: Bildzuschnitt.ganz,
        breite: 3000,
        hoehe: 2000,
        sichtfeld: const Size(600, 400),
        mitte: const Offset(0.5, 0.5),
      )!;
      expect(a.bildBreite, 3000, reason: 'nie hochgerechnet');
      expect(a.zuschnitt.breite, closeTo(0.2, 1e-9));
      expect(kanteVorZuschnitt(a.zuschnitt, 3000, 2000, a.kante), 3000);
    });

    test('bleibt am Rand im Bild', () {
      final a = pixelausschnitt(
        zuschnitt: Bildzuschnitt.ganz,
        breite: 6000,
        hoehe: 4000,
        sichtfeld: const Size(1000, 800),
        mitte: const Offset(0, 1),
      )!;
      expect(a.zuschnitt.links, 0);
      expect(a.zuschnitt.oben + a.zuschnitt.hoehe, closeTo(1, 1e-3));
      expect(a.mitte.dx, closeTo(500 / 4096, 1e-9));
    });

    test('ein Sichtfeld grösser als das Bild zeigt das ganze', () {
      final a = pixelausschnitt(
        zuschnitt: Bildzuschnitt.ganz,
        breite: 800,
        hoehe: 600,
        sichtfeld: const Size(2000, 2000),
        mitte: const Offset(0.2, 0.9),
      )!;
      expect((a.breite, a.hoehe), (800, 600));
      expect(a.zuschnitt.links, 0);
      expect(a.zuschnitt.breite, closeTo(1, 1e-9));
    });

    test('Zuschnitt und Drehung: der Ausschnitt im Original', () {
      // Ein Viertel im Uhrzeigersinn gedreht: In der Anzeige ist das Bild
      // hochkant, oben links liegt im Original unten links.
      final z = Bildzuschnitt(
        links: 0.1,
        oben: 0.2,
        breite: 0.5,
        hoehe: 0.6,
        drehungen: 1,
      );
      final a = pixelausschnitt(
        zuschnitt: z,
        breite: 10000,
        hoehe: 8000,
        sichtfeld: const Size(300, 200),
        mitte: Offset.zero,
      )!;
      expect(a.zuschnitt.drehungen, 1);
      expect(a.zuschnitt.links, closeTo(0.1, 1e-9));
      expect(a.zuschnitt.oben + a.zuschnitt.hoehe, closeTo(0.8, 1e-9));
      // Im Original quer zur Anzeige: 300 Punkte Breite sind dort Höhe.
      // Der Ausschnitt misst 5000 × 4800 Punkte, gespeichert 4096 lang.
      final s = 4096 / 5000;
      expect(a.zuschnitt.hoehe * 8000 * s, closeTo(300, 1e-6));
      expect(a.zuschnitt.breite * 10000 * s, closeTo(200, 1e-6));
      expect(
        kanteVorZuschnitt(a.zuschnitt, 10000, 8000, a.kante),
        kanteVorZuschnitt(z, 10000, 8000, 4096),
      );
    });

    test('ohne bekannte Grösse gibt es keinen', () {
      expect(
        pixelausschnitt(
          zuschnitt: Bildzuschnitt.ganz,
          breite: null,
          hoehe: 4000,
          sichtfeld: const Size(100, 100),
          mitte: const Offset(0.5, 0.5),
        ),
        isNull,
      );
    });
  });

  group('über den Shader gerechnet (Linux, Windows)', () {
    late Directory temp;
    setUp(() => temp = Directory.systemTemp.createTempSync('pv_pixel_'));
    tearDown(() => temp.deleteSync(recursive: true));

    test('stimmt mit dem gespeicherten Bild überein', () async {
      // Feine Struktur, damit Schärfe und Klarheit etwas zu tun haben.
      final zufall = math.Random(662);
      final quelle = img.Image(width: 1200, height: 800);
      for (var y = 0; y < quelle.height; y++) {
        for (var x = 0; x < quelle.width; x++) {
          final s = ((x ~/ 3 + y ~/ 3).isEven ? 60 : 0) + zufall.nextInt(30);
          quelle.setPixelRgb(x, y, 90 + s, 110 + s ~/ 2, 70 + s);
        }
      }
      final datei = File(p.join(temp.path, 'foto.png'))
        ..writeAsBytesSync(img.encodePng(quelle));
      const kante = 600;
      const werte = DevelopAdjustments(
        exposure: 0.4,
        contrast: 0.2,
        sharpness: 0.6,
        clarity: 0.3,
        vignette: -0.4,
      );

      final ganz = await DevelopRender.rendere(
        datei,
        adjustments: werte,
        maxDimension: kante,
        quality: 100,
      );
      final a = pixelausschnitt(
        zuschnitt: Bildzuschnitt.ganz,
        breite: 1200,
        hoehe: 800,
        sichtfeld: const Size(160, 120),
        mitte: const Offset(0.3, 0.7),
        speicherkante: kante,
      )!;
      final teil = await DevelopRender.rendere(
        datei,
        adjustments: DevelopAdjustments(
          exposure: werte.exposure,
          contrast: werte.contrast,
          sharpness: werte.sharpness,
          clarity: werte.clarity,
          vignette: werte.vignette,
          zuschnitt: a.zuschnitt,
        ),
        maxDimension: a.kante,
        quality: 100,
        ausschnittAus: (zuschnitt: Bildzuschnitt.ganz, kante: kante),
      );

      final g = img.decodeImage(ganz!)!;
      final t = img.decodeImage(teil!)!;
      expect((t.width, t.height), (a.breite, a.hoehe));
      final x0 = (a.mitte.dx * a.bildBreite - a.breite / 2).round();
      final y0 = (a.mitte.dy * a.bildHoehe - a.hoehe / 2).round();
      var summe = 0, groesste = 0, n = 0;
      for (var y = 0; y < t.height; y++) {
        for (var x = 0; x < t.width; x++) {
          final u = t.getPixel(x, y), v = g.getPixel(x0 + x, y0 + y);
          for (final d in [u.r - v.r, u.g - v.g, u.b - v.b]) {
            summe += d.abs().toInt();
            groesste = math.max(groesste, d.abs().toInt());
            n++;
          }
        }
      }
      // Gleich bis auf das Runden beim Kodieren.
      expect(summe / n, lessThan(1.0), reason: 'mittlere Abweichung');
      expect(groesste, lessThanOrEqualTo(6), reason: 'grösste Abweichung');
    });
  });
}
