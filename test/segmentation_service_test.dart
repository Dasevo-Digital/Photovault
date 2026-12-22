import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault/services/segmentation_service.dart';

/// Prüft [maskToOriginalResolution] – die reine, von der ONNX-Sitzung
/// unabhängige Nachbearbeitung der 256x256-Masken-Logits (Schwellenwert,
/// Zurückskalieren auf die Original-Bildauflösung). Die eigentliche
/// ONNX-Inferenz selbst braucht die native Plattform (siehe
/// SegmentationService.encodeImage/decodeMask) und wird stattdessen über
/// einen echten `flutter run -d macos`-Lauf verifiziert.
void main() {
  SamImageEmbedding embedding({
    required double scale,
    required int width,
    required int height,
  }) => SamImageEmbedding(
    embeddings: Float32List(0),
    positionalEmbeddings: Float32List(0),
    scale: scale,
    originalWidth: width,
    originalHeight: height,
  );

  test(
    'liefert ein Graustufenbild in der Original-Bildauflösung, nicht in 256x256',
    () {
      final logits = Float32List(256 * 256); // alles <= 0 -> nichts ausgewählt
      final result = SamMaskResult(
        logits: logits,
        iouScore: 0.9,
        sourceEmbedding: embedding(
          scale: 1024 / 2000,
          width: 2000,
          height: 1000,
        ),
      );

      final mask = maskToOriginalResolution(result);

      expect(mask.width, 2000);
      expect(mask.height, 1000);
    },
  );

  test(
    'schwellt Logits bei 0 (entspricht sigmoid > 0.5): positive Logits werden weiß, negative schwarz',
    () {
      const maskSize = 256;
      final logits = Float32List(maskSize * maskSize);
      // Obere Hälfte "ausgewählt" (positiver Logit), untere Hälfte nicht.
      for (var y = 0; y < maskSize; y++) {
        for (var x = 0; x < maskSize; x++) {
          logits[y * maskSize + x] = y < maskSize ~/ 2 ? 5.0 : -5.0;
        }
      }
      // Quadratisches 256x256-Originalbild, realistische Skalierung
      // (1024/längste Kante = 4.0) -> füllt die Encoder-Leinwand komplett aus,
      // kein Auffüllen nötig, daher bildet sich die Logit-Maske 1:1 (ohne
      // Zuschneide-Verzerrung) auf die Original-Auflösung zurück ab.
      final result = SamMaskResult(
        logits: logits,
        iouScore: 0.9,
        sourceEmbedding: embedding(scale: 4.0, width: 256, height: 256),
      );

      final mask = maskToOriginalResolution(result);

      expect(mask.getPixel(128, 10).r, 255); // obere Hälfte: ausgewählt
      expect(mask.getPixel(128, 245).r, 0); // untere Hälfte: nicht ausgewählt
    },
  );

  test(
    'schneidet den aufgefüllten Bereich weg statt ihn mit ins Bild zu übernehmen',
    () {
      // Ein sehr breites Originalbild (Encoder-Leinwand wird oben/unten
      // aufgefüllt) – alles im Logit-Raster als "ausgewählt" markiert; nach
      // dem Zuschneiden auf die tatsächlich genutzte Fläche darf am Rand des
      // Original-Seitenverhältnisses keine unerwartete Verzerrung entstehen.
      final logits = Float32List(256 * 256);
      for (var i = 0; i < logits.length; i++) {
        logits[i] = 1.0;
      }
      final result = SamMaskResult(
        logits: logits,
        iouScore: 0.9,
        sourceEmbedding: embedding(
          scale: 1024 / 4000,
          width: 4000,
          height: 1000,
        ),
      );

      final mask = maskToOriginalResolution(result);

      expect(mask.width, 4000);
      expect(mask.height, 1000);
      // Vollständig "ausgewählt" bleibt nach dem Zuschneiden/Skalieren erhalten.
      expect(mask.getPixel(2000, 500).r, 255);
    },
  );

  // #660: Bis 3.87 wurde das 256er Raster erst geschwellt und dann nach dem
  // nächsten Punkt vergrössert. Jeder Rasterpunkt wurde zu einem Block, und
  // eine schräge Kante zeigte Treppen – in einer 1600er Maske 6–7 Punkte
  // hoch. Die Logits hier sind, wie SAM sie liefert, ungefähr ein
  // vorzeichenbehafteter Abstand zur Kante.
  group('glatte Kante (#660)', () {
    const kante = 1600;
    // 1024 / 1600: Die Leinwand ist ganz genutzt, ein Rasterpunkt sind
    // 6,25 Bildpunkte.
    const punkteJeRaster = kante / 256;

    /// Logits aus [abstand], dem Abstand eines Rasterpunkts (Mitte bei
    /// i + 0,5) zur Kante in Rasterpunkten; drei je Rasterpunkt wie bei
    /// einer deutlichen Auswahl.
    SamMaskResult maske(double Function(double u, double v) abstand) {
      final logits = Float32List(256 * 256);
      for (var j = 0; j < 256; j++) {
        for (var i = 0; i < 256; i++) {
          logits[j * 256 + i] = 3 * abstand(i + 0.5, j + 0.5);
        }
      }
      return SamMaskResult(
        logits: logits,
        iouScore: 0.9,
        sourceEmbedding: embedding(
          scale: 1024 / kante,
          width: kante,
          height: kante,
        ),
      );
    }

    /// Wie viel einer Zeile die Maske deckt, in Bildpunkten.
    List<double> deckungJeZeile(SamMaskResult r) {
      final bild = maskToOriginalResolution(r);
      return [
        for (var y = 0; y < bild.height; y++)
          [
            for (var x = 0; x < bild.width; x++) bild.getPixel(x, y).r / 255,
          ].reduce((a, b) => a + b),
      ];
    }

    test('eine schräge Kante folgt der Linie, ohne Treppen', () {
      // Eine Gerade unter 30°, ausgewählt links davon: In Zeile y liegt
      // die Kante bei x = 800 + (y − 800) · tan 60°.
      final steil = math.tan(math.pi / 3);
      final r = maske((u, v) {
        final x = u * punkteJeRaster, y = v * punkteJeRaster;
        final kanteBei = 800 + (y - 800) * steil;
        // Abstand senkrecht zur Linie, in Rasterpunkten.
        return (kanteBei - x) * math.cos(math.pi / 3) / punkteJeRaster;
      });
      final zeilen = deckungJeZeile(r);
      var groessteAbweichung = 0.0;
      var groessteStufe = 0.0;
      for (var y = 400; y < 1200; y++) {
        final soll = 800 + (y + 0.5 - 800) * steil;
        groessteAbweichung = math.max(
          groessteAbweichung,
          (zeilen[y] - soll).abs(),
        );
        if (y > 400) {
          groessteStufe = math.max(
            groessteStufe,
            (zeilen[y] - zeilen[y - 1]).abs(),
          );
        }
      }
      // Von Zeile zu Zeile wandert die Kante um tan 60° ≈ 1,73 Punkte.
      // Bis 3.87 sprang sie alle 6,25 Zeilen um rund 11.
      expect(groessteStufe, lessThan(steil + 0.5), reason: 'Treppenstufe');
      expect(groessteAbweichung, lessThan(0.5), reason: 'neben der Linie');
    });

    test('die Fläche bleibt, wie die Schwelle sie legt', () {
      // Ein Kreis mit 40 Rasterpunkten Halbmesser, 250 Bildpunkte.
      final r = maske(
        (u, v) => 40 - math.sqrt(math.pow(u - 128, 2) + math.pow(v - 128, 2)),
      );
      final flaeche = deckungJeZeile(r).reduce((a, b) => a + b);
      expect(
        flaeche,
        closeTo(math.pi * 250 * 250, math.pi * 250 * 250 * 0.005),
      );
    });

    test('der Übergang ist schmal: höchstens zwei halbe Punkte je Zeile', () {
      // Eine senkrechte Kante: In jeder Zeile darf nur der Punkt auf der
      // Kante und höchstens ein Nachbar halb gedeckt sein.
      final r = maske((u, v) => (800 / punkteJeRaster) - u);
      final bild = maskToOriginalResolution(r);
      for (final y in [0, 517, 1599]) {
        var halb = 0;
        for (var x = 0; x < kante; x++) {
          final w = bild.getPixel(x, y).r;
          if (w > 0 && w < 255) halb++;
        }
        expect(halb, lessThanOrEqualTo(2), reason: 'Zeile $y');
        expect(bild.getPixel(790, y).r, 255);
        expect(bild.getPixel(810, y).r, 0);
      }
    });
  });
}
