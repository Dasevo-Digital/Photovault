/// **Schlagwörter, wie man sie selbst vergibt** (#601).
///
/// Die Bilderkennung hängt Wörter aus einem festen Vokabular an („Strand“,
/// „Hund“). Was eine Familie wirklich sucht, steht darin nicht: „Opas
/// Garten“, „Wohnwagen“, „Kita-Fest“. Solche Schlagwörter vergibt man von
/// Hand – und meist an Fotos, die einander ähnlich sehen. Hier wird für ein
/// Foto nachgesehen, welche **von Hand** vergebenen Schlagwörter seine
/// nächsten Nachbarn im Bildraum (CLIP) tragen; was dort mehrfach
/// vorkommt, wird vorgeschlagen. Kein Modell lernt dafür etwas Neues, und
/// nichts wird angeheftet, was niemand bestätigt hat.
library;

import 'dart:typed_data';

import '../db/database.dart';
import 'clip_service.dart';

/// Ein vorgeschlagenes Schlagwort: wie viele der Nachbarn es tragen und wie
/// ähnlich sie im Mittel sind.
typedef Schlagwortvorschlag = ({
  String tagId,
  String name,
  int nachbarn,
  double aehnlichkeit,
});

/// Wie viele der ähnlichsten Fotos mit eigenen Schlagwörtern befragt
/// werden.
const schlagwortNachbarn = 20;

/// Ab welcher Ähnlichkeit zweier Bildvektoren ein Foto als Nachbar zählt.
/// Darunter liegen bei CLIP Fotos, die nur das Thema teilen („draussen“,
/// „Menschen“) – deren Schlagwörter wären geraten.
const schlagwortMindestAehnlichkeit = 0.78;

/// Wie viele Nachbarn ein Schlagwort mindestens tragen müssen: Eines allein
/// ist ein Zufall.
const schlagwortMindestNachbarn = 2;

/// Rechnet die Vorschläge aus – rein, ohne Datenbank.
///
/// [vektoren] enthält nur Fotos, die eigene Schlagwörter tragen, mit
/// [tagsJeFoto] als deren Kennungen; [namen] löst Kennungen auf. Was das
/// Foto selbst schon trägt ([schonDa]), fällt weg.
List<Schlagwortvorschlag> schlagwortvorschlaege({
  required String fotoId,
  required Float32List vektor,
  required Map<String, Float32List> vektoren,
  required Map<String, List<String>> tagsJeFoto,
  required Map<String, String> namen,
  Set<String> schonDa = const {},
  int hoechstens = 6,
}) {
  final nachbarn = ClipService.rankBySimilarity(
    vektor,
    {
      for (final e in vektoren.entries)
        if (e.key != fotoId) e.key: e.value,
    },
    topK: schlagwortNachbarn,
  ).where((e) => e.value >= schlagwortMindestAehnlichkeit);
  final anzahl = <String, int>{};
  final summe = <String, double>{};
  for (final n in nachbarn) {
    for (final tag in tagsJeFoto[n.key] ?? const <String>[]) {
      if (schonDa.contains(tag)) continue;
      anzahl[tag] = (anzahl[tag] ?? 0) + 1;
      summe[tag] = (summe[tag] ?? 0) + n.value;
    }
  }
  final liste =
      [
        for (final MapEntry(key: tag, value: n) in anzahl.entries)
          if (n >= schlagwortMindestNachbarn && namen[tag] != null)
            (
              tagId: tag,
              name: namen[tag]!,
              nachbarn: n,
              aehnlichkeit: summe[tag]! / n,
            ),
      ]..sort((a, b) {
        // Wer von mehr Nachbarn getragen wird, zuerst; bei Gleichstand die
        // ähnlicheren.
        final c = b.nachbarn.compareTo(a.nachbarn);
        return c != 0 ? c : b.aehnlichkeit.compareTo(a.aehnlichkeit);
      });
  return liste.length <= hoechstens ? liste : liste.sublist(0, hoechstens);
}

/// Die Vorschläge für das Foto [fotoId] aus der Bibliothek – leer ohne
/// Bildvektor (Bildsuche aus) oder ohne eigene Schlagwörter in der Nähe.
Future<List<Schlagwortvorschlag>> schlagwortvorschlaegeFuer(
  AppDatabase db,
  String fotoId,
) async {
  // Erst das Billige: Ohne eigenen Vektor oder ohne eigene Schlagwörter
  // gibt es nichts zu vergleichen, und der Vorrat aller Vektoren bleibt
  // ungeladen.
  final vektor = await db.embeddingForAsset(fotoId);
  if (vektor == null) return const [];
  final tagsJeFoto = await db.handSchlagwoerterJeAufnahme();
  if (tagsJeFoto.isEmpty) return const [];
  final vektoren = await _vektorenMitHandSchlagwort(db, tagsJeFoto.keys);
  final namen = {for (final t in await db.alleTags()) t.id: t.name};
  final schonDa = {for (final t in await db.tagsForAsset(fotoId)) t.id};
  return schlagwortvorschlaege(
    fotoId: fotoId,
    vektor: vektor,
    vektoren: vektoren,
    tagsJeFoto: tagsJeFoto,
    namen: namen,
    schonDa: schonDa,
  );
}

/// Die Vektoren der Fotos mit Hand-Schlagwort, je Datenbank gemerkt, bis
/// sich der Stand der Einbettungen ändert (#617). Vorher lud jedes Foto im
/// Infoblatt den ganzen Vorrat (bei 50 000 Fotos rund 100 MB), und
/// während eines Imports, der den Stand laufend hochzählt, jedes Mal neu.
final _handVektoren =
    Expando<
      ({int stand, Map<String, Float32List> vektoren, Set<String> geprueft})
    >();

Future<Map<String, Float32List>> _vektorenMitHandSchlagwort(
  AppDatabase db,
  Iterable<String> ids,
) async {
  final stand = db.embeddingsGeneration;
  var vorrat = _handVektoren[db];
  if (vorrat == null || vorrat.stand != stand) {
    vorrat = (stand: stand, vektoren: {}, geprueft: {});
    _handVektoren[db] = vorrat;
  }
  final fehlt = [
    for (final id in ids)
      if (!vorrat.geprueft.contains(id)) id,
  ];
  if (fehlt.isNotEmpty) {
    vorrat.vektoren.addAll(await db.einbettungenFuer(fehlt));
    vorrat.geprueft.addAll(fehlt);
  }
  return {for (final id in ids) id: ?vorrat.vektoren[id]};
}
