// #760: Nach jedem Lauf sagt die Sicherung dem Server, wie er ausging –
// für die Übersicht des Verwalters und die Warnung, wenn ein Telefon nicht
// mehr sichert. Nur Zähler und ein Kennwort, und den Lauf stört es nie.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault_mobil/sicherung/kamerarolle.dart';
import 'package:photo_vault_mobil/sicherung/lauf.dart';
import 'package:photo_vault_mobil/sicherung/sicherungsmeldung.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';

class _Rolle implements Kamerarolle {
  _Rolle(this.ids, this.datei);

  final List<String> ids;
  final File datei;

  @override
  Future<List<Rolleneintrag>> eintraege({required bool videos}) async => [
    for (final id in ids)
      Rolleneintrag(
        id: id,
        geaendert: DateTime(2026, 6, 1),
        aufgenommen: DateTime(2026, 6, 1, 12),
        video: false,
        dateien: (_) async => [
          Rollendatei(teil: 'bild', name: 'IMG_$id.JPG', datei: datei),
        ],
      ),
  ];

  @override
  Future<void> aufraeumen() async {}

  @override
  Future<int> loesche(List<String> ids) async => 0;

  @override
  Future<List<String>> vorhanden(List<String> ids) async => ids;
}

void main() {
  late Directory ordner;
  late Sicherungsstand stand;
  late File datei;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_sicherungsmeldung_');
    stand = Sicherungsstand.oeffne(ordner)
      ..einstellungen = const Sicherungseinstellungen(an: true);
    datei = File('${ordner.path}/IMG_1.JPG')..writeAsBytesSync([1, 2, 3]);
  });

  tearDown(() {
    stand.schliesse();
    ordner.deleteSync(recursive: true);
  });

  Laufbericht bericht({
    int gesamt = 10,
    int offen = 0,
    int fehlgeschlagen = 0,
    Laufabbruch? abbruch,
  }) => Laufbericht(
    ende: DateTime(2026, 12, 1),
    gesamt: gesamt,
    offen: offen,
    hochgeladen: 0,
    vorhanden: 0,
    fehlgeschlagen: fehlgeschlagen,
    vollstaendig: abbruch == null,
    abbruch: abbruch,
  );

  test('nur Zähler und ein Kennwort', () {
    expect(sicherungsmeldung(bericht(offen: 2, fehlgeschlagen: 1)), {
      'sicherung': {'offen': 3, 'fehler': null},
    });
    for (final a in Laufabbruch.values) {
      expect(sicherungsfehler(bericht(abbruch: a)), a.name);
    }
    // Eine leere Kamerarolle – so sieht es auch ohne Zugriff auf die Fotos
    // aus – gilt nicht als gesichert.
    expect(sicherungsfehler(bericht(gesamt: 0)), 'keineAufnahmen');
    expect(
      sicherungsfehler(bericht(gesamt: 0, abbruch: Laufabbruch.serverWeg)),
      'serverWeg',
    );
  });

  Future<Laufbericht> laufe(
    Future<http.Response> Function(http.Request) stand_,
    List<String> anfragen,
  ) async {
    var n = 0;
    final v = Serververbindung(
      Uri.parse('http://localhost:1/'),
      'pv1_test',
      client: MockClient((r) async {
        final pfad = r.url.path;
        anfragen.add('${r.method} $pfad');
        if (pfad.endsWith('/api/v1/geraete/stand')) return stand_(r);
        if (pfad.endsWith('/api/v1/speicher')) {
          return http.Response(jsonEncode({'stufe': 'ausreichend'}), 200);
        }
        if (pfad.endsWith('/api/v1/pruefsummen')) {
          return http.Response(jsonEncode({'vorhanden': {}}), 200);
        }
        if (r.method == 'POST' && pfad.endsWith('/api/v1/hochladen')) {
          return http.Response(
            '',
            201,
            headers: {'location': '/api/v1/hochladen/${++n}'},
          );
        }
        if (r.method == 'PATCH') {
          return http.Response(
            '',
            204,
            headers: {
              'upload-offset': '${r.bodyBytes.length}',
              'pv-ausgang': 'imported',
              'pv-aufnahme': 'a$n',
            },
          );
        }
        return http.Response('', 404);
      }),
    );
    try {
      return await Sicherungslauf(
        rolle: _Rolle(['e1', 'e2'], datei),
        verbindung: v,
        stand: stand,
        wer: 'app',
        pruefTakt: const Duration(milliseconds: 20),
      ).laufe();
    } finally {
      v.schliesse();
    }
  }

  test('nach dem Lauf, mit dem Bericht schon gespeichert, eine Meldung ohne '
      'Dateinamen', () async {
    final gemeldet = <Object?>[];
    Laufbericht? gespeichert;
    final anfragen = <String>[];
    final b = await laufe((r) async {
      gespeichert = stand.letzterLauf;
      gemeldet.add(jsonDecode(r.body));
      return http.Response('{"gespeichert":true}', 200);
    }, anfragen);

    expect(b.geschafft, isTrue);
    expect(gemeldet, [
      {
        'sicherung': {'offen': 0, 'fehler': null},
      },
    ]);
    expect(
      gespeichert?.ende.millisecondsSinceEpoch,
      b.ende.millisecondsSinceEpoch,
      reason: 'erst der Bericht, dann die Meldung',
    );
    expect(anfragen.last, 'POST /api/v1/geraete/stand');
    expect(jsonEncode(gemeldet), isNot(contains('IMG_')));
  });

  test(
    'ein Server bis 3.91 lehnt sie ab – der Lauf merkt davon nichts',
    () async {
      final b = await laufe(
        (_) async => http.Response('{"fehler":"Ungültiger Gerätestand"}', 400),
        [],
      );
      expect(b.geschafft, isTrue);
      expect(b.hochgeladen, 2);
      expect(
        stand.letzterLauf?.ende.millisecondsSinceEpoch,
        b.ende.millisecondsSinceEpoch,
      );
    },
  );

  test('ein Server, der nicht antwortet, hält nur bis zur Frist auf', () async {
    final nie = Completer<http.Response>();
    final v = Serververbindung(
      Uri.parse('http://localhost:1/'),
      'pv1_test',
      client: MockClient((_) => nie.future),
    );
    addTearDown(v.schliesse);
    final uhr = Stopwatch()..start();
    await meldeSicherungsstand(
      v,
      bericht(),
      frist: const Duration(milliseconds: 200),
    );
    expect(uhr.elapsed, lessThan(const Duration(seconds: 2)));
  });
}
