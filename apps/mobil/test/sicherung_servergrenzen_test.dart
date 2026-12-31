// #531: Ist der Server voll oder gerade nicht bereit, hört die Sicherung
// auf, statt jeden Eintrag scheitern zu lassen – und meldet der
// Sofortsicherung nicht „geschafft“.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/tus.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/sicherung.dart';
import 'package:photo_vault_mobil/sicherung/dienst.dart';
import 'package:photo_vault_mobil/sicherung/kamerarolle.dart';
import 'package:photo_vault_mobil/sicherung/lauf.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';

import 'hilfen/attrappe.dart';

/// Eine Rolle mit festen Einträgen, die mitschreibt, was sie bereitstellt.
class _Rolle implements Kamerarolle {
  _Rolle(this.ids, this.datei);

  final List<String> ids;
  final File datei;
  final geholt = <String>[];

  @override
  Future<List<Rolleneintrag>> eintraege({required bool videos}) async => [
    for (final id in ids)
      Rolleneintrag(
        id: id,
        geaendert: DateTime(2026, 6, 1),
        aufgenommen: DateTime(2026, 6, 1, 12),
        video: false,
        dateien: (_) async {
          geholt.add(id);
          return [Rollendatei(teil: 'bild', name: '$id.JPG', datei: datei)];
        },
      ),
  ];

  @override
  Future<void> aufraeumen() async {}

  @override
  Future<int> loesche(List<String> ids) async => 0;

  @override
  Future<List<String>> vorhanden(List<String> ids) async => ids;
}

/// Ein Server zum Schein, der tus so weit spricht, wie der Lauf es braucht.
class _Server {
  String stufe = 'ausreichend';

  /// Antworten auf das Anlegen eines Uploads, eine je Versuch; danach
  /// klappt es.
  final anlegen = <http.Response>[];
  final anfragen = <String>[];
  var hochgeladen = 0;

  Future<http.Response> antworte(http.Request r) async {
    final pfad = r.url.path;
    anfragen.add('${r.method} $pfad');
    if (pfad.endsWith('/api/v1/speicher')) {
      return http.Response(jsonEncode({'stufe': stufe}), 200);
    }
    if (pfad.endsWith('/api/v1/pruefsummen')) {
      return http.Response(jsonEncode({'vorhanden': {}}), 200);
    }
    if (r.method == 'POST' && pfad.endsWith('/api/v1/hochladen')) {
      if (anlegen.isNotEmpty) return anlegen.removeAt(0);
      return http.Response(
        '',
        201,
        headers: {'location': '/api/v1/hochladen/${anfragen.length}'},
      );
    }
    if (r.method == 'PATCH') {
      hochgeladen++;
      return http.Response(
        '',
        204,
        headers: {
          'upload-offset': '${r.bodyBytes.length}',
          'pv-ausgang': 'imported',
          'pv-aufnahme': 'a$hochgeladen',
        },
      );
    }
    return http.Response('', 404);
  }
}

void main() {
  late Directory ordner;
  late Sicherungsstand stand;
  late File datei;
  late _Server server;
  late Serververbindung verbindung;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_servergrenzen_');
    stand = Sicherungsstand.oeffne(ordner)
      ..einstellungen = const Sicherungseinstellungen(an: true);
    datei = File('${ordner.path}/IMG_1.JPG')..writeAsBytesSync([1, 2, 3]);
    server = _Server();
    verbindung = Serververbindung(
      Uri.parse('http://localhost:1/'),
      'pv1_test',
      client: MockClient(server.antworte),
    );
  });

  tearDown(() {
    verbindung.schliesse();
    stand.schliesse();
    ordner.deleteSync(recursive: true);
  });

  Sicherungslauf lauf(
    Kamerarolle rolle, {
    List<Duration> wiederholung = const [
      Duration(milliseconds: 10),
      Duration(milliseconds: 10),
    ],
    Duration laengstesWarten = const Duration(minutes: 2),
  }) => Sicherungslauf(
    rolle: rolle,
    verbindung: verbindung,
    stand: stand,
    wer: 'app',
    gruppe: 1,
    pruefTakt: const Duration(milliseconds: 20),
    wiederholung: wiederholung,
    laengstesWarten: laengstesWarten,
  );

  test('507 beim Hochladen beendet den Lauf: kein Eintrag scheitert, und '
      '„geschafft“ gilt nicht', () async {
    final rolle = _Rolle(['e1', 'e2', 'e3'], datei);
    server.anlegen.add(http.Response('Speicher voll', 507));
    final bericht = await lauf(rolle).laufe();

    expect(bericht.abbruch, Laufabbruch.serverVoll);
    expect(stand.fehler, isEmpty, reason: 'kein Fehlschlag je Eintrag');
    expect(bericht.fehlgeschlagen, 0);
    expect(bericht.offen, 3);
    expect(bericht.geschafft, isFalse);
    // Die Einträge dahinter wurden nicht mehr bereitgestellt (unter iOS
    // hiesse das: nicht aus iCloud geladen).
    expect(rolle.geholt, ['e1']);
  });

  test('sagt der Server vorher, dass er voll ist, wird nichts '
      'bereitgestellt', () async {
    final rolle = _Rolle(['e1', 'e2'], datei);
    server.stufe = 'voll';
    final bericht = await lauf(rolle).laufe();

    expect(bericht.abbruch, Laufabbruch.serverVoll);
    expect(rolle.geholt, isEmpty);
    expect(stand.fehler, isEmpty);
    // Danach nur noch die Meldung an den Verwalter (#760).
    expect(server.anfragen, [
      'GET /api/v1/speicher',
      'POST /api/v1/geraete/stand',
    ]);
  });

  test('503 mit Retry-After: Der Lauf wartet so lange, versucht es noch '
      'einmal und kommt durch', () async {
    final rolle = _Rolle(['e1'], datei);
    server.anlegen.add(http.Response('', 503, headers: {'retry-after': '1'}));
    final uhr = Stopwatch()..start();
    final bericht = await lauf(rolle).laufe();

    expect(uhr.elapsed, greaterThanOrEqualTo(const Duration(seconds: 1)));
    expect(bericht.abbruch, isNull);
    expect(bericht.hochgeladen, 1);
    expect(bericht.geschafft, isTrue);
    expect(stand.fehler, isEmpty);
  });

  test('bleibt der Server bei 502–504 bzw. 429, hört der Lauf nach den '
      'Wiederholungen auf – ohne Fehlschlag', () async {
    for (final status in [429, 502, 503, 504]) {
      stand.letzterLauf = null;
      final rolle = _Rolle(['x$status'], datei);
      server.anlegen
        ..clear()
        ..addAll([for (var i = 0; i < 3; i++) http.Response('', status)]);
      final bericht = await lauf(rolle).laufe();

      expect(bericht.abbruch, Laufabbruch.serverWeg, reason: '$status');
      expect(stand.fehler, isEmpty, reason: '$status');
      expect(server.anlegen, isEmpty, reason: 'drei Versuche bei $status');
      expect(bericht.geschafft, isFalse);
    }
  });

  test('verlangt Retry-After länger, als der Lauf warten mag, hört er '
      'gleich auf', () async {
    final rolle = _Rolle(['e1'], datei);
    server.anlegen.add(
      http.Response('', 429, headers: {'retry-after': '3600'}),
    );
    final uhr = Stopwatch()..start();
    final bericht = await lauf(
      rolle,
      laengstesWarten: const Duration(seconds: 5),
    ).laufe();

    expect(uhr.elapsed, lessThan(const Duration(seconds: 5)));
    expect(bericht.abbruch, Laufabbruch.serverWeg);
    expect(stand.fehler, isEmpty);
  });

  test('ein Fehler, der an der Datei liegt, trifft weiter nur sie', () async {
    final rolle = _Rolle(['kaputt', 'gut'], datei);
    server.anlegen.add(http.Response('', 400));
    final bericht = await lauf(rolle).laufe();

    expect(bericht.abbruch, isNull);
    expect(stand.fehler.keys, ['kaputt']);
    expect(bericht.hochgeladen, 1);
    // Ein Fehlschlag, der beim nächsten Lauf wieder drankommt: noch nicht
    // „geschafft“.
    expect(bericht.vollstaendig, isTrue);
    expect(bericht.geschafft, isFalse);
  });

  test('„geschafft“ trotz endgültig abgelehnter Datei – sie käme auch '
      'beim nächsten Mal nicht herein', () {
    final b = Laufbericht(
      ende: DateTime(2026),
      gesamt: 3,
      offen: 0,
      hochgeladen: 2,
      vorhanden: 0,
      fehlgeschlagen: 1,
      abgelehnt: 1,
      vollstaendig: true,
    );
    expect(b.geschafft, isTrue);
    final zurueck = Laufbericht.ausJson(
      jsonDecode(jsonEncode(b.alsJson())) as Map<String, Object?>,
    );
    expect(zurueck.geschafft, isTrue);
    expect(zurueck.abgelehnt, 1);

    final abgebrochen = Laufbericht.ausJson({
      ...b.alsJson(),
      'abbruch': Laufabbruch.serverVoll.name,
    });
    expect(abgebrochen.abbruch, Laufabbruch.serverVoll);
    expect(abgebrochen.geschafft, isFalse);
  });

  test('Retry-After als Sekunden oder als Datum', () {
    expect(erneutNachAus({'retry-after': '30'}), const Duration(seconds: 30));
    final spaeter = DateTime.now().toUtc().add(const Duration(minutes: 2));
    final datum = erneutNachAus({'retry-after': HttpDate.format(spaeter)});
    expect(datum!.inSeconds, inInclusiveRange(100, 120));
    expect(erneutNachAus({'retry-after': 'bald'}), isNull);
    expect(erneutNachAus(const {}), isNull);
    expect(
      TusHochladen.wartezeit(
        Serverfehler(429, '', erneutNach: const Duration(seconds: 9)),
        const Duration(seconds: 2),
      ),
      const Duration(seconds: 9),
    );
  });

  testWidgets('die Sicherungsseite sagt „Server voll“, und „Jetzt sichern“ '
      'auch', (tester) async {
    // Echte Anfragen an die Attrappe, nicht die 400 des Testrahmens.
    final vorher = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = vorher);
    final server = await tester.runAsync(
      () => starteAttrappe((r) async {
        if (r.uri.path != '/api/v1/speicher') return false;
        r.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'stufe': 'voll'}));
        return true;
      }),
    );
    final eigener = Directory.systemTemp.createTempSync('pv_servervoll_');
    addTearDown(() => eigener.deleteSync(recursive: true));
    Sicherungsstand.oeffne(eigener)
      ..einstellungen = const Sicherungseinstellungen(an: true)
      ..schliesse();
    final rolle = _Rolle(['e1'], datei);
    final d = Sicherungsdienst(
      ordner: eigener,
      server: server!,
      token: 'pv1_test',
      rolle: (_) => rolle,
      netz: (_) async => true,
    )..zugriff = Zugriff.erlaubt;
    addTearDown(d.dispose);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Sicherungsseite(dienst: d),
      ),
    );
    final t = AppTexte.of(tester.element(find.byType(Sicherungsseite)));
    final antwort = await tester.runAsync(d.sichereJetzt);
    await tester.pump();

    expect(antwort, Sicherungsantwort.serverVoll, reason: '${d.fehler}');
    expect(d.wartet, Wartegrund.serverVoll);
    expect(rolle.geholt, isEmpty);
    expect(find.text(t.sicherungServerVoll), findsOneWidget);
  });
}
