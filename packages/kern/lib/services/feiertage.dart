/// **Feiertage über die Jahre** (#605).
///
/// Der Rückblick fragt nach dem Kalendertag („heute vor 12 Jahren“). Ein
/// Fest fällt aber nicht jedes Jahr auf denselben Tag – Ostern wandert
/// über fünf Wochen – und es ist mehr als ein Tag: Wer an Heiligabend
/// fotografiert hat, sucht auch den ersten Feiertag. Hier steht, welche
/// Tage zu einem Fest gehören und wann der Rückblick es zeigt. Die Fotos
/// dazu holt `feiertagUeberDieJahre` (rueckblickseite.dart).
library;

/// Die Feste, die fast jede Familie fotografiert – und die in Deutschland,
/// Österreich und der Schweiz gleich liegen. Regionale Feiertage fehlen
/// mit Absicht: Ohne Wohnort wäre jeder zweite falsch.
enum Feiertag { silvester, ostern, pfingsten, weihnachten }

/// Wie viele Tage vor dem Fest der Rückblick es schon zeigt, und wie
/// viele danach noch: Vorfreude und Nachklang, nicht der ganze Advent.
const feiertagVorlauf = 10;
const feiertagNachlauf = 3;

/// Ostersonntag im gregorianischen Kalender (Algorithmus nach Gauß in der
/// Fassung von Meeus/Jones/Butcher, gültig ab 1583).
DateTime ostersonntag(int jahr) {
  final a = jahr % 19;
  final b = jahr ~/ 100, c = jahr % 100;
  final d = b ~/ 4, e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4, k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final monat = (h + l - 7 * m + 114) ~/ 31;
  final tag = (h + l - 7 * m + 114) % 31 + 1;
  return DateTime(jahr, monat, tag);
}

/// Erster und letzter Tag (einschliesslich) des Festes im Jahr [jahr].
/// Silvester reicht in das folgende Jahr hinein: Die Fotos um Mitternacht
/// gehören dazu.
({DateTime von, DateTime bis}) feiertagstage(Feiertag f, int jahr) {
  switch (f) {
    case Feiertag.silvester:
      return (von: DateTime(jahr, 12, 31), bis: DateTime(jahr + 1, 1, 1));
    case Feiertag.weihnachten:
      return (von: DateTime(jahr, 12, 24), bis: DateTime(jahr, 12, 26));
    case Feiertag.ostern:
      final o = ostersonntag(jahr);
      // Karfreitag bis Ostermontag.
      return (
        von: DateTime(o.year, o.month, o.day - 2),
        bis: DateTime(o.year, o.month, o.day + 1),
      );
    case Feiertag.pfingsten:
      final o = ostersonntag(jahr);
      return (
        von: DateTime(o.year, o.month, o.day + 49),
        bis: DateTime(o.year, o.month, o.day + 50),
      );
  }
}

/// Das Fest, das um [heute] herum liegt, samt dem Jahr, in dem es beginnt
/// – `null`, wenn keines nah ist.
///
/// Zwischen Weihnachten und Silvester liegen beide Feste nah; dann gilt
/// das nähere – am 27. Dezember noch Weihnachten, am 29. schon Silvester.
({Feiertag feiertag, int jahr})? anstehenderFeiertag(DateTime heute) {
  final tag = DateTime(heute.year, heute.month, heute.day);
  ({Feiertag feiertag, int jahr})? bester;
  var besterAbstand = 1 << 30;
  for (final jahr in [heute.year, heute.year - 1]) {
    for (final f in Feiertag.values) {
      final t = feiertagstage(f, jahr);
      final ab = DateTime(t.von.year, t.von.month, t.von.day - feiertagVorlauf);
      final bis = DateTime(
        t.bis.year,
        t.bis.month,
        t.bis.day + feiertagNachlauf,
      );
      if (tag.isBefore(ab) || tag.isAfter(bis)) continue;
      // Tage bis zum Fest oder seit seinem Ende, 0 mittendrin. Gerechnet
      // über die Kalendertage, nicht über Stunden: Die Umstellung auf die
      // Sommerzeit liegt oft in der Osterwoche.
      int tage(DateTime a, DateTime b) => DateTime.utc(
        b.year,
        b.month,
        b.day,
      ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
      final abstand = tag.isBefore(t.von)
          ? tage(tag, t.von)
          : tag.isAfter(t.bis)
          ? tage(t.bis, tag)
          : 0;
      if (abstand < besterAbstand) {
        besterAbstand = abstand;
        bester = (feiertag: f, jahr: jahr);
      }
    }
  }
  return bester;
}
