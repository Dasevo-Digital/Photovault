/// GPX einlesen – und Aufnahmen nachträglich verorten.
///
/// Der eigentliche Gewinn liegt nicht bei den Wanderungen, sondern hier:
/// Eine GPX-Spur trägt Zeitstempel. Damit lassen sich Fotos aus Kameras
/// **ohne** GPS nachträglich verorten, indem man Aufnahmezeit gegen Spur
/// legt. An der echten Bibliothek gemessen tragen nur 1092 von 7988
/// Aufnahmen eine Koordinate – 86 % sind für Karte, Globus und
/// Reiseerkennung unsichtbar.
///
/// Reine Funktionen, ohne Datenbank und ohne Dateizugriff: Ob ein Foto
/// an der richtigen Stelle landet, ist eine Rechnung und keine
/// Ansichtssache.
library;

import 'dart:io';

import 'package:kern/db/database.dart' show SpurpunkteData;
import 'package:kern/services/spurkennzahlen.dart';
import 'package:xml/xml.dart';

import '../l10n/app_localizations.dart';

export 'package:kern/services/profilpunkte.dart';
export 'package:kern/services/spurkennzahlen.dart';

/// Ein Punkt einer aufgezeichneten Spur – mit Zeit, wie ihn das
/// Verorten braucht.
typedef Spurpunkt = ({
  DateTime zeit,
  double breite,
  double laenge,

  /// Meter über dem Meer, falls die Datei sie führt. Nicht jede tut das,
  /// und eine erfundene Null wäre schlimmer als nichts: Sie sähe aus wie
  /// eine Messung.
  double? hoehe,
});

/// Warum eine Datei unbrauchbar war.
enum GpxAbbruch {
  /// Kein `<gpx>`-Wurzelelement – das ist keine GPX-Datei.
  keinGpx,

  /// Punkte ja, aber keiner mit Zeitstempel. Ohne Zeit lässt sich nichts
  /// zuordnen; die Spur wäre nur eine Linie.
  ohneZeit,

  /// Gar keine Punkte.
  leer,

  /// Die Datei liess sich nicht als Text lesen – kein UTF-8 (etwa ein
  /// Bild mit der Endung .gpx) oder kein Zugriff.
  unlesbar,
}

/// Liest eine GPX-Datei als Text.
///
/// Ein Lesefehler ist hier ein [GpxFehler] wie jeder andere: Vorher fingen
/// die Aufrufer nur [GpxFehler]; eine Datei, die kein UTF-8 ist, warf eine
/// FileSystemException, Kreisel und gesperrter Knopf blieben stehen, an
/// anderer Stelle stand der rohe Fehlertext in der Meldung.
Future<String> liesGpxDatei(String pfad) async {
  try {
    return await File(pfad).readAsString();
  } on FileSystemException {
    throw const GpxFehler(GpxAbbruch.unlesbar);
  }
}

/// Der Satz zu einem [GpxFehler] – für alle, die eine GPX-Datei lesen.
String gpxFehlertext(AppTexte t, GpxFehler f) => switch (f.grund) {
  GpxAbbruch.keinGpx => t.gpxFehlerKeinGpx,
  GpxAbbruch.ohneZeit => t.gpxFehlerOhneZeit,
  GpxAbbruch.leer => t.gpxFehlerLeer,
  GpxAbbruch.unlesbar => t.gpxFehlerUnlesbar,
};

class GpxFehler implements Exception {
  final GpxAbbruch grund;
  const GpxFehler(this.grund);

  @override
  String toString() => 'GpxFehler($grund)';
}

/// Die Punkte, die für eine Zuordnung taugen.
///
/// Gelesen werden `trkpt` (Spur), `rtept` (geplante Route) und `wpt`
/// (einzelne Marken) – alle drei tragen dieselben Angaben, und welches
/// Programm welches schreibt, ist nicht vorherzusehen.
///
/// **Punkte ohne `<time>` fallen weg.** Sie sind für die Linie brauchbar,
/// für das Zuordnen nicht, und eine Liste, in der die Hälfte keine Zeit
/// hat, brächte jede Suche durcheinander.
List<Spurpunkt> liesGpx(String inhalt) {
  final alle = liesGpxPunkte(inhalt);
  final spur = <Spurpunkt>[
    for (final p in alle)
      if (p.zeit case final z?)
        (zeit: z, breite: p.breite, laenge: p.laenge, hoehe: p.hoehe),
  ];
  if (spur.isEmpty) throw const GpxFehler(GpxAbbruch.ohneZeit);
  spur.sort((a, b) => a.zeit.compareTo(b.zeit));
  return spur;
}

/// Alle Punkte der Datei, in der Reihenfolge, in der sie dastehen.
///
/// Die Reihenfolge der Datei und **nicht** nach Zeit sortiert: Für eine
/// Linie ist die aufgezeichnete Folge die Aussage. Punkte ohne Zeit
/// bleiben drin – sie sind es, die eine geplante Route ausmachen.
List<Rohpunkt> liesGpxPunkte(String inhalt) {
  final XmlDocument urkunde;
  try {
    urkunde = XmlDocument.parse(inhalt);
  } on XmlException {
    throw const GpxFehler(GpxAbbruch.keinGpx);
  }
  final wurzel = urkunde.rootElement;
  if (wurzel.localName.toLowerCase() != 'gpx') {
    throw const GpxFehler(GpxAbbruch.keinGpx);
  }

  final punkte = <Rohpunkt>[];
  for (final art in ['trkpt', 'rtept', 'wpt']) {
    for (final e in wurzel.findAllElements(art)) {
      final breite = double.tryParse(e.getAttribute('lat') ?? '');
      final laenge = double.tryParse(e.getAttribute('lon') ?? '');
      if (breite == null || laenge == null) continue;
      final zeitText = e.getElement('time')?.innerText.trim();
      final zeit = (zeitText == null || zeitText.isEmpty)
          ? null
          : DateTime.tryParse(zeitText)?.toUtc();
      // `<ele>` ist der Grund für diese Stufe. Bis hierher wurde es
      // gelesen und weggeworfen – ohne Höhe gibt es kein Profil.
      final hoeheText = e.getElement('ele')?.innerText.trim();
      final hoehe = (hoeheText == null || hoeheText.isEmpty)
          ? null
          : double.tryParse(hoeheText);
      punkte.add((zeit: zeit, breite: breite, laenge: laenge, hoehe: hoehe));
    }
  }

  if (punkte.isEmpty) throw const GpxFehler(GpxAbbruch.leer);
  return punkte;
}

/// Wie weit zwei aufeinanderfolgende Punkte auseinanderliegen dürfen,
/// damit dazwischen noch gerechnet wird.
///
/// Eine halbe Stunde. Bei einer längeren Lücke stand das Gerät entweder
/// still oder hatte keinen Empfang – dazwischen zu rechnen hiesse, eine
/// Bewegung zu erfinden, die niemand aufgezeichnet hat.
const Duration gpxHoechsteLuecke = Duration(minutes: 30);

/// Wie weit vor dem ersten und nach dem letzten Punkt noch zugeordnet
/// wird.
///
/// Fünf Minuten: Das Foto vom Start, bevor die Uhr des Empfängers lief.
const Duration gpxRandtoleranz = Duration(minutes: 5);

/// Wo jemand zur Zeit [zeit] war – `null`, wenn die Spur es nicht hergibt.
///
/// Zwischen zwei Punkten wird linear gerechnet. Das ist eine Annahme,
/// aber die einzige, die eine Aufzeichnung überhaupt zulässt – und über
/// eine halbe Stunde hinaus wird sie nicht gemacht.
({double breite, double laenge})? ortZurZeit(
  List<Spurpunkt> spur,
  DateTime zeit, {
  Duration hoechsteLuecke = gpxHoechsteLuecke,
  Duration randtoleranz = gpxRandtoleranz,
}) {
  if (spur.isEmpty) return null;
  final z = zeit.toUtc();

  if (z.isBefore(spur.first.zeit)) {
    return spur.first.zeit.difference(z) <= randtoleranz
        ? (breite: spur.first.breite, laenge: spur.first.laenge)
        : null;
  }
  if (z.isAfter(spur.last.zeit)) {
    return z.difference(spur.last.zeit) <= randtoleranz
        ? (breite: spur.last.breite, laenge: spur.last.laenge)
        : null;
  }

  // Binäre Suche nach dem letzten Punkt, der nicht nach [z] liegt.
  var links = 0;
  var rechts = spur.length - 1;
  while (links < rechts) {
    final mitte = (links + rechts + 1) ~/ 2;
    if (spur[mitte].zeit.isAfter(z)) {
      rechts = mitte - 1;
    } else {
      links = mitte;
    }
  }
  final vor = spur[links];
  if (vor.zeit == z || links == spur.length - 1) {
    return (breite: vor.breite, laenge: vor.laenge);
  }
  final nach = spur[links + 1];
  final luecke = nach.zeit.difference(vor.zeit);
  if (luecke > hoechsteLuecke) return null;
  if (luecke.inMilliseconds == 0) {
    return (breite: vor.breite, laenge: vor.laenge);
  }
  final anteil = z.difference(vor.zeit).inMilliseconds / luecke.inMilliseconds;
  return (
    breite: vor.breite + (nach.breite - vor.breite) * anteil,
    laenge: vor.laenge + (nach.laenge - vor.laenge) * anteil,
  );
}

/// Die Schritte, in denen nach dem Zeitversatz gesucht wird.
///
/// Halbe Stunden von −14 bis +14: Alle Zeitzonen der Welt sind ganze oder
/// halbe Stunden von UTC entfernt (die drei Viertelstunden-Zonen –
/// Nepal, Chatham – fallen durch und lassen sich von Hand einstellen).
List<Duration> gpxVersatzkandidaten() => [
  for (var m = -14 * 60; m <= 14 * 60; m += 30) Duration(minutes: m),
];

/// Sucht den Zeitversatz, bei dem die meisten Aufnahmen auf die Spur
/// passen.
///
/// **Der Grund, warum es diese Funktion gibt:** EXIF schreibt die
/// Aufnahmezeit ohne Zeitzone, GPX schreibt UTC. Zwischen beiden liegt
/// ein Versatz, den niemand kennt – und er ist nicht einmal immer die
/// Zeitzone: Eine Kamera, deren Uhr seit zwei Jahren falsch geht,
/// verschiebt alles um denselben Betrag. Statt den Nutzer raten zu
/// lassen, wird ausprobiert und gezählt.
///
/// Bei Gleichstand gewinnt der kleinere Versatz – wenn zwei Erklärungen
/// gleich viele Fotos treffen, ist die harmlosere die wahrscheinlichere.
Duration besterVersatz(
  List<Spurpunkt> spur,
  Iterable<DateTime> zeiten, {
  List<Duration>? kandidaten,
  Duration hoechsteLuecke = gpxHoechsteLuecke,
  Duration randtoleranz = gpxRandtoleranz,
}) {
  final liste = zeiten.toList();
  var bester = Duration.zero;
  var meiste = -1;
  for (final versatz in kandidaten ?? gpxVersatzkandidaten()) {
    var treffer = 0;
    for (final z in liste) {
      if (ortZurZeit(
            spur,
            z.add(versatz),
            hoechsteLuecke: hoechsteLuecke,
            randtoleranz: randtoleranz,
          ) !=
          null) {
        treffer++;
      }
    }
    if (treffer > meiste ||
        (treffer == meiste && versatz.abs() < bester.abs())) {
      meiste = treffer;
      bester = versatz;
    }
  }
  return bester;
}

/// Die Punkte einer gespeicherten Spur, wie das Verorten sie braucht:
/// nur die mit Zeit, nach der Zeit geordnet. Die Datenbank liefert die
/// Zeiten in Ortszeit zurück; gerechnet wird in UTC wie bei einer Datei.
List<Spurpunkt> spurAusPunkten(Iterable<SpurpunkteData> punkte) {
  final spur = [
    for (final p in punkte)
      if (p.zeit case final zeit?)
        (
          zeit: zeit.toUtc(),
          breite: p.breite,
          laenge: p.laenge,
          hoehe: p.hoehe,
        ),
  ]..sort((a, b) => a.zeit.compareTo(b.zeit));
  return spur;
}

/// Eine geplante Zuordnung – Aufnahme zu Koordinate.
typedef Verortung = ({String assetId, double breite, double laenge});

/// Ordnet allen [aufnahmen] eine Koordinate zu, soweit die Spur es
/// hergibt.
List<Verortung> verorteAusSpur(
  List<Spurpunkt> spur,
  Iterable<({String id, DateTime zeit})> aufnahmen, {
  Duration versatz = Duration.zero,
  Duration hoechsteLuecke = gpxHoechsteLuecke,
  Duration randtoleranz = gpxRandtoleranz,
}) => [
  for (final a in aufnahmen)
    if (ortZurZeit(
          spur,
          a.zeit.add(versatz),
          hoechsteLuecke: hoechsteLuecke,
          randtoleranz: randtoleranz,
        )
        case final ort?)
      (assetId: a.id, breite: ort.breite, laenge: ort.laenge),
];
