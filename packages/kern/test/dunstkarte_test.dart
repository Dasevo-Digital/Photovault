import 'dart:math' as math;
import 'dart:typed_data';

import 'package:kern/services/dunstkarte.dart';
import 'package:test/test.dart';

/// Die Dunstkarte (#663) an einem Bild mit bekanntem Dunst: ganz oben ein
/// Streifen Himmel (t = 0,05), darunter die Ferne, zu 60 % vom Dunstlicht
/// verschleiert (t = 0,4), unten der Vordergrund fast klar (t = 0,95).
/// Alle tragen dieselbe Textur aus dunklen, satten Farben – so, wie ein
/// dunstfreies Bild aussieht.
void main() {
  const licht = (0.85, 0.87, 0.9);

  double zuSrgb(double c) =>
      c <= 0.0031308 ? c * 12.92 : 1.055 * math.pow(c, 1 / 2.4) - 0.055;

  /// [breite] × [hoehe], die obere Hälfte mit Durchlässigkeit [oben].
  Uint8List dunstbild(int breite, int hoehe, {double oben = 0.4}) {
    final aus = Uint8List(4 * breite * hoehe);
    for (var y = 0; y < hoehe; y++) {
      final t = y < hoehe ~/ 6
          ? (oben < 0.9 ? 0.05 : 0.95)
          : y < hoehe ~/ 2
          ? oben
          : 0.95;
      for (var x = 0; x < breite; x++) {
        // Ein Schachbrett aus Grün und Braun, je 4 Punkte breit.
        final feld = ((x ~/ 4) + (y ~/ 4)).isEven;
        final j = feld ? (0.08, 0.3, 0.04) : (0.4, 0.22, 0.06);
        final i = 4 * (y * breite + x);
        final werte = [
          j.$1 * t + licht.$1 * (1 - t),
          j.$2 * t + licht.$2 * (1 - t),
          j.$3 * t + licht.$3 * (1 - t),
        ];
        for (var k = 0; k < 3; k++) {
          aus[i + k] = (zuSrgb(werte[k]) * 255).round().clamp(0, 255);
        }
        aus[i + 3] = 255;
      }
    }
    return aus;
  }

  double fuehrung(Uint8List rgba, int breite, int x, int y) {
    final i = 4 * (y * breite + x);
    return (0.2126 * rgba[i] + 0.7152 * rgba[i + 1] + 0.0722 * rgba[i + 2]) /
        255;
  }

  test('findet das Dunstlicht', () {
    final k = dunstkarte(dunstbild(200, 120), 200, 120);
    expect(k.licht.$1, closeTo(licht.$1, 0.08));
    expect(k.licht.$2, closeTo(licht.$2, 0.08));
    expect(k.licht.$3, closeTo(licht.$3, 0.08));
  });

  test('die Durchlässigkeit trifft den Dunst oben und unten', () {
    final bild = dunstbild(200, 120);
    final k = dunstkarte(bild, 200, 120);
    // Mitten in den Flächen, weit weg von der Grenze und vom Rand.
    double t(int x, int y) =>
        dunstDurchlass(k, x, y, fuehrung(bild, 200, x, y));
    for (final x in [40, 100, 160]) {
      expect(t(x, 40), closeTo(0.4, 0.12), reason: 'oben bei $x');
      expect(t(x, 95), greaterThan(0.8), reason: 'unten bei $x');
    }
  });

  test('ein klares Bild gilt fast überall als durchlässig', () {
    final bild = dunstbild(160, 100, oben: 0.95);
    final k = dunstkarte(bild, 160, 100);
    for (final (x, y) in [(20, 20), (80, 50), (140, 80)]) {
      expect(
        dunstDurchlass(k, x, y, fuehrung(bild, 160, x, y)),
        greaterThan(0.8),
      );
    }
  });

  test('die Karte ist höchstens 256 Punkte lang, im Seitenverhältnis', () {
    expect(dunstKartenGroesse(200, 120), (200, 120));
    expect(dunstKartenGroesse(4096, 2731), (256, 171));
    expect(dunstKartenGroesse(2731, 4096), (171, 256));
    expect(dunstKartenGroesse(8000, 10), (256, 1));
  });

  test('16 Bit reichen über den ganzen Bereich', () {
    for (final v in [-8.0, -2.5, 0.0, 0.4137, 1.0, 7.9]) {
      final k = kodiereDunstwert(v);
      expect(dekodiereDunstwert(k >> 8, k & 0xff), closeTo(v, 16 / 65535));
    }
    // Ausserhalb wird begrenzt, nicht übergelaufen.
    expect(kodiereDunstwert(-20), 0);
    expect(kodiereDunstwert(20), 65535);
  });

  test('ein einfarbiges Bild bricht nicht ab', () {
    final n = 30 * 20;
    final grau = Uint8List(4 * n);
    for (var i = 0; i < n; i++) {
      grau.setAll(4 * i, [128, 128, 128, 255]);
    }
    final k = dunstkarte(grau, 30, 20);
    expect(k.a.length, 4 * n);
    final t = dunstDurchlass(k, 15, 10, 128 / 255);
    expect(t.isFinite, isTrue);
    expect(t, inInclusiveRange(0, 1));
  });
}
