import 'dart:convert';

import 'package:meta/meta.dart';

/// Wie oft ein [Fotoritual] wiederkehrt.
enum Ritualrhythmus {
  /// An bestimmten Wochentagen, jede Woche.
  woche,

  /// Einmal im Monat, an einem Tag.
  monat,

  /// Einmal im Jahr, an einem Datum.
  jahr,
}

/// Ein Fotoritual (#725): regelmässig dasselbe Motiv festhalten – „jeden
/// Monat am 15. das Baby“, „jedes Jahr am 1. September den ersten
/// Schultag“, „sonntags um 10 Uhr den Garten“.
///
/// **Eine Eigenschaft des Albums.** Das Ritual steht als JSON in
/// `albums.ritual` (Schema 109) und gleicht sich mit der Bibliothek ab;
/// so kennt jedes Gerät es. Der Name ist der des Albums, die Fotos sind
/// die des Albums. Das Handy erinnert zur Uhrzeit und legt das Foto über
/// die Sicherung hinein.
///
/// **Alles in Ortszeit.** Ein Termin ist ein Kalendertag mit Uhrzeit, wie
/// ihn das Gerät gerade sieht; ein Foto „gehört“ zu dem Tag, an dem es in
/// Ortszeit aufgenommen wurde.
///
/// Gibt es den Tag in einem Monat nicht (der 31. im April, der 29. Februar
/// ausserhalb eines Schaltjahrs), gilt der letzte Tag dieses Monats – sonst
/// fiele der Termin dort ganz aus und die Serie risse ohne Grund.
@immutable
class Fotoritual {
  const Fotoritual._({
    required this.rhythmus,
    this.wochentage = const [],
    this.tag = 1,
    this.monat = 1,
    required this.stunde,
    required this.minute,
  });

  /// An den [wochentage]n (1 = Montag … 7 = Sonntag, wie
  /// [DateTime.weekday]).
  factory Fotoritual.woechentlich(
    Iterable<int> wochentage, {
    required int stunde,
    required int minute,
  }) {
    final tage = {...wochentage}.toList()..sort();
    if (tage.isEmpty || tage.any((t) => t < 1 || t > 7)) {
      throw FormatException('Ungültige Wochentage: $tage');
    }
    return Fotoritual._(
      rhythmus: Ritualrhythmus.woche,
      wochentage: List.unmodifiable(tage),
      stunde: _pruefeStunde(stunde),
      minute: _pruefeMinute(minute),
    );
  }

  /// Jeden Monat am [tag] (1–31).
  factory Fotoritual.monatlich(
    int tag, {
    required int stunde,
    required int minute,
  }) => Fotoritual._(
    rhythmus: Ritualrhythmus.monat,
    tag: _pruefeTag(tag),
    stunde: _pruefeStunde(stunde),
    minute: _pruefeMinute(minute),
  );

  /// Jedes Jahr am [tag]. [monat].
  factory Fotoritual.jaehrlich(
    int monat,
    int tag, {
    required int stunde,
    required int minute,
  }) {
    if (monat < 1 || monat > 12) {
      throw FormatException('Ungültiger Monat: $monat');
    }
    // Der 31. Juni wäre jedes Jahr der 30.: so nicht gemeint.
    if (tag < 1 || tag > _tageImMonat(2024, monat)) {
      throw FormatException('Ungültiger Tag: $tag.$monat.');
    }
    return Fotoritual._(
      rhythmus: Ritualrhythmus.jahr,
      monat: monat,
      tag: tag,
      stunde: _pruefeStunde(stunde),
      minute: _pruefeMinute(minute),
    );
  }

  final Ritualrhythmus rhythmus;

  /// Bei [Ritualrhythmus.woche]: die Wochentage, aufsteigend.
  final List<int> wochentage;

  /// Bei [Ritualrhythmus.monat] und [Ritualrhythmus.jahr]: der Tag im Monat.
  final int tag;

  /// Bei [Ritualrhythmus.jahr]: der Monat.
  final int monat;

  /// Die Uhrzeit der Erinnerung.
  final int stunde;
  final int minute;

  /// Liest ein Ritual aus der Spalte `albums.ritual`; `null` bei `null`
  /// und bei allem, was sich nicht lesen lässt – ein Album mit kaputtem
  /// Ritual ist ein gewöhnliches Album.
  static Fotoritual? aus(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    try {
      final j = jsonDecode(text);
      if (j is! Map) return null;
      return ausJson(j.cast<String, Object?>());
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  /// Wie [aus], wirft aber [FormatException] – für Befehle, die aus dem
  /// Browser kommen können.
  static Fotoritual ausJson(Map<String, Object?> j) {
    final stunde = _zahl(j['stunde']);
    final minute = _zahl(j['minute']);
    switch (j['rhythmus']) {
      case 'woche':
        final tage = j['wochentage'];
        if (tage is! List) throw const FormatException('wochentage fehlt');
        return Fotoritual.woechentlich(
          [for (final t in tage) _zahl(t)],
          stunde: stunde,
          minute: minute,
        );
      case 'monat':
        return Fotoritual.monatlich(
          _zahl(j['tag']),
          stunde: stunde,
          minute: minute,
        );
      case 'jahr':
        return Fotoritual.jaehrlich(
          _zahl(j['monat']),
          _zahl(j['tag']),
          stunde: stunde,
          minute: minute,
        );
      default:
        throw FormatException('Unbekannter Rhythmus: ${j['rhythmus']}');
    }
  }

  Map<String, Object?> alsJson() => {
    'rhythmus': rhythmus.name,
    if (rhythmus == Ritualrhythmus.woche) 'wochentage': wochentage,
    if (rhythmus != Ritualrhythmus.woche) 'tag': tag,
    if (rhythmus == Ritualrhythmus.jahr) 'monat': monat,
    'stunde': stunde,
    'minute': minute,
  };

  /// So steht es in `albums.ritual`.
  String alsText() => jsonEncode(alsJson());

  /// Ob am Kalendertag von [t] ein Termin ist (nur das Datum zählt).
  bool istTermintag(DateTime t) => switch (rhythmus) {
    Ritualrhythmus.woche => wochentage.contains(t.weekday),
    Ritualrhythmus.monat => t.day == _tagIn(t.year, t.month, tag),
    Ritualrhythmus.jahr =>
      t.month == monat && t.day == _tagIn(t.year, monat, tag),
  };

  /// Der Zeitpunkt der Erinnerung am Kalendertag von [t] (Ortszeit).
  DateTime zeitAm(DateTime t) =>
      DateTime(t.year, t.month, t.day, stunde, minute);

  /// Die Termintage ab dem Kalendertag von [von] (einschliesslich),
  /// aufsteigend und ohne Ende – mit `take` oder `takeWhile` begrenzen.
  /// Jeder Tag steht auf Mitternacht.
  Iterable<DateTime> termintageAb(DateTime von) sync* {
    switch (rhythmus) {
      case Ritualrhythmus.woche:
        for (var d = _tag(von); ; d = _naechster(d)) {
          if (wochentage.contains(d.weekday)) yield d;
        }
      case Ritualrhythmus.monat:
        for (var i = von.year * 12 + von.month - 1; ; i++) {
          final d = _monatstag(i ~/ 12, i % 12 + 1);
          if (!d.isBefore(_tag(von))) yield d;
        }
      case Ritualrhythmus.jahr:
        for (var j = von.year; ; j++) {
          final d = DateTime(j, monat, _tagIn(j, monat, tag));
          if (!d.isBefore(_tag(von))) yield d;
        }
    }
  }

  /// Die Termintage bis zum Kalendertag von [bis] (einschliesslich),
  /// absteigend und ohne Ende.
  Iterable<DateTime> termintageBis(DateTime bis) sync* {
    switch (rhythmus) {
      case Ritualrhythmus.woche:
        for (var d = _tag(bis); ; d = _voriger(d)) {
          if (wochentage.contains(d.weekday)) yield d;
        }
      case Ritualrhythmus.monat:
        for (var i = bis.year * 12 + bis.month - 1; ; i--) {
          final d = _monatstag(i ~/ 12, i % 12 + 1);
          if (!d.isAfter(_tag(bis))) yield d;
        }
      case Ritualrhythmus.jahr:
        for (var j = bis.year; ; j--) {
          final d = DateTime(j, monat, _tagIn(j, monat, tag));
          if (!d.isAfter(_tag(bis))) yield d;
        }
    }
  }

  DateTime _monatstag(int jahr, int monat) =>
      DateTime(jahr, monat, _tagIn(jahr, monat, tag));

  /// Der nächste Termin nach [jetzt] – heute, wenn die Uhrzeit noch kommt.
  DateTime naechsterTermin(DateTime jetzt) =>
      termintageAb(jetzt).map(zeitAm).firstWhere((z) => z.isAfter(jetzt));

  /// Wie viele Termine hintereinander ein Foto haben, vom letzten bis
  /// heute zurück gezählt. [fotoTage] sind die Kalendertage der Fotos im
  /// Album ([tagesschluessel]).
  ///
  /// Ein Termin heute, der noch kein Foto hat, unterbricht die Serie nicht:
  /// Der Tag ist nicht vorbei. Er zählt erst, wenn das Foto da ist.
  int serie(Set<int> fotoTage, DateTime jetzt) {
    final heute = tagesschluessel(jetzt);
    var n = 0;
    // Weit genug für Jahrzehnte wöchentlicher Termine; ein Riegel gegen
    // eine endlose Schleife, falls doch jeder Termin ein Foto hat.
    for (final d in termintageBis(jetzt).take(20000)) {
      final k = tagesschluessel(d);
      if (fotoTage.contains(k)) {
        n++;
      } else if (k != heute) {
        break;
      }
    }
    return n;
  }

  @override
  bool operator ==(Object other) =>
      other is Fotoritual &&
      other.rhythmus == rhythmus &&
      _gleich(other.wochentage, wochentage) &&
      other.tag == tag &&
      other.monat == monat &&
      other.stunde == stunde &&
      other.minute == minute;

  @override
  int get hashCode => Object.hash(
    rhythmus,
    Object.hashAll(wochentage),
    tag,
    monat,
    stunde,
    minute,
  );

  @override
  String toString() => 'Fotoritual(${alsText()})';
}

/// Der Kalendertag von [t] als Zahl (JJJJMMTT) – für Mengen von Tagen.
int tagesschluessel(DateTime t) => t.year * 10000 + t.month * 100 + t.day;

DateTime _tag(DateTime t) => DateTime(t.year, t.month, t.day);

// Über das Datum, nicht über 24 Stunden: Mit der Zeitumstellung hätte ein
// Tag sonst 23 oder 25.
DateTime _naechster(DateTime d) => DateTime(d.year, d.month, d.day + 1);
DateTime _voriger(DateTime d) => DateTime(d.year, d.month, d.day - 1);

int _tageImMonat(int jahr, int monat) => DateTime(jahr, monat + 1, 0).day;

int _tagIn(int jahr, int monat, int tag) {
  final letzter = _tageImMonat(jahr, monat);
  return tag > letzter ? letzter : tag;
}

int _zahl(Object? w) {
  if (w is int) return w;
  // Aus dem Browser kommt eine ganze Zahl womöglich als 10.0.
  if (w is num && w == w.roundToDouble()) return w.toInt();
  throw FormatException('Keine ganze Zahl: $w');
}

int _pruefeStunde(int s) =>
    s < 0 || s > 23 ? throw FormatException('Ungültige Stunde: $s') : s;

int _pruefeMinute(int m) =>
    m < 0 || m > 59 ? throw FormatException('Ungültige Minute: $m') : m;

int _pruefeTag(int t) =>
    t < 1 || t > 31 ? throw FormatException('Ungültiger Tag: $t') : t;

bool _gleich(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
