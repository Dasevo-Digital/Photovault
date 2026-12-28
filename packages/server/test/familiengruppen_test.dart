import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/albumteilungen.dart' show Albumteilungen;
import 'package:photo_vault_server/src/familiengruppen.dart'
    show Familiengruppen;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Familiengruppen für Freigaben (#724): Erika fasst Max und Moritz zur
/// Gruppe „Großeltern“ zusammen und teilt ihr Album „Urlaub“ und ihre
/// Bibliothek mit der Gruppe. Lena kommt später dazu; Paul gehört nicht
/// dazu und sieht nichts.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Handler api;
  late Konto erika;
  late Konto max;
  late Konto moritz;
  late Konto lena;
  late Konto paul;
  late String erikaToken;
  late String maxToken;
  late String moritzToken;
  late String lenaToken;
  late String paulToken;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_gruppen_');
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
    lena = await konten.legeAn('lena', 'ein viertes passwort');
    paul = await konten.legeAn('paul', 'ein fuenftes passwort');
    erikaToken = konten.meldeAn(erika.id, 'Rechner', 'x').token;
    maxToken = konten.meldeAn(max.id, 'Telefon', 'x').token;
    moritzToken = konten.meldeAn(moritz.id, 'Telefon', 'x').token;
    lenaToken = konten.meldeAn(lena.id, 'Telefon', 'x').token;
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

  /// Erikas Album „Urlaub“ mit zwei Fotos.
  Future<(String, String)> urlaub() async {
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
    return (strand, berg);
  }

  Future<List<Map>> mitMir(String token) async =>
      ((await jsonAus(
                await frag('GET', '/api/v1/geteilt', token: token),
              ))['alben']!
              as List)
          .cast<Map>();

  Future<List<Map>> gruppenVon(String token) async =>
      ((await jsonAus(
                await frag('GET', '/api/v1/gruppen', token: token),
              ))['gruppen']!
              as List)
          .cast<Map>();

  /// Legt „Großeltern“ mit Max und Moritz an.
  Future<String> grosseltern() async {
    final r = await json(
      'POST',
      '/api/v1/gruppen',
      token: erikaToken,
      daten: {
        'name': 'Großeltern',
        'mitglieder': [max.id, moritz.id],
      },
    );
    expect(r.statusCode, 201);
    return (await jsonAus(r))['id']! as String;
  }

  test('ein Album mit der Gruppe teilen: jedes Mitglied sieht es, '
      'wer dazukommt sofort, wer geht nicht mehr', () async {
    final (strand, _) = await urlaub();
    final gruppe = await grosseltern();
    final r = await json(
      'PUT',
      '/api/v1/alben/urlaub/gruppen/$gruppe',
      token: erikaToken,
      daten: {'beitragen': false},
    );
    expect(r.statusCode, 200);
    expect(((await jsonAus(r))['alben']! as List).single, {
      'id': 'urlaub',
      'name': 'Urlaub',
      'beitragen': false,
      'mitOrt': false,
    });

    for (final token in [maxToken, moritzToken]) {
      final liste = await mitMir(token);
      expect(liste.single['name'], 'Urlaub');
      expect(liste.single['anzahl'], 2);
    }
    expect(await mitMir(lenaToken), isEmpty);
    expect(await mitMir(paulToken), isEmpty);

    // Der Besitzer sieht, über welche Gruppe es geteilt ist.
    final teilungen = await jsonAus(
      await frag('GET', '/api/v1/alben/urlaub/teilungen', token: erikaToken),
    );
    expect(
      [
        for (final t in (teilungen['teilungen']! as List).cast<Map>())
          (t['name'], (t['gruppe'] as Map?)?['name']),
      ],
      // Mitglieder einer Gruppe entstehen in derselben Millisekunde; ihre
      // Reihenfolge untereinander ist nicht festgelegt.
      unorderedEquals([('max', 'Großeltern'), ('moritz', 'Großeltern')]),
    );
    expect((teilungen['gruppen']! as List).single, {
      'id': gruppe,
      'name': 'Großeltern',
      'beitragen': false,
      'mitOrt': false,
      'mitglieder': 2,
    });

    // Lena kommt dazu und sieht es sofort.
    expect(
      (await frag(
        'PUT',
        '/api/v1/gruppen/$gruppe/mitglieder/${lena.id}',
        token: erikaToken,
      )).statusCode,
      200,
    );
    final lenas = (await mitMir(lenaToken)).single['id']! as String;
    expect(
      (await frag(
        'GET',
        '/api/v1/geteilt/$lenas',
        token: lenaToken,
      )).statusCode,
      200,
    );

    // Max geht: Er sieht weder das Album noch ein Bild darin.
    final maxens = (await mitMir(maxToken)).single['id']! as String;
    expect(
      (await frag(
        'DELETE',
        '/api/v1/gruppen/$gruppe/mitglieder/${max.id}',
        token: erikaToken,
      )).statusCode,
      204,
    );
    expect(await mitMir(maxToken), isEmpty);
    // Wie bei jeder entzogenen Teilung: 404, ohne zu verraten, ob es das
    // Album gibt.
    for (final pfad in [
      '/api/v1/geteilt/$maxens',
      '/api/v1/geteilt/$maxens/aufnahmen/$strand/miniatur',
      '/api/v1/geteilt/$maxens/aktivitaet',
    ]) {
      expect(
        (await frag('GET', pfad, token: maxToken)).statusCode,
        404,
        reason: pfad,
      );
    }
    expect(
      (await json(
        'POST',
        '/api/v1/geteilt/$maxens/kommentare',
        token: maxToken,
        daten: {'text': 'Schön!'},
      )).statusCode,
      404,
    );
    // Die anderen sehen es weiter.
    expect(await mitMir(moritzToken), hasLength(1));
    expect(await mitMir(lenaToken), hasLength(1));
  });

  test('„Beitragen“ gilt je Gruppe', () async {
    await urlaub();
    final gruppe = await grosseltern();
    await json(
      'PUT',
      '/api/v1/alben/urlaub/gruppen/$gruppe',
      token: erikaToken,
      daten: {'beitragen': false},
    );
    final id = (await mitMir(maxToken)).single['id']! as String;
    Future<Response> schicke() {
      final bytes = jpeg(40);
      return frag(
        'POST',
        '/api/v1/geteilt/$id/beitrag?name=see.jpg',
        token: maxToken,
        kopf: {'content-length': '${bytes.length}'},
        inhalt: bytes,
      );
    }

    expect((await schicke()).statusCode, 403);
    // Erika erlaubt es der Gruppe – Max darf, ohne neue Teilung.
    await json(
      'PUT',
      '/api/v1/alben/urlaub/gruppen/$gruppe',
      token: erikaToken,
      daten: {'beitragen': true},
    );
    expect((await mitMir(maxToken)).single['id'], id);
    expect((await mitMir(moritzToken)).single['beitragen'], isTrue);
    expect((await schicke()).statusCode, 201);
  });

  test('zwei Gruppen: das Weitere gilt, und wer eine verlässt, behält das '
      'Album über die andere', () async {
    await urlaub();
    final omaOpa = await grosseltern();
    final familie =
        (await jsonAus(
              await json(
                'POST',
                '/api/v1/gruppen',
                token: erikaToken,
                daten: {
                  'name': 'Familie',
                  'mitglieder': [max.id],
                },
              ),
            ))['id']!
            as String;
    await json(
      'PUT',
      '/api/v1/alben/urlaub/gruppen/$omaOpa',
      token: erikaToken,
      daten: {'beitragen': false},
    );
    await json(
      'PUT',
      '/api/v1/alben/urlaub/gruppen/$familie',
      token: erikaToken,
      daten: {'beitragen': true, 'mitOrt': true},
    );
    final vorher = (await mitMir(maxToken)).single;
    expect(vorher['beitragen'], isTrue);
    expect(vorher['mitOrt'], isTrue);
    expect((await mitMir(moritzToken)).single['beitragen'], isFalse);

    // Max geht aus der „Familie“: Er behält das Album über die
    // „Großeltern“, nur noch zum Ansehen.
    await frag(
      'DELETE',
      '/api/v1/gruppen/$familie/mitglieder/${max.id}',
      token: erikaToken,
    );
    final nachher = (await mitMir(maxToken)).single;
    expect(nachher['id'], vorher['id']);
    expect(nachher['beitragen'], isFalse);
    expect(nachher['mitOrt'], isFalse);

    // Löscht Erika die „Großeltern“, ist es für beide weg.
    expect(
      (await frag(
        'DELETE',
        '/api/v1/gruppen/$omaOpa',
        token: erikaToken,
      )).statusCode,
      204,
    );
    expect(await mitMir(maxToken), isEmpty);
    expect(await mitMir(moritzToken), isEmpty);
    expect(
      sdb.db.select('SELECT count(*) AS n FROM albumteilungen').single['n'],
      0,
    );
  });

  test('eine eigene Teilung bleibt, die Gruppe fasst sie nicht an', () async {
    await urlaub();
    // Erika teilt mit Max selbst, zum Beitragen.
    await json(
      'PUT',
      '/api/v1/alben/urlaub/teilungen/${max.id}',
      token: erikaToken,
      daten: {'beitragen': true},
    );
    final gruppe = await grosseltern();
    await json(
      'PUT',
      '/api/v1/alben/urlaub/gruppen/$gruppe',
      token: erikaToken,
      daten: {'beitragen': false},
    );
    expect((await mitMir(maxToken)).single['beitragen'], isTrue);
    await frag('DELETE', '/api/v1/gruppen/$gruppe', token: erikaToken);
    expect((await mitMir(maxToken)).single['beitragen'], isTrue);
    expect(await mitMir(moritzToken), isEmpty);
  });

  test('eine Teilung über die Gruppe lässt sich nur in der Gruppe '
      'aufheben; die eigene geht und lässt die der Gruppe', () async {
    await urlaub();
    final gruppe = await grosseltern();
    await json(
      'PUT',
      '/api/v1/alben/urlaub/gruppen/$gruppe',
      token: erikaToken,
      daten: {'beitragen': false},
    );
    expect(
      (await frag(
        'DELETE',
        '/api/v1/alben/urlaub/teilungen/${max.id}',
        token: erikaToken,
      )).statusCode,
      409,
    );
    expect(await mitMir(maxToken), hasLength(1));

    // Ausdrücklich selbst geteilt, zum Beitragen: gilt allein.
    expect(
      (await json(
        'PUT',
        '/api/v1/alben/urlaub/teilungen/${max.id}',
        token: erikaToken,
        daten: {'beitragen': true, 'einzeln': true},
      )).statusCode,
      200,
    );
    expect((await mitMir(maxToken)).single['beitragen'], isTrue);
    // Hebt sie das auf, sieht Max es wieder über die Gruppe.
    expect(
      (await frag(
        'DELETE',
        '/api/v1/alben/urlaub/teilungen/${max.id}',
        token: erikaToken,
      )).statusCode,
      204,
    );
    expect((await mitMir(maxToken)).single['beitragen'], isFalse);

    // Ohne die Gruppe ist es weg.
    expect(
      (await frag(
        'DELETE',
        '/api/v1/alben/urlaub/gruppen/$gruppe',
        token: erikaToken,
      )).statusCode,
      204,
    );
    expect(await mitMir(maxToken), isEmpty);
    expect(await mitMir(moritzToken), isEmpty);
  });

  test('eine App ohne Gruppen macht aus einer Teilung über die Gruppe '
      'keine eigene: Wer die Gruppe verlässt, sieht nichts mehr', () async {
    await urlaub();
    await ladeHoch(erikaToken, 'garten.jpg', 50);
    final gruppe = await grosseltern();
    await json(
      'PUT',
      '/api/v1/alben/urlaub/gruppen/$gruppe',
      token: erikaToken,
      daten: {'beitragen': false},
    );
    await json(
      'PUT',
      '/api/v1/partner/gruppen/$gruppe',
      token: erikaToken,
      daten: {},
    );
    // So stellt eine ältere App den Ort für Max um – oder schränkt ein.
    for (final (pfad, daten) in <(String, Object?)>[
      ('/api/v1/alben/urlaub/teilungen/${max.id}', {'beitragen': false}),
      (
        '/api/v1/alben/urlaub/teilungen/${max.id}',
        {'beitragen': true, 'mitOrt': true},
      ),
      ('/api/v1/partner/${max.id}', {'mitOrt': true}),
      ('/api/v1/partner/${max.id}', {'ab': '2026-01-01'}),
      ('/api/v1/partner/${max.id}', null),
    ]) {
      final r = await json('PUT', pfad, token: erikaToken, daten: daten);
      expect(r.statusCode, 409, reason: '$pfad $daten');
      expect((await jsonAus(r))['fehler'], 'über eine Gruppe geteilt');
    }
    expect(
      Albumteilungen(sdb).vonAlbum(erika.id, 'urlaub').map((t) => t.gruppe),
      everyElement(gruppe),
    );
    expect(
      Albumteilungen(sdb).partnerfreigabe(erika.id, max.id)!.gruppe,
      gruppe,
    );
    expect((await mitMir(maxToken)).single['mitOrt'], isFalse);

    // Erika nimmt Max aus der Gruppe: Album und Bibliothek sind für ihn zu.
    await frag(
      'DELETE',
      '/api/v1/gruppen/$gruppe/mitglieder/${max.id}',
      token: erikaToken,
    );
    expect(await mitMir(maxToken), isEmpty);
    expect(
      (await frag(
        'GET',
        '/api/v1/partner/von/${erika.id}/aufnahmen',
        token: maxToken,
      )).statusCode,
      404,
    );
    expect(await mitMir(moritzToken), hasLength(1));
  });

  test(
    'hebt Erika eine eigene Teilung auf, die auch die Gruppe gibt, '
    'bleibt die Zeile: nicht neu geteilt, mit den Rechten der Gruppe',
    () async {
      await urlaub();
      await json(
        'PUT',
        '/api/v1/alben/urlaub/teilungen/${max.id}',
        token: erikaToken,
        daten: {'beitragen': true, 'mitOrt': true},
      );
      final vorher = Albumteilungen(sdb).vonAlbum(erika.id, 'urlaub').single;
      final gruppe = await grosseltern();
      await json(
        'PUT',
        '/api/v1/alben/urlaub/gruppen/$gruppe',
        token: erikaToken,
        daten: {'beitragen': false},
      );
      // Max hat das Album angesehen.
      expect(
        (await json(
          'POST',
          '/api/v1/neuigkeiten/gesehen',
          token: maxToken,
          daten: {
            'orte': ['geteilt:${vorher.id}'],
          },
        )).statusCode,
        204,
      );
      expect(
        (await frag(
          'DELETE',
          '/api/v1/alben/urlaub/teilungen/${max.id}',
          token: erikaToken,
        )).statusCode,
        204,
      );
      final nachher = Albumteilungen(
        sdb,
      ).vonAlbum(erika.id, 'urlaub').firstWhere((t) => t.empfaenger == max.id);
      expect(nachher.id, vorher.id);
      expect(nachher.angelegt, vorher.angelegt);
      expect(nachher.gruppe, gruppe);
      expect(nachher.beitragen, isFalse);
      expect(nachher.mitOrt, isFalse);
      // Für Max ist es nicht „neu mit dir geteilt“.
      final neu = await jsonAus(
        await frag('GET', '/api/v1/neuigkeiten', token: maxToken),
      );
      expect(neu['karten'], isEmpty);
    },
  );

  test('hebt Erika ihre eigene Freigabe der Bibliothek auf, die auch die '
      'Gruppe gibt, bleibt die Zeile samt Zeitleiste', () async {
    await ladeHoch(erikaToken, 'strand.jpg', 10);
    await json(
      'PUT',
      '/api/v1/partner/${max.id}',
      token: erikaToken,
      daten: {'ab': '2020-01-01'},
    );
    expect(
      (await json(
        'PUT',
        '/api/v1/partner/von/${erika.id}/zeitleiste',
        token: maxToken,
        daten: {'an': true},
      )).statusCode,
      204,
    );
    final vorher = Albumteilungen(sdb).partnerfreigabe(erika.id, max.id)!;
    expect(vorher.inZeitleiste, isTrue);
    expect(vorher.ab, isNotNull);
    final gruppe = await grosseltern();
    await json(
      'PUT',
      '/api/v1/partner/gruppen/$gruppe',
      token: erikaToken,
      daten: {'mitOrt': true},
    );
    expect(Albumteilungen(sdb).partnerfreigabe(erika.id, max.id)!.gruppe, null);

    expect(
      (await frag(
        'DELETE',
        '/api/v1/partner/${max.id}',
        token: erikaToken,
      )).statusCode,
      204,
    );
    final nachher = Albumteilungen(sdb).partnerfreigabe(erika.id, max.id)!;
    expect(nachher.gruppe, gruppe);
    expect(nachher.inZeitleiste, isTrue);
    expect(nachher.angelegt, vorher.angelegt);
    // Die Einschränkung war die der eigenen Freigabe.
    expect(nachher.ab, isNull);
    expect(nachher.mitOrt, isTrue);

    // Ohne die Gruppe ist sie ganz weg.
    await frag(
      'DELETE',
      '/api/v1/gruppen/$gruppe/mitglieder/${max.id}',
      token: erikaToken,
    );
    expect(Albumteilungen(sdb).partnerfreigabe(erika.id, max.id), isNull);
  });

  test(
    'ein Nachlasszugang, den auch die Gruppe gibt: Nimmt Erika den '
    'Kontakt zurück, sieht er die Bibliothek weiter über die Gruppe',
    () async {
      await ladeHoch(erikaToken, 'strand.jpg', 10);
      // Max und Lena verlangten vor langer Zeit Zugang; niemand widersprach.
      for (final k in [max, lena]) {
        sdb.db.execute(
          'INSERT INTO nachlass (besitzer, kontakt, frist_tage, angelegt, '
          'angefordert) VALUES (?, ?, 7, 1, 1)',
          [erika.id, k.id],
        );
      }
      expect(konten.nachlass.gibFaelligeFrei(), hasLength(2));
      expect(
        Albumteilungen(sdb).partnerfreigabe(erika.id, max.id)!.nachlass,
        true,
      );

      // Die „Großeltern“ mit Max sehen die Bibliothek; Lena kommt später dazu.
      final gruppe = await grosseltern();
      await json(
        'PUT',
        '/api/v1/partner/gruppen/$gruppe',
        token: erikaToken,
        daten: {},
      );
      await frag(
        'PUT',
        '/api/v1/gruppen/$gruppe/mitglieder/${lena.id}',
        token: erikaToken,
      );
      for (final (k, token) in [(max, maxToken), (lena, lenaToken)]) {
        expect(
          Albumteilungen(sdb).partnerfreigabe(erika.id, k.id)!.gruppe,
          gruppe,
        );
        expect(
          (await frag(
            'DELETE',
            '/api/v1/nachlass/${k.id}',
            token: erikaToken,
          )).statusCode,
          204,
        );
        final f = Albumteilungen(sdb).partnerfreigabe(erika.id, k.id);
        expect(f?.gruppe, gruppe, reason: k.name);
        expect(f!.nachlass, isFalse);
        expect(
          (await frag(
            'GET',
            '/api/v1/partner/von/${erika.id}/aufnahmen',
            token: token,
          )).statusCode,
          200,
        );
      }
    },
  );

  test('wer ein Gruppenalbum verlässt, bekommt es nicht beim nächsten '
      'Mitglied zurück', () async {
    await urlaub();
    final gruppe = await grosseltern();
    await json(
      'PUT',
      '/api/v1/alben/urlaub/gruppen/$gruppe',
      token: erikaToken,
      daten: {'beitragen': false},
    );
    final id = (await mitMir(maxToken)).single['id']! as String;
    expect(
      (await frag('DELETE', '/api/v1/geteilt/$id', token: maxToken)).statusCode,
      204,
    );
    await frag(
      'PUT',
      '/api/v1/gruppen/$gruppe/mitglieder/${lena.id}',
      token: erikaToken,
    );
    await json(
      'PUT',
      '/api/v1/alben/urlaub/gruppen/$gruppe',
      token: erikaToken,
      daten: {'beitragen': true},
    );
    expect(await mitMir(maxToken), isEmpty);
    expect(await mitMir(lenaToken), hasLength(1));
  });

  test('fremde Gruppen sieht und verwaltet niemand', () async {
    await urlaub();
    final gruppe = await grosseltern();
    // Max ist Mitglied – und sieht die Gruppe trotzdem nicht.
    expect(await gruppenVon(maxToken), isEmpty);
    expect(await gruppenVon(paulToken), isEmpty);
    expect((await gruppenVon(erikaToken)).single['name'], 'Großeltern');

    for (final token in [maxToken, paulToken]) {
      final versuche = <(String, String, Object?)>[
        ('PUT', '/api/v1/gruppen/$gruppe', {'name': 'Meins'}),
        ('DELETE', '/api/v1/gruppen/$gruppe', null),
        ('PUT', '/api/v1/gruppen/$gruppe/mitglieder/${paul.id}', null),
        ('DELETE', '/api/v1/gruppen/$gruppe/mitglieder/${moritz.id}', null),
        ('PUT', '/api/v1/partner/gruppen/$gruppe', {'mitOrt': true}),
        ('DELETE', '/api/v1/partner/gruppen/$gruppe', null),
        // Erikas Album über ihre Gruppe teilen.
        ('PUT', '/api/v1/alben/urlaub/gruppen/$gruppe', {'beitragen': true}),
      ];
      for (final (methode, pfad, daten) in versuche) {
        expect(
          (await json(methode, pfad, token: token, daten: daten)).statusCode,
          404,
          reason: '$methode $pfad',
        );
      }
    }
    // Nichts hat sich geändert.
    final g = (await gruppenVon(erikaToken)).single;
    expect(g['name'], 'Großeltern');
    expect(
      [for (final m in (g['mitglieder']! as List).cast<Map>()) m['name']],
      ['max', 'moritz'],
    );
    expect(g['alben'], isEmpty);
    expect(g['partner'], isFalse);
    expect(await mitMir(paulToken), isEmpty);
    expect(
      (await jsonAus(
        await frag('GET', '/api/v1/partner', token: paulToken),
      ))['mitMir'],
      isEmpty,
    );

    // Pauls eigenes Album lässt sich nicht mit Erikas Gruppe teilen.
    await befehl(paulToken, 'albumAnlegen', {
      'albumId': 'pauls',
      'name': 'Pauls',
      'angelegtAm': '2026-10-17T10:00:00Z',
    });
    expect(
      (await json(
        'PUT',
        '/api/v1/alben/pauls/gruppen/$gruppe',
        token: paulToken,
        daten: {'beitragen': true},
      )).statusCode,
      404,
    );
    expect(await mitMir(maxToken), isEmpty);
  });

  test('anlegen, umbenennen, Namen und Konten prüfen', () async {
    final gruppe = await grosseltern();
    // Derselbe Name, anders geschrieben: vergeben. Die Meldung trägt den
    // Namen nicht – die Apps sagen ihn in ihrer Sprache.
    final doppelt = await json(
      'POST',
      '/api/v1/gruppen',
      token: erikaToken,
      daten: {'name': ' großeltern '},
    );
    expect(doppelt.statusCode, 409);
    expect(
      (await jsonAus(doppelt))['fehler'],
      'Eine Gruppe mit diesem Namen gibt es schon.',
    );
    // Ein anderes Konto darf ihn haben.
    expect(
      (await json(
        'POST',
        '/api/v1/gruppen',
        token: maxToken,
        daten: {'name': 'Großeltern'},
      )).statusCode,
      201,
    );
    for (final name in ['', '   ', 'x' * 61, 42]) {
      expect(
        (await json(
          'POST',
          '/api/v1/gruppen',
          token: erikaToken,
          daten: {'name': name},
        )).statusCode,
        400,
        reason: '$name',
      );
    }
    // Sich selbst und unbekannte Konten nimmt keine Gruppe auf.
    for (final mitglieder in [
      [erika.id],
      ['gibt-es-nicht'],
    ]) {
      expect(
        (await json(
          'POST',
          '/api/v1/gruppen',
          token: erikaToken,
          daten: {'name': 'Neu', 'mitglieder': mitglieder},
        )).statusCode,
        404,
      );
    }
    expect(
      (await frag(
        'PUT',
        '/api/v1/gruppen/$gruppe/mitglieder/${erika.id}',
        token: erikaToken,
      )).statusCode,
      404,
    );

    final r = await json(
      'PUT',
      '/api/v1/gruppen/$gruppe',
      token: erikaToken,
      daten: {'name': 'Oma und Opa'},
    );
    expect(r.statusCode, 200);
    expect((await jsonAus(r))['name'], 'Oma und Opa');
    expect(
      [for (final g in await gruppenVon(erikaToken)) g['name']],
      ['Oma und Opa'],
    );
    // Umbenennen auf einen vergebenen Namen: dieselbe Meldung.
    final familie = await json(
      'POST',
      '/api/v1/gruppen',
      token: erikaToken,
      daten: {'name': 'Familie'},
    );
    final vergeben = await json(
      'PUT',
      '/api/v1/gruppen/${(await jsonAus(familie))['id']}',
      token: erikaToken,
      daten: {'name': 'oma und opa'},
    );
    expect(vergeben.statusCode, 409);
    expect(
      (await jsonAus(vergeben))['fehler'],
      'Eine Gruppe mit diesem Namen gibt es schon.',
    );
  });

  test('die Weboberfläche sagt einen vergebenen Namen und die Alben einer '
      'Gruppe in ihrer Sprache', () {
    final app = File('web/app.js').readAsStringSync();
    final texte = File('web/texte.js').readAsStringSync();
    final beginn = app.indexOf('async function zeigeGruppen()');
    final gruppen = app.substring(beginn, app.indexOf('\n}\n', beginn));
    // Kein Name in fest eingebauten deutschen Anführungszeichen.
    expect(gruppen, isNot(contains('`„')));
    expect(gruppen, contains("t('„{name}“', { name: a.name })"));
    // Die Meldung des Servers erkennt sie und sagt den Namen dazu.
    expect(app, contains("x.code === '${Familiengruppen.nameVergeben}'"));
    for (final k in [
      Familiengruppen.nameVergeben,
      'Eine Gruppe „{name}“ gibt es schon.',
      '„{name}“',
    ]) {
      expect(texte, contains("'$k':"), reason: k);
    }
  });

  test('die Bibliothek mit der Gruppe teilen', () async {
    await ladeHoch(erikaToken, 'strand.jpg', 10);
    final gruppe = await grosseltern();
    expect(
      (await json(
        'PUT',
        '/api/v1/partner/gruppen/$gruppe',
        token: erikaToken,
        daten: {'mitOrt': true},
      )).statusCode,
      204,
    );
    Future<Map<String, Object?>> partner(String token) async =>
        jsonAus(await frag('GET', '/api/v1/partner', token: token));
    final bei = await partner(maxToken);
    expect((bei['mitMir']! as List).single, containsPair('anzahl', 1));
    expect((bei['mitMir']! as List).single, containsPair('mitOrt', true));
    final erikas = await partner(erikaToken);
    expect((erikas['gruppen']! as List).single, {
      'id': gruppe,
      'name': 'Großeltern',
      'mitOrt': true,
    });
    expect(
      [
        for (final m in (erikas['meine']! as List).cast<Map>())
          (m['name'], (m['gruppe'] as Map?)?['name']),
      ],
      // Mitglieder einer Gruppe entstehen in derselben Millisekunde; ihre
      // Reihenfolge untereinander ist nicht festgelegt.
      unorderedEquals([('max', 'Großeltern'), ('moritz', 'Großeltern')]),
    );
    expect(
      (await frag(
        'GET',
        '/api/v1/partner/von/${erika.id}/aufnahmen',
        token: moritzToken,
      )).statusCode,
      200,
    );
    // Über die Gruppe lässt es sich nicht einzeln aufheben.
    expect(
      (await frag(
        'DELETE',
        '/api/v1/partner/${max.id}',
        token: erikaToken,
      )).statusCode,
      409,
    );

    // Moritz geht aus der Gruppe: Die Bibliothek ist für ihn zu.
    await frag(
      'DELETE',
      '/api/v1/gruppen/$gruppe/mitglieder/${moritz.id}',
      token: erikaToken,
    );
    expect((await partner(moritzToken))['mitMir'], isEmpty);
    expect(
      (await frag(
        'GET',
        '/api/v1/partner/von/${erika.id}/aufnahmen',
        token: moritzToken,
      )).statusCode,
      404,
    );
    // Lena kommt dazu und sieht sie.
    await frag(
      'PUT',
      '/api/v1/gruppen/$gruppe/mitglieder/${lena.id}',
      token: erikaToken,
    );
    expect((await partner(lenaToken))['mitMir'], hasLength(1));

    // Ohne Freigabe der Gruppe ist sie für alle zu.
    expect(
      (await frag(
        'DELETE',
        '/api/v1/partner/gruppen/$gruppe',
        token: erikaToken,
      )).statusCode,
      204,
    );
    for (final token in [maxToken, lenaToken]) {
      expect((await partner(token))['mitMir'], isEmpty);
    }
    expect((await partner(erikaToken))['gruppen'], isEmpty);
  });

  test(
    'ein freigegebener Nachlasszugang bleibt, wenn die Gruppe geht',
    () async {
      final gruppe = await grosseltern();
      await json(
        'PUT',
        '/api/v1/partner/gruppen/$gruppe',
        token: erikaToken,
        daten: {},
      );
      // Erika hat Max als Nachlasskontakt; der Zugang ist freigegeben.
      sdb.db.execute(
        'INSERT INTO nachlass (besitzer, kontakt, frist_tage, angelegt, '
        'angefordert, freigegeben) VALUES (?, ?, 7, 1, 1, 2)',
        [erika.id, max.id],
      );
      await frag('DELETE', '/api/v1/gruppen/$gruppe', token: erikaToken);
      final f = Albumteilungen(sdb).partnerfreigabe(erika.id, max.id);
      expect(f, isNotNull);
      expect(f!.gruppe, isNull);
      expect(f.nachlass, isTrue);
      expect(Albumteilungen(sdb).partnerfreigabe(erika.id, moritz.id), isNull);
    },
  );

  test('ein gelöschtes Album verschwindet aus der Gruppe', () async {
    final (strand, berg) = await urlaub();
    final gruppe = await grosseltern();
    await json(
      'PUT',
      '/api/v1/alben/urlaub/gruppen/$gruppe',
      token: erikaToken,
      daten: {'beitragen': false},
    );
    await befehl(erikaToken, 'ausAlbumNehmen', {
      'albumId': 'urlaub',
      'ids': [strand, berg],
      'albumLoeschen': true,
    });
    expect((await gruppenVon(erikaToken)).single['alben'], isEmpty);
    expect(await mitMir(maxToken), isEmpty);
    expect(
      sdb.db.select('SELECT count(*) AS n FROM gruppenteilungen').single['n'],
      0,
    );
  });

  test(
    'Serverdatenbank 19: bestehende Teilungen bleiben ohne Gruppe',
    () async {
      final ordner = await Directory.systemTemp.createTemp('pv_gruppen_alt_');
      final datei = File('${ordner.path}/server.sqlite');
      var bank = Serverdatenbank.oeffne(datei);
      try {
        bank.db.execute(
          "INSERT INTO konten (id, name, angelegt) VALUES ('a', 'eins', 1), "
          "('b', 'zwei', 1)",
        );
        for (final t in const [
          'gruppenteilungen',
          'familiengruppen_mitglieder',
          'familiengruppen',
        ]) {
          bank.db.execute('DROP TABLE $t');
        }
        bank.db.execute('ALTER TABLE albumteilungen DROP COLUMN gruppe');
        bank.db.execute('ALTER TABLE partnerfreigaben DROP COLUMN gruppe');
        bank.db.execute(
          'INSERT INTO albumteilungen (id, besitzer, album, empfaenger, '
          "beitragen, angelegt) VALUES ('t', 'a', 'x', 'b', 1, 1)",
        );
        bank.db.execute(
          'INSERT INTO partnerfreigaben (besitzer, partner, angelegt) '
          "VALUES ('a', 'b', 1)",
        );
        bank.db.execute('PRAGMA user_version = 18');
        bank.schliesse();
        bank = Serverdatenbank.oeffne(datei);
        final dienst = Albumteilungen(bank);
        expect(dienst.vonAlbum('a', 'x').single.gruppe, isNull);
        expect(dienst.vonAlbum('a', 'x').single.beitragen, isTrue);
        expect(dienst.partnerfreigabe('a', 'b')!.gruppe, isNull);
        expect(
          bank.db.select('PRAGMA user_version').single.columnAt(0),
          Serverdatenbank.schema,
        );
        // Ein zweites Mal ändert nichts.
        bank.db.execute('PRAGMA user_version = 18');
        bank.schliesse();
        bank = Serverdatenbank.oeffne(datei);
        expect(Albumteilungen(bank).vonAlbum('a', 'x'), hasLength(1));
      } finally {
        bank.schliesse();
        await ordner.delete(recursive: true);
      }
    },
  );
}
