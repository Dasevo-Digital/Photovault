/// Eigene Orte mit Radius – „Zuhause“, „Kita“ – und Privatzonen (#542).
///
/// **Die eine Stelle, die entscheidet.** Ob ein Foto in einem eigenen Ort
/// liegt, fragen Suche, Infoblatt, Export, Teilen am Rechner und der Server
/// (Freigabe-Links, geteilte Alben, Partner). Alle rechnen hier – mit
/// derselben Entfernung auf der Kugel wie die Ortsbestimmung
/// ([ReverseGeocoder.haversineKm]). Eine zweite Rechnung, etwa eine
/// genäherte in SQL, gäbe am Rand des Kreises für dasselbe Foto zwei
/// Antworten: in der Suche „Zuhause“, beim Teilen nicht privat.
///
/// SQL grenzt deshalb nur grob ein ([Ortsumriss], ein Rechteck um den
/// Kreis); was drin liegt, entscheidet [liegtImOrt].
library;

import 'dart:math' as math;

import '../db/database.dart' show EigenerOrtData;
import 'reverse_geocoder.dart';

/// Der kleinste und der grösste Radius, den die Oberfläche anbietet, in
/// Metern. Unter 25 m streut schon das GPS eines Telefons; über 50 km ist
/// es kein Ort mehr, sondern eine Gegend – dafür gibt es Land, Region und
/// Stadt.
const double eigenerOrtRadiusMin = 25;
const double eigenerOrtRadiusMax = 50000;

/// Der Radius, mit dem ein neuer Ort beginnt: ein Grundstück samt Strasse.
const double eigenerOrtRadiusVorgabe = 150;

/// Ob ([breite], [laenge]) in [ort] liegt – auf dem Rand gilt als drin.
/// Ohne Koordinate nie.
bool liegtImOrt(EigenerOrtData ort, double? breite, double? laenge) {
  if (breite == null || laenge == null) return false;
  return ReverseGeocoder.haversineKm(breite, laenge, ort.breite, ort.laenge) *
          1000 <=
      ort.radiusM;
}

/// Die Orte aus [orte], in denen ([breite], [laenge]) liegt – der kleinste
/// zuerst: „Kita“ im Kreis „Wohnviertel“ ist die genauere Antwort.
List<EigenerOrtData> orteBei(
  Iterable<EigenerOrtData> orte,
  double? breite,
  double? laenge,
) => [
  for (final o in orte)
    if (liegtImOrt(o, breite, laenge)) o,
]..sort((a, b) => a.radiusM.compareTo(b.radiusM));

/// Ein Rechteck, das den Kreis von [ort] sicher enthält – für die grobe
/// Vorauswahl in SQL. Etwas grösser als nötig (ein Tausendstel), damit
/// Rundung nie ein Foto am Rand verliert; entschieden wird danach mit
/// [liegtImOrt].
typedef Ortsumriss = ({
  double breiteMin,
  double breiteMax,
  double laengeMin,
  double laengeMax,
});

Ortsumriss ortsumriss(EigenerOrtData ort) {
  // Ein Breitengrad misst überall rund 111,2 km.
  final dB = ort.radiusM / 111195 * 1.001;
  final cos = math.cos(ort.breite * math.pi / 180).abs();
  // Nahe am Pol wird ein Längengrad beliebig schmal – dann eben alle.
  final dL = cos < 1e-6 ? 360.0 : dB / cos;
  return (
    breiteMin: ort.breite - dB,
    breiteMax: ort.breite + dB,
    laengeMin: ort.laenge - dL,
    laengeMax: ort.laenge + dL,
  );
}

/// Die Orte, die als Privatzone gelten – einmal geladen, dann für viele
/// Fotos gefragt (eine Liste mit zweitausend Zeilen fragt nicht
/// zweitausendmal die Datenbank).
class Privatzonen {
  Privatzonen(Iterable<EigenerOrtData> orte)
    : zonen = [
        for (final o in orte)
          if (o.privatzone) o,
      ];

  /// Ohne Zonen – für Prüfstände und Bibliotheken, die keine haben.
  static final keine = Privatzonen(const []);

  final List<EigenerOrtData> zonen;

  bool get leer => zonen.isEmpty;

  /// Ob ([breite], [laenge]) in einer Privatzone liegt.
  bool enthaelt(double? breite, double? laenge) =>
      zonen.any((z) => liegtImOrt(z, breite, laenge));

  /// Ob ein Ort mitgehen darf, den der Aufrufer sonst mitgeben würde
  /// ([mitOrt]): nur, wenn das Foto in keiner Privatzone liegt.
  bool ortErlaubt(bool mitOrt, double? breite, double? laenge) =>
      mitOrt && !enthaelt(breite, laenge);
}

/// Der Wohnort für die Reiseerkennung, wenn ein eigener Ort als „Zuhause“
/// gesetzt ist – sonst `null`, und die Erkennung schliesst ihn wie bisher
/// aus den Aufnahmen (`zuhause` in reisen.dart).
({double breite, double laenge})? festesZuhause(Iterable<EigenerOrtData> orte) {
  for (final o in orte) {
    if (o.zuhause) return (breite: o.breite, laenge: o.laenge);
  }
  return null;
}
