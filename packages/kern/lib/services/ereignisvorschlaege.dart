/// **Ereignisse im Lebenslauf vorschlagen** (#608): Taufe, Einschulung
/// und Hochzeit aus den Fotos einer Person.
///
/// Drei Dinge müssen zusammenkommen: Die Person ist auf dem Foto, ihr
/// Alter passt (getauft wird als Kleinkind, eingeschult mit fünf bis
/// sieben, geheiratet als Erwachsener), und das Bild sieht danach aus –
/// gemessen mit CLIP gegen eine Handvoll gewöhnlicher Szenen, damit nicht
/// jedes Familienfest zur Hochzeit wird. Wie bei den KI-Schlagwörtern
/// zählt nicht der rohe Wert, sondern wie sehr die Szene die anderen
/// aussticht (ai_tagging_service.dart).
library;

import 'dart:math' as math;
import 'dart:typed_data';

/// Was vorgeschlagen werden kann.
enum Vorschlagsereignis { taufe, einschulung, hochzeit }

/// Die Beschreibungen für den Text-Encoder – englisch, wie das Modell
/// gelernt hat.
const ereignisbeschreibungen = {
  Vorschlagsereignis.taufe:
      'a photo of a baby being baptized at a christening in a church',
  Vorschlagsereignis.einschulung:
      'a photo of a child on the first day of school holding a large '
      'paper cone of sweets',
  Vorschlagsereignis.hochzeit:
      'a wedding photo of a bride in a white wedding dress and a groom',
};

/// Gewöhnliche Szenen, gegen die ein Ereignis ausstechen muss.
const ereigniskontraste = [
  'a photo of a family gathering at home',
  'a photo of a birthday party',
  'a photo of people at a restaurant',
  'a photo of a child playing',
  'a photo of people on holiday',
  'a portrait photo of a person',
  'a photo of a christmas celebration',
  'a photo of people outdoors in a park',
];

/// In welchem Alter (in vollen Jahren, einschliesslich) ein Ereignis in
/// Frage kommt; `null` oben heisst: ohne Grenze.
const ereignisalter = {
  Vorschlagsereignis.taufe: (von: 0, bis: 2),
  Vorschlagsereignis.einschulung: (von: 5, bis: 7),
  Vorschlagsereignis.hochzeit: (von: 18, bis: null),
};

/// Ab diesem Anteil (Softmax über Ereignisse und Kontraste) zählt ein
/// Foto für ein Ereignis.
const ereignisMindestAnteil = 0.5;

/// Unter dieser Ähnlichkeit zählt nichts – derselbe Boden wie bei den
/// KI-Schlagwörtern.
const ereignisUntergrenze = 0.20;

/// So viele passende Fotos braucht ein Tag. Eine Hochzeit, eine Taufe,
/// eine Einschulung fotografiert man nicht nur einmal; ein einzelnes
/// Bild ist zu oft ein Zufall.
const ereignisMindestFotos = 2;

/// Ein Vorschlag: an diesem Tag war vermutlich dieses Ereignis.
typedef Ereignisvorschlag = ({
  Vorschlagsereignis art,
  DateTime tag,
  List<String> fotoIds,
  double guete,
});

/// Die Vorschläge aus den [fotos] einer Person, je Art höchstens einer.
///
/// [geburt] grenzt nach Alter ein; ohne Geburtsdatum gibt es nur die
/// Hochzeit, weil sich die anderen ohne Alter nicht von jedem Kinderfoto
/// trennen lassen. [vorhanden] sind die Tage schon eingetragener
/// Ereignisse: Was auf drei Tage daneben liegt, wird nicht noch einmal
/// vorgeschlagen.
List<Ereignisvorschlag> ereignisvorschlaege({
  required List<({String id, DateTime datum, Float32List vektor})> fotos,
  required DateTime? geburt,
  required Map<Vorschlagsereignis, Float32List> ereignisse,
  required List<Float32List> kontraste,
  List<DateTime> vorhanden = const [],
}) {
  final arten = [
    for (final a in Vorschlagsereignis.values)
      if (ereignisse.containsKey(a) &&
          (geburt != null || a == Vorschlagsereignis.hochzeit))
        a,
  ];
  if (arten.isEmpty || fotos.isEmpty) return const [];

  // Je Art und Tag: die Fotos und ihr Anteil.
  final tage = <Vorschlagsereignis, Map<DateTime, List<(String, double)>>>{};
  for (final f in fotos) {
    final tag = DateTime(f.datum.year, f.datum.month, f.datum.day);
    final alter = geburt == null ? null : _alterAm(geburt, tag);
    if (alter != null && alter < 0) continue;
    final alle = [
      for (final a in arten) _kosinus(f.vektor, ereignisse[a]!),
      for (final k in kontraste) _kosinus(f.vektor, k),
    ];
    final groesste = alle.reduce(math.max);
    if (groesste < ereignisUntergrenze) continue;
    final gewichte = [for (final n in alle) math.exp(100 * (n - groesste))];
    final summe = gewichte.reduce((a, b) => a + b);
    for (final (i, a) in arten.indexed) {
      final anteil = gewichte[i] / summe;
      if (anteil < ereignisMindestAnteil || alle[i] < ereignisUntergrenze) {
        continue;
      }
      final grenze = ereignisalter[a]!;
      if (alter != null &&
          (alter < grenze.von || (grenze.bis != null && alter > grenze.bis!))) {
        continue;
      }
      ((tage[a] ??= {})[tag] ??= []).add((f.id, anteil));
    }
  }

  bool schonDa(DateTime tag) => vorhanden.any(
    (v) =>
        DateTime.utc(
          v.year,
          v.month,
          v.day,
        ).difference(DateTime.utc(tag.year, tag.month, tag.day)).inDays.abs() <=
        3,
  );

  final ergebnis = <Ereignisvorschlag>[];
  for (final a in arten) {
    Ereignisvorschlag? bester;
    for (final MapEntry(key: tag, value: liste) in (tage[a] ?? {}).entries) {
      if (liste.length < ereignisMindestFotos || schonDa(tag)) continue;
      final guete = liste.fold<double>(0, (s, e) => s + e.$2);
      if (bester == null || guete > bester.guete) {
        liste.sort((x, y) => y.$2.compareTo(x.$2));
        bester = (
          art: a,
          tag: tag,
          fotoIds: [for (final e in liste) e.$1],
          guete: guete,
        );
      }
    }
    if (bester != null) ergebnis.add(bester);
  }
  ergebnis.sort((x, y) => x.tag.compareTo(y.tag));
  return ergebnis;
}

int _alterAm(DateTime geburt, DateTime am) {
  var jahre = am.year - geburt.year;
  if (am.month < geburt.month ||
      (am.month == geburt.month && am.day < geburt.day)) {
    jahre--;
  }
  return jahre;
}

double _kosinus(Float32List a, Float32List b) {
  var s = 0.0, na = 0.0, nb = 0.0;
  for (var i = 0; i < a.length && i < b.length; i++) {
    s += a[i] * b[i];
    na += a[i] * a[i];
    nb += b[i] * b[i];
  }
  return na == 0 || nb == 0 ? 0 : s / math.sqrt(na * nb);
}
