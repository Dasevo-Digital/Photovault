/// Was der Name eines Ordners über seine Fotos sagt (#599).
///
/// Viele Sammlungen sind von Hand geordnet, lange bevor eine Fotoverwaltung
/// sie sah: `2003/12 Weihnachten bei Oma/`, `1998-07 Gardasee`,
/// `Hochzeit Anna 2011`. Der Import las bisher nur die Dateinamen (siehe
/// `namensdatum.dart`) – der Ordner, in dem jemand Jahre zuvor Anlass und
/// Zeit festgehalten hatte, ging verloren.
///
/// Erkannt wird ein **Titel** (der Name ohne die Zeitangabe) und eine
/// **Zeitspanne** (Jahr, Monat oder Tag, aus dem Ordner selbst oder seinen
/// Eltern). Beides ist nur ein Vorschlag im Importplan; angelegt wird
/// nichts, was niemand angehakt hat.
library;

import 'package:path/path.dart' as p;

import 'aufnahme_datierung.dart';

/// Ein Vorschlag aus einem Ordnernamen.
class Ordnervorschlag {
  const Ordnervorschlag({
    required this.ordner,
    required this.titel,
    required this.datierung,
  });

  /// Der Ordner, wie er auf der Platte heisst (voller Pfad).
  final String ordner;

  /// Der Anlass – als Album- und Schlagwortname; `null`, wenn der Name nur
  /// eine Zeitangabe ist („2003“, „2003-12“).
  final String? titel;

  /// Die Zeitspanne; `null`, wenn kein Teil des Pfades eine nennt.
  final AufnahmeDatierung? datierung;

  bool get leer => titel == null && datierung == null;
}

const _monate = {
  // Ohne „jan“ und „mar“: Das sind auch Vornamen („Jan Geburtstag“).
  'januar': 1, 'january': 1, //
  'februar': 2, 'feb': 2, 'february': 2,
  'märz': 3, 'maerz': 3, 'march': 3,
  'april': 4, 'apr': 4,
  'mai': 5, 'may': 5,
  'juni': 6, 'jun': 6, 'june': 6,
  'juli': 7, 'jul': 7, 'july': 7,
  'august': 8, 'aug': 8,
  'september': 9, 'sep': 9, 'sept': 9,
  'oktober': 10, 'okt': 10, 'october': 10, 'oct': 10,
  'november': 11, 'nov': 11,
  'dezember': 12, 'dez': 12, 'december': 12, 'dec': 12,
};

/// Namen, die ein Gerät oder Programm vergibt – sie sagen nichts über die
/// Fotos und taugen nicht als Album.
final _technisch = RegExp(
  r'^(dcim|\d{3}[a-z_]*|\d{3}_?\d{4}|camera|kamera|camera roll|aufnahmen|'
  r'pictures|photos|fotos|bilder|images|img|import|importe|export|'
  r'downloads?|desktop|schreibtisch|neuer ordner|new folder|unbenannt|'
  r'untitled|whatsapp( images)?|screenshots?|bildschirmfotos|sd|sdcard|'
  r'misc|sonstiges|diverses|temp|tmp|backup|sicherung|all|alle)$',
);

final _jahr = RegExp(r'(?<!\d)((?:19|20)\d\d)(?!\d)');

/// Jahr-Monat(-Tag) in den üblichen Schreibweisen: `2003-12`, `2003_12_24`,
/// `2003.12.24`, `20031224`.
final _jmt = RegExp(
  r'(?<!\d)((?:19|20)\d\d)[-_. ]?(0[1-9]|1[0-2])(?:[-_. ]?(0[1-9]|[12]\d|3[01]))?(?!\d)',
);

/// Tag.Monat.Jahr, wie man es in Deutschland schreibt: `24.12.2003`.
final _tmj = RegExp(
  r'(?<!\d)(0?[1-9]|[12]\d|3[01])\.(0?[1-9]|1[0-2])\.((?:19|20)\d\d)(?!\d)',
);

/// Liest [ordner] (ein Pfad) und, falls nötig, bis zu zwei Elternordner.
/// [wurzel]: über diesen Ordner hinaus wird nicht gelesen (die gewählte
/// Quelle selbst zählt mit).
Ordnervorschlag ordnervorschlagAus(String ordner, {String? wurzel}) {
  final teile = <String>[];
  var aktuell = p.normalize(ordner);
  for (var i = 0; i < 3; i++) {
    final name = p.basename(aktuell);
    if (name.isEmpty || name == p.separator || name == '.') break;
    teile.add(name);
    if (wurzel != null && p.equals(aktuell, wurzel)) break;
    final eltern = p.dirname(aktuell);
    if (eltern == aktuell) break;
    aktuell = eltern;
  }
  if (teile.isEmpty) {
    return Ordnervorschlag(ordner: ordner, titel: null, datierung: null);
  }

  final eigener = _lies(teile.first);
  var jahr = eigener.jahr, monat = eigener.monat, tag = eigener.tag;
  // Fehlt dem Ordner selbst etwas, ergänzen die Eltern: `2003/12 Weihnachten`
  // – der Monat steht im Namen, das Jahr eine Ebene höher.
  for (final name in teile.skip(1)) {
    final e = _lies(name);
    if (jahr == null && e.jahr != null) {
      jahr = e.jahr;
      monat ??= e.monat;
      if (monat == e.monat) tag ??= e.tag;
    } else if (jahr != null && jahr == e.jahr && monat == null) {
      monat = e.monat;
    }
  }
  // Ein nackter Monat („12 Weihnachten“) ohne Jahr ist keiner.
  if (jahr == null) {
    monat = null;
    tag = null;
  }

  AufnahmeDatierung? datierung;
  // Der Ordnername selbst, in keiner Sprache: Die Quelle („aus dem
  // Dateinamen“) übersetzt die Anzeige.
  final hinweis = _kuerze(teile.first);
  try {
    if (jahr != null &&
        monat != null &&
        tag != null &&
        DateTime.utc(jahr, monat, tag).day != tag) {
      datierung = null; // 31.02.: DateTime rollte sonst in den März
    } else if (jahr != null && monat != null && tag != null) {
      datierung = AufnahmeDatierung.tag(
        DateTime.utc(jahr, monat, tag),
        quelle: Datierungsquelle.dateiname,
        hinweis: hinweis,
      );
    } else if (jahr != null && monat != null) {
      datierung = AufnahmeDatierung.monat(
        jahr,
        monat,
        quelle: Datierungsquelle.dateiname,
        hinweis: hinweis,
      );
    } else if (jahr != null) {
      datierung = AufnahmeDatierung.jahr(
        jahr,
        quelle: Datierungsquelle.dateiname,
        hinweis: hinweis,
      );
    }
  } on FormatException {
    datierung = null; // 31.02. und dergleichen
  }
  final titel = eigener.titel;
  return Ordnervorschlag(
    ordner: ordner,
    titel: titel == null || _technisch.hasMatch(titel.toLowerCase())
        ? null
        : titel,
    datierung: datierung,
  );
}

String _kuerze(String text) =>
    text.length <= 160 ? text : '${text.substring(0, 157)}…';

typedef _Gelesen = ({int? jahr, int? monat, int? tag, String? titel});

_Gelesen _lies(String name) {
  var rest = name;
  int? jahr, monat, tag;
  if (_tmj.firstMatch(rest) case final m?) {
    tag = int.parse(m[1]!);
    monat = int.parse(m[2]!);
    jahr = int.parse(m[3]!);
    rest = rest.replaceRange(m.start, m.end, ' ');
  } else if (_jmt.firstMatch(rest) case final m?) {
    jahr = int.parse(m[1]!);
    monat = int.parse(m[2]!);
    tag = m[3] == null ? null : int.parse(m[3]!);
    rest = rest.replaceRange(m.start, m.end, ' ');
  } else if (_jahr.firstMatch(rest) case final m?) {
    jahr = int.parse(m[1]!);
    rest = rest.replaceRange(m.start, m.end, ' ');
  }
  // Ein Monat als Zahl vorn („12 Weihnachten“, „12-Weihnachten“) – nur,
  // wenn sonst kein Monat da ist; das Jahr kommt dann vom Elternordner.
  if (monat == null) {
    if (RegExp(r'^\s*(0?[1-9]|1[0-2])(?:[ ._-]+|$)').firstMatch(rest)
        case final m?) {
      monat = int.parse(m[1]!);
      rest = rest.substring(m.end);
    }
  }
  // Ein Monat als Wort („Juli 1998 Gardasee“, „Weihnachten Dezember“).
  if (monat == null) {
    for (final wort in RegExp(r'[A-Za-zÄÖÜäöüß]+').allMatches(rest)) {
      final m = _monate[wort[0]!.toLowerCase()];
      if (m != null && wort[0]!.length >= 3) {
        monat = m;
        rest = rest.replaceRange(wort.start, wort.end, ' ');
        break;
      }
    }
  }
  final titel = rest
      .replaceAll(RegExp(r'[_]+'), ' ')
      .replaceAll(RegExp(r'^[\s\-–.,:;()\[\]]+|[\s\-–.,:;()\[\]]+$'), '')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();
  return (
    jahr: jahr,
    monat: monat,
    tag: tag,
    // Ein Titel braucht mindestens einen Buchstaben.
    titel: RegExp(r'[A-Za-zÄÖÜäöüß]').hasMatch(titel) ? titel : null,
  );
}
