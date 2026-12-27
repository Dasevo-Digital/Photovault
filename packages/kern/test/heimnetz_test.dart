import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/heimnetz.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:test/test.dart';

/// Die Wahl zwischen Heimadresse und Adresse von aussen (#699), mit
/// Clients aus der Probe. Den echten Handschlag mit dem selbst
/// ausgestellten Zertifikat prüft `heimnetz_tls_test.dart` beim Server.
void main() {
  final aussen = Uri.parse('https://fotos.example/pv/');
  final heim = Heimadresse(Uri.parse('https://nas.example:8791/'), 'ab' * 32);

  /// Was bei der Heimadresse und draussen ankommt.
  late List<http.Request> amHeim;
  late List<http.Request> draussen;
  late bool heimAntwortet;
  late Completer<void>? heimHaengt;

  setUp(() {
    amHeim = [];
    draussen = [];
    heimAntwortet = true;
    heimHaengt = null;
  });

  http.Client heimclient(Heimadresse h) => MockClient((r) async {
    if (heimHaengt case final c?) await c.future;
    if (!heimAntwortet) throw const SocketException('keine Route');
    amHeim.add(r);
    return http.Response('{"wo":"heim"}', 200);
  });

  final aussenclient = MockClient((r) async {
    draussen.add(r);
    return http.Response('{"wo":"aussen"}', 200);
  });

  Heimnetz netz({Duration ruhe = const Duration(minutes: 5)}) =>
      Heimnetz(heim, const Duration(milliseconds: 200), ruhe, heimclient);

  test('Heimadresse: nur mit TLS und vollem Fingerabdruck', () {
    final h = Heimadresse.ausJson({
      'adresse': 'https://nas.example:8791',
      'fingerabdruck': 'AB' * 32,
    });
    expect(h?.adresse, Uri.parse('https://nas.example:8791/'));
    expect(h?.fingerabdruck, 'ab' * 32);
    expect(
      Heimadresse.ausJson({
        'adresse': 'http://nas.example:8790/',
        'fingerabdruck': 'ab' * 32,
      }),
      isNull,
      reason: 'ohne TLS geht das Token nie übers Heimnetz',
    );
    expect(
      Heimadresse.ausJson({
        'adresse': 'https://nas.example/',
        'fingerabdruck': 'ab' * 31,
      }),
      isNull,
    );
    expect(Heimadresse.ausJson({}), isNull);
    expect(Heimadresse.ausJson(null), isNull);
  });

  test('zertifikatPasst prüft Fingerabdruck, Host und Port', () {
    final der = utf8.encode('zertifikat');
    final h = Heimadresse(
      Uri.parse('https://nas.example:8791/'),
      fingerabdruckVon(der),
    );
    expect(zertifikatPasst(h, der, 'nas.example', 8791), isTrue);
    expect(zertifikatPasst(h, der, 'NAS.example', 8791), isTrue);
    expect(zertifikatPasst(h, der, 'nas.example', 8792), isFalse);
    expect(zertifikatPasst(h, der, 'anderer.example', 8791), isFalse);
    expect(
      zertifikatPasst(h, utf8.encode('anderes'), 'nas.example', 8791),
      isFalse,
    );
  });

  test('ohne gelungene Prüfung geht alles nach aussen', () async {
    final n = netz();
    final s = Serververbindung(
      aussen,
      'token',
      client: aussenclient,
      heimnetz: n,
    );
    expect((await s.hole('api/v1/bibliothek'))['wo'], 'aussen');
    expect(draussen.single.url, aussen.resolve('api/v1/bibliothek'));
    expect(amHeim, isEmpty);
    expect(s.adresse('api/v1/x'), aussen.resolve('api/v1/x'));
  });

  test('nach der Prüfung über die Heimadresse – mit allem, was die Anfrage '
      'trägt', () async {
    final n = netz();
    final s = Serververbindung(
      aussen,
      'token',
      client: aussenclient,
      heimnetz: n,
    );
    final wechsel = <bool>[];
    n.wechsel.listen(wechsel.add);
    expect(await n.pruefe(), isTrue);
    expect(n.imHeimnetz, isTrue);
    expect(wechsel, [true]);
    // Die Prüfung selbst trägt kein Token.
    expect(amHeim.single.url, heim.adresse.resolve('api/v1/zustand'));
    expect(amHeim.single.headers.containsKey('authorization'), isFalse);
    amHeim.clear();

    expect(
      (await s.hole(
        'api/v1/dateien/a%2Fb c.jpg',
        parameter: {'nach': 'x y'},
      ))['wo'],
      'heim',
    );
    final r = amHeim.single;
    expect(r.url.toString(), startsWith('https://nas.example:8791/api/v1/'));
    expect(r.url.path, '/api/v1/dateien/a%2Fb%20c.jpg');
    expect(r.url.queryParameters, {'nach': 'x y'});
    expect(r.headers['authorization'], 'Bearer token');

    amHeim.clear();
    await s.schicke('api/v1/befehle', {'a': 1});
    expect(amHeim.single.method, 'POST');
    expect(jsonDecode(amHeim.single.body), {'a': 1});
    expect(amHeim.single.headers['content-type'], 'application/json');

    // Ein Datenstrom (Datei an ein geteiltes Album) kommt ganz an.
    amHeim.clear();
    final ordner = await Directory.systemTemp.createTemp('heimnetz_');
    addTearDown(() => ordner.delete(recursive: true));
    final datei = File('${ordner.path}/foto.jpg')
      ..writeAsBytesSync(List.generate(70000, (i) => i % 251));
    await s.schickeDatei('api/v1/geteilt/x/beitrag', datei);
    expect(amHeim.single.bodyBytes, datei.readAsBytesSync());
    expect(draussen, isEmpty);
  });

  test('scheitert eine Anfrage an die Heimadresse, geht die nächste nach '
      'aussen', () async {
    final n = netz();
    final s = Serververbindung(
      aussen,
      'token',
      client: aussenclient,
      heimnetz: n,
    );
    await n.pruefe();
    heimAntwortet = false;
    await expectLater(
      s.hole('api/v1/bibliothek'),
      throwsA(isA<KeineVerbindung>()),
    );
    expect(n.imHeimnetz, isFalse);
    expect((await s.hole('api/v1/bibliothek'))['wo'], 'aussen');
  });

  test(
    'ein abgelehnter Handschlag ist für die Verbindung wie keine Leitung',
    () async {
      final n = Heimnetz(
        heim,
        const Duration(milliseconds: 200),
        const Duration(minutes: 5),
        (_) => MockClient((r) async {
          if (r.url.path.endsWith('zustand')) return http.Response('{}', 200);
          throw const HandshakeException('fremdes Zertifikat');
        }),
      );
      final s = Serververbindung(
        aussen,
        'token',
        client: aussenclient,
        heimnetz: n,
      );
      await n.pruefe();
      await expectLater(
        s.hole('api/v1/bibliothek'),
        throwsA(isA<KeineVerbindung>()),
      );
      expect(n.imHeimnetz, isFalse);
    },
  );

  test(
    'antwortet die Heimadresse nicht binnen der Frist, bleibt es draussen',
    () async {
      final n = netz();
      heimHaengt = Completer<void>();
      final uhr = Stopwatch()..start();
      expect(await n.pruefe(), isFalse);
      expect(uhr.elapsed, lessThan(const Duration(seconds: 2)));
      expect(n.imHeimnetz, isFalse);
      heimHaengt!.complete();
    },
  );

  test(
    'antwortet die Adresse von aussen nicht, prüft es die Heimadresse',
    () async {
      final n = netz(ruhe: Duration.zero);
      var aussenWeg = true;
      final s = Serververbindung(
        aussen,
        'token',
        client: MockClient((r) async {
          if (aussenWeg) throw http.ClientException('kein Internet', r.url);
          return http.Response('{"wo":"aussen"}', 200);
        }),
        heimnetz: n,
      );
      heimAntwortet = false;
      await n.pruefe();
      heimAntwortet = true;
      final zurueck = n.wechsel.firstWhere((an) => an);
      await expectLater(
        s.hole('api/v1/bibliothek'),
        throwsA(isA<KeineVerbindung>()),
      );
      // Die Prüfung läuft von selbst an.
      await zurueck.timeout(const Duration(seconds: 2));
      expect(n.imHeimnetz, isTrue);
      expect((await s.hole('api/v1/bibliothek'))['wo'], 'heim');
      aussenWeg = false;
    },
  );

  test('eine neue Heimadresse gilt erst nach ihrer Prüfung', () async {
    final n = netz();
    await n.pruefe();
    expect(n.imHeimnetz, isTrue);
    heimAntwortet = false;
    n.setze(Heimadresse(Uri.parse('https://neu.example:8791/'), 'cd' * 32));
    expect(n.imHeimnetz, isFalse);
    expect(await n.pruefe(), isFalse);
    n.setze(null);
    expect(await n.pruefe(), isFalse);
  });

  test(
    'lerne: nur über TLS, und eine leere Antwort nimmt die Adresse weg',
    () async {
      final n = Heimnetz(null, const Duration(milliseconds: 200));
      Map<String, Object?> antwort = heim.alsJson();
      final s = Serververbindung(
        aussen,
        'token',
        client: MockClient(
          (r) async => http.Response(jsonEncode(antwort), 200),
        ),
        heimnetz: n,
      );
      expect(await n.lerne(s), isTrue);
      expect(n.heim, heim);
      expect(await n.lerne(s), isFalse);
      antwort = {};
      expect(await n.lerne(s), isTrue);
      expect(n.heim, isNull);

      final ohneTls = Serververbindung(
        Uri.parse('http://fotos.example/'),
        'token',
        client: MockClient(
          (r) async => http.Response(jsonEncode(heim.alsJson()), 200),
        ),
      );
      expect(await n.lerne(ohneTls), isFalse);
      expect(n.heim, isNull);
      n.schliesse();
    },
  );

  test('Verbindungsdatei merkt sich die Heimadresse', () async {
    final ordner = await Directory.systemTemp.createTemp('heimnetz_datei_');
    addTearDown(() => ordner.delete(recursive: true));
    final v = Verbindungsdatei(
      server: aussen,
      konto: 'k',
      geraet: 'g',
      token: 't',
    );
    await v.mitHeimadresse(heim).schreibe(ordner);
    final gelesen = await Verbindungsdatei.lies(ordner);
    expect(gelesen?.heimadresse, heim);
    // Andere Änderungen behalten sie.
    expect(gelesen?.mitRechenhilfe(true).heimadresse, heim);
    await gelesen!.mitHeimadresse(null).schreibe(ordner);
    expect((await Verbindungsdatei.lies(ordner))?.heimadresse, isNull);
  });
}
