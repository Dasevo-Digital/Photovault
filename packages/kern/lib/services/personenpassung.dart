/// **Welche Gesichter passen nicht zu dieser Person?** (#627)
///
/// Ein falsch bestätigtes Gesicht bleibt nicht folgenlos: Es geht in den
/// Kern der Person ein ([personenkerne]) und zieht ihn ein Stück zu dem
/// Fremden hin, dem es gehört. Danach erreicht dieser Fremde die Schwelle
/// leichter, wird wieder vorgeschlagen, wieder bestätigt – unter fast
/// tausend Gesichtern einer Person kann eines liegen, das kaum noch zum
/// Kern passt. Unter so vielen findet man es von Hand nicht.
///
/// Rein und ohne Datenbankklassen wie [personenkerne]; der Bildschirm
/// holt die Gesichter und zeigt das Ergebnis.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'personenvorschlag.dart' show personenkerne;

/// Ein Gesicht der Person, so wie es aus der Datenbank kommt.
///
/// [bestaetigt] ist falsch für eine Zuordnung, die die Wiedererkennung
/// ohne Rückfrage vorgenommen hat: Sie zählt in der Wiedererkennung nicht
/// zum Kern (#626) und hier deshalb auch nicht.
typedef PassungsGesicht = ({String id, Float32List vektor, bool bestaetigt});

/// Wie gut ein Gesicht zu den übrigen der Person passt – `null`, wenn es
/// nichts zu vergleichen gibt.
typedef Passung = ({String id, double? wert});

/// Die Gesichter von [gesichter], das am wenigsten passende zuerst.
///
/// Gemessen wird, was die Wiedererkennung misst: die Kosinus-Ähnlichkeit
/// zum Kern der Person, dem Mittel ihrer bestätigten Gesichter. Ein
/// bestätigtes Gesicht wird dabei gegen den Kern **ohne sich selbst**
/// gemessen – sonst zöge es den Vergleich zu sich hin, und bei einer
/// Person mit fünf Gesichtern sähe jedes passender aus, als es ist.
/// Dieselbe Rechnung wie beim Lösen einer Zuordnung, wo der Wert über die
/// Ablehnung entscheidet.
///
/// Ein Gesicht ohne Vergleich (das einzige bestätigte, oder eine Person
/// ganz ohne bestätigte) steht am Ende mit `null`: Ihm lässt sich nichts
/// nachsagen.
List<Passung> passungZurPerson(Iterable<PassungsGesicht> gesichter) {
  final liste = gesichter.toList(growable: false);
  if (liste.isEmpty) return const [];
  final dim = liste.first.vektor.length;

  // Die Summe der normierten bestätigten Vektoren zeigt in dieselbe
  // Richtung wie meanNormalizedEmbedding – fürs Messen eines Winkels
  // genügt die Richtung. Ein Gesicht herauszunehmen heisst dann nur noch,
  // seinen Vektor abzuziehen.
  final summe = Float64List(dim);
  final normiert = <String, Float64List?>{};
  var bestaetigte = 0;
  for (final g in liste) {
    final v = _normiert(g.vektor);
    normiert[g.id] = v;
    if (!g.bestaetigt || v == null) continue;
    bestaetigte++;
    for (var i = 0; i < dim; i++) {
      summe[i] += v[i];
    }
  }
  var summeQuadrat = 0.0;
  for (var i = 0; i < dim; i++) {
    summeQuadrat += summe[i] * summe[i];
  }

  final ergebnis = <Passung>[
    for (final g in liste)
      (
        id: g.id,
        wert: switch (normiert[g.id]) {
          final v? when g.bestaetigt && bestaetigte > 1 => _ohneSich(
            v,
            summe,
            summeQuadrat,
          ),
          final v? when !g.bestaetigt && bestaetigte > 0 => _zurSumme(
            v,
            summe,
            summeQuadrat,
          ),
          _ => null,
        },
      ),
  ];
  ergebnis.sort((a, b) {
    final wa = a.wert, wb = b.wert;
    if (wa == null) return wb == null ? 0 : 1;
    if (wb == null) return -1;
    return wa.compareTo(wb);
  });
  return ergebnis;
}

/// Kosinus von [v] zu `summe − v`, ohne den Vektor zu bauen:
/// |s − v|² = |s|² − 2·s·v + |v|², und |v| ist 1.
double? _ohneSich(Float64List v, Float64List summe, double summeQuadrat) {
  final sv = _skalar(v, summe);
  final rest = summeQuadrat - 2 * sv + 1;
  // Alle übrigen heben sich auf – keine Richtung, kein Vergleich.
  if (rest <= 1e-12) return null;
  return (sv - 1) / math.sqrt(rest);
}

/// Kosinus von [v] zum ganzen Kern – für ein Gesicht, das nicht in ihm
/// steckt.
double? _zurSumme(Float64List v, Float64List summe, double summeQuadrat) {
  if (summeQuadrat <= 1e-12) return null;
  return _skalar(v, summe) / math.sqrt(summeQuadrat);
}

double _skalar(Float64List a, Float64List b) {
  var s = 0.0;
  for (var i = 0; i < a.length; i++) {
    s += a[i] * b[i];
  }
  return s;
}

Float64List? _normiert(Float32List v) {
  var q = 0.0;
  for (final x in v) {
    q += x * x;
  }
  if (q == 0) return null;
  final n = math.sqrt(q);
  return Float64List.fromList([for (final x in v) x / n]);
}
