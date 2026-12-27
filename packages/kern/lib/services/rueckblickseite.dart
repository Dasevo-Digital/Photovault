/// Was „Rückblick“ und „Kalender“ zeigen – einmal gerechnet für Rechner,
/// Server (Browser) und Telefon (Issue #185). Vorher lag das in den
/// Bildschirmen des Rechners, und Browser und Telefon kannten beides nicht.
library;

import '../db/database.dart';
import 'familientage.dart';
import 'feiertage.dart';
import 'jahresende.dart';
import 'jahresrueckblick.dart';
import 'lebenslauf.dart';
import 'rueckblick.dart';
import 'stammbaum.dart';

// ---------------------------------------------------------------------------
// Familientage
// ---------------------------------------------------------------------------

/// Ein Familientag mit den Namen der Beteiligten und Fotos von ihnen.
typedef FamilientagMitFotos = ({
  Familientag tag,
  List<String> namen,
  List<AssetData> fotos,
});

/// Die nächsten Geburts-, Todes- und Hochzeitstage aus dem Stammbaum,
/// jeder mit Fotos der Beteiligten – bei einem Paar zuerst die, auf denen
/// beide sind, bei einem Geburtstag die von früheren Geburtstagen (#272).
Future<List<FamilientagMitFotos>> familientageMitFotos(
  AppDatabase db, {
  required DateTime heute,
  int hoechstensTage = 4,
  int hoechstensFotos = 12,
}) async {
  if (hoechstensTage <= 0) return const [];
  final filter = await db.erinnerungsfilter();
  final personen = (await db.allePersonen())
      .where((p) => !filter.personen.contains(p.id))
      .toList();
  if (personen.isEmpty) return const [];
  final nachId = {for (final p in personen) p.id: p};
  final netz = Verwandtschaftsnetz([
    for (final z in await db.alleBeziehungen())
      if (artAusText(z.art) case final art?) kante(z.personId, z.andereId, art),
  ]);
  final hochzeiten = <Hochzeit>[
    for (final e in await db.alleEreignisse())
      if (e.datum case final datum?)
        if (ereignisartAusText(e.art) == Ereignisart.hochzeit &&
            !filter.schliesstTagAus(datum))
          (
            datum: datum,
            personId: e.personId,
            // Bei mehreren Partnern bleibt offen, wen die Hochzeit betraf;
            // dann steht nur die eingetragene Person da.
            partnerId: netz.partner(e.personId).length == 1
                ? netz.partner(e.personId).single
                : null,
          ),
  ];
  final tage = familientage(
    personen: [
      for (final p in personen)
        (id: p.id, geburtsdatum: p.geburtsdatum, sterbedatum: p.sterbedatum),
    ],
    hochzeiten: hochzeiten,
    heute: heute,
  );

  final ergebnis = <FamilientagMitFotos>[];
  for (final tag in tage) {
    if (tag.personen.any(filter.personen.contains)) continue;
    final ids = tag.personen.where(nachId.containsKey).toList();
    if (ids.isEmpty) continue;
    final datum = switch (tag.art) {
      Familientagart.geburtstag => nachId[ids.first]!.geburtsdatum,
      Familientagart.todestag => nachId[ids.first]!.sterbedatum,
      _ => null,
    };
    if (datum != null && filter.schliesstTagAus(datum)) continue;
    final geburtstag = tag.art == Familientagart.geburtstag && ids.length == 1
        ? nachId[ids.single]!.geburtsdatum
        : null;
    ergebnis.add((
      tag: tag,
      namen: [for (final id in ids) nachId[id]!.name],
      fotos: geburtstag == null
          ? await _fotosVon(db, ids, hoechstensFotos)
          : await _vonGeburtstagen(db, ids.single, geburtstag, hoechstensFotos),
    ));
    if (ergebnis.length >= hoechstensTage) break;
  }
  return ergebnis;
}

/// Die Fotos von [personId], die an einem ihrer Geburtstage entstanden
/// sind – wie Immichs Geburtstags-Erinnerungen (#272). Bisher zeigte der
/// Familientag einfach die neuesten Fotos der Person, auch die vom
/// letzten Dienstag.
///
/// Höchstens drei je Jahr, das jüngste Jahr zuerst: Ein Fest mit vierzig
/// Bildern soll die anderen Jahre nicht verdrängen. Wer am 29. Februar
/// geboren ist, feiert in den übrigen Jahren am 28. Gibt es keine solchen
/// Fotos, bleibt es bei den neuesten.
Future<List<AssetData>> _vonGeburtstagen(
  AppDatabase db,
  String personId,
  DateTime geburtsdatum,
  int hoechstens,
) async {
  final alle = await db.filtereErinnerungsaufnahmen(
    await db.assetsFuerPersonen([personId]),
  );
  bool amGeburtstag(DateTime d) {
    if (d.month != geburtsdatum.month) return false;
    if (d.day == geburtsdatum.day) return true;
    final schaltjahr = DateTime(d.year, 2, 29).month == 2;
    return geburtsdatum.month == 2 &&
        geburtsdatum.day == 29 &&
        d.day == 28 &&
        !schaltjahr;
  }

  final jeJahr = <int, List<AssetData>>{};
  for (final a in alle) {
    if (!amGeburtstag(a.fileCreatedAt)) continue;
    final liste = jeJahr.putIfAbsent(a.fileCreatedAt.year, () => []);
    if (liste.length < 3) liste.add(a);
  }
  if (jeJahr.isEmpty) return alle.take(hoechstens).toList();
  final jahre = jeJahr.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final j in jahre) ...jeJahr[j]!].take(hoechstens).toList();
}

Future<List<AssetData>> _fotosVon(
  AppDatabase db,
  List<String> ids,
  int hoechstens,
) async {
  if (ids.length == 1) {
    return (await db.filtereErinnerungsaufnahmen(
      await db.assetsFuerPersonen(ids),
    )).take(hoechstens).toList();
  }
  final je = [
    for (final id in ids) await db.assetsFuerPersonen([id]),
  ];
  final beiAllen = je.skip(1).fold({
    for (final a in je.first) a.id,
  }, (s, liste) => s.intersection({for (final a in liste) a.id}));
  final alle = await db.filtereErinnerungsaufnahmen(
    await db.assetsFuerPersonen(ids),
  );
  final gemeinsam = [
    for (final a in alle)
      if (beiAllen.contains(a.id)) a,
  ];
  return (gemeinsam.isNotEmpty ? gemeinsam : alle).take(hoechstens).toList();
}

// ---------------------------------------------------------------------------
// Erinnerungen
// ---------------------------------------------------------------------------

/// Wie weit die Erinnerungen zurückblicken: heute und die dreizehn Tage
/// davor.
const erinnerungsTage = 14;

/// Eine Erinnerung: was an [tag] vor [jahreHer] Jahren entstanden ist.
typedef Erinnerung = ({DateTime tag, int jahreHer, List<AssetData> dinge});

/// Die Kennung, unter der eine Erinnerung gemerkt wird – der Tag, an dem
/// sie spielt. Zweimal dieselbe zu merken, überschreibt also nur.
String erinnerungsKennung(DateTime tag, int jahreHer) {
  final d = DateTime(tag.year - jahreHer, tag.month, tag.day);
  String zwei(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${zwei(d.month)}-${zwei(d.day)}';
}

/// Die Erinnerungen der letzten [erinnerungsTage] Tage, neueste zuerst
/// und je Tag die jüngsten Jahre zuerst.
List<Erinnerung> erinnerungenDerLetztenTage(
  Map<DateTime, List<AssetData>> jeTag,
) {
  final tage = jeTag.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final tag in tage)
      for (final g in nachJahrenGebuendelt(
        jeTag[tag]!,
        (a) => a.fileCreatedAt,
        tag,
      ))
        (tag: tag, jahreHer: g.jahreHer, dinge: g.dinge),
  ];
}

/// Ein Fest in allen früheren Jahren (#605), das jüngste Jahr zuerst.
typedef FeiertagUeberDieJahre = ({
  Feiertag feiertag,

  /// Das Jahr, in dem das Fest diesmal beginnt.
  int diesesJahr,
  List<({int jahr, List<AssetData> dinge})> jahre,
});

/// Wie viele Fotos je Jahr höchstens: Ein Fest mit achtzig Bildern soll
/// die anderen Jahre nicht verdrängen.
const feiertagFotosJeJahr = 6;

/// Das Fest um [heute] in allen früheren Jahren mit Fotos – `null`, wenn
/// keines nah ist oder nur ein Jahr Fotos hat (das wäre „letztes Jahr“,
/// und das zeigen die Tage darunter schon).
///
/// Nur, was am Tag datiert ist: Ein Foto, das auf „1985“ geschätzt ist,
/// steht am 1. Januar und wäre sonst jedes Mal Silvester.
Future<FeiertagUeberDieJahre?> feiertagUeberDieJahre(
  AppDatabase db, {
  required DateTime heute,
}) async {
  final an = anstehenderFeiertag(heute);
  if (an == null) return null;
  final jahre = (await db.assetCountsByYear()).keys.where((j) => j < an.jahr);
  final liste = <({int jahr, List<AssetData> dinge})>[];
  for (final j in jahre.toList()..sort((a, b) => b.compareTo(a))) {
    final t = feiertagstage(an.feiertag, j);
    final alle = [
      for (final a in await db.aufnahmenImZeitraum(
        t.von,
        t.bis,
        erinnerung: true,
      ))
        if (!a.datumGeschaetzt &&
            (a.datumGenauigkeit == null || a.datumGenauigkeit == 'tag'))
          a,
    ];
    if (alle.isEmpty) continue;
    liste.add((jahr: j, dinge: _auswahl(alle, feiertagFotosJeJahr)));
  }
  if (liste.length < 2) return null;
  return (feiertag: an.feiertag, diesesJahr: an.jahr, jahre: liste);
}

/// Höchstens [n] aus [alle]: Lieblinge zuerst, der Rest gleichmässig über
/// das Fest verteilt, in der Reihenfolge der Aufnahme.
List<AssetData> _auswahl(List<AssetData> alle, int n) {
  if (alle.length <= n) return alle;
  final lieblinge = [
    for (final a in alle)
      if (a.isFavorite) a,
  ];
  final rest = [
    for (final a in alle)
      if (!a.isFavorite) a,
  ];
  final wahl = {...lieblinge.take(n)};
  final frei = n - wahl.length;
  if (frei > 0) {
    final schritt = rest.length / frei;
    for (var i = 0; i < frei; i++) {
      wahl.add(rest[(i * schritt).floor()]);
    }
  }
  return [
    for (final a in alle)
      if (wahl.contains(a)) a,
  ];
}

/// Die Kennung, unter der ein Fest gemerkt wird – je Fest und Jahr eine.
String feiertagsKennung(FeiertagUeberDieJahre f) =>
    'feiertag-${f.feiertag.name}-${f.diesesJahr}';

/// Alles für die Seite „Erinnerungen“: die gemerkten, die der letzten zwei
/// Wochen, das nahe Fest über die Jahre und die Reisen mit den meisten
/// Lieblingsfotos.
typedef Erinnerungsstand = ({
  List<({GemerkteErinnerungenData e, List<AssetData> dinge})> gemerkt,
  List<Erinnerung> letzte,
  FeiertagUeberDieJahre? feiertag,
  List<({ReisenData reise, int lieblinge})> reisen,
});

Future<Erinnerungsstand> erinnerungsstand(
  AppDatabase db, {
  required DateTime heute,
}) async {
  final tag = DateTime(heute.year, heute.month, heute.day);
  final gemerkt = [
    for (final e in await db.alleGemerktenErinnerungen())
      (e: e, dinge: await db.aufnahmenDerErinnerung(e)),
  ];
  final jeTag = await db.assetsAnTagen([
    for (var i = 0; i < erinnerungsTage; i++)
      DateTime(tag.year, tag.month, tag.day - i),
  ]);
  return (
    gemerkt: gemerkt,
    letzte: erinnerungenDerLetztenTage(jeTag),
    feiertag: await feiertagUeberDieJahre(db, heute: tag),
    reisen: await db.schoensteReisen(),
  );
}

// ---------------------------------------------------------------------------
// Jahresrückblick
// ---------------------------------------------------------------------------

/// Das Jahr, das der Rückblick anbietet: bis Februar das vergangene,
/// danach das laufende – im Januar ist vom neuen Jahr noch nichts zu sehen.
int jahresrueckblickJahr(DateTime heute) =>
    heute.month <= 2 ? heute.year - 1 : heute.year;

/// Was in einem Jahr besonders war (#686) – jede Angabe nur, wenn sie
/// belegt ist, sonst `null`. Die Regeln stehen rein in
/// jahresrueckblick.dart.
typedef Jahreshoehepunkte = ({
  /// Der Tag mit den meisten Aufnahmen ([staerksterTag]).
  Tagesrekord? staerksterTag,

  /// Länder und Orte, die es in keinem früheren Jahr gab ([zumErstenMal]).
  /// Die Länder englisch wie in der Datenbank – angezeigt mit
  /// `landAnzeige`.
  Erstbesuche? zumErstenMal,

  /// Die Zahlen des Vorjahres, wenn es dort Aufnahmen gab.
  Vorjahr? vorjahr,

  /// Wer am häufigsten im Bild ist (aus [Jahresinhalt.personen]).
  ({PersonData person, int anzahl})? person,

  /// Die längste Reise des Jahres (aus [Jahresinhalt.reisen]).
  ({ReisenData reise, int tage})? reise,
});

/// Ein Jahr in Zahlen und Bildern – siehe [jahresauswahl].
typedef Jahresinhalt = ({
  Jahreszahlen zahlen,
  List<AssetData> auswahl,
  List<({PersonData person, int anzahl})> personen,
  List<ReisenData> reisen,

  /// Höhepunkte und Rekorde (#686).
  Jahreshoehepunkte hoehepunkte,

  /// Der Jahresfilm (#685): je Monat mit sicheren Fotos ein Kapitel mit
  /// zwei bis vier Fotos, Januar zuerst – siehe [jahresfilm].
  List<({int monat, List<AssetData> fotos})> film,

  /// Je Monat das beste Foto, Januar zuerst – für die Jahrescollage
  /// „12 Monate“ (#687), siehe [monatsbeste].
  List<({int monat, AssetData foto})> monatsbeste,
});

Future<Jahresinhalt> jahresinhalt(AppDatabase db, int jahr) async {
  final von = DateTime(jahr), bis = DateTime(jahr, 12, 31);
  final daten = await db.jahresaufnahmenImZeitraum(von, bis, erinnerung: true);
  final ids = {for (final a in daten) a.id};
  final filter = await db.erinnerungsfilter();
  final reiseIds = {
    for (final a in await db.select(db.reiseAufnahmen).get())
      if (ids.contains(a.assetId)) a.reiseId,
  };
  final auswahl = jahresauswahl(daten);
  final film = jahresfilm(daten);
  final beste = monatsbeste(daten);
  // Gezeigt wird nur, was die Abfrage oben sah; wer zwischendurch gesperrt
  // oder archiviert wurde, bleibt draussen.
  final nachId = {
    for (final a in await db.assetsByIds(
      {
        ...auswahl,
        for (final k in film) ...k.ids,
        for (final b in beste) b.id,
      }.toList(),
    ))
      if (!a.isLocked && !a.isTrashed && !a.isArchived) a.id: a,
  };
  final personen = await db.personenImZeitraum(von, bis, erinnerung: true);
  final reisen = [
    for (final r in await db.alleReisen())
      if (r.von.year <= jahr &&
          r.bis.year >= jahr &&
          (filter.leer || reiseIds.contains(r.id)))
        r,
  ]..sort((a, b) => a.von.compareTo(b.von));
  final frueher = await db.orteVorJahr(jahr);
  final vorjahr = jahreszahlen(
    await db.jahresaufnahmenImZeitraum(
      DateTime(jahr - 1),
      DateTime(jahr - 1, 12, 31),
      erinnerung: true,
    ),
  );
  return (
    zahlen: jahreszahlen(daten),
    auswahl: [for (final id in auswahl) ?nachId[id]],
    personen: personen,
    reisen: reisen,
    hoehepunkte: (
      staerksterTag: staerksterTag(daten),
      zumErstenMal: zumErstenMal(
        daten,
        fruehereLaender: frueher.laender,
        fruehereOrte: frueher.orte,
      ),
      vorjahr: vorjahresvergleich(jahr, vorjahr),
      person: haeufigstePerson(personen),
      reise: laengsteReise(reisen, von: (r) => r.von, bis: (r) => r.bis),
    ),
    film: [
      for (final k in film)
        (monat: k.monat, fotos: [for (final id in k.ids) ?nachId[id]]),
    ]..removeWhere((k) => k.fotos.isEmpty),
    monatsbeste: [
      for (final b in beste)
        if (nachId[b.id] case final a?) (monat: b.monat, foto: a),
    ],
  );
}

/// Die Aufnahmen eines Tages im Jahresrückblick, nach Datum – für den
/// „Tag mit den meisten Aufnahmen“ (#686). Dieselbe Menge, aus der
/// [jahresinhalt] den Rekord zählt (gleiche Abfrage, gleicher
/// Erinnerungsfilter, ohne Archiv), und dieselbe Regel ([aufnahmenAmTag]):
/// Die Zahl auf der Karte ist die Länge dieser Liste (#692).
Future<List<AssetData>> aufnahmenDesTages(AppDatabase db, DateTime tag) async {
  final t = DateTime(tag.year, tag.month, tag.day);
  final ids = aufnahmenAmTag(
    await db.jahresaufnahmenImZeitraum(t, t, erinnerung: true),
    t,
  );
  final nachId = {
    for (final a in await db.assetsByIds(ids))
      if (!a.isLocked && !a.isTrashed && !a.isArchived) a.id: a,
  };
  return [for (final id in ids) ?nachId[id]];
}

/// Die Karte „Dein Jahr“ zum Jahresende (#684): die Zahlen und ein paar
/// Vorschaubilder – ohne Höhepunkte, Personen und Reisen.
typedef Jahreskarte = ({
  int jahr,
  Jahreszahlen zahlen,

  /// Bis zu vier Fotos nach Datum ([jahresvorschau]).
  List<AssetData> vorschau,
});

/// Die Karte für [jahr], oder `null`, wenn es darin keine Aufnahmen gibt.
///
/// Sie lädt beim Start der Oberflächen und darum sparsam: nur die Spalten
/// für die Zahlen ([AppDatabase.jahresaufnahmenImZeitraum]) und dann die
/// wenigen Vorschaubilder. Die Zahlen sind dieselben wie auf der Seite des
/// Rückblicks (gleiche Menge, gleicher Erinnerungsfilter).
Future<Jahreskarte?> jahreskarte(
  AppDatabase db,
  int jahr, {
  int vorschau = 4,
}) async {
  final daten = await db.jahresaufnahmenImZeitraum(
    DateTime(jahr),
    DateTime(jahr, 12, 31),
    erinnerung: true,
  );
  if (daten.isEmpty) return null;
  final bilder = [
    for (final a in await db.assetsByIds(
      jahresvorschau(daten, anzahl: vorschau),
    ))
      if (!a.isLocked && !a.isTrashed && !a.isArchived) a,
  ];
  return (jahr: jahr, zahlen: jahreszahlen(daten), vorschau: bilder);
}

/// Die Karte zum Jahresende für [heute]: `null` ausserhalb vom 20.12. bis
/// 31.01. ([jahresendeJahr]), wenn das Jahr auf diesem Gerät weggeklickt
/// ist ([weggeklickt], siehe [JahresendeMerker]) oder wenn es leer ist.
Future<Jahreskarte?> jahresendkarte(
  AppDatabase db, {
  required DateTime heute,
  Set<int> weggeklickt = const {},
  int vorschau = 4,
}) async {
  final jahr = jahresendeKarteFuer(heute, weggeklickt);
  return jahr == null ? null : jahreskarte(db, jahr, vorschau: vorschau);
}

// ---------------------------------------------------------------------------
// Kalender
// ---------------------------------------------------------------------------

/// Ein Jahr oder Monat im Kalender: wie viele Aufnahmen, und das neueste
/// Foto darin als Titelbild.
typedef Kalenderfeld = ({int nummer, int anzahl, AssetData? titelbild});

/// Die Jahre mit Aufnahmen, das neueste zuerst.
Future<List<Kalenderfeld>> kalenderjahre(AppDatabase db) async {
  final zahlen = await db.assetCountsByYear();
  final jahre = zahlen.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final j in jahre)
      (
        nummer: j,
        anzahl: zahlen[j]!,
        titelbild: await db.newestAssetForYear(j),
      ),
  ];
}

/// Die Monate eines Jahres mit Aufnahmen, Januar zuerst.
Future<List<Kalenderfeld>> kalendermonate(AppDatabase db, int jahr) async {
  final zahlen = await db.assetCountsByMonth(jahr);
  final monate = zahlen.keys.toList()..sort();
  return [
    for (final m in monate)
      (
        nummer: m,
        anzahl: zahlen[m]!,
        titelbild: await db.newestAssetForMonth(jahr, m),
      ),
  ];
}
