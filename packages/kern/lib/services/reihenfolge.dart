/// Eine Reihenfolge von Hand – für die Fotos eines Albums, die Alben und
/// die Albenordner (#542).
///
/// **Kommazahlen statt laufender Nummern.** Wer in einem Album mit
/// zweitausend Fotos eines nach vorn zieht, ändert mit Nummern zweitausend
/// Zeilen; der Abgleich schickt sie alle, und zieht ein zweites Gerät
/// gleichzeitig ein anderes Foto, prallen zweitausend Zeilen aufeinander.
/// Mit Kommazahlen bekommt nur das gezogene Foto eine neue Stelle – die
/// Mitte zwischen seinen neuen Nachbarn. Erst wenn noch keine Stellen
/// vergeben sind (das erste Ziehen) oder zwei Nachbarn zu eng liegen, wird
/// die ganze Reihe neu durchnummeriert.
library;

import 'sortierung.dart';

/// Wie die Fotos eines Albums stehen (Spalte `albums.sortierung`): der
/// Name einer [Rastersortierung] oder [eigene].
abstract final class Albumsortierung {
  /// Die Reihenfolge von Hand (`album_assets.position`).
  static const eigene = 'eigene';

  /// Die [Rastersortierung] zu einem gespeicherten Wert; `null` bei der
  /// eigenen Reihenfolge. Unbekanntes (eine neuere Fassung) und `null`
  /// gelten als die Vorgabe – Aufnahmedatum, neueste zuerst.
  static Rastersortierung? raster(String? wert) => wert == eigene
      ? null
      : Rastersortierung.values.asNameMap()[wert] ?? rastersortierungVorgabe;

  /// Ob [wert] die eigene Reihenfolge ist.
  static bool istEigene(String? wert) => wert == eigene;

  /// Was gespeichert wird; die Vorgabe als `null`, damit ein Album, an dem
  /// niemand etwas eingestellt hat, auch so aussieht.
  static String? alsWert(Rastersortierung? r) => r == null
      ? eigene
      : r == rastersortierungVorgabe
      ? null
      : r.name;

  /// Ob ein gespeicherter Wert gültig ist – für Befehle aus dem Netz.
  static bool gueltig(String? wert) =>
      wert == null ||
      wert == eigene ||
      Rastersortierung.values.asNameMap().containsKey(wert);
}

/// Der Abstand zwischen zwei Stellen nach dem Durchnummerieren. Gross
/// genug, dass sehr oft zwischen zwei Nachbarn eingefügt werden kann,
/// bevor neu nummeriert werden muss (jede Mitte halbiert ihn; ein Double
/// trägt rund vierzig Halbierungen).
const double stellenAbstand = 1024;

/// Unter diesem Abstand wird nicht mehr halbiert, sondern neu nummeriert.
const double _engsterAbstand = 1e-6;

/// Die neuen Stellen, nachdem [bewegt] – in dieser Reihenfolge – in
/// [reihe] vor den Eintrag [vor] gezogen wurde (`null`: ans Ende).
///
/// [reihe] ist die Reihenfolge, wie sie gerade zu sehen ist, [stellen] die
/// gespeicherten Stellen dazu (fehlend oder `null` = keine). Zurück kommen
/// nur die Einträge, deren Stelle sich ändert – genau das, was ein Befehl
/// schreiben muss. Steht [vor] selbst unter [bewegt], bleibt die Reihe, wie
/// sie ist.
Map<String, double> neueStellen({
  required List<String> reihe,
  required Map<String, double?> stellen,
  required List<String> bewegt,
  String? vor,
}) {
  final gezogen = bewegt.where(reihe.contains).toList();
  if (gezogen.isEmpty || (vor != null && gezogen.contains(vor))) {
    return const {};
  }
  final rest = [
    for (final id in reihe)
      if (!gezogen.contains(id)) id,
  ];
  final ziel = vor == null ? rest.length : rest.indexOf(vor);
  final neu = [...rest]..insertAll(ziel < 0 ? rest.length : ziel, gezogen);

  // Der schnelle Weg: Die Reihe trägt schon aufsteigende Stellen, und die
  // Nachbarn lassen Platz – dann bekommen nur die gezogenen eine neue.
  final ohneGezogene = [for (final id in rest) stellen[id]];
  final geordnet =
      ohneGezogene.every((s) => s != null) &&
      [
        for (var i = 1; i < ohneGezogene.length; i++)
          ohneGezogene[i]! > ohneGezogene[i - 1]!,
      ].every((ok) => ok);
  if (geordnet) {
    final start = ziel < 0 ? rest.length : ziel;
    final links = start == 0 ? null : stellen[rest[start - 1]];
    final rechts = start >= rest.length ? null : stellen[rest[start]];
    final unten = links ?? (rechts == null ? 0 : rechts - stellenAbstand);
    final oben = rechts ?? unten + stellenAbstand * (gezogen.length + 1);
    final schritt = (oben - unten) / (gezogen.length + 1);
    if (schritt > _engsterAbstand) {
      return {
        for (final (i, id) in gezogen.indexed)
          if (stellen[id] != unten + schritt * (i + 1))
            id: unten + schritt * (i + 1),
      };
    }
  }
  return durchnummeriert(neu, stellen);
}

/// Alle Einträge von [reihe] mit frischen, gleichmässig verteilten Stellen
/// – zurück nur, was sich gegenüber [stellen] ändert.
Map<String, double> durchnummeriert(
  List<String> reihe,
  Map<String, double?> stellen,
) => {
  for (final (i, id) in reihe.indexed)
    if (stellen[id] != (i + 1) * stellenAbstand) id: (i + 1) * stellenAbstand,
};

/// Die Stelle hinter der letzten aus [stellen] – für ein Album, das ans
/// Ende eines Ordners kommt.
double stelleAmEnde(Iterable<double?> stellen) {
  final da = stellen.whereType<double>();
  return da.isEmpty
      ? stellenAbstand
      : da.reduce((a, b) => a > b ? a : b) + stellenAbstand;
}
