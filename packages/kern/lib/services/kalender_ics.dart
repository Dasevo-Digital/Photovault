/// **Kalender lesen** (#763): VEVENT aus einer ICS-Datei (RFC 5545) – so,
/// wie Familienkalender sie ausgeben, als Datei oder als Abo-Adresse.
///
/// Kein vollständiger Leser, sondern einer für das, was Fotos einen Namen
/// gibt:
///
/// * **ganztägige** und **mehrtägige** Termine (`VALUE=DATE`, `DTEND`
///   ausschliesslich, sonst `DURATION`),
/// * Zeiten in **UTC**, **ohne Zone** (Ortszeit) und mit **`TZID`** – über
///   die `VTIMEZONE`, die jeder gängige Kalender mitschickt. Fehlt sie,
///   gilt die Zeit als Ortszeit: Familienkalender und Fotos liegen fast
///   immer in derselben Zone,
/// * **jährliche** Wiederholung (`RRULE:FREQ=YEARLY`), auch „zweiter
///   Sonntag im Mai“, samt `EXDATE` und geänderten Einzelterminen
///   (`RECURRENCE-ID`).
///
/// Was täglich, wöchentlich oder monatlich wiederkehrt, ist Alltag und
/// bleibt draussen (siehe [Jahresregel]), ebenso abgesagte Termine.
library;

import 'kalendertermine.dart';

/// Was in einer ICS-Datei stand.
class Kalenderdatei {
  const Kalenderdatei({
    this.name,
    required this.eintraege,
    this.uebergangen = 0,
  });

  /// Der Name, den der Kalender sich selbst gibt (`X-WR-CALNAME`).
  final String? name;
  final List<Kalendereintrag> eintraege;

  /// Wie viele Termine nicht übernommen wurden: abgesagt, Alltagsreihen,
  /// unlesbar.
  final int uebergangen;
}

/// Der Text ist kein Kalender.
class KeinKalender implements Exception {
  const KeinKalender();

  @override
  String toString() => 'pv_kalender_kein_kalender';
}

/// So viele Einträge übernimmt ein Kalender höchstens.
const kalenderHoechstensEintraege = 20000;

/// So lang darf ein Titel sein.
const kalenderTitelHoechstens = 200;

/// Liest [text] (eine ICS-Datei). Wirft [KeinKalender], wenn es keine ist.
Kalenderdatei leseKalender(String text) {
  final zeilen = _entfalte(text);
  if (!zeilen.any(
    (z) => z.name == 'BEGIN' && z.wert.toUpperCase() == 'VCALENDAR',
  )) {
    throw const KeinKalender();
  }

  String? name;
  final zonen = <String, _Zeitzone>{};
  final ereignisse = <List<_Zeile>>[];
  final stapel = <String>[];
  List<_Zeile>? ereignis;
  _Zeitzone? zone;
  _Zonenteil? teil;

  for (final z in zeilen) {
    if (z.name == 'BEGIN') {
      final art = z.wert.trim().toUpperCase();
      stapel.add(art);
      if (art == 'VEVENT' && ereignis == null) ereignis = [];
      if (art == 'VTIMEZONE') zone = _Zeitzone();
      if ((art == 'STANDARD' || art == 'DAYLIGHT') && zone != null) {
        teil = _Zonenteil();
      }
      continue;
    }
    if (z.name == 'END') {
      final art = z.wert.trim().toUpperCase();
      final i = stapel.lastIndexOf(art);
      if (i >= 0) stapel.removeRange(i, stapel.length);
      if (art == 'VEVENT' && ereignis != null && !stapel.contains('VEVENT')) {
        ereignisse.add(ereignis);
        ereignis = null;
      } else if ((art == 'STANDARD' || art == 'DAYLIGHT') && teil != null) {
        if (teil.gueltig) zone?.teile.add(teil);
        teil = null;
      } else if (art == 'VTIMEZONE' && zone != null) {
        if (zone.id case final id? when zone.teile.isNotEmpty) zonen[id] = zone;
        zone = null;
      }
      continue;
    }
    final innen = stapel.isEmpty ? '' : stapel.last;
    if (innen == 'VCALENDAR' && z.name == 'X-WR-CALNAME') {
      name = _klartext(z.wert);
    } else if (innen == 'VEVENT') {
      ereignis?.add(z);
    } else if (innen == 'VTIMEZONE' && z.name == 'TZID') {
      zone?.id = z.wert.trim();
    } else if ((innen == 'STANDARD' || innen == 'DAYLIGHT') && teil != null) {
      switch (z.name) {
        case 'DTSTART':
          teil.beginn = _wanduhr(z.wert);
        case 'TZOFFSETFROM':
          teil.von = _versatz(z.wert);
        case 'TZOFFSETTO':
          teil.zu = _versatz(z.wert);
        case 'RRULE':
          teil.regel = _Regel.lies(z.wert);
        case 'RDATE':
          for (final w in z.wert.split(',')) {
            if (_wanduhr(w) case final d?) teil.weitere.add(d);
          }
      }
    }
  }

  // Erst alle lesen, dann zuordnen: Ein geänderter Einzeltermin
  // (RECURRENCE-ID) kann vor seiner Reihe stehen.
  final gelesen = <_Ereignis>[];
  var uebergangen = 0;
  for (final e in ereignisse) {
    final g = _Ereignis.lies(e, zonen);
    if (g == null) {
      uebergangen++;
    } else {
      gelesen.add(g);
    }
  }
  final reihen = <String, _Ereignis>{
    for (final g in gelesen)
      if (g.aenderungVon == null && g.uid.isNotEmpty) g.uid: g,
  };
  final eintraege = <Kalendereintrag>[];
  final ausnahmen = <String, List<DateTime>>{};
  for (final g in gelesen) {
    if (g.aenderungVon case final tag?) {
      final reihe = reihen[g.uid];
      if (reihe != null) {
        ausnahmen.putIfAbsent(g.uid, () => []).add(tag);
        // Eine geänderte Folge einer Alltagsreihe bleibt so draussen wie
        // die Reihe selbst.
        if (reihe.alltag) {
          uebergangen++;
          continue;
        }
      }
    }
    if (g.abgesagt || g.alltag) {
      uebergangen++;
      continue;
    }
    if (eintraege.length >= kalenderHoechstensEintraege) {
      uebergangen++;
      continue;
    }
    eintraege.add(g.eintrag);
  }
  return Kalenderdatei(
    name: name == null || name.isEmpty ? null : name,
    eintraege: [
      for (final e in eintraege)
        if (e.jaehrlich != null && ausnahmen[e.uid] != null)
          Kalendereintrag(
            uid: e.uid,
            titel: e.titel,
            beginn: e.beginn,
            ende: e.ende,
            ganztaegig: e.ganztaegig,
            jaehrlich: e.jaehrlich,
            ausnahmen: [...e.ausnahmen, ...ausnahmen[e.uid]!],
          )
        else
          e,
    ],
    uebergangen: uebergangen,
  );
}

/// Eine Inhaltszeile: Name, Parameter (Namen gross) und Wert.
class _Zeile {
  const _Zeile(this.name, this.parameter, this.wert);

  final String name;
  final Map<String, String> parameter;
  final String wert;

  /// Liest `NAME;PARAM=WERT;PARAM2="a:b":WERT`; `null`, wenn kein
  /// Doppelpunkt ausserhalb von Anführungszeichen steht.
  static _Zeile? lies(String zeile) {
    var inZitat = false;
    final teile = <String>[];
    final b = StringBuffer();
    for (var i = 0; i < zeile.length; i++) {
      final c = zeile[i];
      if (c == '"') {
        inZitat = !inZitat;
        b.write(c);
      } else if (!inZitat && c == ';') {
        teile.add(b.toString());
        b.clear();
      } else if (!inZitat && c == ':') {
        teile.add(b.toString());
        final parameter = <String, String>{};
        for (final p in teile.skip(1)) {
          final gleich = p.indexOf('=');
          if (gleich <= 0) continue;
          var w = p.substring(gleich + 1);
          if (w.length >= 2 && w.startsWith('"') && w.endsWith('"')) {
            w = w.substring(1, w.length - 1);
          }
          parameter[p.substring(0, gleich).trim().toUpperCase()] = w;
        }
        return _Zeile(
          teile.first.trim().toUpperCase(),
          parameter,
          zeile.substring(i + 1),
        );
      } else {
        b.write(c);
      }
    }
    return null;
  }
}

/// Die Zeilen von [text], gefaltete Zeilen wieder zusammengesetzt
/// (RFC 5545, 3.1: eine Zeile, die mit Leerzeichen oder Tab beginnt,
/// setzt die vorige fort).
List<_Zeile> _entfalte(String text) {
  final roh = (text.startsWith('\uFEFF') ? text.substring(1) : text).split(
    RegExp(r'\r\n|\n|\r'),
  );
  final zusammen = <String>[];
  for (final z in roh) {
    if ((z.startsWith(' ') || z.startsWith('\t')) && zusammen.isNotEmpty) {
      zusammen[zusammen.length - 1] += z.substring(1);
    } else if (z.isNotEmpty) {
      zusammen.add(z);
    }
  }
  return [for (final z in zusammen) ?_Zeile.lies(z)];
}

/// Ein Textwert ohne Maskierung, Zeilenumbrüche als Leerzeichen.
String _klartext(String w) {
  final b = StringBuffer();
  for (var i = 0; i < w.length; i++) {
    final c = w[i];
    if (c == r'\' && i + 1 < w.length) {
      final n = w[++i];
      b.write(n == 'n' || n == 'N' ? ' ' : n);
    } else {
      b.write(c);
    }
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

final _datum = RegExp(r'^(\d{4})(\d{2})(\d{2})$');
final _datumZeit = RegExp(
  r'^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})?(Z)?$',
);

/// Eine Zeit als Wanduhr – in UTC kodiert, damit keine Ortszeit
/// hineinrechnet. `null`, wenn [w] keine ist.
DateTime? _wanduhr(String w) {
  final s = w.trim().toUpperCase();
  final d = _datum.firstMatch(s);
  if (d != null) {
    return DateTime.utc(
      int.parse(d.group(1)!),
      int.parse(d.group(2)!),
      int.parse(d.group(3)!),
    );
  }
  final m = _datumZeit.firstMatch(s);
  if (m == null) return null;
  return DateTime.utc(
    int.parse(m.group(1)!),
    int.parse(m.group(2)!),
    int.parse(m.group(3)!),
    int.parse(m.group(4)!),
    int.parse(m.group(5)!),
    int.parse(m.group(6) ?? '0'),
  );
}

/// `+0100`, `-0430`, `+010000` als Dauer.
Duration? _versatz(String w) {
  final m = RegExp(r'^([+-])(\d{2})(\d{2})(\d{2})?$').firstMatch(w.trim());
  if (m == null) return null;
  final d = Duration(
    hours: int.parse(m.group(2)!),
    minutes: int.parse(m.group(3)!),
    seconds: int.parse(m.group(4) ?? '0'),
  );
  return m.group(1) == '-' ? -d : d;
}

/// `P1D`, `PT2H30M`, `P1W` als Dauer.
Duration? _dauer(String w) {
  final m = RegExp(
    r'^([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$',
  ).firstMatch(w.trim().toUpperCase());
  if (m == null) return null;
  int teil(int i) => int.parse(m.group(i) ?? '0');
  final d = Duration(
    days: teil(2) * 7 + teil(3),
    hours: teil(4),
    minutes: teil(5),
    seconds: teil(6),
  );
  return m.group(1) == '-' ? -d : d;
}

const _wochentage = {
  'MO': DateTime.monday,
  'TU': DateTime.tuesday,
  'WE': DateTime.wednesday,
  'TH': DateTime.thursday,
  'FR': DateTime.friday,
  'SA': DateTime.saturday,
  'SU': DateTime.sunday,
};

/// Eine `RRULE`, so weit sie hier gebraucht wird.
class _Regel {
  _Regel(this.frequenz);

  final String frequenz;
  var intervall = 1;
  int? anzahl;
  String? bis;
  final monate = <int>[];
  final monatstage = <int>[];
  final tage = <({int? nummer, int tag})>[];

  /// Ob die Regel mehr verlangt, als hier gelesen wird (`BYSETPOS`,
  /// `BYWEEKNO` …).
  var sonstiges = false;

  static _Regel? lies(String w) {
    final teile = <String, String>{};
    for (final t in w.split(';')) {
      final i = t.indexOf('=');
      if (i > 0) {
        teile[t.substring(0, i).trim().toUpperCase()] = t
            .substring(i + 1)
            .trim();
      }
    }
    final frequenz = teile['FREQ']?.toUpperCase();
    if (frequenz == null) return null;
    final r = _Regel(frequenz);
    for (final e in teile.entries) {
      switch (e.key) {
        case 'FREQ' || 'WKST':
          break;
        case 'INTERVAL':
          r.intervall = (int.tryParse(e.value) ?? 1).clamp(1, 1000);
        case 'COUNT':
          r.anzahl = int.tryParse(e.value);
        case 'UNTIL':
          r.bis = e.value;
        case 'BYMONTH':
          for (final m in e.value.split(',')) {
            final n = int.tryParse(m.trim());
            if (n == null || n < 1 || n > 12) {
              r.sonstiges = true;
            } else {
              r.monate.add(n);
            }
          }
        case 'BYMONTHDAY':
          for (final m in e.value.split(',')) {
            final n = int.tryParse(m.trim());
            if (n == null || n < 1 || n > 31) {
              r.sonstiges = true;
            } else {
              r.monatstage.add(n);
            }
          }
        case 'BYDAY':
          for (final t in e.value.split(',')) {
            final m = RegExp(
              r'^([+-]?\d{1,2})?(MO|TU|WE|TH|FR|SA|SU)$',
            ).firstMatch(t.trim().toUpperCase());
            if (m == null) {
              r.sonstiges = true;
              continue;
            }
            final nummer = m.group(1) == null ? null : int.parse(m.group(1)!);
            if (nummer != null && (nummer == 0 || nummer.abs() > 5)) {
              r.sonstiges = true;
              continue;
            }
            r.tage.add((nummer: nummer, tag: _wochentage[m.group(2)!]!));
          }
        default:
          r.sonstiges = true;
      }
    }
    return r;
  }

  /// Der Tag dieser Regel im [jahr], wenn sie eine jährliche Regel ist,
  /// die sich auf einen Tag festlegt; sonst der Tag von [beginn] im [jahr].
  DateTime? tagIm(int jahr, DateTime beginn) {
    final monat = monate.isEmpty ? beginn.month : monate.first;
    if (tage.length == 1) {
      final t = tage.single;
      if (t.nummer != null) {
        return nterWochentag(jahr, monat, t.nummer!, t.tag);
      }
      // `BYMONTHDAY=8,9,…,14;BYDAY=SU`: der erste passende Tag der Liste –
      // so schrieben ältere Kalender „zweiter Sonntag“.
      final kandidaten = (monatstage.isEmpty ? [1] : monatstage.toList())
        ..sort();
      for (final d in kandidaten) {
        final k = DateTime.utc(jahr, monat, d);
        if (k.month == monat && k.weekday == t.tag) return k;
      }
      return null;
    }
    final d = DateTime.utc(jahr, monat, beginn.day);
    return d.month == monat ? d : null;
  }
}

/// Ein Abschnitt einer `VTIMEZONE` (STANDARD oder DAYLIGHT).
class _Zonenteil {
  DateTime? beginn;
  Duration? von;
  Duration? zu;
  _Regel? regel;
  final weitere = <DateTime>[];

  bool get gueltig => beginn != null && zu != null;

  /// Die Übergänge, die bis [wand] in Frage kommen – als Wanduhr.
  Iterable<DateTime> uebergaengeBis(DateTime wand) sync* {
    final b = beginn!;
    if (!b.isAfter(wand)) yield b;
    for (final w in weitere) {
      if (!w.isAfter(wand)) yield w;
    }
    final r = regel;
    if (r == null || r.frequenz != 'YEARLY') return;
    final bis = r.bis == null ? null : _wanduhr(r.bis!);
    for (final jahr in [wand.year - 1, wand.year]) {
      if (jahr <= b.year) continue;
      final tag = r.tagIm(jahr, b);
      if (tag == null) continue;
      final u = DateTime.utc(
        tag.year,
        tag.month,
        tag.day,
        b.hour,
        b.minute,
        b.second,
      );
      if (bis != null && u.isAfter(bis)) continue;
      if (!u.isAfter(wand)) yield u;
    }
  }
}

/// Eine `VTIMEZONE`: welcher Versatz zu welcher Wanduhr gilt.
class _Zeitzone {
  String? id;
  final teile = <_Zonenteil>[];

  /// Der Versatz zu UTC, der zur Wanduhr [wand] gilt: der des letzten
  /// Übergangs davor.
  Duration versatz(DateTime wand) {
    DateTime? zuletzt;
    Duration? gilt;
    for (final t in teile) {
      for (final u in t.uebergaengeBis(wand)) {
        if (zuletzt == null || u.isAfter(zuletzt)) {
          zuletzt = u;
          gilt = t.zu;
        }
      }
    }
    return gilt ?? teile.first.von ?? teile.first.zu!;
  }
}

/// Eine Zeit aus `DTSTART`, `DTEND`, `EXDATE` oder `UNTIL`: ganztägig als
/// lokaler Tag, sonst als Zeitpunkt in Ortszeit.
({DateTime zeit, bool ganz})? _zeit(
  String wert,
  Map<String, String> parameter,
  Map<String, _Zeitzone> zonen,
) {
  final s = wert.trim().toUpperCase();
  final d = _datum.firstMatch(s);
  if (d != null || parameter['VALUE']?.toUpperCase() == 'DATE') {
    final w = _wanduhr(s.length >= 8 ? s.substring(0, 8) : s);
    if (w == null) return null;
    return (zeit: DateTime(w.year, w.month, w.day), ganz: true);
  }
  final m = _datumZeit.firstMatch(s);
  final w = _wanduhr(s);
  if (m == null || w == null) return null;
  if (m.group(7) == 'Z') return (zeit: w.toLocal(), ganz: false);
  var tzid = parameter['TZID']?.trim();
  if (tzid != null && tzid.startsWith('/')) tzid = tzid.substring(1);
  final zone = tzid == null ? null : zonen[tzid];
  if (zone != null) {
    return (zeit: w.subtract(zone.versatz(w)).toLocal(), ganz: false);
  }
  if (tzid != null &&
      RegExp(
        r'^(Etc/)?(UTC|GMT|Z|Zulu|UCT)$',
        caseSensitive: false,
      ).hasMatch(tzid)) {
    return (zeit: w.toLocal(), ganz: false);
  }
  // Ohne Zone oder mit einer, die die Datei nicht beschreibt: Ortszeit.
  return (
    zeit: DateTime(w.year, w.month, w.day, w.hour, w.minute, w.second),
    ganz: false,
  );
}

/// Ein gelesener VEVENT.
class _Ereignis {
  _Ereignis({
    required this.uid,
    required this.eintrag,
    required this.abgesagt,
    required this.alltag,
    this.aenderungVon,
  });

  final String uid;
  final Kalendereintrag eintrag;
  final bool abgesagt;

  /// Eine Reihe, die nicht jährlich ist (oder deren Regel hier nicht
  /// lesbar ist).
  final bool alltag;

  /// Der Tag der Folge, die dieser Termin ersetzt (`RECURRENCE-ID`).
  final DateTime? aenderungVon;

  static _Ereignis? lies(List<_Zeile> zeilen, Map<String, _Zeitzone> zonen) {
    _Zeile? eins(String name) =>
        zeilen.where((z) => z.name == name).firstOrNull;
    final start = eins('DTSTART');
    if (start == null) return null;
    final beginn = _zeit(start.wert, start.parameter, zonen);
    if (beginn == null) return null;
    final titel = _klartext(eins('SUMMARY')?.wert ?? '');
    final uid = (eins('UID')?.wert ?? '').trim();

    DateTime? ende;
    if (eins('DTEND') case final e?) {
      ende = _zeit(e.wert, e.parameter, zonen)?.zeit;
    } else if (eins('DURATION') case final d?) {
      final dauer = _dauer(d.wert);
      if (dauer != null && !dauer.isNegative) {
        ende = beginn.ganz
            ? DateTime(
                beginn.zeit.year,
                beginn.zeit.month,
                beginn.zeit.day + dauer.inDays,
              )
            : beginn.zeit.add(dauer);
      }
    }
    if (beginn.ganz && ende != null) {
      ende = DateTime(ende.year, ende.month, ende.day);
    }
    if (ende == null || !ende.isAfter(beginn.zeit)) {
      // Ohne Ende: ganztägig ein Tag (RFC 5545); mit Uhrzeit eine Stunde
      // statt eines Augenblicks – ein Termin ohne Dauer fände kein Foto.
      ende = beginn.ganz
          ? DateTime(beginn.zeit.year, beginn.zeit.month, beginn.zeit.day + 1)
          : beginn.zeit.add(const Duration(hours: 1));
    }

    Jahresregel? jaehrlich;
    var alltag = false;
    if (eins('RRULE') case final r?) {
      final regel = _Regel.lies(r.wert);
      jaehrlich = regel == null ? null : _jahresregel(regel, beginn, zonen);
      alltag = jaehrlich == null;
    }

    final ausnahmen = <DateTime>[
      for (final z in zeilen)
        if (z.name == 'EXDATE')
          for (final w in z.wert.split(','))
            if (_zeit(w, z.parameter, zonen) case final t?)
              DateTime(t.zeit.year, t.zeit.month, t.zeit.day),
    ];

    DateTime? aenderungVon;
    if (eins('RECURRENCE-ID') case final r?) {
      if (_zeit(r.wert, r.parameter, zonen) case final t?) {
        aenderungVon = DateTime(t.zeit.year, t.zeit.month, t.zeit.day);
      }
    }

    return _Ereignis(
      uid: uid,
      abgesagt:
          (eins('STATUS')?.wert ?? '').trim().toUpperCase() == 'CANCELLED',
      alltag: alltag,
      aenderungVon: aenderungVon,
      eintrag: Kalendereintrag(
        uid: uid,
        titel: titel.length > kalenderTitelHoechstens
            ? titel.substring(0, kalenderTitelHoechstens).trim()
            : titel,
        beginn: beginn.zeit,
        ende: ende,
        ganztaegig: beginn.ganz,
        jaehrlich: jaehrlich,
        ausnahmen: ausnahmen,
      ),
    );
  }

  /// Die Regel als [Jahresregel] – `null`, wenn sie nicht jährlich ist
  /// oder mehr verlangt, als sich hier abbilden lässt.
  static Jahresregel? _jahresregel(
    _Regel r,
    ({DateTime zeit, bool ganz}) beginn,
    Map<String, _Zeitzone> zonen,
  ) {
    if (r.frequenz != 'YEARLY' || r.sonstiges || r.monate.length > 1) {
      return null;
    }
    final b = beginn.zeit;
    DateTime? bis;
    if (r.bis case final u?) {
      final t = _zeit(u, const {}, zonen);
      if (t == null) return null;
      // Ein Tag als Grenze schliesst den ganzen Tag ein.
      bis = t.ganz
          ? DateTime(
              t.zeit.year,
              t.zeit.month,
              t.zeit.day + 1,
            ).subtract(const Duration(microseconds: 1))
          : t.zeit;
    }
    final monat = r.monate.isEmpty ? null : r.monate.single;
    if (r.tage.isEmpty) {
      if (monat != null && monat != b.month) return null;
      if (r.monatstage.isNotEmpty &&
          (r.monatstage.length > 1 || r.monatstage.single != b.day)) {
        return null;
      }
      return Jahresregel(intervall: r.intervall, anzahl: r.anzahl, bis: bis);
    }
    if (r.tage.length != 1 || r.tage.single.nummer == null) return null;
    if (r.monatstage.isNotEmpty) return null;
    return Jahresregel(
      intervall: r.intervall,
      anzahl: r.anzahl,
      bis: bis,
      monat: monat ?? b.month,
      wochentag: (nummer: r.tage.single.nummer!, tag: r.tage.single.tag),
    );
  }
}
