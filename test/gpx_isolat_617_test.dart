import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kern/berechne.dart';
import 'package:photo_vault/services/google_zeitachse.dart';
import 'package:photo_vault/services/gpx.dart';

/// Grosse Zeitachsen abseits der Oberfläche (#617).
///
/// Eine Records.json hat oft einige hundert MB. Vorher wurde sie in der
/// Oberfläche als Text gelesen, der Text ins Isolat kopiert und dort zu
/// einem Baum aus Maps gemacht, der mehrere GB belegte; die Suche nach dem
/// Zeitversatz lief danach wieder in der Oberfläche. Jetzt geht nur der
/// Pfad hinüber, die Datei wird gestreamt zerlegt, und zurück kommen drei
/// Zahlenreihen samt Vorschlag.
void main() {
  late Directory ordner;
  setUp(() => ordner = Directory.systemTemp.createTempSync('pv_617_'));
  tearDown(() => ordner.deleteSync(recursive: true));

  String ablegen(String name, String inhalt) =>
      (File('${ordner.path}/$name')..writeAsStringSync(inhalt)).path;

  Matcher gpxFehler(GpxAbbruch grund) =>
      throwsA(isA<GpxFehler>().having((f) => f.grund, 'grund', grund));

  /// Eine Ortung, wie sie in einer echten Records.json steht – mit allem,
  /// was das Verorten nicht braucht und was den Baum so gross machte.
  Map<String, Object?> ortung(double breite, double laenge, Object zeit) => {
    'latitudeE7': (breite * 1e7).round(),
    'longitudeE7': (laenge * 1e7).round(),
    'accuracy': 12,
    'activity': [
      {
        'activity': [
          {'type': 'STILL', 'confidence': 76},
          {'type': 'ON_FOOT', 'confidence': 12},
        ],
        'timestamp': '2019-07-01T10:00:00.000Z',
      },
    ],
    'locationMetadata': [
      {
        'wifiScan': {
          'accessPoints': [
            {'mac': '123456789', 'strength': -50},
          ],
        },
      },
    ],
    'source': 'WIFI',
    if (zeit is int) 'timestampMs': '$zeit' else 'timestamp': zeit,
  };

  group('Zeitachse aus der Datei', () {
    test('Records.json: dieselben Punkte wie aus dem Text', () async {
      final inhalt = jsonEncode({
        'locations': [
          ortung(48.2, 11.6, '2019-07-01T10:20:00.000+02:00'),
          ortung(48.1, 11.5, 1561975200000), // 2019-07-01T10:00:00Z
          // Kein Ort auf der Erde und keine Zeit: beides fällt weg.
          ortung(123.0, 11.5, '2019-07-01T10:30:00Z'),
          {'latitudeE7': 481000000, 'longitudeE7': 115000000},
        ],
      });
      final ausDatei = await liesZeitachseDatei(
        ablegen('Records.json', inhalt),
      );
      final ausText = liesZeitachse(inhalt);

      expect(ausDatei.map((p) => p.zeit), [
        DateTime.utc(2019, 7, 1, 8, 20),
        DateTime.utc(2019, 7, 1, 10),
      ]);
      expect(ausDatei.breiten.first, closeTo(48.2, 1e-9));
      expect(ausDatei.zeiten, ausText.zeiten);
      expect(ausDatei.breiten, ausText.breiten);
      expect(ausDatei.laengen, ausText.laengen);
    });

    test('was nicht zu lesen ist, ist ein GpxFehler', () async {
      await expectLater(
        liesZeitachseDatei(ablegen('halb.json', '{"locations": [')),
        gpxFehler(GpxAbbruch.unlesbar),
      );
      await expectLater(
        liesZeitachseDatei(ablegen('leer.json', '')),
        gpxFehler(GpxAbbruch.unlesbar),
      );
      final bild = File('${ordner.path}/bild.json')
        ..writeAsBytesSync(const [0x7B, 0xFF, 0xD8, 0xFF, 0x7D]);
      await expectLater(
        liesZeitachseDatei(bild.path),
        gpxFehler(GpxAbbruch.unlesbar),
      );
      await expectLater(
        liesZeitachseDatei('${ordner.path}/gibt-es-nicht.json'),
        gpxFehler(GpxAbbruch.unlesbar),
      );
      await expectLater(
        liesZeitachseDatei(ablegen('fremd.json', '{"foo": [1, 2]}')),
        gpxFehler(GpxAbbruch.leer),
      );
    });

    test('eine Ortung an anderer Stelle bleibt, was sie dort ist', () {
      // Eingedampft wird nur, was nirgends sonst etwas hergäbe: Ein
      // Eintrag mit `latitudeE7`, der zugleich ein Aufenthalt ist, bleibt
      // ein Aufenthalt.
      final spur = liesZeitachse(
        jsonEncode({
          'timelineObjects': [
            {
              'latitudeE7': 10,
              'longitudeE7': 10,
              'timestamp': '2020-08-01T08:00:00Z',
              'placeVisit': {
                'location': {'latitudeE7': 450000000, 'longitudeE7': 70000000},
                'duration': {'startTimestamp': '2020-08-01T09:00:00Z'},
              },
            },
          ],
        }),
      );
      expect(spur, hasLength(1));
      expect(spur.single.zeit, DateTime.utc(2020, 8, 1, 9));
      expect(spur.single.breite, closeTo(45, 1e-9));
    });
  });

  group('Im Isolat', () {
    const gpx =
        '<?xml version="1.0"?><gpx version="1.1"><trk><trkseg>'
        '<trkpt lat="52.1" lon="13.1"><ele>40</ele>'
        '<time>2024-06-03T09:10:00Z</time></trkpt>'
        '<trkpt lat="52.0" lon="13.0"><time>2024-06-03T09:00:00Z</time>'
        '</trkpt></trkseg></trk></gpx>';

    test('nur der Pfad geht hinüber, zurück kommt eine Zeitspur', () async {
      final pfad = ablegen(
        'Records.json',
        jsonEncode({
          'locations': [
            for (var m = 0; m < 60; m += 10)
              ortung(
                52 + m / 1000,
                13,
                DateTime.utc(2024, 6, 3, 9, m).toIso8601String(),
              ),
          ],
        }),
      );
      final spur = await berechne(liesSpurdatei, pfad);
      expect(spur, isA<Zeitspur>());
      expect(spur, hasLength(6));
      expect(spur.last.zeit, DateTime.utc(2024, 6, 3, 9, 50));
    });

    test('GPX geht denselben Weg und ergibt dieselbe Spur', () async {
      final spur = await berechne(liesSpurdatei, ablegen('weg.gpx', gpx));
      final bisher = liesGpx(gpx);
      expect(spur.map((p) => (p.zeit, p.breite, p.laenge)), [
        for (final p in bisher) (p.zeit, p.breite, p.laenge),
      ]);
    });

    test('ein GpxFehler kommt als GpxFehler zurück', () async {
      // Der Bildschirm fängt nur GpxFehler – kämen sie als RemoteError
      // an, blieben Kreisel und gesperrter Knopf stehen.
      await expectLater(
        berechne(liesSpurdatei, ablegen('halb.json', '[{"startTime": ')),
        gpxFehler(GpxAbbruch.unlesbar),
      );
      await expectLater(
        berechne(liesSpurdatei, ablegen('brief.gpx', 'Das ist ein Brief.')),
        gpxFehler(GpxAbbruch.keinGpx),
      );
    });
  });

  group('Der Vorschlag', () {
    // Eine Spur von 09:00 bis 11:00 UTC, alle zehn Minuten ein Punkt.
    final spur = Zeitspur.aus([
      for (var m = 0; m <= 120; m += 10)
        (
          zeit: DateTime.utc(2024, 6, 3, 9).add(Duration(minutes: m)),
          breite: 52 + m / 1000,
          laenge: 13.0,
          hoehe: null,
        ),
    ]);
    // Fünf Fotos, zwei Stunden versetzt (MESZ), dazu eins drei Tage
    // davor und eins knapp innerhalb des Umfelds danach.
    final zeiten = [
      DateTime.utc(2024, 5, 31, 12),
      for (var m = 0; m <= 120; m += 30)
        DateTime.utc(2024, 6, 3, 11).add(Duration(minutes: m)),
      DateTime.utc(2024, 6, 4, 11),
    ];
    final fotozeiten = Int64List.fromList([
      for (final z in zeiten) z.microsecondsSinceEpoch,
    ]);

    test('nimmt nur Fotos im Umfeld und findet den Versatz', () {
      final vorschlag = schlageVerortungVor(spur, fotozeiten);
      expect(vorschlag.kandidaten, [1, 2, 3, 4, 5, 6]);
      expect(vorschlag.versatz, const Duration(hours: -2));
      expect(
        vorschlag.versatz,
        besterVersatz(spur, [for (final i in vorschlag.kandidaten) zeiten[i]]),
      );
    });

    test('im Isolat dasselbe', () async {
      // Wie der Bildschirm: eine Funktion ohne Rahmen, Spur und Zeiten
      // als Auftrag.
      final vorschlag = await berechne(_vorschlag, (
        spur: spur,
        fotozeiten: fotozeiten,
      ));
      expect(vorschlag.kandidaten, [1, 2, 3, 4, 5, 6]);
      expect(vorschlag.versatz, const Duration(hours: -2));
      expect(vorschlag.spur.zeiten, spur.zeiten);
    });

    test('eine leere Spur schlägt nichts vor, statt zu werfen', () {
      final vorschlag = schlageVerortungVor(Zeitspur.aus(const []), fotozeiten);
      expect(vorschlag.kandidaten, isEmpty);
      expect(vorschlag.versatz, Duration.zero);
    });
  });

  group('Die Zeitspur', () {
    test('bleibt eine Liste von Spurpunkten, nur unveränderlich', () {
      final spur = Zeitspur.aus([
        (zeit: DateTime.utc(2024), breite: 1.0, laenge: 2.0, hoehe: 5.0),
      ]);
      expect(spur.single.zeit, DateTime.utc(2024));
      expect(spur.single.zeit.isUtc, isTrue);
      expect(spur.single.breite, 1.0);
      expect(identical(Zeitspur.aus(spur), spur), isTrue);
      expect(() => spur.add(spur.first), throwsUnsupportedError);
    });

    test('rechnet wie bisher auf DateTime – auch bei krummen Zeiten', () {
      // Massstab ist die bisherige Rechnung auf DateTime und Duration,
      // hier nachgebaut: Lücken unter einer Millisekunde, gleiche Zeiten,
      // Lücken über einer halben Stunde, Zeiten vor und nach der Spur.
      final zufall = Random(617);
      for (var lauf = 0; lauf < 20; lauf++) {
        var t = DateTime.utc(2024, 6, 3);
        final punkte = <Spurpunkt>[];
        for (var i = 0; i < 300; i++) {
          t = t.add(
            Duration(
              microseconds: switch (zufall.nextInt(6)) {
                0 => 0,
                1 => zufall.nextInt(999),
                2 => 31 * 60 * 1000000,
                _ => zufall.nextInt(600 * 1000000),
              },
            ),
          );
          punkte.add((
            zeit: t,
            breite: zufall.nextDouble() * 10,
            laenge: zufall.nextDouble() * 10,
            hoehe: null,
          ));
        }
        final spur = Zeitspur.aus(punkte);
        final anfang = punkte.first.zeit.subtract(const Duration(minutes: 10));
        final spanne = t.difference(anfang) + const Duration(minutes: 20);
        final zeiten = [
          for (var i = 0; i < 400; i++)
            anfang.add(
              Duration(
                microseconds: (zufall.nextDouble() * spanne.inMicroseconds)
                    .floor(),
              ),
            ),
          // Genau auf den Punkten, wo gleiche Zeiten zählen.
          for (var i = 0; i < 100; i++)
            punkte[zufall.nextInt(punkte.length)].zeit,
        ];
        for (final z in zeiten) {
          final bisher = _ortWieBisher(punkte, z);
          final jetzt = ortZurZeit(spur, z);
          expect(
            jetzt == null ? null : (jetzt.breite, jetzt.laenge),
            bisher == null ? null : (bisher.breite, bisher.laenge),
            reason: 'Lauf $lauf, $z',
          );
        }
      }
    });
  });
}

Verortungsvorschlag _vorschlag(
  ({Zeitspur spur, Int64List fotozeiten}) auftrag,
) => schlageVerortungVor(auftrag.spur, auftrag.fotozeiten);

/// `ortZurZeit`, wie es vor #617 auf [DateTime] und [Duration] rechnete.
({double breite, double laenge})? _ortWieBisher(
  List<Spurpunkt> spur,
  DateTime zeit,
) {
  if (spur.isEmpty) return null;
  final z = zeit.toUtc();
  if (z.isBefore(spur.first.zeit)) {
    return spur.first.zeit.difference(z) <= gpxRandtoleranz
        ? (breite: spur.first.breite, laenge: spur.first.laenge)
        : null;
  }
  if (z.isAfter(spur.last.zeit)) {
    return z.difference(spur.last.zeit) <= gpxRandtoleranz
        ? (breite: spur.last.breite, laenge: spur.last.laenge)
        : null;
  }
  var links = 0;
  var rechts = spur.length - 1;
  while (links < rechts) {
    final mitte = (links + rechts + 1) ~/ 2;
    if (spur[mitte].zeit.isAfter(z)) {
      rechts = mitte - 1;
    } else {
      links = mitte;
    }
  }
  final vor = spur[links];
  if (vor.zeit == z || links == spur.length - 1) {
    return (breite: vor.breite, laenge: vor.laenge);
  }
  final nach = spur[links + 1];
  final luecke = nach.zeit.difference(vor.zeit);
  if (luecke > gpxHoechsteLuecke) return null;
  if (luecke.inMilliseconds == 0) {
    return (breite: vor.breite, laenge: vor.laenge);
  }
  final anteil = z.difference(vor.zeit).inMilliseconds / luecke.inMilliseconds;
  return (
    breite: vor.breite + (nach.breite - vor.breite) * anteil,
    laenge: vor.laenge + (nach.laenge - vor.laenge) * anteil,
  );
}
