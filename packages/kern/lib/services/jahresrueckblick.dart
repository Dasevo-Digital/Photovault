/// **Ein Jahr in Zahlen und Bildern.**
///
/// Google zeigt am Jahresende einen „Recap", Apple einen Jahresrückblick.
/// Die Bausteine liegen hier alle schon vor – Aufnahmen mit Datum, Ort,
/// Bewertung und Schärfe, erkannte Personen, bestätigte Reisen. Es fehlte
/// die Seite, die sie für ein Jahr zusammenstellt.
///
/// Rein und ohne Datenbankklassen: Welche Fotos die „besten" sind, ist
/// eine Regel, und die soll sich prüfen lassen.
library;

import 'dart:math' as math;

/// Eine Aufnahme, so weit sie hier gebraucht wird.
typedef Jahresaufnahme = ({
  String id,
  DateTime wann,
  bool video,
  bool favorit,
  int bewertung,
  double? schaerfe,
  String? land,
  String? ort,

  /// Das Datum ist aus dem Dateizeitstempel geraten. Solche Aufnahmen
  /// zählen mit, zeigen aber keinen Tag an und kommen nicht in die
  /// Auswahl – ein falsch datiertes Foto wäre im Rückblick auf das
  /// falsche Jahr eine Behauptung.
  bool datumGeraten,

  /// Nur das Jahr ist bekannt (Datierung „Jahr“ oder „Zeitraum“): Die
  /// Aufnahme zählt mit, aber in keinem Monat – [wann] wäre der 1. Januar,
  /// und der stimmt nicht (#481).
  bool monatOffen,

  /// Der Tag ist nicht bekannt, höchstens der Monat (Datierung „Monat“,
  /// „Jahr“ oder „Zeitraum“): [wann] ist dann ein Anker, kein Tag. Für den
  /// „Tag mit den meisten Fotos“ (#686) zählt so eine Aufnahme nicht.
  bool tagOffen,
});

/// Was über ein Jahr zu sagen ist.
class Jahreszahlen {
  final int fotos;
  final int videos;

  /// An wie vielen verschiedenen Tagen fotografiert wurde – nur
  /// Aufnahmen, deren Tag bekannt ist ([tagBekannt]): Ein auf „1985“
  /// datierter Scan steht am 1. Januar, fotografiert wurde er dort nicht.
  final int tage;

  final Set<String> laender;
  final Set<String> orte;

  /// Aufnahmen je Monat, Januar zuerst.
  final List<int> jeMonat;

  const Jahreszahlen({
    required this.fotos,
    required this.videos,
    required this.tage,
    required this.laender,
    required this.orte,
    required this.jeMonat,
  });

  /// Der Monat mit den meisten Aufnahmen (1 bis 12), oder `null`.
  int? get staerksterMonat {
    var bester = -1, anzahl = 0;
    for (var m = 0; m < 12; m++) {
      if (jeMonat[m] > anzahl) {
        anzahl = jeMonat[m];
        bester = m;
      }
    }
    return bester < 0 ? null : bester + 1;
  }
}

/// Zählt [aufnahmen] eines Jahres.
Jahreszahlen jahreszahlen(Iterable<Jahresaufnahme> aufnahmen) {
  var fotos = 0, videos = 0;
  final tage = <int>{};
  final laender = <String>{}, orte = <String>{};
  final jeMonat = List<int>.filled(12, 0);
  for (final a in aufnahmen) {
    a.video ? videos++ : fotos++;
    if (!a.monatOffen) jeMonat[a.wann.month - 1]++;
    // Der Kalendertag selbst als Schlüssel (#694). Vorher die Differenz
    // zweier Mitternächte in Ortszeit: Nach der Umstellung auf Sommerzeit
    // fehlt ihr eine Stunde, `inDays` rundet ab, und der 29. und 30. März
    // waren in Berlin derselbe Tag.
    if (tagBekannt(a)) {
      tage.add(a.wann.year * 10000 + a.wann.month * 100 + a.wann.day);
    }
    if (a.land case final l? when l.isNotEmpty) laender.add(l);
    if (a.ort case final o? when o.isNotEmpty) orte.add(o);
  }
  return Jahreszahlen(
    fotos: fotos,
    videos: videos,
    tage: tage.length,
    laender: laender,
    orte: orte,
    jeMonat: jeMonat,
  );
}

/// Wie viele Fotos die Auswahl höchstens hat.
const jahresauswahlGroesse = 24;

/// Die besten Fotos eines Jahres, nach Datum geordnet.
///
/// **Erst über das Jahr verteilt, dann nach Güte.** Nach Güte allein käme
/// der eine Urlaub mit den vielen Favoriten zwölfmal vor und der Rest des
/// Jahres gar nicht. Deshalb bekommt zuerst jeder Monat, in dem
/// fotografiert wurde, sein bestes Foto; der restliche Platz geht nach
/// Güte. Güte heisst: Favorit, dann Sterne, dann Schärfe.
///
/// Videos und Fotos mit geratenem Datum kommen nicht hinein.
List<String> jahresauswahl(
  Iterable<Jahresaufnahme> aufnahmen, {
  int groesse = jahresauswahlGroesse,
}) {
  final kandidaten = [
    for (final a in aufnahmen)
      if (!a.video && !a.datumGeraten) a,
  ];
  if (kandidaten.isEmpty) return const [];
  final nachGuete = _nachGuete(kandidaten);

  final gewaehlt = <String>{};
  final jeMonat = <int, List<Jahresaufnahme>>{};
  for (final a in kandidaten) {
    jeMonat.putIfAbsent(a.wann.month, () => []).add(a);
  }
  for (final monat in jeMonat.keys.toList()..sort()) {
    if (gewaehlt.length >= groesse) break;
    final liste = jeMonat[monat]!..sort(nachGuete);
    gewaehlt.add(liste.first.id);
  }
  for (final a in [...kandidaten]..sort(nachGuete)) {
    if (gewaehlt.length >= groesse) break;
    gewaehlt.add(a.id);
  }
  final nachId = {for (final a in kandidaten) a.id: a};
  return gewaehlt.toList()
    ..sort((a, b) => nachId[a]!.wann.compareTo(nachId[b]!.wann));
}

/// Die Reihenfolge nach Güte, die beste zuerst: Favorit, dann Sterne, dann
/// Schärfe. Die Schärfe nur als Abstufung innerhalb gleicher Sterne: auf
/// 0..1 gebracht über den grössten Wert in [alle]. Bei Gleichstand die
/// frühere Aufnahme, dann die Kennung – damit dieselbe Bibliothek immer
/// dieselbe Auswahl ergibt.
Comparator<Jahresaufnahme> _nachGuete(Iterable<Jahresaufnahme> alle) {
  final hoechsteSchaerfe = alle.fold<double>(
    0,
    (m, a) => math.max(m, a.schaerfe ?? 0),
  );
  double guete(Jahresaufnahme a) =>
      (a.favorit ? 10 : 0) +
      a.bewertung +
      (hoechsteSchaerfe > 0 ? (a.schaerfe ?? 0) / hoechsteSchaerfe : 0);
  return (a, b) {
    final g = guete(b).compareTo(guete(a));
    if (g != 0) return g;
    final w = a.wann.compareTo(b.wann);
    return w != 0 ? w : a.id.compareTo(b.id);
  };
}

int _nachDatum(Jahresaufnahme a, Jahresaufnahme b) {
  final w = a.wann.compareTo(b.wann);
  return w != 0 ? w : a.id.compareTo(b.id);
}

/// Die sicheren Fotos jedes Monats, das beste zuerst – Januar zuerst, nur
/// Monate mit solchen Fotos.
///
/// **Sicher** heisst: kein Video, das Datum nicht geraten, und der Monat
/// bekannt. Eine nur auf „2026“ datierte Aufnahme stünde sonst im Januar.
/// Die Regel für „gut“ ist dieselbe wie bei [jahresauswahl].
({
  List<int> monate,
  Map<int, List<Jahresaufnahme>> fotos,
  Comparator<Jahresaufnahme> nachGuete,
})
_monateNachGuete(Iterable<Jahresaufnahme> aufnahmen) {
  final kandidaten = [
    for (final a in aufnahmen)
      if (!a.video && !a.datumGeraten && !a.monatOffen) a,
  ];
  final nachGuete = _nachGuete(kandidaten);
  final fotos = <int, List<Jahresaufnahme>>{};
  for (final a in kandidaten) {
    fotos.putIfAbsent(a.wann.month, () => []).add(a);
  }
  for (final liste in fotos.values) {
    liste.sort(nachGuete);
  }
  return (
    monate: fotos.keys.toList()..sort(),
    fotos: fotos,
    nachGuete: nachGuete,
  );
}

// ---------------------------------------------------------------------------
// Je Monat: Jahresfilm (#685) und Jahrescollage (#687)
// ---------------------------------------------------------------------------

/// Wie viele Fotos der Jahresfilm höchstens hat – so viele wie jede andere
/// Diashow als Video (`diashowHoechstensBilder` im Paket `gelaende`). Mit
/// zwölf Monatskarten, Titel und Schluss sind das knapp drei Minuten.
const jahresfilmHoechstens = 40;

/// So viele Fotos bekommt ein Monat mindestens, wenn er sie hat …
const jahresfilmMindestensJeMonat = 2;

/// … und höchstens.
const jahresfilmHoechstensJeMonat = 4;

/// Ein Kapitel des Jahresfilms: ein Monat (1 bis 12) und seine Fotos, nach
/// Datum geordnet.
typedef Filmkapitel = ({int monat, List<String> ids});

/// Die Fotos des Jahresfilms, je Monat ein Kapitel (#685).
///
/// Erst bekommt jeder Monat sein bestes Foto, dann sein zweitbestes (bis
/// [mindestensJeMonat]); den restlichen Platz bis [hoechstens] füllen die
/// besten übrigen Fotos des Jahres, je Monat höchstens [hoechstensJeMonat].
/// So kommt der Urlaub mit den vielen Favoriten nicht auf zwanzig Fotos,
/// und ein stiller Monat fällt nicht weg. Monate ohne sichere Fotos
/// ([_monateNachGuete]) haben kein Kapitel.
List<Filmkapitel> jahresfilm(
  Iterable<Jahresaufnahme> aufnahmen, {
  int hoechstens = jahresfilmHoechstens,
  int mindestensJeMonat = jahresfilmMindestensJeMonat,
  int hoechstensJeMonat = jahresfilmHoechstensJeMonat,
}) {
  final m = _monateNachGuete(aufnahmen);
  final mindestens = math.min(mindestensJeMonat, hoechstensJeMonat);
  final gewaehlt = {for (final monat in m.monate) monat: <Jahresaufnahme>[]};
  var frei = hoechstens;
  for (var runde = 0; runde < mindestens; runde++) {
    for (final monat in m.monate) {
      if (frei <= 0) break;
      final liste = m.fotos[monat]!;
      if (liste.length > runde) {
        gewaehlt[monat]!.add(liste[runde]);
        frei--;
      }
    }
  }
  final rest = [
    for (final monat in m.monate) ...m.fotos[monat]!.skip(mindestens),
  ]..sort(m.nachGuete);
  for (final a in rest) {
    if (frei <= 0) break;
    final liste = gewaehlt[a.wann.month]!;
    if (liste.length < hoechstensJeMonat) {
      liste.add(a);
      frei--;
    }
  }
  return [
    for (final monat in m.monate)
      if (gewaehlt[monat]!.isNotEmpty)
        (
          monat: monat,
          ids: [for (final a in gewaehlt[monat]!..sort(_nachDatum)) a.id],
        ),
  ];
}

/// Je Monat mit sicheren Fotos das beste – für die Jahrescollage
/// „12 Monate“ (#687), Januar zuerst. Dieselbe Regel wie [jahresauswahl];
/// das beste Foto eines Monats steht auch immer in seinem Filmkapitel.
List<({int monat, String id})> monatsbeste(Iterable<Jahresaufnahme> aufnahmen) {
  final m = _monateNachGuete(aufnahmen);
  return [
    for (final monat in m.monate) (monat: monat, id: m.fotos[monat]!.first.id),
  ];
}

/// Ein paar Fotos für die Karte zum Jahresende (#684), nach Datum: die
/// Monatsbesten der stärksten Monate, damit nicht vier Bilder desselben
/// Urlaubs kommen. Hat das Jahr weniger Monate, kommen die zweitbesten
/// dieser Monate dazu, dann die drittbesten …
List<String> jahresvorschau(
  Iterable<Jahresaufnahme> aufnahmen, {
  int anzahl = 4,
}) {
  final m = _monateNachGuete(aufnahmen);
  final monate = [...m.monate]
    ..sort((a, b) => m.nachGuete(m.fotos[a]!.first, m.fotos[b]!.first));
  final wahl = <Jahresaufnahme>[];
  for (var runde = 0; wahl.length < anzahl; runde++) {
    var weiter = false;
    for (final monat in monate) {
      final liste = m.fotos[monat]!;
      if (liste.length <= runde) continue;
      weiter = true;
      if (wahl.length < anzahl) wahl.add(liste[runde]);
    }
    if (!weiter) break;
  }
  return [for (final a in wahl..sort(_nachDatum)) a.id];
}

// ---------------------------------------------------------------------------
// Höhepunkte (#686)
// ---------------------------------------------------------------------------

/// Der Tag mit den meisten Aufnahmen.
typedef Tagesrekord = ({DateTime tag, int fotos, int videos});

/// Ob der Tag einer Aufnahme bekannt ist: kein geratenes Datum, keine
/// Datierung nur auf Monat oder Jahr. Nur solche zählt [staerksterTag],
/// und nur solche zeigt die Liste dieses Tages ([aufnahmenAmTag]).
bool tagBekannt(Jahresaufnahme a) =>
    !a.datumGeraten && !a.monatOffen && !a.tagOffen;

/// Der Tag des Jahres mit den meisten Aufnahmen (Fotos und Videos) – bei
/// Gleichstand der frühere. Nur Aufnahmen, deren Tag bekannt ist
/// ([tagBekannt]). `null`, wenn kein Tag mehr als eine Aufnahme hat – dann
/// gibt es keinen Rekord.
Tagesrekord? staerksterTag(Iterable<Jahresaufnahme> aufnahmen) {
  final jeTag = <DateTime, ({int fotos, int videos})>{};
  for (final a in aufnahmen) {
    if (!tagBekannt(a)) continue;
    final tag = _tag(a.wann);
    final z = jeTag[tag] ?? (fotos: 0, videos: 0);
    jeTag[tag] = a.video
        ? (fotos: z.fotos, videos: z.videos + 1)
        : (fotos: z.fotos + 1, videos: z.videos);
  }
  Tagesrekord? bester;
  for (final tag in jeTag.keys.toList()..sort()) {
    final z = jeTag[tag]!;
    if (bester == null || z.fotos + z.videos > bester.fotos + bester.videos) {
      bester = (tag: tag, fotos: z.fotos, videos: z.videos);
    }
  }
  if (bester == null || bester.fotos + bester.videos < 2) return null;
  return bester;
}

/// Die Aufnahmen an [tag], nach Datum – genau die, die [staerksterTag]
/// für diesen Tag zählt (#692): derselbe Zeitbegriff ([Jahresaufnahme.wann],
/// also die Datierung vor dem Dateidatum) und dieselbe Regel
/// ([tagBekannt]). Rechner, Handy und Web zeigten vorher je eine andere
/// Menge: nach Dateidatum, mit allem, was den Tag überlappt, oder mit
/// geratenen Daten.
List<String> aufnahmenAmTag(Iterable<Jahresaufnahme> aufnahmen, DateTime tag) {
  final gesucht = _tag(tag);
  return [
    for (final a in [
      for (final a in aufnahmen)
        if (tagBekannt(a) && _tag(a.wann) == gesucht) a,
    ]..sort(_nachDatum))
      a.id,
  ];
}

/// Ein Ort, wie er an einer Aufnahme steht: das Land (englisch, wie in
/// der Datenbank) und die Stadt.
typedef Ortsangabe = ({String? land, String ort});

/// Was es in einem Jahr zum ersten Mal gab, jeweils mit dem ersten Tag.
typedef Erstbesuche = ({
  List<({String land, DateTime tag})> laender,
  List<({String? land, String ort, DateTime tag})> orte,
});

/// Länder und Orte des Jahres, die in keinem früheren Jahr vorkommen, in
/// der Reihenfolge des ersten Besuchs.
///
/// [fruehereLaender] und [fruehereOrte] sind alles, was vor dem Jahr an
/// Aufnahmen steht. Sind beide leer, gibt es keinen Vergleich – die
/// Bibliothek beginnt in diesem Jahr, und „zum ersten Mal in Deutschland“
/// wäre eine leere Behauptung. Dann wie ohne Treffer `null`.
///
/// Nur Aufnahmen mit sicherem Datum: Ein geratenes Datum kann ein Foto
/// von früher in dieses Jahr legen. Orte vergleicht die Regel mit ihrem
/// Land: Ein Paris in Texas ist nicht das in Frankreich. Eine Stadt in
/// einem neuen Land steht auch unter `orte`; wer sie dort nicht doppelt
/// zeigen will, lässt die Orte weg, deren Land neu ist.
Erstbesuche? zumErstenMal(
  Iterable<Jahresaufnahme> aufnahmen, {
  required Set<String> fruehereLaender,
  required Set<Ortsangabe> fruehereOrte,
}) {
  if (fruehereLaender.isEmpty && fruehereOrte.isEmpty) return null;
  final laender = <String, DateTime>{};
  final orte = <Ortsangabe, DateTime>{};
  for (final a in aufnahmen) {
    if (a.datumGeraten) continue;
    final land = (a.land?.isEmpty ?? true) ? null : a.land;
    if (land != null && !fruehereLaender.contains(land)) {
      final bisher = laender[land];
      if (bisher == null || a.wann.isBefore(bisher)) laender[land] = a.wann;
    }
    if (a.ort case final ort? when ort.isNotEmpty) {
      final o = (land: land, ort: ort);
      if (!fruehereOrte.contains(o)) {
        final bisher = orte[o];
        if (bisher == null || a.wann.isBefore(bisher)) orte[o] = a.wann;
      }
    }
  }
  if (laender.isEmpty && orte.isEmpty) return null;
  int frueher(DateTime a, DateTime b, String x, String y) {
    final c = a.compareTo(b);
    return c != 0 ? c : x.compareTo(y);
  }

  return (
    laender: [
      for (final e
          in laender.entries.toList()
            ..sort((a, b) => frueher(a.value, b.value, a.key, b.key)))
        (land: e.key, tag: _tag(e.value)),
    ],
    orte: [
      for (final e
          in orte.entries.toList()
            ..sort((a, b) => frueher(a.value, b.value, a.key.ort, b.key.ort)))
        (land: e.key.land, ort: e.key.ort, tag: _tag(e.value)),
    ],
  );
}

/// Ein Jahr im Vergleich: die Zahlen des Vorjahres.
typedef Vorjahr = ({int jahr, int fotos, int videos, int tage});

// ---------------------------------------------------------------------------
// Zahlenzeile und Vorjahresvergleich (#695) – eine Regel für alle Oberflächen
// ---------------------------------------------------------------------------

/// Was eine Zahlenzeile nennt. Der Name geht so an die Weboberfläche.
enum Jahreszahl { fotos, videos, tage, laender }

/// Ein Teil der Zahlenzeile: was, und wie viele – im Vorjahresvergleich
/// der Unterschied, der auch null oder negativ sein kann.
typedef Zahlenteil = ({Jahreszahl art, int anzahl});

/// **Die Zahlenzeile** – „1.234 Fotos · 56 Videos · 187 Tage · 5 Länder“:
/// Fotos, Videos, Tage und Länder in dieser Folge; was null ist, fehlt.
/// Orte nicht, die nennt die Seite selbst.
///
/// Dieselbe Zeile auf der Karte „Dein Jahr“, der Schlusskarte des
/// Jahresfilms und (ohne Länder) für das Vorjahr in seinem Vergleich – am
/// Rechner, auf dem Telefon und im Web (#695). Vorher stellte jede
/// Oberfläche sie selbst zusammen: Das Web liess auf der Schlusskarte die
/// Videos weg und nannte auf der Karte die Orte, der Rechner schrieb
/// „0 Fotos“.
List<Zahlenteil> zahlenzeile({
  required int fotos,
  required int videos,
  required int tage,
  int laender = 0,
}) => [
  if (fotos > 0) (art: Jahreszahl.fotos, anzahl: fotos),
  if (videos > 0) (art: Jahreszahl.videos, anzahl: videos),
  if (tage > 0) (art: Jahreszahl.tage, anzahl: tage),
  if (laender > 0) (art: Jahreszahl.laender, anzahl: laender),
];

/// Die [zahlenzeile] eines Jahres.
List<Zahlenteil> jahreszahlenzeile(Jahreszahlen z) => zahlenzeile(
  fotos: z.fotos,
  videos: z.videos,
  tage: z.tage,
  laender: z.laender.length,
);

/// Die [zahlenzeile] des Vorjahres, ohne Länder.
List<Zahlenteil> vorjahreszeile(Vorjahr v) =>
    zahlenzeile(fotos: v.fotos, videos: v.videos, tage: v.tage);

/// **Der Vergleich mit dem Vorjahr** (#695): je Fotos, Videos und Tage der
/// Unterschied ([Zahlenteil.anzahl], positiv heisst mehr) – Videos nur,
/// wenn eines der beiden Jahre welche hat.
///
/// Ein Massstab für Rechner, Telefon und Web. Vorher rechnete das Web in
/// Prozent aller Aufnahmen und das Telefon nur mit den Fotos: Ein Jahr mit
/// 300 Fotos weniger und 500 Videos mehr hiess dort „300 Fotos weniger“,
/// im Web „… % mehr Aufnahmen“.
List<Zahlenteil> vorjahresunterschiede(Jahreszahlen jahr, Vorjahr vorjahr) => [
  (art: Jahreszahl.fotos, anzahl: jahr.fotos - vorjahr.fotos),
  if (jahr.videos > 0 || vorjahr.videos > 0)
    (art: Jahreszahl.videos, anzahl: jahr.videos - vorjahr.videos),
  (art: Jahreszahl.tage, anzahl: jahr.tage - vorjahr.tage),
];

/// Die Zahlen des Vorjahres für den Vergleich – `null`, wenn es dort keine
/// Aufnahmen gab: „+1.200 Fotos gegenüber 2025“ von null aus sagt nichts.
Vorjahr? vorjahresvergleich(int jahr, Jahreszahlen vorjahr) =>
    vorjahr.fotos + vorjahr.videos == 0
    ? null
    : (
        jahr: jahr - 1,
        fotos: vorjahr.fotos,
        videos: vorjahr.videos,
        tage: vorjahr.tage,
      );

/// Wer am häufigsten im Bild ist: der Eintrag mit der grössten [anzahl],
/// bei Gleichstand der erste. `null` ohne Personen.
({T person, int anzahl})? haeufigstePerson<T>(
  Iterable<({T person, int anzahl})> personen,
) {
  ({T person, int anzahl})? beste;
  for (final p in personen) {
    if (p.anzahl > 0 && (beste == null || p.anzahl > beste.anzahl)) beste = p;
  }
  return beste;
}

/// Die längste Reise nach Kalendertagen (erster und letzter Tag zählen
/// mit), bei Gleichstand die frühere. `null` ohne Reisen.
({T reise, int tage})? laengsteReise<T>(
  Iterable<T> reisen, {
  required DateTime Function(T) von,
  required DateTime Function(T) bis,
}) {
  ({T reise, int tage})? beste;
  DateTime? besterBeginn;
  for (final r in reisen) {
    final a = von(r), e = bis(r);
    final tage =
        DateTime.utc(
          e.year,
          e.month,
          e.day,
        ).difference(DateTime.utc(a.year, a.month, a.day)).inDays +
        1;
    if (tage < 1) continue;
    if (beste == null ||
        tage > beste.tage ||
        (tage == beste.tage && a.isBefore(besterBeginn!))) {
      beste = (reise: r, tage: tage);
      besterBeginn = a;
    }
  }
  return beste;
}

DateTime _tag(DateTime d) => DateTime(d.year, d.month, d.day);
