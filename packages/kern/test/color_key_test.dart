import 'package:kern/services/develop_color.dart';
import 'package:test/test.dart';

/// Color Key im Farbmischer (#616): ein Klick, und nur ein Farbband behält
/// seine Farbe.
void main() {
  double buntheit(List<double> c) =>
      [c[0], c[1], c[2]].reduce((a, b) => a > b ? a : b) -
      [c[0], c[1], c[2]].reduce((a, b) => a < b ? a : b);

  test('das gewählte Band bleibt farbig, die übrigen werden grau', () {
    final m = ColorMixer.neutral.colorKey(ColorBand.rot);
    final rot = applyColorMixer(m, 0.8, 0.1, 0.1);
    expect(buntheit(rot), closeTo(0.7, 0.02));
    for (final (name, farbe) in [
      ('grün', (0.2, 0.7, 0.2)),
      ('blau', (0.1, 0.2, 0.8)),
      ('gelb', (0.8, 0.8, 0.1)),
      ('aqua', (0.1, 0.7, 0.7)),
    ]) {
      final c = applyColorMixer(m, farbe.$1, farbe.$2, farbe.$3);
      expect(buntheit(c), lessThan(0.02), reason: name);
    }
  });

  test('zwischen zwei Bändern bleibt ein Teil der Farbe', () {
    // Farbton 15°: halb Rot, halb Orange.
    final m = ColorMixer.neutral.colorKey(ColorBand.rot);
    final c = applyColorMixer(m, 0.8, 0.275, 0.1);
    expect(buntheit(c), inExclusiveRange(0.1, 0.6));
  });

  test('Farbton und Helligkeit der Bänder bleiben, die Entfärbung des '
      'ganzen Bildes fällt weg', () {
    const vorher = ColorMixer(
      {
        ColorBand.blau: BandAnpassung(farbton: 0.2, helligkeit: -0.3),
        ColorBand.rot: BandAnpassung(saettigung: 0.4),
      },
      saettigung: -0.5,
      dynamik: 0.3,
    );
    final m = vorher.colorKey(ColorBand.rot);
    expect(m.band(ColorBand.rot), vorher.band(ColorBand.rot));
    expect(m.band(ColorBand.blau).farbton, 0.2);
    expect(m.band(ColorBand.blau).helligkeit, -0.3);
    expect(m.band(ColorBand.blau).saettigung, -1);
    expect(m.saettigung, 0);
    expect(m.dynamik, 0.3);
  });

  test('istColorKey erkennt die Einstellung', () {
    final m = ColorMixer.neutral.colorKey(ColorBand.gruen);
    expect(m.istColorKey(ColorBand.gruen), isTrue);
    expect(m.istColorKey(ColorBand.rot), isFalse);
    expect(ColorMixer.neutral.istColorKey(ColorBand.gruen), isFalse);
    // Über die Speicherung hinweg.
    expect(ColorMixer.decode(m.encode()).istColorKey(ColorBand.gruen), isTrue);
  });
}
