/// Stichwortlisten im Textformat von Lightroom und dem „Controlled
/// Vocabulary Keyword Catalog“ (#511, angeregt von digiKam 8.8).
///
/// Das Format, wie Lightroom es schreibt und liest:
///
///     Orte
///     	Europa
///     		Paris
///     			{Lutetia}
///     [Personen]
///     	Anna
///
/// - je Zeile ein Begriff, die Hierarchie über führende Tabulatoren;
/// - `{…}` eine Zeile tiefer ist ein Synonym des Begriffs darüber;
/// - `[…]` ist ein Ordnungsbegriff, den Lightroom nicht in die Fotos
///   schreibt („Beim Export einschließen“ aus).
///
/// Photo Vault kennt nur flache Schlagwörter, keine Hierarchie und keine
/// Synonyme. Beim Einlesen wird deshalb jeder Begriff ein Schlagwort – auch
/// die Oberbegriffe, die Lightroom beim Export ohnehin mit in die Datei
/// schreibt. Ordnungsbegriffe und Synonyme werden gezählt, damit die
/// Oberfläche sagen kann, was nicht übernommen wurde.
library;

import 'dart:convert';

/// Ein Begriff aus einer Stichwortliste.
class Stichwort {
  const Stichwort(
    this.name, {
    this.oberbegriffe = const [],
    this.synonyme = const [],
    this.nurOrdnung = false,
  });

  final String name;

  /// Die Begriffe darüber, der oberste zuerst.
  final List<String> oberbegriffe;
  final List<String> synonyme;

  /// In eckigen Klammern: ein Ordnungsbegriff, der nicht ins Foto gehört.
  final bool nurOrdnung;
}

/// Liest eine Stichwortliste. Doppelte Begriffe zählen einmal (der erste
/// gewinnt) – Lightroom erlaubt „Paris“ unter Frankreich und unter Texas,
/// als flaches Schlagwort ist es dasselbe.
List<Stichwort> liesStichwortliste(String text) {
  if (text.startsWith('﻿')) text = text.substring(1);
  final ergebnis = <String, Stichwort>{};
  final kette = <String>[];
  String? letzter;
  var letzteTiefe = -1;
  for (final roh in text.split(RegExp(r'\r\n|\r|\n'))) {
    final zeile = roh.trimRight();
    if (zeile.trim().isEmpty) continue;
    var tiefe = 0;
    while (tiefe < zeile.length && zeile[tiefe] == '\t') {
      tiefe++;
    }
    final inhalt = zeile.substring(tiefe).trim();
    if (inhalt.startsWith('{') && inhalt.endsWith('}')) {
      // Ein Synonym gehört zum Begriff eine Ebene höher.
      final name = inhalt.substring(1, inhalt.length - 1).trim();
      final zu = letzter;
      if (name.isNotEmpty && zu != null && tiefe > letzteTiefe) {
        final s = ergebnis[zu]!;
        ergebnis[zu] = Stichwort(
          s.name,
          oberbegriffe: s.oberbegriffe,
          synonyme: [...s.synonyme, name],
          nurOrdnung: s.nurOrdnung,
        );
      }
      continue;
    }
    final ordnung = inhalt.startsWith('[') && inhalt.endsWith(']');
    final name = (ordnung ? inhalt.substring(1, inhalt.length - 1) : inhalt)
        .trim();
    if (name.isEmpty) continue;
    if (tiefe > kette.length) tiefe = kette.length;
    kette.length = tiefe;
    ergebnis.putIfAbsent(
      name,
      () => Stichwort(name, oberbegriffe: List.of(kette), nurOrdnung: ordnung),
    );
    kette.add(name);
    letzter = name;
    letzteTiefe = tiefe;
  }
  return ergebnis.values.toList();
}

/// Schreibt [namen] als flache Stichwortliste, alphabetisch und ohne
/// Doppelte. Lightroom, digiKam und Bridge lesen sie so ein.
///
/// Zeilenumbrüche und Tabulatoren in einem Namen würden die Liste
/// zerbrechen und werden zu Leerzeichen. Klammern am Anfang hiessen in
/// diesem Format etwas anderes; Photo Vault vergibt solche Namen nicht,
/// und ein importierter Ordnungsbegriff kommt ohne sie zurück.
String schreibeStichwortliste(Iterable<String> namen) {
  final sauber = <String>{
    for (final n in namen)
      if (n.replaceAll(RegExp(r'[\t\r\n]+'), ' ').trim() case final s
          when s.isNotEmpty)
        s,
  }.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return sauber.isEmpty ? '' : '${sauber.join('\n')}\n';
}

/// Macht aus den Bytes einer Stichwortliste Text. Lightroom schreibt
/// UTF-8, ältere Fassungen und andere Programme auch UTF-16 mit
/// Byte-Reihenfolge-Marke oder Latin-1. Was kein gültiges UTF-8 ist, wird
/// als Latin-1 gelesen – das geht immer und trifft bei westlichen Namen.
String dekodiereStichwortliste(List<int> bytes) {
  if (bytes.length >= 2) {
    final le = bytes[0] == 0xFF && bytes[1] == 0xFE;
    final be = bytes[0] == 0xFE && bytes[1] == 0xFF;
    if (le || be) {
      final einheiten = <int>[
        for (var i = 2; i + 1 < bytes.length; i += 2)
          le ? bytes[i] | bytes[i + 1] << 8 : bytes[i] << 8 | bytes[i + 1],
      ];
      return String.fromCharCodes(einheiten);
    }
  }
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}
