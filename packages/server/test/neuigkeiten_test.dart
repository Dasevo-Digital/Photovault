import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/neuigkeiten.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Neues von der Familie (#721): Erika teilt ihr Album „Urlaub“ mit Max
/// und ihre Bibliothek mit Moritz. Was dort neu ist, sehen beide an einer
/// Stelle – und nur, was sie heute sehen dürfen. Paul hat nichts.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Handler api;
  late Konto erika;
  late Konto max;
  late Konto moritz;
  late String erikaToken;
  late String maxToken;
  late String moritzToken;
  late String paulToken;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_neuigkeiten_');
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
    api = baueApi(konten: konten, bibliotheken: bibliotheken);
    erika = await konten.legeAn('erika', 'ein langes passwort');
    max = await konten.legeAn('max', 'noch ein passwort');
    moritz = await konten.legeAn('moritz', 'ein drittes passwort');
    final paul = await konten.legeAn('paul', 'ein viertes passwort');
    erikaToken = konten.meldeAn(erika.id, 'Rechner', 'x').token;
    maxToken = konten.meldeAn(max.id, 'Telefon', 'x').token;
    moritzToken = konten.meldeAn(moritz.id, 'Telefon', 'x').token;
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
    Map<String, String> kopf = const {},
    Object? inhalt,
  }) async => api(
    Request(
      methode,
      Uri.parse('http://server$pfad'),
      headers: {'authorization': 'Bearer $token', ...kopf},
      body: inhalt,
    ),
  );

  Future<Response> json(
    String methode,
    String pfad, {
    required String token,
    Object? daten,
  }) => frag(
    methode,
    pfad,
    token: token,
    kopf: {'content-type': 'application/json'},
    inhalt: daten == null ? null : jsonEncode(daten),
  );

  Future<Map<String, Object?>> jsonAus(Response r) async =>
      (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();

  Uint8List jpeg(int farbe) {
    final bild = img.Image(width: 48, height: 32);
    img.fill(bild, color: img.ColorRgb8(farbe, 120, 255 - farbe));
    return Uint8List.fromList(img.encodeJpg(bild));
  }

  Future<String> ladeHoch(String token, String name, int farbe) async {
    final bytes = jpeg(farbe);
    final tus = {'tus-resumable': '1.0.0'};
    final angelegt = await frag(
      'POST',
      '/api/v1/hochladen',
      token: token,
      kopf: {
        ...tus,
        'upload-length': '${bytes.length}',
        'upload-metadata': 'filename ${base64.encode(utf8.encode(name))}',
      },
    );
    final fertig = await frag(
      'PATCH',
      angelegt.headers['location']!,
      token: token,
      kopf: {
        ...tus,
        'content-type': 'application/offset+octet-stream',
        'upload-offset': '0',
      },
      inhalt: bytes,
    );
    expect(fertig.headers['pv-ausgang'], 'imported', reason: name);
    return fertig.headers['pv-aufnahme']!;
  }

  Future<Response> befehl(String token, String art, Map<String, Object?> w) =>
      json(
        'POST',
        '/api/v1/befehle',
        token: token,
        daten: {'art': art, 'werte': w},
      );

  /// Erikas Album „Urlaub“ mit zwei Fotos, mit Max geteilt (zum
  /// Beitragen); die Kennung der Teilung.
  Future<String> urlaubMitMax({Object? freiAb}) async {
    final strand = await ladeHoch(erikaToken, 'strand.jpg', 10);
    final berg = await ladeHoch(erikaToken, 'berg.jpg', 90);
    await befehl(erikaToken, 'albumAnlegen', {
      'albumId': 'urlaub',
      'name': 'Urlaub',
      'angelegtAm': '2026-10-17T10:00:00Z',
    });
    await befehl(erikaToken, 'albumFuellen', {
      'albumId': 'urlaub',
      'ids': [strand, berg],
    });
    final r = await json(
      'PUT',
      '/api/v1/alben/urlaub/teilungen/${max.id}',
      token: erikaToken,
      daten: {'beitragen': true, 'freiAb': ?freiAb},
    );
    expect(r.statusCode, anyOf(200, 201));
    final mit =
        (await jsonAus(await frag('GET', '/api/v1/geteilt', token: maxToken)))
            as Map;
    return ((mit['alben'] as List).single as Map)['id'] as String;
  }

  Future<Map<String, Object?>> neues(String token) async {
    final r = await frag('GET', '/api/v1/neuigkeiten', token: token);
    expect(r.statusCode, 200);
    return jsonAus(r);
  }

  Future<List<Map>> karten(String token) async =>
      ((await neues(token))['karten']! as List).cast<Map>();

  Future<void> gesehen(String token, List<String> orte) async {
    final r = await json(
      'POST',
      '/api/v1/neuigkeiten/gesehen',
      token: token,
      daten: {'orte': orte},
    );
    expect(r.statusCode, 204);
    // Was danach geschieht, liegt sicher hinter dem Stand.
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }

  Future<void> sperre(String besitzer, String aufnahme) async {
    final db = (await bibliotheken.fuer(besitzer)).bibliothek.db;
    await db.customStatement('UPDATE assets SET is_locked = 1 WHERE id = ?', [
      aufnahme,
    ]);
  }

  test('neu geteilt, dann Fotos, Beiträge, Kommentare und „Gefällt mir“ – '
      'die Marke zeigt die neuen Fotos und geht nach dem Öffnen', () async {
    final id = await urlaubMitMax();
    var k = await karten(maxToken);
    expect(k, hasLength(1));
    expect(k.single['ort'], 'geteilt:$id');
    expect(k.single['art'], 'geteilt');
    expect(k.single['ziel'], id);
    expect(k.single['name'], 'Urlaub');
    expect(k.single['besitzer'], 'erika');
    expect(k.single['neuGeteilt'], isTrue);
    expect(k.single['fotos'], 2);
    expect((k.single['bilder'] as List), hasLength(2));
    expect(((k.single['bilder'] as List).first as Map)['stand'], isNotEmpty);

    await gesehen(maxToken, ['geteilt:$id']);
    expect(await karten(maxToken), isEmpty);

    // Max legt selbst ein Foto hinein: für ihn nicht neu, für Erika schon.
    final bytes = jpeg(40);
    final beitrag = await frag(
      'POST',
      '/api/v1/geteilt/$id/beitrag?name=see.jpg',
      token: maxToken,
      kopf: {'content-length': '${bytes.length}'},
      inhalt: bytes,
    );
    expect(beitrag.statusCode, 201);
    final see = (await jsonAus(beitrag))['aufnahme']! as String;
    expect(await karten(maxToken), isEmpty);
    final beiErika = await karten(erikaToken);
    expect(beiErika.single['ort'], 'album:urlaub');
    expect(beiErika.single['beitraege'], 1);
    expect(beiErika.single['von'], ['max']);

    // Erika legt drei Fotos dazu, kommentiert und mag das Foto von Max.
    final neu = [
      for (final (n, f) in [('a.jpg', 20), ('b.jpg', 30), ('c.jpg', 50)])
        await ladeHoch(erikaToken, n, f),
    ];
    await befehl(erikaToken, 'albumFuellen', {'albumId': 'urlaub', 'ids': neu});
    expect(
      (await json(
        'POST',
        '/api/v1/alben/urlaub/kommentare',
        token: erikaToken,
        daten: {'text': 'Schön!', 'aufnahme': see},
      )).statusCode,
      201,
    );
    expect(
      (await frag(
        'PUT',
        '/api/v1/alben/urlaub/gefaellt/$see',
        token: erikaToken,
      )).statusCode,
      204,
    );
    final d = await neues(maxToken);
    k = (d['karten']! as List).cast<Map>();
    expect(k, hasLength(1));
    expect(k.single['fotos'], 3);
    expect(k.single['beitraege'], 0);
    expect(k.single['kommentare'], 1);
    expect(k.single['gefaellt'], 1);
    expect(k.single['neuGeteilt'], isFalse);
    expect(k.single['kommentar'], {'name': 'erika', 'text': 'Schön!'});
    expect(k.single['von'], ['erika']);
    expect(d['orte'], {'geteilt:$id': 3});

    // Öffnen markiert als gesehen.
    await gesehen(maxToken, ['geteilt:$id']);
    expect(await neues(maxToken), {'karten': <Object?>[], 'orte': {}});
    // Wer das Album nicht hat, sieht nichts davon.
    expect(await karten(paulToken), isEmpty);
    expect(await karten(moritzToken), isEmpty);
  });

  test('ein entzogenes Album verschwindet, samt seinem Stand', () async {
    final id = await urlaubMitMax();
    expect(await karten(maxToken), hasLength(1));
    await gesehen(maxToken, ['geteilt:$id']);
    expect(konten.neuigkeiten.staende(max.id), contains('geteilt:$id'));
    await ladeHoch(erikaToken, 'neu.jpg', 70).then(
      (a) => befehl(erikaToken, 'albumFuellen', {
        'albumId': 'urlaub',
        'ids': [a],
      }),
    );
    expect(await karten(maxToken), hasLength(1));
    final weg = await frag(
      'DELETE',
      '/api/v1/alben/urlaub/teilungen/${max.id}',
      token: erikaToken,
    );
    expect(weg.statusCode, 204);
    expect(await neues(maxToken), {'karten': <Object?>[], 'orte': {}});
    expect(konten.neuigkeiten.staende(max.id), isNot(contains('geteilt:$id')));
    // Ein Ort, der nicht (mehr) zu Max gehört, lässt sich nicht markieren.
    await gesehen(maxToken, ['geteilt:$id', 'album:urlaub', 'partner:x']);
    expect(konten.neuigkeiten.staende(max.id), isEmpty);
  });

  test('gesperrte Fotos erscheinen nie – weder neu geteilt noch neu dazu, '
      'auch nicht mit Kommentar', () async {
    final id = await urlaubMitMax();
    final db = (await bibliotheken.fuer(erika.id)).bibliothek.db;
    final alle = await db.albumAufnahmen('urlaub');
    await sperre(erika.id, alle.first.id);
    var k = await karten(maxToken);
    expect(k.single['fotos'], 1);
    expect(
      [for (final b in k.single['bilder'] as List) (b as Map)['id']],
      [alle.last.id],
    );
    await gesehen(maxToken, ['geteilt:$id']);

    final heimlich = await ladeHoch(erikaToken, 'heimlich.jpg', 33);
    await befehl(erikaToken, 'albumFuellen', {
      'albumId': 'urlaub',
      'ids': [heimlich],
    });
    await sperre(erika.id, heimlich);
    // Auch ein Kommentar zu dem Foto, den Erika schrieb, als es kurz
    // offen war, bleibt unsichtbar, solange es gesperrt ist.
    await db.customStatement('UPDATE assets SET is_locked = 0 WHERE id = ?', [
      heimlich,
    ]);
    await json(
      'POST',
      '/api/v1/alben/urlaub/kommentare',
      token: erikaToken,
      daten: {'text': 'Psst', 'aufnahme': heimlich},
    );
    await sperre(erika.id, heimlich);
    k = await karten(maxToken);
    expect(k, isEmpty, reason: '$k');
  });

  test('eine verschlossene Zeitkapsel bleibt unsichtbar; geht sie auf, '
      'ist das ganze Album neu', () async {
    final morgen = DateTime.now().add(const Duration(days: 1));
    final id = await urlaubMitMax(freiAb: morgen.toUtc().toIso8601String());
    await json(
      'POST',
      '/api/v1/alben/urlaub/kommentare',
      token: erikaToken,
      daten: {'text': 'Bald!'},
    );
    expect(await neues(maxToken), {'karten': <Object?>[], 'orte': {}});
    // Markieren nützt vorher nichts und schadet nicht.
    await gesehen(maxToken, ['geteilt:$id']);
    // Der Tag ist da.
    sdb.db.execute('UPDATE albumteilungen SET frei_ab = ? WHERE id = ?', [
      DateTime.now().millisecondsSinceEpoch - 1,
      id,
    ]);
    final k = await karten(maxToken);
    expect(k, hasLength(1));
    expect(k.single['zeitkapsel'], isTrue);
    expect(k.single['neuGeteilt'], isFalse);
    expect(k.single['fotos'], 2);
  });

  test('die Bibliothek: neu freigegeben, dann neue Importe – nur, was die '
      'Freigabe zeigt', () async {
    final strand = await ladeHoch(erikaToken, 'strand.jpg', 10);
    await ladeHoch(erikaToken, 'berg.jpg', 90);
    expect(
      (await json(
        'PUT',
        '/api/v1/partner/${moritz.id}',
        token: erikaToken,
        daten: const {},
      )).statusCode,
      204,
    );
    var k = await karten(moritzToken);
    expect(k.single['ort'], 'partner:${erika.id}');
    expect(k.single['art'], 'partner');
    expect(k.single['neuGeteilt'], isTrue);
    expect(k.single['fotos'], 2);
    expect(await karten(maxToken), isEmpty);

    await gesehen(moritzToken, ['partner:${erika.id}']);
    expect(await karten(moritzToken), isEmpty);
    final db = (await bibliotheken.fuer(erika.id)).bibliothek.db;
    // Der Import zählt in ganzen Sekunden: ein Import nach dem Blick.
    final spaeter = DateTime.now().add(const Duration(minutes: 1));
    final neu = await ladeHoch(erikaToken, 'neu.jpg', 60);
    final gesperrt = await ladeHoch(erikaToken, 'zu.jpg', 61);
    for (final a in [neu, gesperrt]) {
      await db.customStatement(
        'UPDATE assets SET imported_at = ? WHERE id = ?',
        [spaeter.millisecondsSinceEpoch ~/ 1000, a],
      );
    }
    await sperre(erika.id, gesperrt);
    final d = await neues(moritzToken);
    k = (d['karten']! as List).cast<Map>();
    expect(k.single['fotos'], 1);
    expect(
      [for (final b in k.single['bilder'] as List) (b as Map)['id']],
      [neu],
    );
    expect(d['orte'], {'partner:${erika.id}': 1});
    expect(strand, isNot(neu));

    // Nimmt Erika die Freigabe zurück, ist auch das Neue weg.
    await frag('DELETE', '/api/v1/partner/${moritz.id}', token: erikaToken);
    expect(await karten(moritzToken), isEmpty);
  });

  test('Beschriftungsvorschläge in den eigenen Alben, und der Blick über '
      'die alten Beiträge markiert mit', () async {
    final id = await urlaubMitMax();
    final db = (await bibliotheken.fuer(erika.id)).bibliothek.db;
    final foto = (await db.albumAufnahmen('urlaub')).first.id;
    final r = await json(
      'POST',
      '/api/v1/geteilt/$id/beschriftungen',
      token: maxToken,
      daten: {'aufnahme': foto, 'art': 'jahr', 'wert': '1987'},
    );
    expect(r.statusCode, 201);
    var k = await karten(erikaToken);
    expect(k.single['ort'], 'album:urlaub');
    expect(k.single['beschriftungen'], 1);
    expect(k.single['von'], ['max']);
    // Max sieht seinen eigenen Vorschlag nicht als neu.
    await gesehen(maxToken, ['geteilt:$id']);
    expect(await karten(maxToken), isEmpty);

    // Der Weg der Beiträge (#295) markiert das Album gleich mit.
    expect(
      (await frag(
        'POST',
        '/api/v1/alben/urlaub/kontobeitraege/gesehen',
        token: erikaToken,
      )).statusCode,
      204,
    );
    k = await karten(erikaToken);
    expect(k, isEmpty);
    // Max kann Erikas Album nicht für sie markieren – und nicht für sich.
    expect(konten.neuigkeiten.staende(max.id).keys, ['geteilt:$id']);
  });

  test('„alles gesehen“ und unlesbare Anfragen', () async {
    final id = await urlaubMitMax();
    expect(await karten(maxToken), hasLength(1));
    final r = await json(
      'POST',
      '/api/v1/neuigkeiten/gesehen',
      token: maxToken,
      daten: {
        'orte': ['*'],
      },
    );
    expect(r.statusCode, 204);
    expect(await karten(maxToken), isEmpty);
    expect(konten.neuigkeiten.staende(max.id).keys, ['*']);
    for (final falsch in [
      '[]',
      '{"orte": "geteilt:$id"}',
      '{"orte": [1]}',
      '{"orte": [${List.filled(201, '"x"').join(',')}]}',
      'kein json',
    ]) {
      final f = await frag(
        'POST',
        '/api/v1/neuigkeiten/gesehen',
        token: maxToken,
        kopf: {'content-type': 'application/json'},
        inhalt: falsch,
      );
      expect(f.statusCode, 400, reason: falsch);
    }
    expect(
      (await frag('GET', '/api/v1/neuigkeiten', token: 'falsch')).statusCode,
      401,
    );
  });

  test(
    'Serverdatenbank 20: wer schon da ist, hat bis jetzt alles gesehen',
    () async {
      final ordner = await Directory.systemTemp.createTemp('pv_neu_alt_');
      final datei = File('${ordner.path}/server.sqlite');
      var bank = Serverdatenbank.oeffne(datei);
      try {
        bank.db.execute(
          "INSERT INTO konten (id, name, angelegt) VALUES ('a', 'eins', 1), "
          "('b', 'zwei', 1)",
        );
        bank.db.execute('DROP TABLE neuigkeiten_gesehen');
        bank.db.execute('DROP TABLE albumeingang');
        bank.db.execute('PRAGMA user_version = 19');
        bank.schliesse();
        final vorher = DateTime.now().millisecondsSinceEpoch;
        bank = Serverdatenbank.oeffne(datei);
        final dienst = Neuigkeiten(bank);
        expect(dienst.staende('a').keys, ['*']);
        expect(dienst.staende('b')['*'], greaterThanOrEqualTo(vorher));
        expect(
          bank.db.select('PRAGMA user_version').single.columnAt(0),
          Serverdatenbank.schema,
        );
        // Ein zweites Mal ändert nichts.
        dienst.gesehen('a', ['album:x']);
        bank.db.execute('PRAGMA user_version = 19');
        bank.schliesse();
        bank = Serverdatenbank.oeffne(datei);
        expect(
          Neuigkeiten(bank).staende('a').keys,
          unorderedEquals(['*', 'album:x']),
        );
      } finally {
        bank.schliesse();
        await ordner.delete(recursive: true);
      }
    },
  );

  test('der Eingang eines Albums: beim ersten Blick seit dem Import, '
      'danach hinter dem letzten Blick', () {
    var jetzt = DateTime.utc(2026, 12, 1, 12);
    final dienst = Neuigkeiten(sdb, uhr: () => jetzt);
    final t0 = jetzt.millisecondsSinceEpoch;
    dienst.beobachte(erika.id, 'urlaub', {'alt': t0 - 50000, 'neu': t0 + 999});
    expect(dienst.eingang(erika.id, 'urlaub', nach: 0), {
      'alt': t0 - 50000,
      'neu': t0,
    });
    jetzt = jetzt.add(const Duration(hours: 1));
    dienst.beobachte(erika.id, 'urlaub', {'neu': t0, 'spaet': t0 - 1000});
    expect(dienst.eingang(erika.id, 'urlaub', nach: t0), {'spaet': t0 + 1});
    expect(
      dienst.eingang(erika.id, 'urlaub', nach: 0).keys,
      unorderedEquals(['neu', 'spaet']),
      reason: 'was nicht mehr im Album liegt, geht',
    );
    konten.albumteilungen.entferneAlbum(erika.id, 'urlaub');
    expect(dienst.eingang(erika.id, 'urlaub', nach: 0), isEmpty);
  });

  test('was nach dem Blick beim Markieren kommt, ist neu – auch in '
      'derselben Millisekunde', () {
    final jetzt = DateTime.utc(2026, 12, 1, 12);
    final dienst = Neuigkeiten(sdb, uhr: () => jetzt);
    final t0 = jetzt.millisecondsSinceEpoch;
    final erster = dienst.beobachte(erika.id, 'urlaub', {'a': t0 - 5000});
    dienst.gesehen(max.id, ['geteilt:x'], bis: {'geteilt:x': erster});
    // Die Uhr steht: Der nächste Blick liegt trotzdem dahinter.
    final zweiter = dienst.beobachte(erika.id, 'urlaub', {
      'a': t0 - 5000,
      'b': t0 - 10,
    });
    expect(zweiter, greaterThan(erster));
    final stand = Neuigkeiten.stand(dienst.staende(max.id), 'geteilt:x');
    expect(stand, erster);
    expect(dienst.eingang(erika.id, 'urlaub', nach: stand).keys, ['b']);
  });
}
