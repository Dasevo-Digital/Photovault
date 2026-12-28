/// Die globale Suche der Befehlspalette (#728): ⌘K findet nicht nur
/// Bereiche, sondern auch Personen, Alben, Orte, Reisen und Schlagwörter.
///
/// Rein und ohne Flutter: Was gefunden wird und in welcher Reihenfolge,
/// lässt sich so ohne Oberfläche prüfen. Die Weboberfläche rechnet nach
/// denselben Regeln (`paletteTreffer` in `packages/server/web/app.js`).
library;

/// Wonach ein Eintrag der Palette verlangt.
enum Fundart { befehl, person, album, ort, reise, schlagwort, satz }

/// Ein Eintrag der Palette – ein Bereich der App oder etwas aus der
/// Bibliothek.
class Fund {
  const Fund(this.art, this.titel, {this.unterzeile, this.wert});

  final Fundart art;
  final String titel;
  final String? unterzeile;

  /// Was zum Öffnen gebraucht wird: die Nummer des Bereichs, die Person,
  /// das Album, die Reise … Die Palette selbst sieht nicht hinein.
  final Object? wert;
}

/// Die Präfixe, die die Suche auf eine Art beschränken.
const palettenpraefixe = {
  '@': Fundart.person,
  '#': Fundart.schlagwort,
  '/': Fundart.album,
  '>': Fundart.befehl,
};

/// In dieser Reihenfolge stehen die Gruppen; die Satzsuche kommt zuletzt.
const fundreihenfolge = [
  Fundart.befehl,
  Fundart.person,
  Fundart.album,
  Fundart.ort,
  Fundart.reise,
  Fundart.schlagwort,
];

/// [eingabe] ohne ihr Präfix, und auf welche Art es die Suche beschränkt.
({Fundart? nur, String text}) zerlegePaletteneingabe(String eingabe) {
  final e = eingabe.trimLeft();
  if (e.isNotEmpty) {
    final art = palettenpraefixe[e[0]];
    if (art != null) return (nur: art, text: e.substring(1).trim());
  }
  return (nur: null, text: e.trim());
}

const _gefaltet = {
  'ä': 'a', 'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'å': 'a', //
  'ö': 'o', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ø': 'o', //
  'ü': 'u', 'ù': 'u', 'ú': 'u', 'û': 'u', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', //
  'ç': 'c', 'ñ': 'n', 'ß': 'ss',
};

/// Klein und ohne Akzente: „Zürich“ findet man auch mit „zur“.
String paletteFalte(String s) {
  final klein = s.toLowerCase();
  final aus = StringBuffer();
  for (final z in klein.split('')) {
    aus.write(_gefaltet[z] ?? z);
  }
  return aus.toString();
}

/// Wie gut [titel] zu [nadel] passt (beide gefaltet): 0 am Anfang, 1 am
/// Anfang eines Wortes, 2 irgendwo; `null`, wenn gar nicht.
int? _rang(String titel, String nadel) {
  final i = titel.indexOf(nadel);
  if (i < 0) return null;
  if (i == 0) return 0;
  for (final m in _wortgrenze.allMatches(titel)) {
    if (titel.startsWith(nadel, m.end)) return 1;
  }
  return 2;
}

final _wortgrenze = RegExp(r'[\s\-_.,/(]');

/// Was zu [eingabe] passt, nach [fundreihenfolge] gruppiert.
///
/// Ohne Eingabe nur die Befehle, wie bisher. Mit einem Präfix nur dessen
/// Art, dann auch ohne weiteren Text alles davon. Sonst je Art höchstens
/// [jeArt] Treffer – zuerst die, die mit der Eingabe beginnen, dann die
/// mit einem Wort, das damit beginnt, dann der Rest, jeweils in der
/// Reihenfolge von [kandidaten]. Zuletzt die Satzsuche mit dem ganzen Text.
List<Fund> paletteTreffer(
  String eingabe,
  List<Fund> kandidaten, {
  int jeArt = 5,
  int nurEineArt = 60,
}) {
  final (:nur, :text) = zerlegePaletteneingabe(eingabe);
  final nadel = paletteFalte(text);
  if (nur == null && nadel.isEmpty) {
    return [
      for (final k in kandidaten)
        if (k.art == Fundart.befehl) k,
    ];
  }
  final aus = <Fund>[];
  for (final art in fundreihenfolge) {
    if (nur != null && art != nur) continue;
    final passend = <(int, int, Fund)>[];
    for (var i = 0; i < kandidaten.length; i++) {
      final k = kandidaten[i];
      if (k.art != art) continue;
      final r = _rang(paletteFalte(k.titel), nadel);
      if (r != null) passend.add((r, i, k));
    }
    passend.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
    aus.addAll(passend.take(nur == null ? jeArt : nurEineArt).map((p) => p.$3));
  }
  if (nur == null && text.isNotEmpty) {
    aus.add(Fund(Fundart.satz, text, wert: text));
  }
  return aus;
}
