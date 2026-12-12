/// **Fotokalender** (#607): zwölf Monate, je ein Foto, im Kalendarium die
/// Geburtstage, Hochzeitstage und Gedenktage der Familie.
///
/// Hier steht, was ohne Bilder und ohne PDF zu entscheiden ist: welches
/// Foto in welchen Monat kommt und welche Familientage in einem Jahr
/// anfallen.
library;

import '../db/database.dart';
import 'familientage.dart';
import 'lebenslauf.dart';
import 'stammbaum.dart';

/// Welches der [fotos] in welchen Monat kommt – zwölf Stellen, Januar
/// zuerst.
///
/// Ein Foto, das in einem Monat aufgenommen ist, kommt bevorzugt in
/// diesen Monat: Der Schnee in den Januar, das Freibad in den Juli.
/// Unter mehreren gewinnt ein Favorit, sonst das zuerst gewählte. Was
/// danach frei ist, füllen die übrigen Fotos in der Reihenfolge der
/// Auswahl; sind es weniger als zwölf, kommen sie wieder dran.
List<int> kalenderbilder(List<({DateTime datum, bool favorit})> fotos) {
  if (fotos.isEmpty) return const [];
  final monate = List<int?>.filled(12, null);
  final benutzt = <int>{};
  for (var m = 1; m <= 12; m++) {
    int? beste;
    for (final (i, f) in fotos.indexed) {
      if (benutzt.contains(i) || f.datum.month != m) continue;
      if (beste == null || (f.favorit && !fotos[beste].favorit)) beste = i;
    }
    if (beste != null) {
      monate[m - 1] = beste;
      benutzt.add(beste);
    }
  }
  final uebrig = [
    for (var i = 0; i < fotos.length; i++)
      if (!benutzt.contains(i)) i,
  ];
  var naechstes = 0;
  for (var m = 0; m < 12; m++) {
    if (monate[m] != null) continue;
    monate[m] = naechstes < uebrig.length
        ? uebrig[naechstes++]
        : (naechstes++ - uebrig.length) % fotos.length;
  }
  return [for (final m in monate) m!];
}

/// Ein Familientag an seinem Tag im Kalenderjahr.
typedef Kalenderfest = ({DateTime tag, Familientag fest});

/// Alle Familientage im Jahr [jahr], nach Tag geordnet.
List<Kalenderfest> familientageImJahr({
  required Iterable<Familienmitglied> personen,
  required Iterable<Hochzeit> hochzeiten,
  required int jahr,
}) => [
  for (final f in familientage(
    personen: personen,
    hochzeiten: hochzeiten,
    heute: DateTime(jahr),
    vorausblick: 366,
  ))
    if (DateTime(jahr, 1, 1 + f.inTagen) case final tag when tag.year == jahr)
      (tag: tag, fest: f),
];

/// Die Familientage im Jahr [jahr] aus der Bibliothek, mit den Namen.
///
/// Wer aus den Erinnerungen ausgeschlossen ist, steht auch nicht im
/// Kalender – derselbe Wunsch, an diesen Tag nicht erinnert zu werden.
Future<List<({DateTime tag, Familientag fest, List<String> namen})>>
familientageFuerKalender(AppDatabase db, int jahr) async {
  final filter = await db.erinnerungsfilter();
  final personen = [
    for (final p in await db.allePersonen())
      if (!filter.personen.contains(p.id)) p,
  ];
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
            nachId.containsKey(e.personId) &&
            !filter.schliesstTagAus(datum))
          (
            datum: datum,
            personId: e.personId,
            partnerId: netz.partner(e.personId).length == 1
                ? netz.partner(e.personId).single
                : null,
          ),
  ];
  bool ausgeschlossen(Kalenderfest k) {
    final erste = nachId[k.fest.personen.first]!;
    final datum = switch (k.fest.art) {
      Familientagart.geburtstag => erste.geburtsdatum,
      Familientagart.todestag => erste.sterbedatum,
      Familientagart.hochzeitstag => null,
    };
    return datum != null && filter.schliesstTagAus(datum);
  }

  return [
    for (final k in familientageImJahr(
      personen: [
        for (final p in personen)
          (id: p.id, geburtsdatum: p.geburtsdatum, sterbedatum: p.sterbedatum),
      ],
      hochzeiten: hochzeiten,
      jahr: jahr,
    ))
      if (k.fest.personen.every(nachId.containsKey) && !ausgeschlossen(k))
        (
          tag: k.tag,
          fest: k.fest,
          namen: [for (final id in k.fest.personen) nachId[id]!.name],
        ),
  ];
}
