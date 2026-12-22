import 'dart:math' as math;

import '../db/rasterzeile.dart';

/// Fasst Aufnahmen mit Ort zu Punkten zusammen, die bei [zoom] nicht
/// übereinanderlägen: Die Welt wird in Zellen von [kante] Bildpunkten
/// geteilt (Web-Mercator), alles in einer Zelle ist ein Punkt. Dieselbe
/// Rechnung auf dem Telefon und für den Browser auf dem Server – damit
/// zwei Karten dieselben Punkte zeigen.
List<List<Rasterzeile>> kartengruppen(
  List<Rasterzeile> orte,
  double zoom, {
  double kante = 64,
}) => kartengruppenVon(
  orte,
  zoom,
  breite: (z) => z.latitude!,
  laenge: (z) => z.longitude!,
  kante: kante,
);

/// Wie [kartengruppen], für Einträge beliebiger Art: Der Server braucht für
/// die Punkte keine ganzen Zeilen.
List<List<T>> kartengruppenVon<T>(
  Iterable<T> orte,
  double zoom, {
  required double Function(T) breite,
  required double Function(T) laenge,
  double kante = 64,
}) {
  final zelle = _zellenrechner(zoom, kante);
  final zellen = <(int, int), List<T>>{};
  for (final z in orte) {
    zellen.putIfAbsent(zelle(breite(z), laenge(z)), () => []).add(z);
  }
  return zellen.values.toList();
}

/// Die Zelle von [kartengruppenVon], in die ein Ort bei [zoom] fällt.
(int, int) kartenzelle(
  double breite,
  double laenge,
  double zoom, {
  double kante = 64,
}) => _zellenrechner(zoom, kante)(breite, laenge);

(int, int) Function(double breite, double laenge) _zellenrechner(
  double zoom,
  double kante,
) {
  final welt = 256 * math.pow(2, zoom);
  return (breite, laenge) {
    final x = (laenge + 180) / 360 * welt;
    final s = math.sin(breite * math.pi / 180).clamp(-0.9999, 0.9999);
    final y = (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * welt;
    return (x ~/ kante, y ~/ kante);
  };
}

/// Ein Ausschnitt der Karte für den Browser (#644), auf ganze Zellen von
/// [kartengruppenVon] erweitert.
///
/// **Warum.** Bis 3.87 gruppierte der Server bei jedem Zoomschritt alle
/// verorteten Aufnahmen der Welt, und der Browser legte für jede Gruppe
/// einen Marker an, auch weit ausserhalb des Bildes. Ab mittlerem Zoom
/// schickt der Browser jetzt seinen Ausschnitt mit Rand.
///
/// **Ganze Zellen.** Eine Zelle, die der Ausschnitt nur anschneidet, ergäbe
/// am Rand eine Gruppe mit zu kleiner Zahl an falscher Stelle – und wer
/// innerhalb des Geladenen verschiebt, sähe sie. Deshalb reicht der
/// Ausschnitt bis an die Ränder jeder Zelle, die er berührt.
///
/// [west] und [ost] dürfen über ±180 hinausgehen: Leaflet zählt jenseits
/// der Datumsgrenze weiter (170 bis 190). [laengen] bringt das für die
/// Abfrage auf -180 bis 180, notfalls in zwei Stücken.
class Kartenausschnitt {
  Kartenausschnitt._(this.sued, this.west, this.nord, this.ost);

  /// Der Ausschnitt [sued] bis [nord], [west] bis [ost] (Grad) bei [zoom].
  /// Liegt [ost] westlich von [west], reicht er über die Datumsgrenze.
  factory Kartenausschnitt.um(
    double zoom, {
    required double sued,
    required double west,
    required double nord,
    required double ost,
    double kante = 64,
  }) {
    final r = _Zellraster(zoom, kante);
    // Liegt [ost] westlich von [west], kreuzt der Ausschnitt die
    // Datumsgrenze (170 bis -170).
    final zx0 = (r.x(west) / kante).floor();
    final zx1 = (r.x(ost < west ? ost + 360 : ost) / kante).floor();
    final zy0 = (r.y(math.max(sued, nord)) / kante).floor();
    final zy1 = (r.y(math.min(sued, nord)) / kante).floor();
    return Kartenausschnitt._(
      r.suedrand(zy1),
      r.laengeBei(zx0),
      r.nordrand(zy0),
      r.laengeBei(zx1 + 1),
    );
  }

  /// Genau die Zelle [zx], [zy] (siehe [kartenzelle]) bei [zoom].
  factory Kartenausschnitt.zelle(
    double zoom,
    int zx,
    int zy, {
    double kante = 64,
  }) {
    final r = _Zellraster(zoom, kante);
    return Kartenausschnitt._(
      r.suedrand(zy),
      r.laengeBei(zx),
      r.nordrand(zy),
      r.laengeBei(zx + 1),
    );
  }

  final double sued;
  final double west;
  final double nord;
  final double ost;

  /// Die Längenbereiche (von, bis) in -180 bis 180 – zwei, wenn der
  /// Ausschnitt die Datumsgrenze kreuzt; `null`, wenn er rundum reicht.
  List<(double, double)>? get laengen {
    if (ost - west >= 360) return null;
    final verschiebung = ((west + 180) / 360).floor() * 360.0;
    final w = west - verschiebung;
    final o = ost - verschiebung;
    if (o <= 180) return [(w, o)];
    return [(w, 180), (-180, o - 360)];
  }

  Map<String, double> toJson() => {
    'sued': sued,
    'west': west,
    'nord': nord,
    'ost': ost,
  };
}

/// Die Rechnung von [_zellenrechner] in beide Richtungen, für
/// [Kartenausschnitt].
class _Zellraster {
  _Zellraster(double zoom, this.kante)
    : welt = 256 * math.pow(2, zoom).toDouble();

  final double kante;
  final double welt;

  /// Mercator reicht bis hierhin; Leaflet zeigt nicht mehr.
  static const _grenze = 85.0511287798;

  double x(double laenge) => (laenge + 180) / 360 * welt;

  double y(double breite) {
    final s = math.sin(breite.clamp(-_grenze, _grenze) * math.pi / 180);
    return (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * welt;
  }

  double laengeBei(int zx) => zx * kante / welt * 360 - 180;

  double _breiteBei(int zy) {
    final t = math.pi * (1 - 2 * zy * kante / welt);
    return math.atan((math.exp(t) - math.exp(-t)) / 2) * 180 / math.pi;
  }

  /// Die oberste und unterste Zeile nehmen alles bis zum Pol mit: Dorthin
  /// legt [_zellenrechner] auch, was jenseits der Mercator-Grenze liegt.
  double nordrand(int zy) => zy <= 0 ? 90 : _breiteBei(zy);

  double suedrand(int zy) =>
      (zy + 1) * kante >= welt ? -90 : _breiteBei(zy + 1);
}

/// Der Schwerpunkt einer Gruppe.
({double breite, double laenge}) gruppenmitte(List<Rasterzeile> g) => (
  breite: g.map((z) => z.latitude!).reduce((a, b) => a + b) / g.length,
  laenge: g.map((z) => z.longitude!).reduce((a, b) => a + b) / g.length,
);
