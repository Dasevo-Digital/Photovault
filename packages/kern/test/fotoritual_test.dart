import 'package:kern/services/fotoritual.dart';
import 'package:test/test.dart';

/// Fotorituale (#725): Termine, Serie und die Spalte `albums.ritual`.
///
/// Alles in Ortszeit: Die Tests bauen ihre Zeitpunkte mit `DateTime(…)`
/// und gelten so in jeder Zeitzone, auch über eine Zeitumstellung hinweg.
void main() {
  group('lesen und schreiben', () {
    test('jede Art übersteht den Weg über den Text', () {
      for (final r in [
        Fotoritual.woechentlich([7, 3], stunde: 10, minute: 0),
        Fotoritual.monatlich(15, stunde: 9, minute: 30),
        Fotoritual.jaehrlich(9, 1, stunde: 8, minute: 5),
      ]) {
        expect(Fotoritual.aus(r.alsText()), r);
      }
      expect(
        Fotoritual.woechentlich([7, 3, 3], stunde: 10, minute: 0).wochentage,
        [3, 7],
      );
    });

    test('Unlesbares ist kein Ritual', () {
      for (final text in [
        null,
        '',
        'kein json',
        '[]',
        '{"rhythmus":"taeglich","stunde":1,"minute":0}',
        '{"rhythmus":"woche","wochentage":[],"stunde":1,"minute":0}',
        '{"rhythmus":"woche","wochentage":[8],"stunde":1,"minute":0}',
        '{"rhythmus":"monat","tag":32,"stunde":1,"minute":0}',
        '{"rhythmus":"monat","tag":3,"stunde":24,"minute":0}',
        '{"rhythmus":"jahr","monat":6,"tag":31,"stunde":1,"minute":0}',
        '{"rhythmus":"jahr","monat":2,"tag":1,"stunde":"1","minute":0}',
      ]) {
        expect(Fotoritual.aus(text), isNull, reason: '$text');
      }
    });

    test('ganze Zahlen aus dem Browser dürfen Kommazahlen sein', () {
      expect(
        Fotoritual.ausJson({
          'rhythmus': 'monat',
          'tag': 15.0,
          'stunde': 9,
          'minute': 0.0,
        }),
        Fotoritual.monatlich(15, stunde: 9, minute: 0),
      );
      expect(
        () => Fotoritual.ausJson({
          'rhythmus': 'monat',
          'tag': 15.5,
          'stunde': 9,
          'minute': 0,
        }),
        throwsFormatException,
      );
    });

    test('der 29. Februar ist ein gültiges Datum', () {
      final r = Fotoritual.jaehrlich(2, 29, stunde: 12, minute: 0);
      expect(Fotoritual.aus(r.alsText()), r);
    });
  });

  group('Termine', () {
    test('wöchentlich an den gewählten Tagen', () {
      // Sonntag und Mittwoch; der 6.12.2026 ist ein Sonntag.
      final r = Fotoritual.woechentlich([7, 3], stunde: 10, minute: 0);
      expect(r.termintageAb(DateTime(2026, 12, 6, 23)).take(4).toList(), [
        DateTime(2026, 12, 6),
        DateTime(2026, 12, 9),
        DateTime(2026, 12, 13),
        DateTime(2026, 12, 16),
      ]);
      expect(r.termintageBis(DateTime(2026, 12, 8)).take(3).toList(), [
        DateTime(2026, 12, 6),
        DateTime(2026, 12, 2),
        DateTime(2026, 11, 29),
      ]);
      expect(r.istTermintag(DateTime(2026, 12, 13, 3)), isTrue);
      expect(r.istTermintag(DateTime(2026, 12, 14)), isFalse);
    });

    test('über die Zeitumstellung hinweg bleibt jeder Tag ein Tag', () {
      final r = Fotoritual.woechentlich(
        [1, 2, 3, 4, 5, 6, 7],
        stunde: 2,
        minute: 30,
      );
      final tage = r.termintageAb(DateTime(2026, 3, 27)).take(5).toList();
      expect([for (final d in tage) d.day], [27, 28, 29, 30, 31]);
      expect(r.zeitAm(DateTime(2026, 3, 29)).day, 29);
    });

    test('monatlich: fehlt der Tag, gilt der letzte des Monats', () {
      final r = Fotoritual.monatlich(31, stunde: 18, minute: 0);
      expect(r.termintageAb(DateTime(2027, 1, 31)).take(4).toList(), [
        DateTime(2027, 1, 31),
        DateTime(2027, 2, 28),
        DateTime(2027, 3, 31),
        DateTime(2027, 4, 30),
      ]);
      expect(r.termintageBis(DateTime(2028, 3, 30)).take(2).toList(), [
        DateTime(2028, 2, 29),
        DateTime(2028, 1, 31),
      ]);
      expect(r.istTermintag(DateTime(2027, 4, 30)), isTrue);
      expect(r.istTermintag(DateTime(2027, 5, 30)), isFalse);
    });

    test('jährlich, auch am 29. Februar', () {
      final r = Fotoritual.jaehrlich(2, 29, stunde: 9, minute: 0);
      expect(r.termintageAb(DateTime(2027, 3, 1)).take(3).toList(), [
        DateTime(2028, 2, 29),
        DateTime(2029, 2, 28),
        DateTime(2030, 2, 28),
      ]);
      final schule = Fotoritual.jaehrlich(9, 1, stunde: 8, minute: 0);
      expect(
        schule.termintageBis(DateTime(2026, 8, 31)).first,
        DateTime(2025, 9, 1),
      );
    });

    test('der nächste Termin ist heute, solange die Uhrzeit noch kommt', () {
      final r = Fotoritual.woechentlich([7], stunde: 10, minute: 0);
      expect(
        r.naechsterTermin(DateTime(2026, 12, 6, 9, 59)),
        DateTime(2026, 12, 6, 10),
      );
      expect(
        r.naechsterTermin(DateTime(2026, 12, 6, 10)),
        DateTime(2026, 12, 13, 10),
      );
    });
  });

  group('Serie', () {
    final sonntags = Fotoritual.woechentlich([7], stunde: 10, minute: 0);
    Set<int> tage(List<DateTime> d) => {for (final t in d) tagesschluessel(t)};

    test('zählt die Termine mit Foto bis zur ersten Lücke', () {
      final fotos = tage([
        DateTime(2026, 11, 15, 11),
        DateTime(2026, 11, 22, 10, 5),
        DateTime(2026, 11, 29, 23, 59),
        DateTime(2026, 12, 6, 0, 1),
        // Ein Foto an einem anderen Tag zählt nicht.
        DateTime(2026, 11, 3),
      ]);
      // Mittwoch nach dem 6.12.: vier Sonntage hintereinander.
      expect(sonntags.serie(fotos, DateTime(2026, 12, 9)), 4);
      // Der 8.11. fehlt: Davor zählt nichts mehr.
      expect(
        sonntags.serie({
          ...fotos,
          tagesschluessel(DateTime(2026, 11, 1)),
        }, DateTime(2026, 12, 9)),
        4,
      );
    });

    test('heute ohne Foto unterbricht nicht, ein verpasster Tag schon', () {
      final fotos = tage([DateTime(2026, 11, 29), DateTime(2026, 12, 6)]);
      // Sonntag, 13.12., morgens: noch offen.
      expect(sonntags.serie(fotos, DateTime(2026, 12, 13, 8)), 2);
      // Mit dem Foto von heute: drei.
      expect(
        sonntags.serie({
          ...fotos,
          tagesschluessel(DateTime(2026, 12, 13)),
        }, DateTime(2026, 12, 13, 8)),
        3,
      );
      // Montag danach ohne Foto vom Sonntag: vorbei.
      expect(sonntags.serie(fotos, DateTime(2026, 12, 14)), 0);
    });

    test('ohne Fotos null', () {
      expect(sonntags.serie({}, DateTime(2026, 12, 9)), 0);
      expect(
        Fotoritual.jaehrlich(
          9,
          1,
          stunde: 8,
          minute: 0,
        ).serie({}, DateTime(2026, 12, 9)),
        0,
      );
    });

    test('monatlich am 31. mit dem Foto vom letzten Februartag', () {
      final r = Fotoritual.monatlich(31, stunde: 8, minute: 0);
      final fotos = tage([
        DateTime(2027, 1, 31),
        DateTime(2027, 2, 28),
        DateTime(2027, 3, 31),
      ]);
      expect(r.serie(fotos, DateTime(2027, 4, 2)), 3);
    });
  });
}
