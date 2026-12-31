import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

/// Der Familienkalender auf dem Server (#763): Erika liest ihren Kalender
/// ein (als Datei und als Abo-Adresse). Ihre Fotos bekommen die Namen der
/// Termine – in der Liste der Termine, in der Suche und in den
/// Erinnerungen. Max sieht ihre Bibliothek als Partner, die Termine aber
/// erst, wenn Erika es erlaubt; Paul sieht gar nichts.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Handler api;
  late Konto erika;
  late Konto max;
  late String erikaToken;
  late String maxToken;
  late String paulToken;

  // Die Probe aus dem Befund: ganztägig, mehrtägig, mit Zeitzone, jährlich.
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
END:VCALENDAR
''';

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_familienkalender_');
    sdb = Serverdatenbank.imSpeicher();
    konten = Kontodienst(
      sdb,
      Tresorschluessel(List.filled(32, 7)),
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
    );
    bibliotheken = Bibliotheken(
      wurzel: Directory('${ordner.path}/bibliotheken'),
      eingang: Directory('${ordner.path}/eingang'),
      ruhe: const Duration(hours: 1),
    );
    api = baueApi(konten: konten, bibliotheken: bibliotheken);
    erika = await konten.legeAn('erika', 'ein langes passwort');
    max = await konten.legeAn('max', 'noch ein passwort');
    final paul = await konten.legeAn('paul', 'ein drittes passwort');
    erikaToken = konten.meldeAn(erika.id, 'Rechner', 'x').token;
    maxToken = konten.meldeAn(max.id, 'Telefon', 'x').token;
    paulToken = konten.meldeAn(paul.id, 'Telefon', 'x').token;
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<Response> frag(
    String methode,
    String pfad, {
    required String token,
    Object? daten,
  }) async => api(
    Request(
      methode,
      Uri.parse('http://server$pfad'),
      headers: {
        'authorization': 'Bearer $token',
        if (daten != null) 'content-type': 'application/json',
      },
      body: daten == null ? null : jsonEncode(daten),
    ),
  );

  Future<Map<String, Object?>> jsonAus(Response r) async =>
      (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();

  Future<Set<String>> titel(String token) async => {
    for (final t
        in (await jsonAus(
              await frag(
                'GET',
                '/api/v1/familienkalender/termine',
                token: token,
              ),
            ))['termine']!
            as List)
      (t as Map)['titel'] as String,
  };

  Future<void> foto(String konto, String id, DateTime zeit) async {
    final db = (await bibliotheken.fuer(konto)).bibliothek.db;
    await db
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
  }

  /// Fotos in den Zeitfenstern und daneben.
  Future<void> fotos(String konto) async {
    // Nicht auf voller Stunde: Die gilt den Erinnerungen als verdächtig.
    await foto(konto, 'fest', DateTime(2025, 6, 14, 15, 12));
    await foto(konto, 'danach', DateTime(2025, 6, 15, 9, 41));
    await foto(konto, 'see', DateTime(2025, 7, 23, 11));
    await foto(konto, 'weg-see', DateTime(2025, 7, 24, 11));
    // 19–22 Uhr in UTC+9 = 10–13 Uhr UTC.
    await foto(konto, 'konzert', DateTime.utc(2025, 9, 12, 11));
    await foto(konto, 'vorher', DateTime.utc(2025, 9, 12, 9, 30));
    await foto(konto, 'oma', DateTime(2024, 3, 10, 16));
  }

  Future<String> dateiEinlesen() async {
    final r = await frag(
      'POST',
      '/api/v1/familienkalender/datei',
      token: erikaToken,
      daten: {'name': '', 'inhalt': ics},
    );
    expect(r.statusCode, 201);
    final q = (await jsonAus(r))['quelle']! as Map;
    expect(q['name'], 'Familie');
    expect(q['anzahl'], 4);
    return q['id']! as String;
  }

  test('eine Datei: nur Termine mit Fotos, in Suche und Erinnerungen; '
      'entfernt ist alles fort', () async {
    await fotos(erika.id);
    expect(await titel(erikaToken), isEmpty);
    final id = await dateiEinlesen();

    expect(await titel(erikaToken), {
      'Sommerfest',
      'Urlaub an der See',
      'Konzert in Tokio',
      'Omas Geburtstag',
    });

    Future<List<Object?>> suche(String text) async =>
        (await jsonAus(
              await frag(
                'GET',
                '/api/v1/suche?modus=text&text=${Uri.encodeComponent(text)}',
                token: erikaToken,
              ),
            ))['kennungen']!
            as List;
    expect(await suche('Sommerfest'), ['fest']);
    expect(await suche('konzert tokio'), ['konzert']);
    expect(await suche('urlaub'), ['see']);

    final rueckblick = await jsonAus(
      await frag(
        'GET',
        '/api/v1/rueckblick?heute=2026-06-20',
        token: erikaToken,
      ),
    );
    final letzte = (rueckblick['letzte']! as List).cast<Map>();
    expect(
      {for (final l in letzte) l['tag']: l['termin']},
      {'2026-06-15': null, '2026-06-14': 'Sommerfest'},
    );

    // Abgeschaltet zählt der Kalender nicht.
    final aus = await frag(
      'POST',
      '/api/v1/familienkalender/quellen/$id',
      token: erikaToken,
      daten: {'aktiv': false},
    );
    expect(((await jsonAus(aus))['quelle']! as Map)['aktiv'], isFalse);
    expect(await titel(erikaToken), isEmpty);
    await frag(
      'POST',
      '/api/v1/familienkalender/quellen/$id',
      token: erikaToken,
      daten: {'aktiv': true},
    );

    // Ausschlusswörter.
    final e = await frag(
      'POST',
      '/api/v1/familienkalender/einstellungen',
      token: erikaToken,
      daten: {
        'ausschluss': ['geburtstag', ' '],
      },
    );
    expect((await jsonAus(e))['ausschluss'], ['geburtstag']);
    expect(await titel(erikaToken), isNot(contains('Omas Geburtstag')));

    // Ein anderes Konto kommt nicht an den Kalender.
    expect(
      (await frag(
        'DELETE',
        '/api/v1/familienkalender/quellen/$id',
        token: paulToken,
      )).statusCode,
      404,
    );
    expect(await titel(paulToken), isEmpty);

    expect(
      (await frag(
        'DELETE',
        '/api/v1/familienkalender/quellen/$id',
        token: erikaToken,
      )).statusCode,
      200,
    );
    expect(await titel(erikaToken), isEmpty);
    expect(await suche('Sommerfest'), isEmpty);
  });

  test('keine ICS-Datei wird nicht angelegt', () async {
    final r = await frag(
      'POST',
      '/api/v1/familienkalender/datei',
      token: erikaToken,
      daten: {'name': 'x', 'inhalt': '<html></html>'},
    );
    expect(r.statusCode, 422);
    expect((await jsonAus(r))['fehler'], 'pv_kalender_kein_kalender');
    final stand = await jsonAus(
      await frag('GET', '/api/v1/familienkalender', token: erikaToken),
    );
    expect(stand['quellen'], isEmpty);
  });

  group('Abo-Adresse', () {
    const adresse = 'https://kalender.beispiel.invalid/geheim-4711/familie.ics';
    late String antwort;
    late int status;
    final abgerufen = <Uri>[];

    setUp(() {
      antwort = ics;
      status = 200;
      abgerufen.clear();
      konten.kalender.netz = MockClient((r) async {
        abgerufen.add(r.url);
        return http.Response(antwort, status);
      });
    });

    test('nur verschlüsselt gespeichert und nie zurückgegeben', () async {
      await fotos(erika.id);
      final r = await frag(
        'POST',
        '/api/v1/familienkalender/abo',
        token: erikaToken,
        daten: {
          'adresse':
              'webcal://kalender.beispiel.invalid/geheim-4711/familie.ics',
        },
      );
      expect(r.statusCode, 201);
      expect(abgerufen.single.toString(), adresse);
      final text = await r.readAsString();
      expect(text, isNot(contains('geheim-4711')));
      final q = (jsonDecode(text) as Map)['quelle'] as Map;
      expect(q['art'], 'abo');
      expect(q['name'], 'Familie');

      final stand = await frag(
        'GET',
        '/api/v1/familienkalender',
        token: erikaToken,
      );
      expect(await stand.readAsString(), isNot(contains('geheim-4711')));
      // In server.sqlite steht sie nicht im Klartext.
      final roh = sdb.db.select('SELECT adresse FROM kalenderquellen');
      expect(roh.single['adresse'], isNot(contains('geheim')));
      expect(await titel(erikaToken), contains('Sommerfest'));

      // Neuer Abruf mit geändertem Kalender.
      antwort = ics.replaceAll('Sommerfest', 'Gartenfest');
      final neu = await frag(
        'POST',
        '/api/v1/familienkalender/quellen/${q['id']}/abrufen',
        token: erikaToken,
      );
      expect(((await jsonAus(neu))['quelle']! as Map)['fehler'], isNull);
      expect(await titel(erikaToken), contains('Gartenfest'));

      // Scheitert der Abruf, bleiben die Termine – der Fehler ist eine
      // Kennung, nicht die Adresse.
      status = 500;
      final kaputt = await frag(
        'POST',
        '/api/v1/familienkalender/quellen/${q['id']}/abrufen',
        token: erikaToken,
      );
      final kaputtText = await kaputt.readAsString();
      expect(kaputtText, contains('pv_kalender_antwort'));
      expect(kaputtText, isNot(contains('geheim-4711')));
      expect(await titel(erikaToken), contains('Gartenfest'));

      // Der Takt ruft alle ab.
      status = 200;
      antwort = ics.replaceAll('Sommerfest', 'Hoffest');
      expect(await konten.kalender.rufeAlleAb(), 0);
      expect(await titel(erikaToken), contains('Hoffest'));

      // Entfernt: Adresse und Titel sind fort.
      await frag(
        'DELETE',
        '/api/v1/familienkalender/quellen/${q['id']}',
        token: erikaToken,
      );
      expect(sdb.db.select('SELECT * FROM kalenderquellen'), isEmpty);
      expect(await titel(erikaToken), isEmpty);
    });

    test('nur HTTPS, und was sich nicht abrufen lässt, wird nichts', () async {
      Future<String?> fehler(String a) async {
        final r = await frag(
          'POST',
          '/api/v1/familienkalender/abo',
          token: erikaToken,
          daten: {'adresse': a},
        );
        expect(r.statusCode, 422, reason: a);
        return (await jsonAus(r))['fehler'] as String?;
      }

      expect(
        await fehler('http://kalender.beispiel.invalid/k.ics'),
        'pv_kalender_nur_https',
      );
      expect(await fehler('kein link'), 'pv_kalender_adresse');
      expect(abgerufen, isEmpty);
      status = 404;
      expect(await fehler(adresse), 'pv_kalender_nicht_gefunden');
      status = 200;
      antwort = '<html>Anmelden</html>';
      expect(await fehler(adresse), 'pv_kalender_kein_kalender');
      konten.kalender.netz = MockClient(
        (_) async => throw http.ClientException('kaputt: $adresse'),
      );
      expect(await fehler(adresse), 'pv_kalender_nicht_erreichbar');
      expect(sdb.db.select('SELECT * FROM kalenderquellen'), isEmpty);
    });
  });

  test('Partner bekommen die Termine nur, wenn der Besitzer es will', () async {
    await fotos(erika.id);
    await dateiEinlesen();
    expect(
      (await frag(
        'PUT',
        '/api/v1/partner/${max.id}',
        token: erikaToken,
        daten: const <String, Object?>{},
      )).statusCode,
      lessThan(300),
    );
    expect(await titel(maxToken), isEmpty);

    final e = await frag(
      'POST',
      '/api/v1/familienkalender/einstellungen',
      token: erikaToken,
      daten: {'anPartner': true},
    );
    expect((await jsonAus(e))['anPartner'], isTrue);
    final termine =
        (await jsonAus(
              await frag(
                'GET',
                '/api/v1/familienkalender/termine',
                token: maxToken,
              ),
            ))['termine']!
            as List;
    expect(
      {for (final t in termine) (t as Map)['titel']},
      {
        'Sommerfest',
        'Urlaub an der See',
        'Konzert in Tokio',
        'Omas Geburtstag',
      },
    );
    expect({for (final t in termine) (t as Map)['konto']}, {erika.id});
    // Die Kalender selbst sieht Max nicht.
    final stand = await jsonAus(
      await frag('GET', '/api/v1/familienkalender', token: maxToken),
    );
    expect(stand['quellen'], isEmpty);
    // Paul ist kein Partner.
    expect(await titel(paulToken), isEmpty);
  });

  group('Weboberfläche', () {
    final app = File('web/app.js').readAsStringSync();
    final texte = File('web/texte.js').readAsStringSync();
    final html = File('web/index.html').readAsStringSync();
    String abschnitt(String von, String bis) =>
        app.substring(app.indexOf(von), app.indexOf(bis, app.indexOf(von)));

    test('Tagesköpfe tragen die Termine, das Konto richtet sie ein', () {
      expect(
        abschnitt('function tageskopf(', '\n}\n'),
        contains('setzeTermin(k)'),
      );
      expect(
        abschnitt('async function starte()', '\n}\n'),
        contains('ladeFamilientermine();'),
      );
      expect(
        abschnitt('async function zeigeKonto()', '\n}\n'),
        contains('zeigeKalender()'),
      );
      expect(app, contains("api('/api/v1/familienkalender/termine')"));
      // Die Seite liest keine Adresse zurück – der Server schickt keine.
      expect(
        abschnitt('async function zeigeKalender()', '\n}\n'),
        isNot(contains('adresse')),
      );
      expect(
        File('web/rueckblick.js').readAsStringSync(),
        contains('l.termin ?'),
      );
    });

    test('alle Texte gibt es auch auf Englisch', () {
      final teil = abschnitt(
        '// --- Familienkalender (#763)',
        "\$('kalender-partner').addEventListener",
      );
      final deutsch = {
        for (final m in RegExp(r"\bt\('([^']+)'").allMatches(teil)) m[1]!,
        for (final m
            in RegExp(r'(?:placeholder|aria-label)="([^"]+)"').allMatches(
              html.substring(
                html.indexOf('<h3>Familienkalender</h3>'),
                html.indexOf('<h3>Geteilte Links</h3>'),
              ),
            ))
          m[1]!,
        'Familienkalender',
        'Abonnieren',
        'ICS-Datei einlesen …',
        'Termine auch Partnern zeigen',
      };
      expect(deutsch.length, greaterThan(20));
      for (final d in deutsch) {
        expect(texte, contains("  '$d': '"), reason: d);
      }
    });
  });

  // Von 20 und von 21 aus: Schritt 21 (#760) entstand zur gleichen Zeit
  // und darf den Kalender nicht überspringen lassen. Der alte Stand ist eine
  // echte Datei dieses Standes: die heutige, zurückgebaut.
  for (final von in [20, 21]) {
    test('server.sqlite bekommt die Tabellen beim Schritt von $von auf 22', () {
      final datei = File('${ordner.path}/server_$von.sqlite');
      Serverdatenbank.oeffne(datei).db.close();
      final alt = sqlite3.open(datei.path)
        ..execute('DROP TABLE kalendereinstellungen')
        ..execute('DROP TABLE kalenderquellen');
      if (von < 21) {
        for (final feld in [
          'sicherung_gemeldet',
          'sicherung_erfolg',
          'sicherung_offen',
          'sicherung_fehler',
          'sicherung_gewarnt',
        ]) {
          alt.execute('ALTER TABLE geraete DROP COLUMN $feld');
        }
      }
      alt.execute('PRAGMA user_version = $von');
      alt.close();
      final neu = Serverdatenbank.oeffne(datei);
      addTearDown(neu.schliesse);
      expect(neu.db.select('PRAGMA user_version').single.columnAt(0), 22);
      expect(
        {
          for (final z in neu.db.select(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name LIKE 'kalender%'",
          ))
            z['name'],
        },
        {'kalenderquellen', 'kalendereinstellungen'},
      );
    });
  }
}
