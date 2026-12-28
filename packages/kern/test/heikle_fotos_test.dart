import 'dart:typed_data';

import 'package:kern/services/heikle_fotos.dart';
import 'package:test/test.dart';

/// Heikle Fotos vor dem Teilen (#727): die Wertung, nur mit erfundenen
/// Vektoren. Jeder Satz bekommt eine eigene Achse; ein „Bild“ ist eine
/// Mischung daraus, so wie eine echte CLIP-Einbettung jedem Satz ein
/// wenig ähnlich ist und einem mehr als den anderen.
void main() {
  final saetze = [
    for (final t in heikelthemen) ...[...t.heikel, ...t.neutral],
  ];
  final achse = {for (var i = 0; i < saetze.length; i++) saetze[i]: i};
  final laenge = saetze.length + 1;

  Future<Float32List> einbetten(String satz) async {
    final v = Float32List(laenge);
    v[achse[satz]!] = 1;
    return v;
  }

  /// Allen Sätzen gleich ähnlich (0,25), [naeher] etwas mehr.
  Float32List bild(Map<String, double> naeher) {
    final v = Float32List(laenge)..fillRange(0, laenge, 0.25);
    for (final e in naeher.entries) {
      v[achse[e.key]!] = 0.25 + e.value;
    }
    return v;
  }

  late Heikelpruefung pruefung;
  setUpAll(() async => pruefung = await Heikelpruefung.aus(einbetten));

  test('ein Bild, das deutlich zum heiklen Satz passt, wird genannt', () {
    final b = bild({'a photo of a naked person': 0.05});
    expect(pruefung.wert(b), greaterThan(0.9));
    expect(pruefung.heikel(b), isTrue);
  });

  test('passt der harmlose Nachbar besser, bleibt es still', () {
    final b = bild({
      'a photo of a naked person': 0.02,
      'a photo of people in everyday clothes': 0.05,
    });
    expect(pruefung.heikel(b), isFalse);
  });

  test('Erwachsene am Strand sind kein Kinderbadebild', () {
    final b = bild({
      'a photo of a child in swimwear at the beach': 0.02,
      'a photo of adults in swimwear at the beach': 0.05,
      'a photo of people in swimwear': 0.05,
    });
    expect(pruefung.heikel(b), isFalse);
  });

  test('ein Kind in der Wanne wird genannt', () {
    final b = bild({'a photo of a child in the bathtub': 0.04});
    expect(pruefung.heikel(b), isTrue);
  });

  test('kein Satz passt besser: der Anteil der heiklen Sätze, unter der '
      'Schwelle', () {
    final b = bild({});
    for (final t in heikelthemen) {
      final anteil = t.heikel.length / (t.heikel.length + t.neutral.length);
      // Die Schwelle muss über dem Anteil liegen, sonst warnte jedes Foto,
      // über das die Sätze nichts wissen.
      expect(heikelSchwelle, greaterThan(anteil + 0.1));
    }
    expect(pruefung.heikel(b), isFalse);
  });

  test('ein knapper Vorsprung reicht nicht – vorsichtig, nicht ängstlich', () {
    // Ein Hundertstel mehr Ähnlichkeit zu einem heiklen Satz als zu allen
    // anderen: Das ist das Rauschen zwischen ähnlichen Fotos.
    final b = bild({'a photo of a child in swimwear at the beach': 0.01});
    expect(pruefung.wert(b), lessThan(heikelSchwelle));
  });

  test('ein Vektor eines anderen Modells oder ein leerer wird nie genannt', () {
    expect(pruefung.heikel(Float32List(7)..[0] = 1), isFalse);
    expect(pruefung.heikel(Float32List(laenge)), isFalse);
  });

  test('aus fertigen Vektoren: ein Paar, positiv gegen neutral', () {
    final p = Heikelpruefung([
      (
        heikel: [
          Float32List.fromList([1, 0, 0]),
        ],
        neutral: [
          Float32List.fromList([0, 1, 0]),
        ],
      ),
    ]);
    expect(p.heikel(Float32List.fromList([0.3, 0.25, 0.9])), isTrue);
    expect(p.heikel(Float32List.fromList([0.25, 0.3, 0.9])), isFalse);
  });
}
