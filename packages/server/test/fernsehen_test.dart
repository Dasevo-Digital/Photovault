import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Videos auf den Fernseher (#542): Ein Chromecast oder Apple TV holt das
/// Video selbst, ohne Cookie und ohne Token. Er bekommt deshalb eine
/// kurzlebige Adresse für genau dieses eine Video.
void main() {
  group('Fernsehadressen', () {
    var jetzt = DateTime(2026, 12, 7, 20);
    Fernsehadressen neu({int hoechstens = 2000}) =>
        Fernsehadressen(uhr: () => jetzt, hoechstens: hoechstens);
    setUp(() => jetzt = DateTime(2026, 12, 7, 20));

    test('gilt vier Stunden, danach nicht mehr', () {
      final f = neu();
      final a = f.stelleAus(
        konto: 'k',
        geraet: 'g',
        aufnahme: 'v1',
        art: 'wiedergabe',
      );
      expect(a.bis, DateTime(2026, 12, 8));
      expect(a.token.length, greaterThanOrEqualTo(43), reason: '32 Bytes');
      expect(f.loese(a.token)?.aufnahme, 'v1');
      jetzt = jetzt.add(const Duration(hours: 3, minutes: 59));
      expect(f.loese(a.token), isNotNull);
      jetzt = jetzt.add(const Duration(minutes: 1));
      expect(f.loese(a.token), isNull);
      expect(f.anzahl, 0, reason: 'die abgelaufene ist weg');
    });

    test('dasselbe Video bekommt dieselbe Adresse, solange sie noch eine '
        'Weile gilt', () {
      final f = neu();
      String aus({String art = 'wiedergabe', String geraet = 'g'}) => f
          .stelleAus(konto: 'k', geraet: geraet, aufnahme: 'v1', art: art)
          .token;
      final erste = aus();
      expect(aus(), erste);
      expect(aus(art: 'abspielbar'), isNot(erste));
      expect(aus(geraet: 'anderes'), isNot(erste));
      expect(f.anzahl, 3);
      // Nach mehr als der halben Zeit gibt es eine frische.
      jetzt = jetzt.add(const Duration(hours: 2, minutes: 1));
      expect(aus(), isNot(erste));
      expect(f.loese(erste), isNotNull, reason: 'die alte gilt weiter');
    });

    test('mehr als die Obergrenze verdrängt die älteste', () {
      final f = neu(hoechstens: 2);
      final a = f.stelleAus(
        konto: 'k',
        geraet: 'g',
        aufnahme: 'v1',
        art: 'wiedergabe',
      );
      f.stelleAus(konto: 'k', geraet: 'g', aufnahme: 'v2', art: 'wiedergabe');
      f.stelleAus(konto: 'k', geraet: 'g', aufnahme: 'v3', art: 'wiedergabe');
      expect(f.anzahl, 2);
      expect(f.loese(a.token), isNull);
    });

    test('je Konto eine eigene Grenze (#594): ein Konto verdrängt nur '
        'seine eigenen', () {
      final f = Fernsehadressen(uhr: () => jetzt, hoechstens: 10, jeKonto: 2);
      final fremd = f.stelleAus(
        konto: 'andere',
        geraet: 'g',
        aufnahme: 'film',
        art: 'wiedergabe',
      );
      final erste = f.stelleAus(
        konto: 'k',
        geraet: 'g',
        aufnahme: 'v1',
        art: 'wiedergabe',
      );
      for (var i = 2; i <= 6; i++) {
        f.stelleAus(
          konto: 'k',
          geraet: 'g',
          aufnahme: 'v$i',
          art: 'wiedergabe',
        );
      }
      expect(f.anzahl, 3);
      expect(f.loese(erste.token), isNull);
      expect(f.loese(fremd.token), isNotNull, reason: 'der Film läuft weiter');
    });

    test('nur die Fassungen, die der Betrachter spielt', () {
      expect(
        () => neu().stelleAus(
          konto: 'k',
          geraet: 'g',
          aufnahme: 'v',
          art: 'original',
        ),
        throwsArgumentError,
      );
    });
  });

  group('über die Schnittstelle', () {
    late Directory ordner;
    late Serverdatenbank sdb;
    late Kontodienst konten;
    late Bibliotheken bibliotheken;
    late Handler api;
    late Konto erika;
    late Angemeldet erikaRechner;
    late String maxToken;
    var jetzt = DateTime.now();

    setUp(() async {
      jetzt = DateTime.now();
      ordner = await Directory.systemTemp.createTemp('pv_fernsehen_');
      sdb = Serverdatenbank.imSpeicher();
      konten = Kontodienst(
        sdb,
        Tresorschluessel(List.filled(32, 5)),
        passwort: const Passwort(speicher: 64, durchgaenge: 1),
        totpPflicht: false,
      );
      bibliotheken = Bibliotheken(
        wurzel: Directory('${ordner.path}/bibliotheken'),
        eingang: Directory('${ordner.path}/eingang'),
        ruhe: const Duration(hours: 1),
      );
      api = baueApi(
        konten: konten,
        bibliotheken: bibliotheken,
        fernsehadressen: Fernsehadressen(uhr: () => jetzt),
      );
      erika = await konten.legeAn('erika', 'ein langes passwort');
      final max = await konten.legeAn('max', 'noch ein passwort');
      erikaRechner = konten.meldeAn(erika.id, 'Rechner', 'x');
      maxToken = konten.meldeAn(max.id, 'Rechner', 'x').token;
    });

    tearDown(() async {
      await bibliotheken.schliesseAlle();
      sdb.schliesse();
      await ordner.delete(recursive: true);
    });

    Future<Response> frag(
      String methode,
      String pfad, {
      String? token,
      Map<String, String> kopf = const {},
      Object? inhalt,
    }) async => api(
      Request(
        methode,
        Uri.parse('http://server$pfad'),
        headers: {if (token != null) 'authorization': 'Bearer $token', ...kopf},
        body: inhalt,
      ),
    );

    Future<Map<String, Object?>> jsonAus(Response r) async =>
        (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();

    /// Eine Aufnahme hochladen; mit [video] steht sie danach als Video in
    /// der Bibliothek – zum Ausliefern genügt dem Server die Datei.
    Future<String> ladeHoch(String name, {bool video = true}) async {
      final bild = img.Image(width: 48, height: 32);
      // Jede Aufnahme anders, sonst wäre die zweite ein Duplikat.
      final farbe = name.codeUnits.fold(0, (n, c) => (n * 31 + c) % 256);
      img.fill(bild, color: img.ColorRgb8(farbe, 120, 255 - farbe));
      final bytes = Uint8List.fromList(img.encodeJpg(bild));
      final tus = {'tus-resumable': '1.0.0'};
      final angelegt = await frag(
        'POST',
        '/api/v1/hochladen',
        token: erikaRechner.token,
        kopf: {
          ...tus,
          'upload-length': '${bytes.length}',
          'upload-metadata': 'filename ${base64.encode(utf8.encode(name))}',
        },
      );
      final fertig = await frag(
        'PATCH',
        angelegt.headers['location']!,
        token: erikaRechner.token,
        kopf: {
          ...tus,
          'content-type': 'application/offset+octet-stream',
          'upload-offset': '0',
        },
        inhalt: bytes,
      );
      final id = fertig.headers['pv-aufnahme']!;
      if (video) {
        final db = (await bibliotheken.fuer(erika.id)).bibliothek.db;
        await (db.update(db.assets)..where((t) => t.id.equals(id))).write(
          const AssetsCompanion(type: Value('VIDEO')),
        );
      }
      return id;
    }

    Future<Response> stelleAus(String id, {String? token, Object? inhalt}) =>
        frag(
          'POST',
          '/api/v1/aufnahmen/$id/fernsehadresse',
          token: token ?? erikaRechner.token,
          kopf: {'content-type': 'application/json'},
          inhalt: inhalt == null ? null : jsonEncode(inhalt),
        );

    test('ausstellen und ohne Anmeldung abrufen, auch in Teilen', () async {
      final id = await ladeHoch('film.jpg');
      final r = await stelleAus(id);
      expect(r.statusCode, 200);
      final j = await jsonAus(r);
      final adresse = j['adresse']! as String;
      expect(
        adresse,
        matches(RegExp(r'^/api/v1/fernsehen/[\w-]{43}/wiedergabe$')),
      );
      expect(DateTime.parse(j['bis']! as String).isAfter(jetzt), isTrue);

      final ganz = await frag('GET', adresse);
      expect(ganz.statusCode, 200);
      final b = (await bibliotheken.fuer(erika.id)).bibliothek;
      final a = (await b.db.assetById(id))!;
      final original = await b.pfade.absolute(a.relativePath).readAsBytes();
      expect(
        await ganz.read().fold<List<int>>([], (x, y) => x..addAll(y)),
        original,
      );
      // Der Empfänger ist eine fremde Seite – er muss das Video laden dürfen.
      expect(ganz.headers['cross-origin-resource-policy'], 'cross-origin');
      expect(ganz.headers['access-control-allow-origin'], '*');
      expect(ganz.headers['cache-control'], 'private, no-store');

      final teil = await frag('GET', adresse, kopf: {'range': 'bytes=0-9'});
      expect(teil.statusCode, 206);
      expect(teil.headers['content-length'], '10');

      // Die gewöhnliche Adresse bleibt, wie sie war.
      final eigen = await frag(
        'GET',
        '/api/v1/aufnahmen/$id/wiedergabe',
        token: erikaRechner.token,
      );
      expect(eigen.headers['cross-origin-resource-policy'], 'same-origin');
      expect(
        (await frag('GET', '/api/v1/aufnahmen/$id/wiedergabe')).statusCode,
        401,
      );
    });

    test('nur für angemeldete Geräte, eigene Videos und die zwei '
        'Fassungen', () async {
      final video = await ladeHoch('film.jpg');
      final foto = await ladeHoch('foto.jpg', video: false);
      final ohne = await frag(
        'POST',
        '/api/v1/aufnahmen/$video/fernsehadresse',
      );
      expect(ohne.statusCode, 401);
      expect((await stelleAus(foto)).statusCode, 404);
      expect(
        (await stelleAus(video, token: maxToken)).statusCode,
        404,
        reason: 'ein anderes Konto sieht das Video nicht',
      );
      expect(
        (await stelleAus(video, inhalt: {'art': 'original'})).statusCode,
        400,
      );
      final leicht = await jsonAus(
        await stelleAus(video, inhalt: {'art': 'abspielbar'}),
      );
      expect(leicht['adresse'], endsWith('/abspielbar'));

      final adresse =
          (await jsonAus(await stelleAus(video)))['adresse']! as String;
      final andereArt = adresse.replaceFirst(
        RegExp(r'wiedergabe$'),
        'original',
      );
      expect((await frag('GET', andereArt)).statusCode, 404);
      expect(
        (await frag('GET', '/api/v1/fernsehen/erfunden/wiedergabe')).statusCode,
        404,
      );
    });

    test('gesperrt, abgemeldet oder abgelaufen: 404', () async {
      final a = await ladeHoch('a.jpg');
      final b = await ladeHoch('bb.jpg');
      final c = await ladeHoch('ccc.jpg');
      Future<String> adresse(String id) async =>
          (await jsonAus(await stelleAus(id)))['adresse']! as String;
      final zuA = await adresse(a), zuB = await adresse(b);
      expect((await frag('GET', zuA)).statusCode, 200);

      final db = (await bibliotheken.fuer(erika.id)).bibliothek.db;
      await (db.update(db.assets)..where((t) => t.id.equals(a))).write(
        const AssetsCompanion(isLocked: Value(true)),
      );
      expect((await frag('GET', zuA)).statusCode, 404, reason: 'gesperrt');
      expect((await stelleAus(a)).statusCode, 404);

      // Im Papierkorb ist es gelöscht (#594).
      final d = await ladeHoch('dddd.jpg');
      final zuD = await adresse(d);
      expect((await frag('GET', zuD)).statusCode, 200);
      await (db.update(db.assets)..where((t) => t.id.equals(d))).write(
        const AssetsCompanion(isTrashed: Value(true)),
      );
      expect((await frag('GET', zuD)).statusCode, 404, reason: 'Papierkorb');
      expect((await stelleAus(d)).statusCode, 404);

      final zuC = await adresse(c);
      jetzt = jetzt.add(const Duration(hours: 4));
      expect((await frag('GET', zuC)).statusCode, 404, reason: 'abgelaufen');

      jetzt = jetzt.subtract(const Duration(hours: 4));
      expect((await frag('GET', zuB)).statusCode, 200);
      konten.abmelden(erika.id, erikaRechner.geraet.id);
      expect((await frag('GET', zuB)).statusCode, 404, reason: 'abgemeldet');
    });

    test('der Zustand nennt die Funktion', () async {
      final z = await jsonAus(await frag('GET', '/api/v1/zustand'));
      expect((z['funktionen']! as Map)['fernsehen'], 1);
    });
  });
}
