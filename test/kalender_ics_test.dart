import 'package:flutter_test/flutter_test.dart';
import 'package:kern/services/kalender_ics.dart';
import 'package:kern/services/kalendertermine.dart';

/// Kalender lesen (#763): was aus einer ICS-Datei wird.
///
/// Die Zeiten werden als Zeitpunkte verglichen (`toUtc`) oder als
/// Kalendertage – so laufen die Prüfungen in jeder Zeitzone gleich.
void main() {
  const vtimezoneNewYork = '''
BEGIN:VTIMEZONE
TZID:America/New_York
BEGIN:DAYLIGHT
TZOFFSETFROM:-0500
TZOFFSETTO:-0400
TZNAME:EDT
DTSTART:19700308T020000
RRULE:FREQ=YEARLY;BYMONTH=3;BYDAY=2SU
END:DAYLIGHT
BEGIN:STANDARD
TZOFFSETFROM:-0400
TZOFFSETTO:-0500
TZNAME:EST
DTSTART:19701101T020000
RRULE:FREQ=YEARLY;BYMONTH=11;BYDAY=1SU
END:STANDARD
END:VTIMEZONE''';

  String kalender(String inhalt) =>
      'BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Probe//DE\r\n'
      'X-WR-CALNAME:Familie\r\n'
      '${inhalt.replaceAll('\n', '\r\n')}\r\nEND:VCALENDAR\r\n';

  Kalendereintrag eins(String vevent, {String zonen = ''}) => leseKalender(
    kalender('$zonen\nBEGIN:VEVENT\n$vevent\nEND:VEVENT'),
  ).eintraege.single;

  test('kein Kalender wirft', () {
    expect(() => leseKalender('Hallo'), throwsA(isA<KeinKalender>()));
  });

  test('der Name des Kalenders und ein ganztägiger Termin', () {
    final k = leseKalender(
      kalender('''
BEGIN:VEVENT
UID:a@probe
DTSTART;VALUE=DATE:20250614
DTEND;VALUE=DATE:20250615
SUMMARY:Sommerfest
END:VEVENT'''),
    );
    expect(k.name, 'Familie');
    final e = k.eintraege.single;
    expect(e.titel, 'Sommerfest');
    expect(e.uid, 'a@probe');
    expect(e.ganztaegig, isTrue);
    expect(e.beginn, DateTime(2025, 6, 14));
    expect(e.ende, DateTime(2025, 6, 15));
  });

  test('ganztägig ohne Ende ist ein Tag, mit DURATION mehrere', () {
    final ohne = eins('DTSTART;VALUE=DATE:20250614\nSUMMARY:Fest');
    expect(ohne.ende, DateTime(2025, 6, 15));
    final lang = eins('DTSTART;VALUE=DATE:20250720\nDURATION:P7D\nSUMMARY:See');
    expect(lang.ende, DateTime(2025, 7, 27));
  });

  test('mehrtägig: DTEND ist der Tag nach dem letzten', () {
    final e = eins('''
DTSTART;VALUE=DATE:20250720
DTEND;VALUE=DATE:20250727
SUMMARY:Urlaub an der See''');
    final t = termineAus([e], bis: DateTime(2030)).single;
    expect(t.tage, hasLength(7));
    expect(t.tage.first, DateTime(2025, 7, 20));
    expect(t.tage.last, DateTime(2025, 7, 26));
  });

  test('UTC, Ortszeit ohne Zone und TZID über die VTIMEZONE', () {
    final utc = eins(
      'DTSTART:20250704T120000Z\nDTEND:20250704T140000Z\nSUMMARY:A',
    );
    expect(utc.beginn.toUtc(), DateTime.utc(2025, 7, 4, 12));
    expect(utc.ende.toUtc(), DateTime.utc(2025, 7, 4, 14));

    final ort = eins('DTSTART:20250704T150000\nSUMMARY:B');
    expect(ort.beginn, DateTime(2025, 7, 4, 15));
    // Ohne Ende eine Stunde, damit ein Foto hineinfallen kann.
    expect(ort.ende, DateTime(2025, 7, 4, 16));

    // 19 Uhr in New York ist im September Sommerzeit (UTC-4), im Dezember
    // Normalzeit (UTC-5).
    final sommer = eins(
      'DTSTART;TZID=America/New_York:20250912T190000\n'
      'DTEND;TZID=America/New_York:20250912T220000\nSUMMARY:Konzert',
      zonen: vtimezoneNewYork,
    );
    expect(sommer.beginn.toUtc(), DateTime.utc(2025, 9, 12, 23));
    expect(sommer.ende.toUtc(), DateTime.utc(2025, 9, 13, 2));
    final winter = eins(
      'DTSTART;TZID=America/New_York:20251212T190000\nSUMMARY:Konzert',
      zonen: vtimezoneNewYork,
    );
    expect(winter.beginn.toUtc(), DateTime.utc(2025, 12, 13, 0));
  });

  test('eine TZID ohne VTIMEZONE gilt als Ortszeit, UTC als UTC', () {
    final fremd = eins(
      'DTSTART;TZID=Europe/Berlin:20250704T150000\nSUMMARY:Ohne Zone',
    );
    expect(fremd.beginn, DateTime(2025, 7, 4, 15));
    final utc = eins('DTSTART;TZID=UTC:20250704T150000\nSUMMARY:UTC');
    expect(utc.beginn.toUtc(), DateTime.utc(2025, 7, 4, 15));
  });

  test('gefaltete Zeilen, Maskierung und ein Wecker im Termin', () {
    final e = eins(
      'DTSTART;VALUE=DATE:20250901\n'
      'SUMMARY:Einschulung\\, Lena \\; mit \n Oma\\nund Opa\n'
      'BEGIN:VALARM\nACTION:DISPLAY\nSUMMARY:Erinnerung\n'
      'TRIGGER:-PT1H\nEND:VALARM',
    );
    expect(e.titel, 'Einschulung, Lena ; mit Oma und Opa');
  });

  test('jährlich: Geburtstag mit Ausnahme und Anzahl', () {
    final e = eins('''
DTSTART;VALUE=DATE:20200310
RRULE:FREQ=YEARLY;COUNT=5
EXDATE;VALUE=DATE:20220310
SUMMARY:Omas Geburtstag''');
    expect(e.jaehrlich, isNotNull);
    final t = termineAus([e], bis: DateTime(2040));
    expect([for (final x in t) x.von.year], [2020, 2021, 2023, 2024]);
    expect(t.last.bis, DateTime(2024, 3, 11));
  });

  test('jährlich mit UNTIL und Intervall', () {
    final e = eins('''
DTSTART;VALUE=DATE:20180501
RRULE:FREQ=YEARLY;INTERVAL=2;UNTIL=20240501
SUMMARY:Treffen''');
    final t = termineAus([e], bis: DateTime(2040));
    expect([for (final x in t) x.von.year], [2018, 2020, 2022, 2024]);
  });

  test('jährlich am zweiten Sonntag im Mai', () {
    final e = eins('''
DTSTART;VALUE=DATE:20230514
RRULE:FREQ=YEARLY;BYMONTH=5;BYDAY=2SU
SUMMARY:Muttertag''');
    final t = termineAus([e], bis: DateTime(2026));
    expect(
      [for (final x in t) x.von],
      [DateTime(2023, 5, 14), DateTime(2024, 5, 12), DateTime(2025, 5, 11)],
    );
  });

  test('jährlich mit Uhrzeit behält die Uhrzeit', () {
    final e = eins('''
DTSTART:20220610T150000
DTEND:20220610T180000
RRULE:FREQ=YEARLY
SUMMARY:Gartenfest''');
    final t = termineAus([e], bis: DateTime(2024, 12, 31));
    expect(t, hasLength(3));
    expect(t.last.von, DateTime(2024, 6, 10, 15));
    expect(t.last.bis, DateTime(2024, 6, 10, 18));
  });

  test('wöchentliche Reihen und abgesagte Termine bleiben draussen', () {
    final k = leseKalender(
      kalender('''
BEGIN:VEVENT
UID:t@probe
DTSTART:20250106T170000
RRULE:FREQ=WEEKLY;BYDAY=MO
SUMMARY:Training
END:VEVENT
BEGIN:VEVENT
UID:t@probe
RECURRENCE-ID:20250113T170000
DTSTART:20250114T170000
SUMMARY:Training verschoben
END:VEVENT
BEGIN:VEVENT
DTSTART;VALUE=DATE:20250301
STATUS:CANCELLED
SUMMARY:Abgesagt
END:VEVENT
BEGIN:VEVENT
DTSTART;VALUE=DATE:20250302
SUMMARY:Bleibt
END:VEVENT'''),
    );
    expect([for (final e in k.eintraege) e.titel], ['Bleibt']);
    expect(k.uebergangen, 3);
  });

  test('ein geänderter Einzeltermin ersetzt seine Folge der Reihe', () {
    final k = leseKalender(
      kalender('''
BEGIN:VEVENT
UID:g@probe
RECURRENCE-ID;VALUE=DATE:20240615
DTSTART;VALUE=DATE:20240616
SUMMARY:Gartenfest (verschoben)
END:VEVENT
BEGIN:VEVENT
UID:g@probe
DTSTART;VALUE=DATE:20230615
RRULE:FREQ=YEARLY
SUMMARY:Gartenfest
END:VEVENT'''),
    );
    final t = termineAus(k.eintraege, bis: DateTime(2025, 12, 31));
    final tage = [for (final x in t) (x.titel, x.von)]
      ..sort((a, b) => a.$2.compareTo(b.$2));
    expect(tage, [
      ('Gartenfest', DateTime(2023, 6, 15)),
      ('Gartenfest (verschoben)', DateTime(2024, 6, 16)),
      ('Gartenfest', DateTime(2025, 6, 15)),
    ]);
  });

  test('Einträge überstehen den Weg durch JSON', () {
    final e = eins('''
UID:x@probe
DTSTART;VALUE=DATE:20230514
RRULE:FREQ=YEARLY;BYMONTH=5;BYDAY=2SU;COUNT=3
EXDATE;VALUE=DATE:20240512
SUMMARY:Muttertag''');
    final zurueck = Kalendereintrag.ausJson(e.alsJson())!;
    expect(
      termineAus([zurueck], bis: DateTime(2030)),
      termineAus([e], bis: DateTime(2030)),
    );
    final zeit = eins('DTSTART:20250704T120000Z\nSUMMARY:A');
    final z2 = Kalendereintrag.ausJson(zeit.alsJson())!;
    expect(z2.beginn.toUtc(), DateTime.utc(2025, 7, 4, 12));
    expect(z2.ganztaegig, isFalse);
  });
}
