/// **Termine aus dem Familienkalender** (#763): Namen für Tage, Reisen,
/// Rückblicke und Alben.
///
/// Die Fotos wissen, wann und wo etwas war, aber nicht, *was* es war. Der
/// Familienkalender weiss es: „Sommerfest“, „Einschulung“, „Urlaub an der
/// See“. Erst beides zusammen ergibt ein Album, das so heisst, wie die
/// Familie es nennt – und eine Suche, die „Sommerfest“ noch Jahre später
/// findet.
///
/// **Nur, was Fotos hat.** Ein Kalender trägt Arzttermine, Elternabende
/// und Müllabfuhr. Ein Termin zählt hier erst, wenn in seinem Zeitfenster
/// mindestens eine Aufnahme liegt ([termineMitFotos]); was dazu nichts
/// beiträgt, taucht nirgends auf. Was trotzdem stört, nehmen die
/// Ausschlusswörter heraus ([termineAus]).
///
/// Zwei Stufen: Ein [Kalendereintrag] ist, was im Kalender steht – mit
/// seiner jährlichen Wiederholung. Ein [Termin] ist ein einzelnes
/// Vorkommen davon, und nur damit wird gerechnet.
///
/// Rein und ohne Datenbankklassen, damit sich jede Regel prüfen lässt;
/// was die Bibliothek braucht, steht in kalender_bibliothek.dart.
library;

/// Wie sich ein Eintrag jährlich wiederholt (`RRULE:FREQ=YEARLY`).
///
/// **Nur jährlich.** Geburtstage, Jahrestage, das Sommerfest stehen
/// einmal im Jahr im Kalender. Was täglich, wöchentlich oder monatlich
/// wiederkehrt – Training, Müllabfuhr, Elternsprechtag –, ist Alltag und
/// gäbe Fotos keinen Namen; der Leser übergeht solche Reihen.
class Jahresregel {
  const Jahresregel({
    this.intervall = 1,
    this.anzahl,
    this.bis,
    this.monat,
    this.wochentag,
  });

  /// Alle wie viele Jahre (`INTERVAL`).
  final int intervall;

  /// Wie viele Vorkommen höchstens, das erste mitgezählt (`COUNT`).
  final int? anzahl;

  /// Das letzte mögliche Vorkommen, einschliesslich (`UNTIL`).
  final DateTime? bis;

  /// Mit [wochentag]: der Monat (`BYMONTH`), etwa 5 für den Muttertag.
  final int? monat;

  /// Der wievielte Wochentag des [monat] (`BYDAY=2SU`): [nummer] 1 bis 5
  /// von vorn, -1 bis -5 von hinten; [tag] wie [DateTime.monday].
  final ({int nummer, int tag})? wochentag;

  Map<String, Object?> alsJson() => {
    if (intervall != 1) 'intervall': intervall,
    'anzahl': ?anzahl,
    if (bis case final b?) 'bis': b.toUtc().toIso8601String(),
    'monat': ?monat,
    if (wochentag case final w?) 'wochentag': [w.nummer, w.tag],
  };

  static Jahresregel? ausJson(Object? j) {
    if (j is! Map) return null;
    final intervall = j['intervall'];
    final anzahl = j['anzahl'];
    final bis = j['bis'];
    final monat = j['monat'];
    final w = j['wochentag'];
    return Jahresregel(
      intervall: intervall is int && intervall > 0 ? intervall : 1,
      anzahl: anzahl is int && anzahl > 0 ? anzahl : null,
      bis: bis is String ? DateTime.tryParse(bis)?.toLocal() : null,
      monat: monat is int && monat >= 1 && monat <= 12 ? monat : null,
      wochentag:
          w is List &&
              w.length == 2 &&
              w[0] is int &&
              w[1] is int &&
              (w[0] as int) != 0 &&
              (w[0] as int).abs() <= 5 &&
              (w[1] as int) >= 1 &&
              (w[1] as int) <= 7
          ? (nummer: w[0] as int, tag: w[1] as int)
          : null,
    );
  }
}

/// Ein Eintrag, wie er im Kalender steht.
class Kalendereintrag {
  const Kalendereintrag({
    required this.uid,
    required this.titel,
    required this.beginn,
    required this.ende,
    this.ganztaegig = false,
    this.jaehrlich,
    this.ausnahmen = const [],
  });

  /// Die Kennung aus dem Kalender (`UID`) – leer, wenn er keine nennt.
  final String uid;
  final String titel;

  /// Ganztägig der erste Tag (lokal, 0 Uhr), sonst der Zeitpunkt in
  /// Ortszeit.
  final DateTime beginn;

  /// Ausschliesslich: ganztägig der Tag nach dem letzten, sonst das Ende.
  final DateTime ende;
  final bool ganztaegig;
  final Jahresregel? jaehrlich;

  /// Die Tage (lokal, 0 Uhr), an denen ein Vorkommen ausfällt (`EXDATE`).
  final List<DateTime> ausnahmen;

  Map<String, Object?> alsJson() => {
    if (uid.isNotEmpty) 'uid': uid,
    'titel': titel,
    'von': zeitAlsText(beginn, ganztaegig: ganztaegig),
    'bis': zeitAlsText(ende, ganztaegig: ganztaegig),
    if (ganztaegig) 'ganztaegig': true,
    if (jaehrlich case final r?) 'jaehrlich': r.alsJson(),
    if (ausnahmen.isNotEmpty)
      'ausnahmen': [for (final a in ausnahmen) tagAlsText(a)],
  };

  /// `null`, wenn [j] kein Eintrag ist.
  static Kalendereintrag? ausJson(Object? j) {
    if (j is! Map) return null;
    final titel = j['titel'];
    final ganz = j['ganztaegig'] == true;
    final von = zeitAusText(j['von'], ganztaegig: ganz);
    final bis = zeitAusText(j['bis'], ganztaegig: ganz);
    if (titel is! String || von == null || bis == null) return null;
    final uid = j['uid'];
    final aus = j['ausnahmen'];
    return Kalendereintrag(
      uid: uid is String ? uid : '',
      titel: titel,
      beginn: von,
      ende: bis,
      ganztaegig: ganz,
      jaehrlich: Jahresregel.ausJson(j['jaehrlich']),
      ausnahmen: [
        if (aus is List)
          for (final a in aus) ?zeitAusText(a, ganztaegig: true),
      ],
    );
  }
}

/// Ein einzelnes Vorkommen eines Termins – das, womit gerechnet wird.
class Termin {
  const Termin({
    required this.titel,
    required this.von,
    required this.bis,
    this.ganztaegig = false,
    this.konto,
  });

  final String titel;

  /// Ganztägig der erste Tag (lokal, 0 Uhr), sonst der Beginn.
  final DateTime von;

  /// Ausschliesslich – ganztägig der Tag nach dem letzten.
  final DateTime bis;
  final bool ganztaegig;

  /// Wem der Termin gehört, wenn nicht dem eigenen Konto: der Partner, der
  /// seine Termine mitgibt (#763). `null` für eigene.
  final String? konto;

  /// Ob [zeitpunkt] im Zeitfenster liegt.
  bool enthaelt(DateTime zeitpunkt) =>
      !zeitpunkt.isBefore(von) && zeitpunkt.isBefore(bis);

  /// Die Kalendertage (lokal, 0 Uhr), die der Termin berührt – höchstens
  /// [terminHoechstensTage].
  List<DateTime> get tage {
    final erster = DateTime(von.year, von.month, von.day);
    final letzter = bis.isAfter(von)
        ? bis.subtract(const Duration(microseconds: 1))
        : von;
    final ergebnis = <DateTime>[];
    for (
      var t = erster;
      !t.isAfter(letzter) && ergebnis.length < terminHoechstensTage;
      t = DateTime(t.year, t.month, t.day + 1)
    ) {
      ergebnis.add(t);
    }
    return ergebnis;
  }

  Map<String, Object?> alsJson() => {
    'titel': titel,
    'von': zeitAlsText(von, ganztaegig: ganztaegig),
    'bis': zeitAlsText(bis, ganztaegig: ganztaegig),
    if (ganztaegig) 'ganztaegig': true,
    'konto': ?konto,
  };

  /// `null`, wenn [j] kein Termin ist.
  static Termin? ausJson(Object? j) {
    if (j is! Map) return null;
    final titel = j['titel'];
    final ganz = j['ganztaegig'] == true;
    final von = zeitAusText(j['von'], ganztaegig: ganz);
    final bis = zeitAusText(j['bis'], ganztaegig: ganz);
    final konto = j['konto'];
    if (titel is! String || titel.trim().isEmpty || von == null) return null;
    if (bis == null || !bis.isAfter(von)) return null;
    return Termin(
      titel: titel,
      von: von,
      bis: bis,
      ganztaegig: ganz,
      konto: konto is String ? konto : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Termin &&
      other.titel == titel &&
      other.von == von &&
      other.bis == bis &&
      other.ganztaegig == ganztaegig &&
      other.konto == konto;

  @override
  int get hashCode => Object.hash(titel, von, bis, ganztaegig, konto);

  @override
  String toString() =>
      'Termin($titel, $von – $bis${ganztaegig ? ', ganz' : ''})';
}

/// So viele Tage berührt ein Termin höchstens ([Termin.tage]). Ein Eintrag
/// über ein ganzes Jahr („Elternzeit“) benennt keinen einzelnen Tag mehr.
const terminHoechstensTage = 62;

/// So viele Vorkommen liefert eine Wiederholung höchstens – ein
/// Geburtstag seit 1900 sind 127.
const terminHoechstensVorkommen = 200;

/// `JJJJ-MM-TT` für ganztägige, sonst ISO 8601 in UTC.
String zeitAlsText(DateTime d, {required bool ganztaegig}) =>
    ganztaegig ? tagAlsText(d) : d.toUtc().toIso8601String();

/// Der Kalendertag von [d] als `JJJJ-MM-TT`.
String tagAlsText(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Das Gegenstück zu [zeitAlsText]; `null`, wenn [w] keine Zeit ist.
DateTime? zeitAusText(Object? w, {required bool ganztaegig}) {
  if (w is! String) return null;
  if (ganztaegig) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(w);
    if (m == null) return null;
    final j = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final t = int.parse(m.group(3)!);
    final d = DateTime(j, mo, t);
    return d.month == mo && d.day == t ? d : null;
  }
  return DateTime.tryParse(w)?.toLocal();
}

/// Text ohne Gross- und Kleinschreibung und ohne Akzente – „Über“ wie
/// „uber“, „Straße“ wie „strasse“.
String terminSuchform(String text) {
  final klein = text.toLowerCase();
  final b = StringBuffer();
  for (final r in klein.runes) {
    final z = String.fromCharCode(r);
    b.write(_ohneAkzent[z] ?? z);
  }
  return b.toString();
}

const _ohneAkzent = {
  'ä': 'a',
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'å': 'a',
  'ã': 'a',
  'ç': 'c',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ñ': 'n',
  'ö': 'o',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'õ': 'o',
  'ø': 'o',
  'ü': 'u',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ß': 'ss',
};

/// Die Ausschlusswörter aus einer Eingabe: durch Komma, Semikolon oder
/// Zeilenumbruch getrennt, ohne leere und doppelte.
List<String> ausschlusswoerterAus(String eingabe) {
  final gesehen = <String>{};
  return [
    for (final w in eingabe.split(RegExp(r'[,;\n]')))
      if (w.trim() case final s
          when s.isNotEmpty && gesehen.add(s.toLowerCase()))
        s,
  ];
}

/// Ob [titel] eines der [ausschluss]-Wörter enthält – als Teil eines
/// Wortes: „Arzt“ nimmt auch „Zahnarzt“ heraus.
bool terminAusgeschlossen(String titel, Iterable<String> ausschluss) {
  final t = terminSuchform(titel);
  for (final w in ausschluss) {
    final s = terminSuchform(w.trim());
    if (s.isNotEmpty && t.contains(s)) return true;
  }
  return false;
}

/// Der [nummer]-te [wochentag] im [monat] des [jahr] – `-1` ist der
/// letzte. `null`, wenn es ihn nicht gibt (der fünfte Montag im Februar).
DateTime? nterWochentag(int jahr, int monat, int nummer, int wochentag) {
  if (nummer > 0) {
    final erster = DateTime.utc(jahr, monat, 1);
    final versatz = (wochentag - erster.weekday + 7) % 7;
    final tag = 1 + versatz + (nummer - 1) * 7;
    final d = DateTime.utc(jahr, monat, tag);
    return d.month == monat ? d : null;
  }
  final letzter = DateTime.utc(jahr, monat + 1, 0);
  final versatz = (letzter.weekday - wochentag + 7) % 7;
  final tag = letzter.day - versatz - (-nummer - 1) * 7;
  return tag >= 1 ? DateTime.utc(jahr, monat, tag) : null;
}

/// Die Vorkommen der [eintraege] bis [bis] (ausschliesslich) – ohne
/// leere Titel und ohne die, die ein [ausschluss]-Wort tragen.
///
/// Das erste Vorkommen ist immer der Beginn des Eintrags, wie in RFC 5545;
/// danach jedes [Jahresregel.intervall]-te Jahr. Ein 29. Februar fällt in
/// Gemeinjahren aus (ebenfalls RFC 5545): Wer ihn im Kalender stehen hat,
/// hat ihn so eingetragen.
///
/// [konto] trägt sich in jeden Termin ein (siehe [Termin.konto]).
List<Termin> termineAus(
  Iterable<Kalendereintrag> eintraege, {
  required DateTime bis,
  Iterable<String> ausschluss = const [],
  String? konto,
}) {
  final ergebnis = <Termin>[];
  final aus = [
    for (final w in ausschluss)
      if (w.trim().isNotEmpty) w,
  ];
  for (final e in eintraege) {
    final titel = e.titel.trim();
    if (titel.isEmpty || terminAusgeschlossen(titel, aus)) continue;
    if (!e.ende.isAfter(e.beginn)) continue;
    final regel = e.jaehrlich;
    if (regel == null) {
      if (e.beginn.isBefore(bis)) {
        ergebnis.add(
          Termin(
            titel: titel,
            von: e.beginn,
            bis: e.ende,
            ganztaegig: e.ganztaegig,
            konto: konto,
          ),
        );
      }
      continue;
    }
    final ausfall = {for (final a in e.ausnahmen) tagAlsText(a)};
    final dauer = e.ende.difference(e.beginn);
    final tage = DateTime.utc(e.ende.year, e.ende.month, e.ende.day)
        .difference(DateTime.utc(e.beginn.year, e.beginn.month, e.beginn.day))
        .inDays;
    var gezaehlt = 0;
    for (
      var jahr = e.beginn.year;
      gezaehlt < terminHoechstensVorkommen && jahr <= bis.year;
      jahr += regel.intervall
    ) {
      DateTime? tag;
      if (jahr == e.beginn.year) {
        tag = DateTime.utc(e.beginn.year, e.beginn.month, e.beginn.day);
      } else if (regel.monat != null && regel.wochentag != null) {
        tag = nterWochentag(
          jahr,
          regel.monat!,
          regel.wochentag!.nummer,
          regel.wochentag!.tag,
        );
      } else {
        final d = DateTime.utc(jahr, e.beginn.month, e.beginn.day);
        tag = d.month == e.beginn.month ? d : null;
      }
      if (tag == null) continue;
      final von = e.ganztaegig
          ? DateTime(tag.year, tag.month, tag.day)
          : DateTime(
              tag.year,
              tag.month,
              tag.day,
              e.beginn.hour,
              e.beginn.minute,
              e.beginn.second,
            );
      if (!von.isBefore(bis)) break;
      if (regel.bis case final u? when von.isAfter(u)) break;
      if (regel.anzahl case final n? when gezaehlt >= n) break;
      gezaehlt++;
      if (ausfall.contains(tagAlsText(von))) continue;
      ergebnis.add(
        Termin(
          titel: titel,
          von: von,
          bis: e.ganztaegig
              ? DateTime(von.year, von.month, von.day + tage)
              : von.add(dauer),
          ganztaegig: e.ganztaegig,
          konto: konto,
        ),
      );
    }
  }
  return ergebnis;
}

/// Nur die [termine], in deren Zeitfenster eine der [zeiten] liegt –
/// Aufnahmezeitpunkte in Millisekunden seit 1970, **aufsteigend sortiert**.
List<Termin> termineMitFotos(Iterable<Termin> termine, List<int> zeiten) {
  if (zeiten.isEmpty) return const [];
  return [
    for (final t in termine)
      if (_ersteAb(zeiten, t.von.millisecondsSinceEpoch) case final i
          when i < zeiten.length && zeiten[i] < t.bis.millisecondsSinceEpoch)
        t,
  ];
}

/// Die erste Stelle in [zeiten], deren Wert mindestens [ab] ist.
int _ersteAb(List<int> zeiten, int ab) {
  var unten = 0, oben = zeiten.length;
  while (unten < oben) {
    final mitte = (unten + oben) >> 1;
    if (zeiten[mitte] < ab) {
      unten = mitte + 1;
    } else {
      oben = mitte;
    }
  }
  return unten;
}

/// Der Schlüssel eines Kalendertages.
int _tagesschluessel(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

/// Die Termine nach Tagen – für die Tagesköpfe der Zeitleiste und die
/// Titel der Rückblicke.
///
/// **Der genaueste zuerst.** Am dritten Tag des „Urlaubs an der See“ war
/// das „Sommerfest“: Der kürzere Termin sagt mehr über den Tag, also steht
/// er vorn. Mehr als zwei Namen werden es nicht – ein Tageskopf ist keine
/// Terminliste.
class Tagestitel {
  Tagestitel(Iterable<Termin> termine) {
    final je = <int, List<Termin>>{};
    for (final t in termine) {
      for (final tag in t.tage) {
        je.putIfAbsent(_tagesschluessel(tag), () => []).add(t);
      }
    }
    for (final e in je.entries) {
      final liste = e.value
        ..sort((a, b) {
          final l = a.bis.difference(a.von).compareTo(b.bis.difference(b.von));
          if (l != 0) return l;
          final v = a.von.compareTo(b.von);
          return v != 0 ? v : a.titel.compareTo(b.titel);
        });
      final namen = <String>[];
      for (final t in liste) {
        if (!namen.contains(t.titel)) namen.add(t.titel);
        if (namen.length == hoechstens) break;
      }
      _namen[e.key] = namen;
    }
  }

  /// Ohne Termine – solange keine geladen sind.
  static final leer = Tagestitel(const []);

  /// So viele Namen je Tag.
  static const hoechstens = 2;

  final _namen = <int, List<String>>{};

  bool get istLeer => _namen.isEmpty;

  /// Die Namen am Kalendertag von [tag], der genaueste zuerst.
  List<String> namen(DateTime tag) => _namen[_tagesschluessel(tag)] ?? const [];

  /// Die Namen als eine Zeile, `null` an einem Tag ohne Termin.
  String? fuer(DateTime tag) {
    final n = namen(tag);
    return n.isEmpty ? null : n.join(' · ');
  }
}

/// Der Termin, nach dem eine Reise von [von] bis [bis] heissen kann – oder
/// `null`.
///
/// **Er muss die Reise tragen.** Ein Termin benennt sie, wenn er an
/// mindestens der Hälfte ihrer Tage liegt und nicht viel länger ist als
/// sie: Das „Sommerfest“ am dritten von zehn Reisetagen ist nicht der Name
/// der Reise, die „Elternzeit“ über drei Monate auch nicht. Unter mehreren
/// gewinnt, wer mehr Reisetage deckt, dann der kürzere.
String? terminFuerZeitraum(
  Iterable<Termin> termine,
  DateTime von,
  DateTime bis,
) {
  final reisetage = Termin(
    titel: '',
    von: von,
    bis: bis.add(const Duration(microseconds: 1)),
  ).tage.map(_tagesschluessel).toSet();
  if (reisetage.isEmpty) return null;
  Termin? bester;
  var besteDeckung = 0;
  var besteLaenge = 0;
  for (final t in termine) {
    final tage = t.tage.map(_tagesschluessel).toSet();
    final deckung = tage.intersection(reisetage).length;
    if (deckung * 2 < reisetage.length) continue;
    if (tage.length > reisetage.length * 2 + 2) continue;
    if (bester == null ||
        deckung > besteDeckung ||
        (deckung == besteDeckung && tage.length < besteLaenge)) {
      bester = t;
      besteDeckung = deckung;
      besteLaenge = tage.length;
    }
  }
  return bester?.titel;
}

/// Die [termine], deren Titel ein Wort trägt, das mit [wort] beginnt – ohne
/// Rücksicht auf Gross- und Kleinschreibung und Akzente, wie die Suche
/// sonst auch.
List<Termin> termineZumWort(Iterable<Termin> termine, String wort) {
  final w = terminSuchform(wort);
  if (w.isEmpty) return const [];
  return [
    for (final t in termine)
      if (RegExp(r'[\p{L}\p{N}_]+', unicode: true)
          .allMatches(terminSuchform(t.titel))
          .any((m) => m.group(0)!.startsWith(w)))
        t,
  ];
}
