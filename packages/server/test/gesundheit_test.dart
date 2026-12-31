import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';

class _Verbindung implements HttpConnectionInfo {
  _Verbindung(String adresse) : remoteAddress = InternetAddress(adresse);
  @override
  final InternetAddress remoteAddress;
  @override
  int get localPort => 8790;
  @override
  int get remotePort => 40000;
}

/// Wie es dem Server geht (#535): `/api/v1/gesundheit`, das Lebenszeichen
/// und die Benachrichtigungen.
void main() {
  // Adressen als Zahlen – im Text sähen sie aus wie ein echtes Netz.
  String v4(int a, int b, int c, int d) => '$a.$b.$c.$d';
  final heim = v4(192, 168, 1, 20);
  final draussen = v4(203, 0, 113, 9);

  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Konto erika;
  late Konto max;
  var frei = 500 * 1000 * 1000 * 1000;

  Speicherwaechter speicher() => Speicherwaechter(
    ordner,
    messung: (_) async =>
        Speicherstand(gesamt: 1000 * 1000 * 1000 * 1000, frei: frei),
  );

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_gesundheit_');
    sdb = Serverdatenbank.imSpeicher();
    konten = Kontodienst(
      sdb,
      Tresorschluessel(List.filled(32, 9)),
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
    );
    bibliotheken = Bibliotheken(
      wurzel: Directory('${ordner.path}/bibliotheken'),
      eingang: Directory('${ordner.path}/eingang'),
      ruhe: const Duration(hours: 1),
    );
    erika = await konten.legeAn('erika', 'ein langes passwort');
    max = await konten.legeAn('max', 'ein langes passwort', verwalter: false);
    frei = 500 * 1000 * 1000 * 1000;
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    if (Platform.isMacOS || Platform.isLinux) {
      await Process.run('chmod', ['-R', 'u+w', ordner.path]);
    }
    await ordner.delete(recursive: true);
  });

  Future<(int, Map<String, Object?>)> frage(
    Handler api, {
    required String von,
    String? token,
    Map<String, String> kopf = const {},
  }) async {
    final r = await api(
      Request(
        'GET',
        Uri.parse('http://server/api/v1/gesundheit'),
        headers: {if (token != null) 'authorization': 'Bearer $token', ...kopf},
        context: {'shelf.io.connection_info': _Verbindung(von)},
      ),
    );
    return (
      r.statusCode,
      (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>(),
    );
  }

  Map<String, Object?> bereich(Map<String, Object?> g, String name) =>
      ((g['bereiche']! as Map)[name]! as Map).cast<String, Object?>();

  group('/api/v1/gesundheit', () {
    test('alles gut: 200 aus dem Heimnetz, ohne Anmeldung', () async {
      final s = speicher();
      await s.pruefe();
      final api = baueApi(
        konten: konten,
        bibliotheken: bibliotheken,
        speicher: s,
      );
      final (status, g) = await frage(api, von: heim);
      expect(status, 200);
      expect(g['stufe'], 'ok');
      expect(bereich(g, 'speicher')['stufe'], 'ok');
      expect(bereich(g, 'datenbank')['stufe'], 'ok');
      expect(bereich(g, 'bibliotheken'), containsPair('konten', 2));
      expect(lebenszeichenKrank(g), isFalse);
    });

    test('voller Speicher: 503, und das Lebenszeichen schlägt an', () async {
      frei = 1000;
      final s = speicher();
      await s.pruefe();
      final api = baueApi(
        konten: konten,
        bibliotheken: bibliotheken,
        speicher: s,
      );
      final (status, g) = await frage(api, von: heim);
      expect(status, 503);
      expect(g['stufe'], 'fehler');
      expect(bereich(g, 'speicher')['stufe'], 'fehler');
      expect(lebenszeichenKrank(g), isTrue);
    });

    test('knapper Speicher: Warnung, aber gesund', () async {
      frei = 5 * 1000 * 1000 * 1000;
      final s = speicher();
      await s.pruefe();
      final g = await Gesundheit(
        konten: konten,
        bibliotheken: bibliotheken,
        speicher: s,
      ).pruefe();
      expect(g['stufe'], 'warnung');
      expect(lebenszeichenKrank(g), isFalse);
    });

    test('von draussen nur für Verwalter', () async {
      final api = baueApi(
        konten: konten,
        bibliotheken: bibliotheken,
        absender: Absender(['privat']),
      );
      // Über einen vertrauten Proxy, der die Adresse von draussen nennt.
      final kopf = {'x-forwarded-for': draussen};
      expect((await frage(api, von: heim, kopf: kopf)).$1, 401);
      final nutzer = konten.meldeAn(max.id, 'Telefon', draussen).token;
      expect((await frage(api, von: heim, kopf: kopf, token: nutzer)).$1, 403);
      final verwalter = konten.meldeAn(erika.id, 'Rechner', draussen).token;
      expect(
        (await frage(api, von: heim, kopf: kopf, token: verwalter)).$1,
        200,
      );
    });

    test('eine Bibliothek, die sich nicht öffnen lässt: Fehler mit Namen '
        'nur für Verwalter', () async {
      // Eine Datei, wo der Ordner der Bibliothek hingehört.
      File('${ordner.path}/bibliotheken/${erika.id}')
        ..createSync(recursive: true)
        ..writeAsStringSync('kein Ordner');
      await expectLater(bibliotheken.fuer(erika.id), throwsA(anything));
      final api = baueApi(konten: konten, bibliotheken: bibliotheken);

      final (status, anonym) = await frage(api, von: heim);
      expect(status, 503);
      final b = bereich(anonym, 'bibliotheken');
      expect(b['stufe'], 'fehler');
      expect(b['nichtGeoeffnet'], 1);
      expect(b.containsKey('fehler'), isFalse);
      expect(jsonEncode(anonym), isNot(contains('erika')));

      final token = konten.meldeAn(erika.id, 'Rechner', heim).token;
      final (_, voll) = await frage(api, von: heim, token: token);
      expect(
        (bereich(voll, 'bibliotheken')['fehler']! as List).single,
        containsPair('konto', 'erika'),
      );
      // Die Datenbank ist in Ordnung: kein Grund für das Lebenszeichen.
      expect(lebenszeichenKrank(voll), isFalse);
    });

    test('ein Datenordner, der kein Schreiben annimmt', () async {
      final eingang = Directory('${ordner.path}/eingang')..createSync();
      await Process.run('chmod', ['500', eingang.path]);
      final g = await Gesundheit(
        konten: konten,
        bibliotheken: bibliotheken,
      ).pruefe();
      expect(bereich(g, 'datenbank')['stufe'], 'fehler');
      expect(lebenszeichenKrank(g), isTrue);
    }, skip: Platform.isWindows ? 'chmod' : null);

    test('eine gescheiterte Sicherung ist ein Fehler, aber kein Grund für '
        'das Lebenszeichen', () async {
      final daten = Directory('${ordner.path}/daten')..createSync();
      final nas = Directory('${ordner.path}/nas')..createSync();
      final sicherung = Serversicherung(
        daten: daten,
        ziel: nas,
        tresor: Tresorschluessel(List.filled(32, 9)),
        konten: konten,
        bibliotheken: bibliotheken,
      );
      await sicherung.einrichten('eine lange passphrase');
      File('${nas.path}/${Serversicherung.markeName}').deleteSync();
      await sicherung.jetzt();
      final g = await Gesundheit(
        konten: konten,
        bibliotheken: bibliotheken,
        sicherung: sicherung,
      ).pruefe();
      expect(bereich(g, 'sicherung')['stufe'], 'fehler');
      expect(bereich(g, 'sicherung')['zustand'], 'zielFehlt');
      expect(g['stufe'], 'fehler');
      expect(lebenszeichenKrank(g), isFalse);
      sicherung.beende();
    });

    test('Warteschlangen zur Auskunft', () async {
      await bibliotheken.fuer(erika.id);
      final g = await Gesundheit(
        konten: konten,
        bibliotheken: bibliotheken,
      ).pruefe();
      final w = bereich(g, 'warteschlangen');
      expect(w['stufe'], 'ok');
      expect(w['videofassungen'], 0);
      expect(w['gastpruefung'], 0);
      expect(w['auswertung'], isA<Map>());
    });
  });

  group('Benachrichtigungen', () {
    late HttpServer empfaenger;
    late List<
      ({String pfad, Map<String, String> abfrage, String kopf, String text})
    >
    eingang;
    var antwortStatus = 200;

    setUp(() async {
      eingang = [];
      antwortStatus = 200;
      empfaenger = await shelf_io.serve(
        (Request r) async {
          eingang.add((
            pfad: r.url.path,
            abfrage: r.url.queryParameters,
            kopf:
                '${r.headers['authorization'] ?? ''}'
                '${r.headers['x-gotify-key'] ?? ''}',
            text: await r.readAsString(),
          ));
          return Response(antwortStatus);
        },
        InternetAddress.loopbackIPv4,
        0,
      );
    });
    tearDown(() => empfaenger.close(force: true));

    Uri adresse(String pfad) => Uri.parse(
      'http://${InternetAddress.loopbackIPv4.address}:${empfaenger.port}$pfad',
    );

    test('die Art aus der Adresse oder ausdrücklich', () {
      expect(
        Meldeziel.artVon(Uri.parse('https://ntfy.example.org/fotos')),
        Meldeart.ntfy,
      );
      expect(
        Meldeziel.artVon(Uri.parse('https://push.example.org/message?token=x')),
        Meldeart.gotify,
      );
      expect(
        Meldeziel.artVon(Uri.parse('https://hooks.example.org/abc')),
        Meldeart.webhook,
      );
      final z = Meldeziel.aus({
        'PV_MELDEN_URL': 'https://push.example.org/fotos',
        'PV_MELDEN_ART': 'ntfy',
        'PV_MELDEN_TOKEN': 'tk_beispiel',
      })!;
      expect(z.art, Meldeart.ntfy);
      expect(z.token, 'tk_beispiel');
      expect(Meldeziel.aus({}), isNull);
      expect(
        () => Meldeziel.aus({'PV_MELDEN_URL': 'ftp://x'}),
        throwsArgumentError,
      );
      expect(
        () => Meldeziel.aus({
          'PV_MELDEN_URL': 'https://x.example.org',
          'PV_MELDEN_ART': 'brieftaube',
        }),
        throwsArgumentError,
      );
      // Auch über die Einstellungen.
      final e = Einstellungen.ausUmgebung({
        'PV_DATEN': ordner.path,
        'PV_MELDEN_URL': 'https://ntfy.example.org/fotos',
      });
      expect(e.melden?.art, Meldeart.ntfy);
    });

    test('ntfy, Gotify und Webhook in ihrem Format', () async {
      await Melder(
        Meldeziel(adresse('/fotos'), art: Meldeart.ntfy, token: 'tk'),
      ).melde(
        'a',
        titel: 'Speicher – knapp',
        text: 'Noch 5 GB frei',
        stufe: Gesundheitsstufe.fehler,
      );
      await Melder(
        Meldeziel(adresse('/message?token=abc')),
      ).melde('a', titel: 'T', text: 'Gotify');
      await Melder(
        Meldeziel(adresse('/haken'), token: 'geheim'),
      ).melde('ereignis.x', titel: 'T', text: 'Webhook');
      expect(eingang, hasLength(3));
      final ntfy = eingang[0];
      expect(ntfy.pfad, 'fotos');
      expect(ntfy.abfrage['title'], 'Speicher – knapp');
      expect(ntfy.abfrage['priority'], 'high');
      expect(ntfy.text, 'Noch 5 GB frei');
      expect(ntfy.kopf, 'Bearer tk');
      final gotify = jsonDecode(eingang[1].text) as Map;
      expect(eingang[1].abfrage['token'], 'abc');
      expect(gotify, containsPair('message', 'Gotify'));
      expect(gotify, containsPair('priority', 5));
      final haken = jsonDecode(eingang[2].text) as Map;
      expect(haken, containsPair('ereignis', 'ereignis.x'));
      expect(haken, containsPair('stufe', 'warnung'));
      expect(eingang[2].kopf, 'Bearer geheim');
    });

    test('entprellt, und was nicht ankam, geht beim nächsten Mal', () async {
      var jetzt = DateTime(2026, 12, 1, 12);
      final m = Melder(
        Meldeziel(adresse('/haken')),
        uhr: () => jetzt,
        jeStunde: 3,
      );
      Future<bool> einmal(String s) =>
          m.melde(s, titel: 'T', text: s, ruhe: const Duration(minutes: 10));

      antwortStatus = 500;
      expect(await einmal('a'), isFalse);
      antwortStatus = 200;
      expect(await einmal('a'), isTrue);
      expect(await einmal('a'), isFalse, reason: 'entprellt');
      jetzt = jetzt.add(const Duration(minutes: 11));
      expect(await einmal('a'), isTrue);
      m.vergiss('a');
      expect(await einmal('a'), isTrue);
      // Höchstens drei in der Stunde, gleich welche.
      expect(await einmal('b'), isFalse);
      jetzt = jetzt.add(const Duration(hours: 2));
      expect(await einmal('b'), isTrue);
    });

    test('der Speicher: knapp, voll, wieder gut – je einmal', () async {
      final s = speicher();
      final meldungen = Gesundheitsmeldungen(
        Gesundheit(konten: konten, bibliotheken: bibliotheken, speicher: s),
        Melder(Meldeziel(adresse('/haken'))),
      );
      Future<void> runde(int gb) async {
        frei = gb * 1000 * 1000 * 1000;
        await s.pruefe();
        await meldungen.pruefe();
      }

      List<String> ereignisse() => [
        for (final e in eingang) '${(jsonDecode(e.text) as Map)['ereignis']}',
      ];
      await runde(500);
      expect(eingang, isEmpty);
      await runde(5);
      await runde(5);
      expect(ereignisse(), ['speicher.warnung']);
      await runde(1);
      expect(ereignisse(), ['speicher.warnung', 'speicher.fehler']);
      await runde(500);
      await runde(500);
      expect(ereignisse(), [
        'speicher.warnung',
        'speicher.fehler',
        'speicher.ok',
      ]);
      expect((jsonDecode(eingang.last.text) as Map)['text'], contains('GB'));
    });

    test(
      'ein liegengebliebener Umzug: Warnung mit Konto und Grösse (#702)',
      () async {
        final rest = File(
          '${bibliotheken.wurzel.path}/${erika.id}.umzug/library/originals/a.jpg',
        )..createSync(recursive: true);
        rest.writeAsBytesSync(List.filled(2000, 1));
        var spaeter = Duration.zero;
        final meldungen = Gesundheitsmeldungen(
          Gesundheit(
            konten: konten,
            bibliotheken: bibliotheken,
            uhr: () => DateTime.now().add(spaeter),
          ),
          Melder(Meldeziel(adresse('/haken'))),
        );
        await meldungen.pruefe();
        expect(eingang, isEmpty, reason: 'ein laufender Umzug ist kein Grund');
        spaeter = const Duration(days: 2);
        await meldungen.pruefe();
        final m = jsonDecode(eingang.single.text) as Map;
        expect(m['ereignis'], 'umzuege.warnung');
        expect(m['text'], allOf(contains('„erika“'), contains('GB')));
      },
    );

    test('ein Konto nahe seiner Grenze: Warnung mit Konto (#698)', () async {
      File('${bibliotheken.wurzel.path}/${erika.id}/library/originals/a.jpg')
        ..createSync(recursive: true)
        ..writeAsBytesSync(List.filled(950, 1));
      konten.setzeKontingent(erika.id, 1000);
      final meldungen = Gesundheitsmeldungen(
        Gesundheit(konten: konten, bibliotheken: bibliotheken),
        Melder(Meldeziel(adresse('/haken'))),
      );
      await meldungen.pruefe();
      final m = jsonDecode(eingang.single.text) as Map;
      expect(m['ereignis'], 'kontingente.warnung');
      expect(m['text'], allOf(contains('„erika“'), contains('Grenze')));
    });

    test(
      'ein Telefon, das nicht mehr sichert: genau eine Meldung je Gerät '
      'und Ausfall, nach einem neuen Lauf ist die Warnung weg (#760)',
      () async {
        var jetzt = DateTime(2026, 12, 1, 12);
        final k = Kontodienst(
          sdb,
          Tresorschluessel(List.filled(32, 9)),
          passwort: const Passwort(speicher: 64, durchgaenge: 1),
          totpPflicht: false,
          uhr: () => jetzt,
        );
        final telefon = k.meldeAn(erika.id, 'iPhone', heim).geraet;
        // Ein Rechner meldet keine Sicherung und gilt nie als überfällig.
        k.meldeAn(erika.id, 'Rechner', heim);
        Gesundheit gesundheit() =>
            Gesundheit(konten: k, bibliotheken: bibliotheken, uhr: () => jetzt);
        Gesundheitsmeldungen meldungen() => Gesundheitsmeldungen(
          gesundheit(),
          Melder(Meldeziel(adresse('/haken')), uhr: () => jetzt),
        );
        List<Map> geraeteMeldungen() => [
          for (final e in eingang)
            if ('${(jsonDecode(e.text) as Map)['ereignis']}'.startsWith(
              'geraete.',
            ))
              jsonDecode(e.text) as Map,
        ];

        k.meldeSicherung(erika.id, telefon.id, offen: 0);
        var m = meldungen();
        await m.pruefe();
        jetzt = jetzt.add(const Duration(days: 6));
        await m.pruefe();
        expect(eingang, isEmpty, reason: 'sechs Tage sind noch kein Ausfall');

        // Läufe mit Fehler sichern nichts: Die Zeit läuft weiter.
        k.meldeSicherung(
          erika.id,
          telefon.id,
          offen: 5,
          fehler: 'kontingentVoll',
        );
        jetzt = jetzt.add(const Duration(days: 2));
        var g = await gesundheit().pruefe();
        final b = bereich(g, 'geraete');
        expect(b['stufe'], 'warnung');
        expect(b['anzahl'], 1);
        expect(b['sichernd'], 1);
        expect(b['schwelleTage'], 7);
        expect(
          (b['ueberfaellig']! as List).single,
          containsPair('name', 'iPhone'),
        );
        // Ohne Anmeldung nur Zahlen, keine Namen.
        final anonym = await gesundheit().pruefe(ausfuehrlich: false);
        expect(bereich(anonym, 'geraete').containsKey('ueberfaellig'), isFalse);
        expect(bereich(anonym, 'geraete')['anzahl'], 1);

        await m.pruefe();
        await m.pruefe();
        jetzt = jetzt.add(const Duration(days: 3));
        await m.pruefe();
        expect(geraeteMeldungen(), hasLength(1));
        final text = '${geraeteMeldungen().single['text']}';
        expect(
          text,
          allOf(
            contains('„iPhone“ von „erika“'),
            contains('seit 8 Tagen'),
            contains('5 Aufnahmen'),
            contains('Speichergrenze des Kontos'),
          ),
        );
        expect(geraeteMeldungen().single['ereignis'], 'geraete.${telefon.id}');
        // Auch ein neu gestarteter Server meldet es nicht noch einmal.
        m = meldungen();
        await m.pruefe();
        expect(geraeteMeldungen(), hasLength(1));

        // Ein neuer Lauf ohne Fehler: Die Warnung ist weg, ohne Entwarnung.
        k.meldeSicherung(erika.id, telefon.id, offen: 0);
        g = await gesundheit().pruefe();
        expect(bereich(g, 'geraete')['stufe'], 'ok');
        expect(bereich(g, 'geraete').containsKey('ueberfaellig'), isFalse);
        await m.pruefe();
        expect(geraeteMeldungen(), hasLength(1));

        // Der nächste Ausfall wird wieder gemeldet – einmal.
        jetzt = jetzt.add(const Duration(days: 8));
        await m.pruefe();
        await m.pruefe();
        expect(geraeteMeldungen(), hasLength(2));
        expect(
          '${geraeteMeldungen().last['text']}',
          contains('Seitdem meldete es keinen Lauf'),
        );
        expect(eingang, hasLength(2), reason: 'keine anderen Meldungen');
      },
    );

    test(
      'ohne Schwelle (PV_GERAETE_WARNUNG=aus) nie überfällig (#760)',
      () async {
        var jetzt = DateTime(2026, 12, 1, 12);
        final k = Kontodienst(
          sdb,
          Tresorschluessel(List.filled(32, 9)),
          passwort: const Passwort(speicher: 64, durchgaenge: 1),
          totpPflicht: false,
          sicherungSchwelle: null,
          uhr: () => jetzt,
        );
        final telefon = k.meldeAn(erika.id, 'Pixel', heim).geraet;
        k.meldeSicherung(erika.id, telefon.id, offen: 2);
        jetzt = jetzt.add(const Duration(days: 60));
        final g = await Gesundheit(
          konten: k,
          bibliotheken: bibliotheken,
          uhr: () => jetzt,
        ).pruefe();
        expect(bereich(g, 'geraete')['stufe'], 'ok');
        expect(bereich(g, 'geraete')['schwelleTage'], isNull);
        expect(k.sicherungUeberfaellig(k.geraete(erika.id).first), isFalse);
      },
    );

    test('eine Anfrage auf einen Nachlass ruft den Melder', () async {
      final angefragt = <String>[];
      konten.nachlass.beiAnfrage = (e, besitzer, kontakt) =>
          angefragt.add('$besitzer>$kontakt');
      konten.nachlass.benenne(erika.id, max.id, 30);
      konten.nachlass.fordereAn(erika.id, max.id);
      konten.nachlass.fordereAn(erika.id, max.id);
      expect(angefragt, ['${erika.id}>${max.id}'], reason: 'nur neu');
    });
  });
}
