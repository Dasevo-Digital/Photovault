import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kern/services/jahresrueckblick.dart';
import 'package:path/path.dart' as p;

void main() {
  Jahresaufnahme aufnahme(
    String id,
    DateTime wann, {
    bool video = false,
    bool favorit = false,
    int bewertung = 0,
    double? schaerfe,
    String? land,
    String? ort,
    bool geraten = false,
    bool monatOffen = false,
    bool tagOffen = false,
  }) => (
    id: id,
    wann: wann,
    video: video,
    favorit: favorit,
    bewertung: bewertung,
    schaerfe: schaerfe,
    land: land,
    ort: ort,
    datumGeraten: geraten,
    monatOffen: monatOffen,
    tagOffen: tagOffen || monatOffen,
  );

  group('Zahlen', () {
    test('Fotos, Videos, Tage, Länder, Orte und Monate', () {
      final z = jahreszahlen([
        aufnahme('a', DateTime(2025, 3, 1, 9), land: 'DE', ort: 'Goslar'),
        aufnahme('b', DateTime(2025, 3, 1, 17), land: 'DE', ort: 'Goslar'),
        aufnahme('c', DateTime(2025, 7, 4), video: true, land: 'IT'),
        aufnahme('d', DateTime(2025, 7, 9), geraten: true),
      ]);
      expect(z.fotos, 3);
      expect(z.videos, 1);
      expect(z.tage, 2, reason: 'zwei am selben Tag, eins geraten');
      expect(z.laender, {'DE', 'IT'});
      expect(z.orte, {'Goslar'});
      expect(z.jeMonat[2], 2);
      expect(z.jeMonat[6], 2);
      expect(z.staerksterMonat, 3, reason: 'bei Gleichstand der frühere');
    });

    test('nur Tage, die bekannt sind (#694)', () {
      final z = jahreszahlen([
        aufnahme('a', DateTime(2025, 3, 1, 9)),
        // Nur auf Juli bzw. 2025 datiert: Ihr Datum ist der Anker am 1.,
        // fotografiert wurde dort nicht.
        aufnahme('juli', DateTime(2025, 7), tagOffen: true),
        aufnahme('jahr', DateTime(2025), monatOffen: true),
      ]);
      expect(z.fotos, 3);
      expect(z.tage, 1);
    });

    test('um die Umstellung auf Sommerzeit jeder Tag für sich (#694)', () {
      // In Ortszeit: Ohne Zone mit Sommerzeit war das immer richtig; unter
      // TZ=Europe/Berlin galten der 29. und 30. März als ein Tag.
      expect(
        jahreszahlen([
          aufnahme('a', DateTime(2026, 3, 29, 12)),
          aufnahme('b', DateTime(2026, 3, 30, 12)),
        ]).tage,
        2,
      );
    });

    test(
      'Tage mit Fotos in Zeitzonen mit Sommerzeit (#694)',
      () async {
        final sdk = Platform.environment['FLUTTER_ROOT'];
        final dart = sdk == null
            ? 'dart'
            : p.join(sdk, 'bin', 'cache', 'dart-sdk', 'bin', 'dart');
        for (final zone in [
          'Europe/Berlin',
          'America/New_York',
          'Australia/Lord_Howe',
        ]) {
          final r = await Process.run(
            dart,
            ['run', 'test/fixtures/jahreszahlen_zeitzone.dart', '2026'],
            environment: {'TZ': zone},
          );
          expect(r.exitCode, 0, reason: '$zone: ${r.stderr}');
          expect(jsonDecode(r.stdout as String), {
            'jahr': 365,
            'europaFruehling': 4,
            'europaHerbst': 3,
            'amerikaFruehling': 3,
            'lordHowe': 6,
          }, reason: zone);
        }
      },
      // Windows kennt TZ nicht in dieser Form.
      skip: Platform.isWindows,
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test('ein leeres Jahr hat keinen stärksten Monat', () {
      expect(jahreszahlen(const []).staerksterMonat, isNull);
    });
  });

  group('Auswahl', () {
    test(
      'jeder Monat mit Fotos kommt vor, auch neben einem Favoritenurlaub',
      () {
        final urlaub = [
          for (var i = 0; i < 30; i++)
            aufnahme('u$i', DateTime(2025, 8, 1 + i % 28), favorit: true),
        ];
        final auswahl = jahresauswahl([
          ...urlaub,
          aufnahme('jan', DateTime(2025, 1, 5)),
          aufnahme('mai', DateTime(2025, 5, 5)),
        ], groesse: 6);
        expect(auswahl, hasLength(6));
        expect(auswahl, containsAll(['jan', 'mai']));
        expect(auswahl.first, 'jan', reason: 'nach Datum geordnet');
      },
    );

    test('innerhalb eines Monats: Favorit vor Sternen vor Schärfe', () {
      final auswahl = jahresauswahl([
        aufnahme('scharf', DateTime(2025, 2, 1), schaerfe: 900),
        aufnahme('sterne', DateTime(2025, 2, 2), bewertung: 4),
        aufnahme('favorit', DateTime(2025, 2, 3), favorit: true),
      ], groesse: 1);
      expect(auswahl, ['favorit']);
      expect(
        jahresauswahl([
          aufnahme('scharf', DateTime(2025, 2, 1), schaerfe: 900),
          aufnahme('weich', DateTime(2025, 2, 2), schaerfe: 10),
        ], groesse: 1),
        ['scharf'],
      );
    });

    test('Videos und geratene Daten kommen nicht hinein', () {
      expect(
        jahresauswahl([
          aufnahme('v', DateTime(2025, 1, 1), video: true, favorit: true),
          aufnahme('g', DateTime(2025, 1, 1), geraten: true, favorit: true),
          aufnahme('f', DateTime(2025, 1, 2)),
        ]),
        ['f'],
      );
    });
  });

  group('Jahresfilm (#685)', () {
    test('je Monat mit sicheren Fotos ein Kapitel, in Monatsfolge', () {
      final film = jahresfilm([
        aufnahme('mai1', DateTime(2025, 5, 3)),
        aufnahme('jan1', DateTime(2025, 1, 9)),
        aufnahme('jan2', DateTime(2025, 1, 2), bewertung: 3),
        // Weder Video noch geratenes Datum noch nur das Jahr machen ein
        // Kapitel.
        aufnahme('v', DateTime(2025, 3, 1), video: true),
        aufnahme('g', DateTime(2025, 4, 1), geraten: true),
        aufnahme('j', DateTime(2025, 1, 1), monatOffen: true, favorit: true),
      ]);
      expect([for (final k in film) k.monat], [1, 5]);
      expect(film.first.ids, ['jan2', 'jan1'], reason: 'nach Datum');
      expect(film.last.ids, ['mai1']);
    });

    test('zwei bis vier je Monat, höchstens 40 im ganzen Film', () {
      final alle = [
        for (var m = 1; m <= 12; m++)
          for (var i = 0; i < 10; i++)
            aufnahme('m$m-$i', DateTime(2025, m, 1 + i), bewertung: i % 5),
      ];
      final film = jahresfilm(alle);
      expect(film, hasLength(12));
      final zahl = [for (final k in film) k.ids.length];
      expect(zahl.reduce((a, b) => a + b), jahresfilmHoechstens);
      for (final n in zahl) {
        expect(n, inInclusiveRange(2, 4));
      }
    });

    test(
      'ein Favoritenurlaub bekommt höchstens vier, die Monate ihr bestes',
      () {
        final film = jahresfilm([
          for (var i = 0; i < 30; i++)
            aufnahme('u$i', DateTime(2025, 8, 1 + i % 28), favorit: true),
          aufnahme('feb', DateTime(2025, 2, 5)),
          aufnahme('okt1', DateTime(2025, 10, 5)),
          aufnahme('okt2', DateTime(2025, 10, 6), bewertung: 2),
        ]);
        expect(
          {for (final k in film) k.monat: k.ids.length},
          {2: 1, 8: 4, 10: 2},
        );
      },
    );

    test('ist der Platz knapp, bekommt erst jeder Monat sein bestes', () {
      final film = jahresfilm([
        for (final m in [3, 6, 9])
          for (var i = 0; i < 5; i++)
            aufnahme('m$m-$i', DateTime(2025, m, 1 + i), bewertung: i),
      ], hoechstens: 5);
      expect(
        {for (final k in film) k.monat: k.ids},
        {
          3: ['m3-3', 'm3-4'],
          6: ['m6-3', 'm6-4'],
          9: ['m9-4'],
        },
      );
    });

    test('das beste Foto eines Monats ist auch sein Monatsbestes', () {
      final alle = [
        aufnahme('a', DateTime(2025, 1, 1)),
        aufnahme('b', DateTime(2025, 1, 2), favorit: true),
        aufnahme('c', DateTime(2025, 1, 3), bewertung: 5),
        aufnahme('d', DateTime(2025, 7, 3), schaerfe: 10),
        aufnahme('e', DateTime(2025, 7, 4), schaerfe: 90),
        aufnahme('v', DateTime(2025, 9, 4), video: true),
      ];
      final beste = monatsbeste(alle);
      expect(beste, [(monat: 1, id: 'b'), (monat: 7, id: 'e')]);
      final film = jahresfilm(alle);
      for (final b in beste) {
        expect(film.firstWhere((k) => k.monat == b.monat).ids, contains(b.id));
      }
    });
  });

  group('Vorschau der Jahreskarte (#684)', () {
    test('die besten Monatsbesten, nach Datum', () {
      final vorschau = jahresvorschau([
        for (var i = 0; i < 10; i++)
          aufnahme('u$i', DateTime(2025, 8, 1 + i), favorit: true),
        aufnahme('jan', DateTime(2025, 1, 5), bewertung: 2),
        aufnahme('mar', DateTime(2025, 3, 5), bewertung: 4),
        aufnahme('mai', DateTime(2025, 5, 5), bewertung: 3),
        aufnahme('nov', DateTime(2025, 11, 5)),
      ]);
      // Der Urlaub nur mit seinem besten, der schwächste Monat fällt weg.
      expect(vorschau, ['jan', 'mar', 'mai', 'u0']);
    });

    test('mit wenigen Monaten füllen die nächstbesten auf', () {
      expect(
        jahresvorschau([
          aufnahme('a', DateTime(2025, 12, 1)),
          aufnahme('b', DateTime(2025, 12, 2), bewertung: 1),
          aufnahme('c', DateTime(2025, 12, 3), bewertung: 2),
        ]),
        ['a', 'b', 'c'],
      );
    });
  });

  group('Höhepunkte (#686)', () {
    test('der Tag mit den meisten Aufnahmen, nur mit sicherem Tag', () {
      final r = staerksterTag([
        aufnahme('a', DateTime(2025, 5, 1, 9)),
        aufnahme('b', DateTime(2025, 5, 1, 18), video: true),
        aufnahme('c', DateTime(2025, 6, 2, 10)),
        aufnahme('d', DateTime(2025, 6, 2, 11)),
        // Drei auf dem 1. Juli, aber keinem davon ist der Tag sicher.
        aufnahme('g', DateTime(2025, 7, 1), geraten: true),
        aufnahme('m', DateTime(2025, 7, 1), tagOffen: true),
        aufnahme('j', DateTime(2025, 7, 1), monatOffen: true),
      ]);
      expect(r, (tag: DateTime(2025, 5, 1), fotos: 1, videos: 1));
    });

    test('die Liste des Tages ist die Menge, die er zählt (#692)', () {
      final alle = [
        aufnahme('spaet', DateTime(2025, 7, 1, 18)),
        aufnahme('frueh', DateTime(2025, 7, 1, 9), video: true),
        // Auf den 1. Juli datiert, das Dateidatum ist ein anderes: Hier
        // zählt die Datierung, [wann] ist ihr Tag.
        aufnahme('scan', DateTime(2025, 7, 1)),
        aufnahme('geraten', DateTime(2025, 7, 1, 12), geraten: true),
        aufnahme('juli', DateTime(2025, 7, 1), tagOffen: true),
        aufnahme('jahr', DateTime(2025, 7, 1), monatOffen: true),
        aufnahme('anderer', DateTime(2025, 7, 2, 9)),
      ];
      final rekord = staerksterTag(alle)!;
      expect(rekord, (tag: DateTime(2025, 7, 1), fotos: 2, videos: 1));
      final liste = aufnahmenAmTag(alle, rekord.tag);
      expect(liste, ['scan', 'frueh', 'spaet'], reason: 'nach Datum');
      expect(liste.length, rekord.fotos + rekord.videos);
      expect(aufnahmenAmTag(alle, DateTime(2025, 7, 2, 15)), ['anderer']);
      expect(aufnahmenAmTag(alle, DateTime(2025, 7, 3)), isEmpty);
    });

    test('ohne Tag mit zwei Aufnahmen gibt es keinen Rekord', () {
      expect(
        staerksterTag([
          aufnahme('a', DateTime(2025, 5, 1)),
          aufnahme('b', DateTime(2025, 5, 2)),
        ]),
        isNull,
      );
      expect(staerksterTag(const []), isNull);
    });

    test('zum ersten Mal: neue Länder und Orte mit ihrem ersten Tag', () {
      final e = zumErstenMal(
        [
          aufnahme('a', DateTime(2025, 3, 2), land: 'Germany', ort: 'Bonn'),
          aufnahme('b', DateTime(2025, 9, 4), land: 'Japan', ort: 'Kyoto'),
          aufnahme('c', DateTime(2025, 9, 1), land: 'Japan', ort: 'Tokyo'),
          aufnahme('d', DateTime(2025, 4, 1), land: 'Germany', ort: 'Goslar'),
          // Paris in Texas ist nicht das in Frankreich.
          aufnahme('e', DateTime(2025, 5, 1), land: 'France', ort: 'Paris'),
          aufnahme(
            'f',
            DateTime(2025, 6, 1),
            land: 'United States',
            ort: 'Paris',
          ),
          // Geratene Daten behaupten nichts.
          aufnahme('g', DateTime(2025, 1, 1), land: 'Peru', geraten: true),
        ],
        fruehereLaender: {'Germany', 'France', 'United States'},
        fruehereOrte: {
          (land: 'Germany', ort: 'Bonn'),
          (land: 'France', ort: 'Paris'),
        },
      )!;
      expect(e.laender, [(land: 'Japan', tag: DateTime(2025, 9, 1))]);
      expect(e.orte, [
        (land: 'Germany', ort: 'Goslar', tag: DateTime(2025, 4, 1)),
        (land: 'United States', ort: 'Paris', tag: DateTime(2025, 6, 1)),
        (land: 'Japan', ort: 'Tokyo', tag: DateTime(2025, 9, 1)),
        (land: 'Japan', ort: 'Kyoto', tag: DateTime(2025, 9, 4)),
      ]);
    });

    test('ohne frühere Orte oder ohne Neues: keine Karte', () {
      final dieses = [
        aufnahme('a', DateTime(2025, 3, 2), land: 'Germany', ort: 'Bonn'),
      ];
      expect(
        zumErstenMal(dieses, fruehereLaender: {}, fruehereOrte: {}),
        isNull,
        reason: 'die Bibliothek beginnt in diesem Jahr',
      );
      expect(
        zumErstenMal(
          dieses,
          fruehereLaender: {'Germany'},
          fruehereOrte: {(land: 'Germany', ort: 'Bonn')},
        ),
        isNull,
      );
    });

    test(
      'die Zahlenzeile: Fotos, Videos, Tage, Länder – ohne Nullen (#695)',
      () {
        final z = jahreszahlen([
          aufnahme('a', DateTime(2025, 3, 1, 9), land: 'DE', ort: 'Goslar'),
          aufnahme('b', DateTime(2025, 7, 4), video: true, land: 'IT'),
        ]);
        expect(jahreszahlenzeile(z), [
          (art: Jahreszahl.fotos, anzahl: 1),
          (art: Jahreszahl.videos, anzahl: 1),
          (art: Jahreszahl.tage, anzahl: 2),
          (art: Jahreszahl.laender, anzahl: 2),
        ], reason: 'Orte nennt die Seite, nicht die Zeile');
        // Nur Videos: kein „0 Fotos“.
        expect(
          jahreszahlenzeile(
            jahreszahlen([aufnahme('v', DateTime(2025, 5, 5), video: true)]),
          ),
          [
            (art: Jahreszahl.videos, anzahl: 1),
            (art: Jahreszahl.tage, anzahl: 1),
          ],
        );
        expect(jahreszahlenzeile(jahreszahlen(const [])), isEmpty);
      },
    );

    test('der Vergleich: je Fotos, Videos und Tage der Unterschied (#695)', () {
      // Das Beispiel aus dem Fehlerbericht: 300 Fotos weniger, 500 Videos
      // mehr – eine Zahl allein sagte je nach Oberfläche „weniger“ oder
      // „mehr“.
      final jetzt = Jahreszahlen(
        fotos: 700,
        videos: 600,
        tage: 120,
        laender: const {},
        orte: const {},
        jeMonat: List.filled(12, 0),
      );
      const vorher = (jahr: 2025, fotos: 1000, videos: 100, tage: 120);
      expect(vorjahresunterschiede(jetzt, vorher), [
        (art: Jahreszahl.fotos, anzahl: -300),
        (art: Jahreszahl.videos, anzahl: 500),
        (art: Jahreszahl.tage, anzahl: 0),
      ]);
      expect(vorjahreszeile(vorher), [
        (art: Jahreszahl.fotos, anzahl: 1000),
        (art: Jahreszahl.videos, anzahl: 100),
        (art: Jahreszahl.tage, anzahl: 120),
      ]);
      // Ohne Videos in beiden Jahren keine Zeile dafür.
      expect(
        [
          for (final u in vorjahresunterschiede(
            jahreszahlen([aufnahme('a', DateTime(2026, 1, 1))]),
            (jahr: 2025, fotos: 3, videos: 0, tage: 2),
          ))
            u.art,
        ],
        [Jahreszahl.fotos, Jahreszahl.tage],
      );
    });

    test('Vorjahr nur, wenn es dort Aufnahmen gab', () {
      expect(vorjahresvergleich(2026, jahreszahlen(const [])), isNull);
      expect(
        vorjahresvergleich(
          2026,
          jahreszahlen([
            aufnahme('a', DateTime(2025, 3, 2)),
            aufnahme('b', DateTime(2025, 3, 2), video: true),
          ]),
        ),
        (jahr: 2025, fotos: 1, videos: 1, tage: 1),
      );
    });

    test('am häufigsten im Bild und die längste Reise', () {
      expect(
        haeufigstePerson([
          (person: 'Ada', anzahl: 3),
          (person: 'Ben', anzahl: 7),
          (person: 'Cem', anzahl: 7),
        ]),
        (person: 'Ben', anzahl: 7),
      );
      expect(haeufigstePerson<String>(const []), isNull);

      final reisen = [
        (n: 'Harz', von: DateTime(2025, 2, 1), bis: DateTime(2025, 2, 3)),
        (n: 'Rom', von: DateTime(2025, 5, 1), bis: DateTime(2025, 5, 10, 18)),
        (n: 'Ostsee', von: DateTime(2025, 8, 1), bis: DateTime(2025, 8, 10)),
      ];
      final l = laengsteReise(reisen, von: (r) => r.von, bis: (r) => r.bis)!;
      expect(l.reise.n, 'Rom', reason: 'gleich lang, die frühere');
      expect(l.tage, 10);
      expect(
        laengsteReise(const <DateTime>[], von: (d) => d, bis: (d) => d),
        isNull,
      );
    });
  });
}
