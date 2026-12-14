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

import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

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

/// Eine Spur fürs Verorten, Spalte für Spalte: Zeit, Breite, Länge.
///
/// **Warum nicht einfach eine Liste von [Spurpunkt] (#617):** Eine
/// Records.json aus Google Takeout hat Millionen Punkte. Als Record mit
/// [DateTime] kostet jeder mehrere Objekte und um die hundert Bytes, hier
/// sind es 24 Bytes in drei Zahlenreihen. Typisierte Listen kommen ausserdem
/// ohne Umbau aus einem Isolat zurück, und die Suche nach dem Zeitversatz –
/// 57 Versätze, je Foto eine Binärsuche – rechnet auf ganzen Zahlen statt
/// auf Zeitobjekten.
///
/// Nach aussen bleibt sie eine unveränderliche Liste von [Spurpunkt]: Wer
/// `spur.first.zeit` liest, merkt keinen Unterschied. Nur die Höhe führt
/// sie nicht – fürs Verorten zählt sie nicht.
class Zeitspur extends ListBase<Spurpunkt> {
  /// Drei gleich lange Spalten, nach [zeiten] aufsteigend geordnet.
  Zeitspur(this.zeiten, this.breiten, this.laengen)
    : assert(
        breiten.length == zeiten.length && laengen.length == zeiten.length,
      );

  /// Die Punkte von [spur] – die schon **nach der Zeit geordnet** sein
  /// muss, wie [liesGpx], [spurAusPunkten] und die Zeitachse sie liefern.
  ///
  /// Neu geordnet wird hier absichtlich nicht: Bei gleichen Zeiten könnte
  /// das die Reihenfolge ändern und damit den Ort, der zu genau dieser Zeit
  /// gilt. Eine [Zeitspur] kommt unverändert zurück.
  factory Zeitspur.aus(List<Spurpunkt> spur) {
    if (spur is Zeitspur) return spur;
    final n = spur.length;
    final zeiten = Int64List(n);
    final breiten = Float64List(n);
    final laengen = Float64List(n);
    for (var i = 0; i < n; i++) {
      final p = spur[i];
      zeiten[i] = p.zeit.microsecondsSinceEpoch;
      breiten[i] = p.breite;
      laengen[i] = p.laenge;
    }
    return Zeitspur(zeiten, breiten, laengen);
  }

  /// Mikrosekunden seit 1970 (UTC), aufsteigend.
  final Int64List zeiten;
  final Float64List breiten;
  final Float64List laengen;

  @override
  int get length => zeiten.length;

  @override
  set length(int neu) => throw UnsupportedError('pv_zeitspur_unveraenderlich');

  @override
  Spurpunkt operator [](int i) => (
    zeit: DateTime.fromMicrosecondsSinceEpoch(zeiten[i], isUtc: true),
    breite: breiten[i],
    laenge: laengen[i],
    hoehe: null,
  );

  @override
  void operator []=(int i, Spurpunkt wert) =>
      throw UnsupportedError('pv_zeitspur_unveraenderlich');

  /// [ortZurZeit] in Mikrosekunden – der Kern, ohne ein einziges
  /// Zeitobjekt. [z], [hoechsteLuecke] und [randtoleranz] in Mikrosekunden.
  ///
  /// Rechnet Schritt für Schritt wie zuvor auf [DateTime] und [Duration]:
  /// derselbe Vergleich in Mikrosekunden, derselbe Anteil aus ganzen
  /// Millisekunden. Dieselbe Zeit ergibt denselben Ort.
  ({double breite, double laenge})? _ort(
    int z,
    int hoechsteLuecke,
    int randtoleranz,
  ) {
    final n = zeiten.length;
    if (n == 0) return null;
    final letzter = n - 1;

    if (z < zeiten[0]) {
      return zeiten[0] - z <= randtoleranz
          ? (breite: breiten[0], laenge: laengen[0])
          : null;
    }
    if (z > zeiten[letzter]) {
      return z - zeiten[letzter] <= randtoleranz
          ? (breite: breiten[letzter], laenge: laengen[letzter])
          : null;
    }

    // Binäre Suche nach dem letzten Punkt, der nicht nach [z] liegt.
    var links = 0;
    var rechts = letzter;
    while (links < rechts) {
      final mitte = (links + rechts + 1) ~/ 2;
      if (zeiten[mitte] > z) {
        rechts = mitte - 1;
      } else {
        links = mitte;
      }
    }
    final vor = zeiten[links];
    if (vor == z || links == letzter) {
      return (breite: breiten[links], laenge: laengen[links]);
    }
    final luecke = zeiten[links + 1] - vor;
    if (luecke > hoechsteLuecke) return null;
    // Ganze Millisekunden, wie `Duration.inMilliseconds`.
    final lueckeMs = luecke ~/ 1000;
    if (lueckeMs == 0) return (breite: breiten[links], laenge: laengen[links]);
    final anteil = ((z - vor) ~/ 1000) / lueckeMs;
    final b = breiten[links], l = laengen[links];
    return (
      breite: b + (breiten[links + 1] - b) * anteil,
      laenge: l + (laengen[links + 1] - l) * anteil,
    );
  }
}

/// Wo jemand zur Zeit [zeit] war – `null`, wenn die Spur es nicht hergibt.
///
/// Zwischen zwei Punkten wird linear gerechnet. Das ist eine Annahme,
/// aber die einzige, die eine Aufzeichnung überhaupt zulässt – und über
/// eine halbe Stunde hinaus wird sie nicht gemacht.
///
/// Für viele Abfragen eine [Zeitspur] übergeben: Eine gewöhnliche Liste
/// wird bei jedem Aufruf erst in Spalten umgeschrieben.
({double breite, double laenge})? ortZurZeit(
  List<Spurpunkt> spur,
  DateTime zeit, {
  Duration hoechsteLuecke = gpxHoechsteLuecke,
  Duration randtoleranz = gpxRandtoleranz,
}) => Zeitspur.aus(spur)._ort(
  zeit.microsecondsSinceEpoch,
  hoechsteLuecke.inMicroseconds,
  randtoleranz.inMicroseconds,
);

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
}) => _besterVersatz(
  Zeitspur.aus(spur),
  [for (final z in zeiten) z.microsecondsSinceEpoch],
  kandidaten ?? gpxVersatzkandidaten(),
  hoechsteLuecke.inMicroseconds,
  randtoleranz.inMicroseconds,
);

/// [besterVersatz] auf Mikrosekunden.
Duration _besterVersatz(
  Zeitspur spur,
  List<int> fotozeiten,
  List<Duration> kandidaten,
  int hoechsteLuecke,
  int randtoleranz,
) {
  var bester = Duration.zero;
  var meiste = -1;
  for (final versatz in kandidaten) {
    final v = versatz.inMicroseconds;
    var treffer = 0;
    for (final z in fotozeiten) {
      if (spur._ort(z + v, hoechsteLuecke, randtoleranz) != null) treffer++;
    }
    if (treffer > meiste ||
        (treffer == meiste && versatz.abs() < bester.abs())) {
      meiste = treffer;
      bester = versatz;
    }
  }
  return bester;
}

/// Wie weit vor dem Anfang und nach dem Ende einer Spur Aufnahmen in
/// Frage kommen.
///
/// Ein Tag Luft an beiden Enden deckt jeden Zeitversatz ab, den es geben
/// kann (±14 Stunden), ohne die ganze Bibliothek durchzurechnen.
const Duration gpxUmfeld = Duration(days: 1);

/// Was das Verorten zu einer Spur vorschlägt: die Spur selbst, welche
/// Aufnahmen in ihrem Umfeld liegen – als Stellen in der Liste, die
/// hineinging – und der Versatz, der die meisten davon trifft.
typedef Verortungsvorschlag = ({
  Zeitspur spur,
  Int32List kandidaten,
  Duration versatz,
});

/// Nimmt aus [fotozeiten] (Mikrosekunden seit 1970) die Aufnahmen im
/// [gpxUmfeld] der [spur] und sucht für sie den [besterVersatz].
///
/// Gedacht für ein Isolat (#617): Hinein gehen nur Zahlen und keine
/// Datenbankzeilen, heraus kommen nur Zahlen. 57 Versätze gegen jedes Foto
/// ohne Ort im Zeitraum, je mit einer Binärsuche über die Punkte – bei
/// einer Zeitachse über Jahre ist das zu viel für die Oberfläche.
Verortungsvorschlag schlageVerortungVor(Zeitspur spur, Int64List fotozeiten) {
  if (spur.isEmpty) {
    return (spur: spur, kandidaten: Int32List(0), versatz: Duration.zero);
  }
  final umfeld = gpxUmfeld.inMicroseconds;
  final von = spur.zeiten.first - umfeld;
  final bis = spur.zeiten.last + umfeld;
  final stellen = Int32List.fromList([
    for (var i = 0; i < fotozeiten.length; i++)
      if (fotozeiten[i] >= von && fotozeiten[i] <= bis) i,
  ]);
  final versatz = _besterVersatz(
    spur,
    [for (final i in stellen) fotozeiten[i]],
    gpxVersatzkandidaten(),
    gpxHoechsteLuecke.inMicroseconds,
    gpxRandtoleranz.inMicroseconds,
  );
  return (spur: spur, kandidaten: stellen, versatz: versatz);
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
}) {
  final spalten = Zeitspur.aus(spur);
  final v = versatz.inMicroseconds;
  final luecke = hoechsteLuecke.inMicroseconds;
  final rand = randtoleranz.inMicroseconds;
  return [
    for (final a in aufnahmen)
      if (spalten._ort(a.zeit.microsecondsSinceEpoch + v, luecke, rand)
          case final ort?)
        (assetId: a.id, breite: ort.breite, laenge: ort.laenge),
  ];
}
