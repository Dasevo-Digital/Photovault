import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kern/abgleich/heimnetz.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';

/// Der Weg übers Heimnetz (#699) mit echtem TLS: das selbst ausgestellte
/// Zertifikat des Servers, der Client des Kerns, der nur ihm traut, und ein
/// fremdes Gerät unter derselben Adresse, das kein Token bekommt.
void main() {
  late Directory ordner;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_heimnetz_');
  });

  tearDown(() async {
    await ordner.delete(recursive: true);
  });

  /// Ein Server mit [zertifikat] auf 127.0.0.1, der sich merkt, was
  /// ankommt.
  Future<(HttpServer, List<Request>)> starte(
    Heimnetzzertifikat zertifikat, {
    int port = 0,
  }) async {
    final angekommen = <Request>[];
    final s = await shelf_io.serve(
      (Request r) {
        angekommen.add(r);
        return Response.ok(
          '{"ok":true}',
          headers: {'content-type': 'application/json'},
        );
      },
      InternetAddress.loopbackIPv4,
      port,
      securityContext: zertifikat.kontext,
    );
    return (s, angekommen);
  }

  Heimadresse heimadresse(int port, Heimnetzzertifikat z) =>
      Heimadresse(Uri.parse('https://127.0.0.1:$port/'), z.fingerabdruck);

  test(
    'der Client spricht mit dem Server, dessen Zertifikat er gelernt hat',
    () async {
      final z = Heimnetzzertifikat.erzeuge('127.0.0.1');
      final (server, angekommen) = await starte(z);
      addTearDown(server.close);
      final netz = Heimnetz(heimadresse(server.port, z));
      addTearDown(netz.schliesse);
      expect(await netz.pruefe(), isTrue);
      expect(angekommen.single.url.path, 'api/v1/zustand');
      expect(angekommen.single.headers['authorization'], isNull);

      final s = Serververbindung(
        Uri.parse('https://fotos.example/'),
        'das-token',
        heimnetz: netz,
      );
      addTearDown(s.schliesse);
      expect(await s.hole('api/v1/bibliothek'), {'ok': true});
      expect(angekommen.last.headers['authorization'], 'Bearer das-token');
    },
  );

  /// Die Heimadresse gilt noch – das Telefon war eben zu Hause –, aber es
  /// steht jetzt in einem fremden WLAN mit demselben Adressbereich, und
  /// unter der Adresse des Servers antwortet dort ein anderes Gerät, das
  /// [fremd] startet.
  Future<(Serververbindung, Heimnetz)> imFremdenNetz(
    Future<void> Function(int port) fremd,
  ) async {
    final echt = Heimnetzzertifikat.erzeuge('127.0.0.1');
    final (server, _) = await starte(echt);
    final port = server.port;
    final netz = Heimnetz(heimadresse(port, echt));
    addTearDown(netz.schliesse);
    expect(await netz.pruefe(), isTrue);
    await server.close(force: true);
    // Bis die alte Verbindung als geschlossen gilt.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await fremd(port);
    final s = Serververbindung(
      Uri.parse('https://fotos.example/'),
      'das-token',
      heimnetz: netz,
    );
    addTearDown(s.schliesse);
    return (s, netz);
  }

  test('ein fremdes Gerät mit eigenem Zertifikat bekommt kein Token', () async {
    late List<Request> beimFremden;
    final (s, netz) = await imFremdenNetz((port) async {
      final (anderer, angekommen) = await starte(
        Heimnetzzertifikat.erzeuge('127.0.0.1'),
        port: port,
      );
      addTearDown(() => anderer.close(force: true));
      beimFremden = angekommen;
    });
    await expectLater(
      s.hole('api/v1/bibliothek'),
      throwsA(isA<KeineVerbindung>()),
    );
    expect(netz.imHeimnetz, isFalse);
    expect(await netz.pruefe(), isFalse);
    expect(beimFremden, isEmpty, reason: 'der Handschlag scheitert vorher');
  });

  test('ein fremdes Gerät ohne TLS bekommt kein Token', () async {
    final bytes = <int>[];
    var verbunden = 0;
    final (s, netz) = await imFremdenNetz((port) async {
      final roh = await ServerSocket.bind(InternetAddress.loopbackIPv4, port);
      addTearDown(roh.close);
      roh.listen((v) {
        verbunden++;
        v.listen(bytes.addAll, onError: (Object _) {});
        v.write('HTTP/1.1 200 OK\r\ncontent-length: 2\r\n\r\n{}');
        unawaited(v.flush().then((_) => v.close()));
      });
    });
    await expectLater(
      s.hole('api/v1/bibliothek'),
      throwsA(isA<KeineVerbindung>()),
    );
    expect(netz.imHeimnetz, isFalse);
    expect(verbunden, greaterThan(0), reason: 'die Anfrage kam dort an');
    final text = latin1.decode(bytes).toLowerCase();
    expect(text, isNot(contains('das-token')));
    expect(text, isNot(contains('authorization')));
    expect(text, isNot(contains('bibliothek')));
  });

  test(
    'das Zertifikat bleibt, bis sich der Host ändert oder es abläuft',
    () async {
      final datei = File('${ordner.path}/heimnetz.zertifikat');
      final a = Heimnetzzertifikat.ladeOderLegeAn(datei, 'nas.example');
      expect(datei.existsSync(), isTrue);
      if (!Platform.isWindows) {
        expect(datei.statSync().mode & 0x3f, 0, reason: 'nur für den Besitzer');
      }
      final jetzt = DateTime.now().toUtc();
      expect(
        a.bis.difference(jetzt).inDays,
        inInclusiveRange(
          Heimnetzzertifikat.laufzeit.inDays - 2,
          Heimnetzzertifikat.laufzeit.inDays,
        ),
      );
      final b = Heimnetzzertifikat.ladeOderLegeAn(datei, 'nas.example');
      expect(b.fingerabdruck, a.fingerabdruck);
      final c = Heimnetzzertifikat.ladeOderLegeAn(datei, 'anderer.example');
      expect(c.fingerabdruck, isNot(a.fingerabdruck));
      final spaeter = Heimnetzzertifikat.ladeOderLegeAn(
        datei,
        'anderer.example',
        jetzt: jetzt.add(
          Heimnetzzertifikat.laufzeit - const Duration(days: 10),
        ),
      );
      expect(spaeter.fingerabdruck, isNot(c.fingerabdruck));
      datei.writeAsStringSync('kaputt');
      expect(
        Heimnetzzertifikat.ladeOderLegeAn(datei, 'nas.example').fingerabdruck,
        isNot(spaeter.fingerabdruck),
      );
    },
  );

  test(
    'ein Zertifikat für einen Namen trägt ihn – auch über 2049 hinaus',
    () async {
      final z = Heimnetzzertifikat.erzeuge(
        'nas.example',
        jetzt: DateTime.utc(2049, 6, 1),
      );
      expect(z.bis.year, 2051);
      expect(
        ascii.decode(z.zertifikat, allowInvalid: true),
        contains('nas.example'),
      );
      // Der Server lädt es.
      final s = await HttpServer.bindSecure(
        InternetAddress.loopbackIPv4,
        0,
        z.kontext,
      );
      await s.close();
    },
  );

  test(
    'der Port fürs Heimnetz antwortet nur Adressen aus dem eigenen Netz',
    () async {
      final h = nurAusDemHeimnetz((_) => Response.ok('drin'));
      Request von(String adresse) => Request(
        'GET',
        Uri.parse('https://nas.example:8791/api/v1/zustand'),
        context: {'shelf.io.connection_info': _Verbindung(adresse)},
      );
      expect((await h(von('127.0.0.1'))).statusCode, 200);
      expect((await h(von('fd00::5'))).statusCode, 200);
      expect((await h(von('8.8.8.8'))).statusCode, 403);
      expect(
        (await h(Request('GET', Uri.parse('https://nas.example/')))).statusCode,
        403,
      );
    },
  );

  test('am Port fürs Heimnetz gelten keine Proxy-Köpfe und keine Rechte '
      'des Heimnetzes', () async {
    // Hinter docker-proxy kommt jede Verbindung vom Gateway, auch eine von
    // aussen; und PV_PROXY=privat glaubte sonst jedem Gerät im Netz.
    final absender = Absender(const ['privat']);
    late Request drinnen;
    final h = nurAusDemHeimnetz((r) {
      drinnen = r;
      return Response.ok('drin');
    });
    final r = Request(
      'GET',
      Uri.parse('https://nas.example:8791/api/v1/zustand'),
      headers: {
        'x-forwarded-for': '203.0.113.9',
        'forwarded': 'for=203.0.113.9',
        'x-real-ip': '203.0.113.9',
      },
      context: {'shelf.io.connection_info': _Verbindung('fd00:17::1')},
    );
    expect((await h(r)).statusCode, 200);
    expect(drinnen.headers.keys, isNot(contains('x-forwarded-for')));
    expect(drinnen.headers.keys, isNot(contains('forwarded')));
    expect(drinnen.headers.keys, isNot(contains('x-real-ip')));
    expect(absender.von(drinnen), 'fd00:17::1');
    expect(absender.ausDemHeimnetz(drinnen), isFalse);
    // Am Hauptport bleibt es, wie es war.
    final direkt = Request(
      'GET',
      Uri.parse('http://127.0.0.1:8790/api/v1/zustand'),
      context: {'shelf.io.connection_info': _Verbindung('fd00::20')},
    );
    expect(absender.ausDemHeimnetz(direkt), isTrue);
  });

  test('PV_HEIMADRESSE: Name oder Adresse, nur https, eigener Port', () {
    Einstellungen mit(Map<String, String> u) =>
        Einstellungen.ausUmgebung({'PV_DATEN': ordner.path, ...u});
    expect(mit({}).heimadresse, isNull);
    expect(
      mit({'PV_HEIMADRESSE': 'nas.example'}).heimadresse,
      Uri.parse('https://nas.example:8791/'),
    );
    expect(
      mit({
        'PV_HEIMADRESSE': 'https://nas.example:18791',
        'PV_HEIMNETZ_PORT': '8443',
      }).heimadresse,
      Uri.parse('https://nas.example:18791/'),
    );
    expect(
      mit({
        'PV_HEIMADRESSE': 'nas.example',
        'PV_HEIMNETZ_PORT': '8443',
      }).heimnetzPort,
      8443,
    );
    expect(
      () => mit({'PV_HEIMADRESSE': 'http://nas.example:8790'}),
      throwsArgumentError,
    );
    expect(
      () => mit({'PV_HEIMADRESSE': 'nas.example', 'PV_HEIMNETZ_PORT': '8790'}),
      throwsArgumentError,
    );
    expect(
      () => mit({'PV_HEIMADRESSE': 'nas.example', 'PV_HEIMNETZ_PORT': 'x'}),
      throwsArgumentError,
    );
  });

  test('GET /api/v1/heimnetz meldet Adresse und Fingerabdruck nur '
      'Angemeldeten', () async {
    final sdb = Serverdatenbank.imSpeicher();
    addTearDown(sdb.schliesse);
    final konten = Kontodienst(
      sdb,
      Tresorschluessel(List.filled(32, 5)),
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
    );
    final bibliotheken = Bibliotheken(
      wurzel: Directory('${ordner.path}/bibliotheken'),
      eingang: Directory('${ordner.path}/eingang'),
      ruhe: const Duration(hours: 1),
    );
    addTearDown(bibliotheken.schliesseAlle);
    final konto = await konten.legeAn('erika', 'ein langes passwort');
    final token = konten.meldeAn(konto.id, 'Telefon', 'x').token;
    final z = Heimnetzzertifikat.erzeuge('nas.example');
    Future<Response> frag(Handler api, {bool angemeldet = true}) async => api(
      Request(
        'GET',
        Uri.parse('http://server/api/v1/heimnetz'),
        headers: {if (angemeldet) 'authorization': 'Bearer $token'},
      ),
    );
    final mit = baueApi(
      konten: konten,
      bibliotheken: bibliotheken,
      heimnetz: Heimnetzweg(
        adresse: Uri.parse('https://nas.example:8791/'),
        zertifikat: z,
      ),
    );
    final r = await frag(mit);
    expect(r.statusCode, 200);
    final j = jsonDecode(await r.readAsString());
    expect(Heimadresse.ausJson(j)?.fingerabdruck, z.fingerabdruck);
    expect(
      Heimadresse.ausJson(j)?.adresse,
      Uri.parse('https://nas.example:8791/'),
    );
    expect((await frag(mit, angemeldet: false)).statusCode, 401);
    final ohne = baueApi(konten: konten, bibliotheken: bibliotheken);
    expect(jsonDecode(await (await frag(ohne)).readAsString()), isEmpty);
  });
}

class _Verbindung implements HttpConnectionInfo {
  _Verbindung(String adresse) : remoteAddress = InternetAddress(adresse);

  @override
  final InternetAddress remoteAddress;

  @override
  int get localPort => 8791;

  @override
  int get remotePort => 50000;
}
