import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart' show kopieMassePassen;
import 'package:kern/services/messengerkopien.dart';

/// Die Vorauswahl der Messenger-Kopien (#513) rechnet seit #536 mit einem
/// Überschlag in `Float32x4` und vier Kopien auf einmal. Sie muss dabei
/// genau dasselbe liefern wie vorher: dieselben Paare in derselben
/// Reihenfolge mit denselben Ähnlichkeiten – auch knapp an der Schwelle.

/// Die Fassung vor #536, unverändert, als Massstab.
List<({String kopie, String original, double aehnlichkeit})> kopiepaareBisher(
  Kopiesuche suche,
) {
  double verhaeltnis(Kopiebild b) => b.breite / b.hoehe;
  final originale = [...suche.originale]
    ..sort((a, b) => verhaeltnis(a).compareTo(verhaeltnis(b)));
  final verhaeltnisse = [for (final o in originale) verhaeltnis(o)];
  int ersterAb(double wert) {
    var lo = 0, hi = verhaeltnisse.length;
    while (lo < hi) {
      final mitte = (lo + hi) >> 1;
      if (verhaeltnisse[mitte] < wert) {
        lo = mitte + 1;
      } else {
        hi = mitte;
      }
    }
    return lo;
  }

  final ergebnis = <({String kopie, String original, double aehnlichkeit})>[];
  for (final k in suche.kopien) {
    final r = verhaeltnis(k);
    final treffer = <({String original, double aehnlichkeit})>[];
    for (var i = ersterAb(r * 0.98); i < originale.length; i++) {
      if (verhaeltnisse[i] > r * 1.02) break;
      final o = originale[i];
      if (o.id == k.id ||
          !kopieMassePassen(k.breite, k.hoehe, o.breite, o.hoehe)) {
        continue;
      }
      final s = skalarproduktBisher(k.vektor, o.vektor);
      if (s >= kopieClipSchwelle) {
        treffer.add((original: o.id, aehnlichkeit: s));
      }
    }
    treffer.sort((a, b) => b.aehnlichkeit.compareTo(a.aehnlichkeit));
    for (final t in treffer.take(kopieKandidatenJeKopie)) {
      ergebnis.add((
        kopie: k.id,
        original: t.original,
        aehnlichkeit: t.aehnlichkeit,
      ));
    }
  }
  return ergebnis;
}

double skalarproduktBisher(Float32List a, Float32List b) {
  if (a.length != b.length || a.isEmpty) return double.nan;
  var summe = 0.0;
  for (var i = 0; i < a.length; i++) {
    summe += a[i] * b[i];
  }
  return summe;
}

double _gauss(math.Random z) {
  final u = 1 - z.nextDouble();
  return math.sqrt(-2 * math.log(u)) * math.cos(2 * math.pi * z.nextDouble());
}

List<double> _normiert(List<double> v) {
  var n = 0.0;
  for (final x in v) {
    n += x * x;
  }
  n = math.sqrt(n);
  return [for (final x in v) x / n];
}

/// [werte] als Float32List – mit [versatz] Bytes Abstand zum Anfang des
/// Puffers, wie eine Sicht in einen grösseren Datenbankblock.
Float32List _float32(List<double> werte, {int versatz = 0}) {
  final puffer = ByteData(versatz + werte.length * 4 + 16).buffer;
  final v = Float32List.view(puffer, versatz, werte.length);
  for (var i = 0; i < werte.length; i++) {
    v[i] = werte[i];
  }
  return v;
}

/// Eine Suche mit Gruppen ähnlicher Bilder, Paaren knapp an der Schwelle,
/// Sichten mit krummem Versatz und ein paar verdorbenen Vektoren.
Kopiesuche _suche(int seed, {int dim = 512, int kopien = 160}) {
  final z = math.Random(seed);
  List<double> zufall() => [for (var i = 0; i < dim; i++) _gauss(z)];
  final gemeinsam = _normiert(zufall());
  final mitten = [for (var g = 0; g < 12; g++) _normiert(zufall())];
  int versatz() => const [0, 0, 4, 8, 12][z.nextInt(5)];

  Float32List gruppe() {
    final mitte = mitten[z.nextInt(mitten.length)];
    final g = 0.6 + 0.2 * z.nextDouble();
    final m = 0.5 + 0.4 * z.nextDouble();
    final r = (0.05 + 0.3 * z.nextDouble()) / math.sqrt(dim);
    return _float32(
      _normiert([
        for (var i = 0; i < dim; i++)
          g * gemeinsam[i] + m * mitte[i] + r * _gauss(z),
      ]),
      versatz: versatz(),
    );
  }

  /// Ein Vektor mit Ähnlichkeit (fast genau) [s] zu [v]: in der Ebene aus
  /// [v] und einer Zufallsrichtung senkrecht dazu.
  Float32List mitAehnlichkeit(Float32List v, double s) {
    final u = zufall();
    var dot = 0.0;
    for (var i = 0; i < dim; i++) {
      dot += u[i] * v[i];
    }
    final senkrecht = _normiert([
      for (var i = 0; i < dim; i++) u[i] - dot * v[i],
    ]);
    final c = math.sqrt(1 - s * s);
    return _float32([
      for (var i = 0; i < dim; i++) s * v[i] + c * senkrecht[i],
    ], versatz: versatz());
  }

  const masse = [
    (4032, 3024),
    (3024, 4032),
    (6000, 4000),
    (4000, 6000),
    (3840, 2160),
    (4000, 3000),
  ];
  final originale = <Kopiebild>[];
  for (var i = 0; i < 400; i++) {
    final (b, h) = masse[z.nextInt(masse.length)];
    originale.add((id: 'o$i', breite: b, hoehe: h, vektor: gruppe()));
  }
  final liste = <Kopiebild>[];
  for (var i = 0; i < kopien; i++) {
    final o = originale[z.nextInt(originale.length)];
    final klein = 0.2 + 0.8 * z.nextDouble();
    // Meist kleiner als ein Original, manchmal gleich gross oder grösser,
    // manchmal knapp am Rand des Spielraums der Seitenverhältnisse.
    final b = switch (z.nextInt(6)) {
      0 => o.breite,
      1 => (o.breite * 1.3).round(),
      2 => (o.breite * klein * 1.012).round(),
      _ => (o.breite * klein).round(),
    };
    final h = (o.hoehe * (b / o.breite)).round();
    final Float32List v;
    switch (z.nextInt(4)) {
      case 0:
        v = gruppe();
      case 1:
        // Knapp an der Schwelle: darüber, darunter, genau darauf.
        const knapp = [0.9, 0.9 + 1e-7, 0.9 - 1e-7, 0.9 + 3e-6, 0.9 - 3e-6];
        v = mitAehnlichkeit(o.vektor, knapp[z.nextInt(knapp.length)]);
      case 2:
        v = mitAehnlichkeit(o.vektor, 0.88 + 0.12 * z.nextDouble());
      default:
        v = mitAehnlichkeit(o.vektor, 0.9 + 0.1 * z.nextDouble());
    }
    liste.add((
      id: 'k$i',
      breite: math.max(b, 1),
      hoehe: math.max(h, 1),
      vektor: v,
    ));
  }
  // Was die Abschätzung nicht abdeckt: nicht normiert, verdorben, andere
  // Länge, leer – auf beiden Seiten.
  final o0 = originale.first;
  final doppelt = _float32([for (final x in o0.vektor) 2 * x]);
  final kaputt = Float32List.fromList(o0.vektor)..[3] = double.nan;
  final unendlich = Float32List.fromList(o0.vektor)..[5] = double.infinity;
  final kurz = Float32List.fromList(o0.vektor.sublist(0, dim - 1));
  for (final (id, v) in [
    ('doppelt', doppelt),
    ('kaputt', kaputt),
    ('unendlich', unendlich),
    ('kurz', kurz),
    ('leer', Float32List(0)),
    ('gleich', Float32List.fromList(o0.vektor)),
  ]) {
    liste.add((
      id: 'k-$id',
      breite: o0.breite ~/ 2,
      hoehe: o0.hoehe ~/ 2,
      vektor: v,
    ));
    originale.add((id: 'o-$id', breite: o0.breite, hoehe: o0.hoehe, vektor: v));
  }
  // Dieselbe Aufnahme auf beiden Seiten zählt nicht.
  liste.add(originale[1]);
  // Seltsame Masse: ohne Höhe, ohne beides.
  liste.add((id: 'k-ohneHoehe', breite: 10, hoehe: 0, vektor: gruppe()));
  originale.add((id: 'o-ohneMasse', breite: 0, hoehe: 0, vektor: gruppe()));
  originale.add((id: 'o-ohneHoehe', breite: 5, hoehe: 0, vektor: gruppe()));
  liste.shuffle(z);
  originale.shuffle(z);
  return Kopiesuche(liste, originale);
}

void main() {
  test('dieselben Paare und Ähnlichkeiten wie vorher', () {
    var paare = 0;
    var knapp = 0;
    for (var seed = 0; seed < 12; seed++) {
      final suche = _suche(seed, dim: seed % 4 == 3 ? 37 : 512);
      final vorher = kopiepaareBisher(suche);
      final jetzt = kopiepaare(suche);
      expect(jetzt, vorher, reason: 'Seed $seed');
      paare += vorher.length;
      knapp += vorher
          .where((p) => (p.aehnlichkeit - kopieClipSchwelle).abs() < 1e-5)
          .length;
    }
    // Die Daten prüfen wirklich etwas: viele Paare, auch knapp darüber.
    expect(paare, greaterThan(300));
    expect(knapp, greaterThan(10));
  });

  test('knapp über der Schwelle zählt, knapp darunter nicht – wie vorher', () {
    // Kopien, deren genaues Skalarprodukt mit dem Original höchstens 1e-7
    // neben der Schwelle liegt: in der Ebene aus dem Original und einer
    // Richtung senkrecht dazu.
    final z = math.Random(7);
    const dim = 512;
    final a = _normiert([for (var i = 0; i < dim; i++) _gauss(z)]);
    final u = [for (var i = 0; i < dim; i++) _gauss(z)];
    var dot = 0.0;
    for (var i = 0; i < dim; i++) {
      dot += u[i] * a[i];
    }
    final s = _normiert([for (var i = 0; i < dim; i++) u[i] - dot * a[i]]);
    final original = Float32List.fromList(a);
    final kopien = <Kopiebild>[];
    for (var j = -10; j <= 10; j++) {
      final c = kopieClipSchwelle + j * 1e-8;
      final w = math.sqrt(1 - c * c);
      kopien.add((
        id: 'k$j',
        breite: 2016,
        hoehe: 1512,
        vektor: Float32List.fromList([
          for (var i = 0; i < dim; i++) c * a[i] + w * s[i],
        ]),
      ));
    }
    final suche = Kopiesuche(kopien, [
      (id: 'o', breite: 4032, hoehe: 3024, vektor: original),
    ]);
    final vorher = kopiepaareBisher(suche);
    expect(kopiepaare(suche), vorher);
    // Ein Teil liegt darüber, ein Teil darunter.
    expect(vorher.length, inInclusiveRange(1, kopien.length - 1));
    for (final p in vorher) {
      expect(p.aehnlichkeit - kopieClipSchwelle, lessThan(2e-7));
    }
  });

  test('leere Seiten', () {
    final s = _suche(1);
    expect(kopiepaare(Kopiesuche(const [], s.originale)), isEmpty);
    expect(kopiepaare(Kopiesuche(s.kopien, const [])), isEmpty);
  });
}
