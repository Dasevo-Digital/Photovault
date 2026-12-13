/// Länge und Höhenbilanz einer Spur – für GPX-Dateien am Rechner wie für
/// die Strecke, die das Handy aufzeichnet (#611). Hier im Kern, damit
/// beide dieselben Zahlen rechnen.
library;

import 'reverse_geocoder.dart';

/// Ein Punkt, wie er in der Datei steht – **ohne** die Bedingung, eine
/// Zeit zu tragen.
///
/// Für die Linie und für das Höhenprofil taugt auch ein Punkt ohne Zeit;
/// nur zum Zuordnen von Fotos taugt er nicht. Zwei Typen und nicht einer
/// mit einem Merker, weil das Zuordnen von Fotos und alles darunter sich sonst
/// jedes Mal fragen müssten, ob die Zeit diesmal da ist.
typedef Rohpunkt = ({
  DateTime? zeit,
  double breite,
  double laenge,
  double? hoehe,
});

/// Die Länge einer Spur in Kilometern – Summe der Luftlinien.
///
/// Ohne Glättung, anders als bei den Aktivitäten: Eine Aufzeichnung ist
/// bereits eine Folge gemessener Punkte und keine Sammlung von Fotos,
/// die zufällig nebeneinanderliegen. Wer sie glättete, verkürzte jede
/// Serpentine.
double spurlaengeKm(List<({double breite, double laenge})> punkte) {
  var summe = 0.0;
  for (var i = 1; i < punkte.length; i++) {
    summe += ReverseGeocoder.haversineKm(
      punkte[i - 1].breite,
      punkte[i - 1].laenge,
      punkte[i].breite,
      punkte[i].laenge,
    );
  }
  return summe;
}

/// Ab welchem Unterschied ein Höhenwechsel als Höhenwechsel zählt.
///
/// **Die angreifbarste Zahl dieser Stufe, deshalb steht sie hier und
/// nicht versteckt im Code.** Fünf Meter. Die Höhe aus GPS ist um ein
/// Vielfaches ungenauer als die Position – ein stehendes Gerät wandert
/// über Minuten um mehrere Meter auf und ab. Ohne Schwelle summiert eine
/// flache Runde um den See hundert Höhenmeter, die es nie gab; mit einer
/// zu grossen fällt jede Treppe weg.
const double hoehenSchwelle = 5;

/// Über so viele Punkte wird die Höhe gemittelt, bevor gezählt wird.
///
/// **Die Schwelle allein reicht nicht.** Sie wirkt gegen den Abstand
/// zweier Messungen, und der ist beim Rauschen doppelt so gross wie
/// dessen Ausschlag: Ein Gerät, das um ±3 m schwankt, springt zwischen
/// zwei Punkten um 6 m – über der Schwelle von 5, also gezählt. Erst das
/// Mitteln nimmt dem Rauschen die Spitzen; die Schwelle fängt danach,
/// was übrig ist. Beides zusammen, nicht eins von beidem.
const int hoehenGlaettung = 5;

/// Mittelt eine Höhenreihe über ein **symmetrisch schrumpfendes**
/// Fenster.
///
/// Symmetrisch, damit die Enden stehen bleiben: Ein einseitiges Fenster
/// zöge den ersten Punkt in Richtung des zweiten und den letzten in
/// Richtung des vorletzten – ein Anstieg verlöre an beiden Enden Meter,
/// die er hatte. Auf einer gleichmässigen Steigung ändert dieses Mitteln
/// gar nichts, und genau das soll es.
List<double> geglaetteteHoehen(
  List<double> hoehen, {
  int fenster = hoehenGlaettung,
}) {
  if (fenster <= 1 || hoehen.length < 3) return hoehen;
  final halb = fenster ~/ 2;
  return [
    for (var i = 0; i < hoehen.length; i++)
      () {
        final h = [
          halb,
          i,
          hoehen.length - 1 - i,
        ].reduce((a, b) => a < b ? a : b);
        if (h == 0) return hoehen[i];
        var summe = 0.0;
        for (var k = i - h; k <= i + h; k++) {
          summe += hoehen[k];
        }
        return summe / (2 * h + 1);
      }(),
  ];
}

/// Auf- und Abstieg in Metern.
///
/// Zwei Stufen: erst [geglaetteteHoehen], dann eine Hysterese. Gemerkt
/// wird eine Bezugshöhe; erst wenn die aktuelle sie um mehr als
/// [schwelle] über- oder unterschreitet, wird der Unterschied gezählt
/// und die Bezugshöhe nachgezogen. Punkt für Punkt gezählt wäre jedes
/// Rauschen ein Anstieg.
///
/// Punkte ohne Höhe werden übersprungen, nicht durch Null ersetzt: Eine
/// fehlende Höhe als Null zu lesen ergäbe einen Absturz auf Meereshöhe
/// und einen Wiederaufstieg.
({double aufstieg, double abstieg}) hoehenbilanz(
  Iterable<double?> hoehen, {
  double schwelle = hoehenSchwelle,
  int glaettung = hoehenGlaettung,
}) {
  final vorhanden = [for (final h in hoehen) ?h];
  final reihe = geglaetteteHoehen(vorhanden, fenster: glaettung);
  if (reihe.isEmpty) return (aufstieg: 0, abstieg: 0);

  var bezug = reihe.first;
  var auf = 0.0;
  var ab = 0.0;
  for (final h in reihe.skip(1)) {
    final d = h - bezug;
    if (d > schwelle) {
      auf += d;
      bezug = h;
    } else if (d < -schwelle) {
      ab += -d;
      bezug = h;
    }
  }
  return (aufstieg: auf, abstieg: ab);
}

/// Was über eine Spur im Ganzen gesagt werden kann.
typedef Spurkennzahlen = ({
  DateTime? von,
  DateTime? bis,
  int punktzahl,
  double laengeKm,

  /// `null`, wenn **kein** Punkt eine Höhe trug. Null Meter Aufstieg und
  /// „keine Höhenangabe" sind zweierlei – das eine ist eine flache
  /// Runde, das andere ein Gerät ohne Barometer.
  double? aufstieg,
  double? abstieg,
});

/// Rechnet die Kennzahlen einer Spur – einmal beim Einlesen, nicht bei
/// jeder Anzeige.
Spurkennzahlen spurkennzahlen(List<Rohpunkt> punkte) {
  final zeiten = [for (final p in punkte) ?p.zeit]..sort();
  final mitHoehe = punkte.any((p) => p.hoehe != null);
  final bilanz = mitHoehe
      ? hoehenbilanz([for (final p in punkte) p.hoehe])
      : null;
  return (
    von: zeiten.isEmpty ? null : zeiten.first,
    bis: zeiten.isEmpty ? null : zeiten.last,
    punktzahl: punkte.length,
    laengeKm: spurlaengeKm([
      for (final p in punkte) (breite: p.breite, laenge: p.laenge),
    ]),
    aufstieg: bilanz?.aufstieg,
    abstieg: bilanz?.abstieg,
  );
}
