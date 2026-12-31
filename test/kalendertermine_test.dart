import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/kalender_bibliothek.dart';
import 'package:kern/services/kalenderquellen.dart';
import 'package:kern/services/kalendertermine.dart';
import 'package:kern/services/reisen.dart';

/// Termine aus dem Kalender (#763): welche zählen und wofür.
void main() {
  Termin termin(
    String titel,
    DateTime von,
    DateTime bis, {
    bool ganz = false,
    String? konto,
  }) =>
      Termin(titel: titel, von: von, bis: bis, ganztaegig: ganz, konto: konto);

  group('Auswahl', () {
    test('nur Termine mit einem Foto im Zeitfenster', () {
      final fest = termin(
        'Sommerfest',
        DateTime(2025, 6, 14, 14),
        DateTime(2025, 6, 14, 18),
      );
      final arzt = termin(
        'Kinderarzt',
        DateTime(2025, 6, 16, 9),
        DateTime(2025, 6, 16, 10),
      );
      final zeiten = [
        DateTime(2025, 6, 14, 13, 59).millisecondsSinceEpoch,
        DateTime(2025, 6, 14, 15).millisecondsSinceEpoch,
        DateTime(2025, 6, 16, 10).millisecondsSinceEpoch,
      ]..sort();
      expect(termineMitFotos([fest, arzt], zeiten), [fest]);
      expect(termineMitFotos([fest], const []), isEmpty);
    });

    test('Ausschlusswörter nehmen auch Teile von Wörtern heraus', () {
      final e = [
        Kalendereintrag(
          uid: '1',
          titel: 'Zahnarzt Lena',
          beginn: DateTime(2025, 1, 2),
          ende: DateTime(2025, 1, 3),
          ganztaegig: true,
        ),
        Kalendereintrag(
          uid: '2',
          titel: 'Müllabfuhr',
          beginn: DateTime(2025, 1, 3),
          ende: DateTime(2025, 1, 4),
          ganztaegig: true,
        ),
        Kalendereintrag(
          uid: '3',
          titel: 'Taufe',
          beginn: DateTime(2025, 1, 4),
          ende: DateTime(2025, 1, 5),
          ganztaegig: true,
        ),
      ];
      final t = termineAus(
        e,
        bis: DateTime(2026),
        ausschluss: ausschlusswoerterAus('arzt, MULL\n\n'),
      );
      expect([for (final x in t) x.titel], ['Taufe']);
      expect(ausschlusswoerterAus('Arzt, arzt; Müll'), ['Arzt', 'Müll']);
    });

    test('was nach „bis“ liegt, zählt nicht', () {
      final e = Kalendereintrag(
        uid: '',
        titel: 'Geburtstag',
        beginn: DateTime(2000, 5, 1),
        ende: DateTime(2000, 5, 2),
        ganztaegig: true,
        jaehrlich: const Jahresregel(),
      );
      final t = termineAus([e], bis: DateTime(2003, 5, 1));
      expect([for (final x in t) x.von.year], [2000, 2001, 2002]);
    });
  });

  group('Tagestitel', () {
    test('der kürzere Termin steht vorn, höchstens zwei', () {
      final titel = Tagestitel([
        termin(
          'Urlaub an der See',
          DateTime(2025, 7, 20),
          DateTime(2025, 7, 27),
          ganz: true,
        ),
        termin(
          'Sommerfest',
          DateTime(2025, 7, 22, 15),
          DateTime(2025, 7, 22, 20),
        ),
        termin(
          'Hafenfest',
          DateTime(2025, 7, 22),
          DateTime(2025, 7, 23),
          ganz: true,
        ),
      ]);
      expect(titel.fuer(DateTime(2025, 7, 21, 12)), 'Urlaub an der See');
      expect(titel.fuer(DateTime(2025, 7, 22, 9)), 'Sommerfest · Hafenfest');
      expect(titel.fuer(DateTime(2025, 7, 27)), isNull);
      expect(Tagestitel.leer.fuer(DateTime(2025, 7, 22)), isNull);
    });

    test('über Mitternacht zählen beide Tage', () {
      final titel = Tagestitel([
        termin(
          'Silvester',
          DateTime(2025, 12, 31, 20),
          DateTime(2026, 1, 1, 2),
        ),
      ]);
      expect(titel.fuer(DateTime(2025, 12, 31)), 'Silvester');
      expect(titel.fuer(DateTime(2026, 1, 1)), 'Silvester');
      expect(titel.fuer(DateTime(2026, 1, 2)), isNull);
    });
  });

  group('Reisen', () {
    final see = termin(
      'Urlaub an der See',
      DateTime(2025, 7, 20),
      DateTime(2025, 7, 27),
      ganz: true,
    );
    final fest = termin(
      'Sommerfest',
      DateTime(2025, 7, 22, 15),
      DateTime(2025, 7, 22, 20),
    );
    final elternzeit = termin(
      'Elternzeit',
      DateTime(2025, 5, 1),
      DateTime(2025, 9, 1),
      ganz: true,
    );

    test('ein Termin, der die Reise trägt, gibt ihr den Namen', () {
      expect(
        terminFuerZeitraum(
          [fest, see, elternzeit],
          DateTime(2025, 7, 20, 10),
          DateTime(2025, 7, 26, 18),
        ),
        'Urlaub an der See',
      );
    });

    test('ein einzelner Tag oder ein viel längerer Termin nicht', () {
      expect(
        terminFuerZeitraum(
          [fest, elternzeit],
          DateTime(2025, 7, 20, 10),
          DateTime(2025, 7, 26, 18),
        ),
        isNull,
      );
    });

    test('erkenneReisen nimmt den Namen aus dem Termin', () {
      final aufnahmen = <Reiseaufnahme>[
        for (var i = 0; i < 30; i++)
          (
            id: 'z$i',
            zeit: DateTime(2025, 1, 1).add(Duration(days: i * 5)),
            breite: 52.5,
            laenge: 13.4,
            land: 'Deutschland',
            region: null,
            stadt: 'Berlin',
          ),
        for (var i = 0; i < 7; i++)
          (
            id: 's$i',
            zeit: DateTime(2025, 7, 20 + i, 12),
            breite: 54.1,
            laenge: 12.1,
            land: 'Deutschland',
            region: null,
            stadt: 'Rostock',
          ),
      ];
      final ohne = erkenneReisen(aufnahmen, ohneOrt: '?');
      expect(ohne.single.name, 'Rostock');
      final mit = erkenneReisen(aufnahmen, ohneOrt: '?', termine: [see]);
      expect(mit.single.name, 'Urlaub an der See');
    });
  });

  test('Suche: ein Wort am Anfang eines Wortes im Titel, ohne Akzente', () {
    final t = [
      termin('Sommerfest Kita', DateTime(2025, 6, 14), DateTime(2025, 6, 15)),
      termin(
        'Großes Familientreffen',
        DateTime(2025, 8, 1),
        DateTime(2025, 8, 2),
      ),
    ];
    expect(termineZumWort(t, 'sommer'), [t[0]]);
    expect(termineZumWort(t, 'GROSSES'), [t[1]]);
    expect(termineZumWort(t, 'fest'), isEmpty);
  });

  test('Termine überstehen den Weg durch JSON, auch mit Konto', () {
    final a = termin(
      'See',
      DateTime(2025, 7, 20),
      DateTime(2025, 7, 27),
      ganz: true,
      konto: 'k1',
    );
    final b = termin(
      'Fest',
      DateTime.utc(2025, 6, 14, 12),
      DateTime.utc(2025, 6, 14, 16),
    );
    expect(Termin.ausJson(a.alsJson()), a);
    final zurueck = Termin.ausJson(b.alsJson())!;
    expect(zurueck.von.toUtc(), b.von);
    expect(a.alsJson()['von'], '2025-07-20');
    expect(Termin.ausJson({'titel': '', 'von': 'x'}), isNull);
  });

  group('in der Bibliothek', () {
    late AppDatabase db;
    late Directory ordner;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      ordner = await Directory.systemTemp.createTemp('pv_kalender_');
    });
    tearDown(() async {
      await db.close();
      await ordner.delete(recursive: true);
    });

    Future<void> foto(String id, DateTime zeit) => db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: 'originals/$id.jpg',
            checksum: 'pruef-$id',
            type: 'IMAGE',
            fileCreatedAt: zeit,
            importedAt: DateTime(2026),
            isTrashed: Value(id.startsWith('weg')),
          ),
        );

    // Die Probe aus dem Befund: ein ganztägiger, ein mehrtägiger, ein
    // zeitzonenbehafteter und ein jährlicher Termin.
    const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
X-WR-CALNAME:Familie
BEGIN:VTIMEZONE
TZID:Fern/Ost
BEGIN:STANDARD
TZOFFSETFROM:+0900
TZOFFSETTO:+0900
DTSTART:19700101T000000
END:STANDARD
END:VTIMEZONE
BEGIN:VEVENT
UID:1
DTSTART;VALUE=DATE:20250614
SUMMARY:Sommerfest
END:VEVENT
BEGIN:VEVENT
UID:2
DTSTART;VALUE=DATE:20250720
DTEND;VALUE=DATE:20250727
SUMMARY:Urlaub an der See
END:VEVENT
BEGIN:VEVENT
UID:3
DTSTART;TZID=Fern/Ost:20250912T190000
DTEND;TZID=Fern/Ost:20250912T220000
SUMMARY:Konzert in Tokio
END:VEVENT
BEGIN:VEVENT
UID:4
DTSTART;VALUE=DATE:20200310
RRULE:FREQ=YEARLY
SUMMARY:Omas Geburtstag
END:VEVENT
BEGIN:VEVENT
UID:5
DTSTART;VALUE=DATE:20250801
SUMMARY:Elternabend
END:VEVENT
END:VCALENDAR
''';

    test('Fotos im Zeitfenster ergeben Vorschläge mit dem richtigen Titel, '
        'ohne Quelle sind die Titel weg', () async {
      // Sommerfest: drei Fotos am Tag, eines am Tag danach.
      for (var i = 0; i < 3; i++) {
        await foto('f$i', DateTime(2025, 6, 14, 12 + i));
      }
      await foto('danach', DateTime(2025, 6, 15, 9));
      // Urlaub: vier Fotos über die Woche, eines im Papierkorb.
      for (var i = 0; i < 4; i++) {
        await foto('u$i', DateTime(2025, 7, 20 + i, 10));
      }
      await foto('weg1', DateTime(2025, 7, 25, 10));
      // Konzert 19–22 Uhr in UTC+9 = 10–13 Uhr UTC.
      for (var i = 0; i < 3; i++) {
        await foto('k$i', DateTime.utc(2025, 9, 12, 10 + i, 30));
      }
      await foto('vorher', DateTime.utc(2025, 9, 12, 9, 30));
      // Geburtstag 2023 und 2024 mit Fotos, 2025 ohne.
      for (var i = 0; i < 3; i++) {
        await foto('g23_$i', DateTime(2023, 3, 10, 15, i));
        await foto('g24_$i', DateTime(2024, 3, 10, 15, i));
      }
      // Elternabend: kein Foto.

      final kalender = LokalerKalender(
        Kalenderablage.neben(ordner),
        db,
        uhr: () => DateTime(2025, 12, 1),
      );
      final q = await kalender.dateiHinzufuegen('', ics);
      expect(q.name, 'Familie');
      expect(q.anzahl, 5);

      final termine = await kalender.termine();
      expect(
        {for (final t in termine) t.titel},
        {
          'Sommerfest',
          'Urlaub an der See',
          'Konzert in Tokio',
          'Omas Geburtstag',
        },
      );

      final alben = await termineAlsAlben(db, termine);
      final namen = {for (final a in alben) a.name: a.ids};
      expect(namen.keys.toSet(), {
        'Sommerfest',
        'Urlaub an der See',
        'Konzert in Tokio',
        'Omas Geburtstag 2024',
        'Omas Geburtstag 2023',
      });
      expect(namen['Sommerfest'], ['f0', 'f1', 'f2']);
      expect(namen['Urlaub an der See'], ['u0', 'u1', 'u2', 'u3']);
      expect(namen['Konzert in Tokio'], ['k0', 'k1', 'k2']);

      // Ein Album gleichen Namens gibt es schon – der Vorschlag entfällt.
      await db.createAlbum(
        AlbumsCompanion.insert(
          id: 'a1',
          name: 'sommerfest',
          createdAt: DateTime(2025, 6, 20),
        ),
      );
      expect([
        for (final a in await termineAlsAlben(db, termine)) a.name,
      ], isNot(contains('Sommerfest')));

      // Abgeschaltet zählt der Kalender nicht, entfernt ist er fort.
      await kalender.schalte(q.id, aktiv: false);
      expect(await kalender.termine(), isEmpty);
      await kalender.schalte(q.id, aktiv: true);
      expect(await kalender.termine(), isNotEmpty);
      await kalender.entferne(q.id);
      expect(await kalender.termine(), isEmpty);
      expect((await kalender.stand()).quellen, isEmpty);
    });

    test('Ausschlusswörter gelten für die Termine der Ablage', () async {
      await foto('f', DateTime(2025, 6, 14, 12));
      final kalender = LokalerKalender(
        Kalenderablage.neben(ordner),
        db,
        uhr: () => DateTime(2025, 12, 1),
      );
      await kalender.dateiHinzufuegen('Familie', ics);
      expect(await kalender.termine(), hasLength(1));
      await kalender.setzeAusschluss(['sommer']);
      expect(await kalender.termine(), isEmpty);
      expect((await kalender.stand()).ausschluss, ['sommer']);
    });

    test('die Suche findet Fotos über den Titel eines Termins', () async {
      await foto('f1', DateTime(2025, 6, 14, 12));
      await foto('f2', DateTime(2025, 6, 15, 12));
      expect(await db.textfundstellen('sommerfest'), isEmpty);
      db.kalendertermine = [
        termin(
          'Sommerfest Kita',
          DateTime(2025, 6, 14),
          DateTime(2025, 6, 15),
          ganz: true,
        ),
        termin(
          'Partnerfest',
          DateTime(2025, 6, 15),
          DateTime(2025, 6, 16),
          ganz: true,
          konto: 'partner',
        ),
      ];
      expect(await db.textfundstellen('sommerfest'), ['f1']);
      expect(await db.textfundstellen('Kita Sommer'), ['f1']);
      // Die Termine eines Partners meinen seine Fotos, nicht diese.
      expect(await db.textfundstellen('partnerfest'), isEmpty);
    });

    test(
      'keine ICS-Datei: verständlicher Fehler, nichts gespeichert',
      () async {
        final kalender = LokalerKalender(Kalenderablage.neben(ordner), db);
        await expectLater(
          kalender.dateiHinzufuegen('x', 'kein Kalender'),
          throwsA(
            isA<Kalenderfehler>().having(
              (f) => f.kennung,
              'kennung',
              'pv_kalender_kein_kalender',
            ),
          ),
        );
        expect((await kalender.stand()).quellen, isEmpty);
        await expectLater(
          kalender.aboHinzufuegen('https://beispiel.invalid/k.ics'),
          throwsA(isA<Kalenderfehler>()),
        );
      },
    );
  });
}
