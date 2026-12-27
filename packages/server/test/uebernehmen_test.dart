import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/herkunft.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/belegung.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Fotos aus der Partnerfreigabe und aus geteilten Alben in die eigene
/// Bibliothek übernehmen (#700): Erika teilt mit Max, Max übernimmt.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Konto erika;
  late Konto max;
  late Handler api;
  late String erikaToken;
  late String maxToken;
  late String moritzToken;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_uebernehmen_');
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
    final moritz = await konten.legeAn('moritz', 'ein drittes passwort');
    erikaToken = konten.meldeAn(erika.id, 'Rechner', 'x').token;
    maxToken = konten.meldeAn(max.id, 'Telefon', 'x').token;
    moritzToken = konten.meldeAn(moritz.id, 'Telefon', 'x').token;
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
    Object? json,
  }) async => api(
    Request(
      methode,
      Uri.parse('http://server$pfad'),
      headers: {
        'authorization': 'Bearer $token',
        if (json != null) 'content-type': 'application/json',
      },
      body: json == null ? null : jsonEncode(json),
    ),
  );

  Future<Map<String, Object?>> jsonAus(Response r) async =>
      (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();

  /// Ein JPEG mit Ort und Aufnahmezeit, je [farbe] eine andere Datei.
  Uint8List jpegMitOrt(int farbe) {
    final bild = img.Image(width: 40, height: 24);
    img.fill(bild, color: img.ColorRgb8(farbe, 140, 255 - farbe));
    bild.exif.exifIfd['DateTimeOriginal'] = img.IfdValueAscii(
      '2025:09:11 12:00:00',
    );
    final gps = bild.exif.gpsIfd;
    gps[1] = img.IfdValueAscii('N');
    gps[2] = img.IfdValueRational(54, 1)
      ..value.addAll(img.IfdValueRational(19, 1).value)
      ..value.addAll(img.IfdValueRational(0, 1).value);
    gps[3] = img.IfdValueAscii('E');
    gps[4] = img.IfdValueRational(10, 1)
      ..value.addAll(img.IfdValueRational(7, 1).value)
      ..value.addAll(img.IfdValueRational(0, 1).value);
    return Uint8List.fromList(img.encodeJpg(bild, quality: 90));
  }

  Future<String> ladeHoch(String token, String name, Uint8List bytes) async {
    final tus = {'tus-resumable': '1.0.0'};
    final angelegt = await api(
      Request(
        'POST',
        Uri.parse('http://server/api/v1/hochladen'),
        headers: {
          'authorization': 'Bearer $token',
          ...tus,
          'upload-length': '${bytes.length}',
          'upload-metadata': 'filename ${base64.encode(utf8.encode(name))}',
        },
      ),
    );
    final fertig = await api(
      Request(
        'PATCH',
        Uri.parse('http://server${angelegt.headers['location']!}'),
        headers: {
          'authorization': 'Bearer $token',
          ...tus,
          'content-type': 'application/offset+octet-stream',
          'upload-offset': '0',
        },
        body: bytes,
      ),
    );
    expect(fertig.headers['pv-ausgang'], 'imported', reason: name);
    return fertig.headers['pv-aufnahme']!;
  }

  Future<void> befehl(String token, String art, Map<String, Object?> w) async {
    final r = await frag(
      'POST',
      '/api/v1/befehle',
      token: token,
      json: {'art': art, 'werte': w},
    );
    expect(r.statusCode, lessThan(300), reason: art);
  }

  Future<List<Map<String, Object?>>> uebernimm(
    String pfad,
    List<String> ids, {
    String? token,
  }) async {
    final r = await frag(
      'POST',
      pfad,
      token: token ?? maxToken,
      json: {'aufnahmen': ids},
    );
    expect(r.statusCode, 200);
    return [
      for (final e in (await jsonAus(r))['ergebnisse']! as List)
        (e as Map).cast<String, Object?>(),
    ];
  }

  Future<Bibliothek> beiMax() async =>
      (await bibliotheken.fuer(max.id)).bibliothek;

  String partnerweg() => '/api/v1/partner/von/${erika.id}/uebernehmen';

  Future<void> teilePartner({required bool mitOrt}) async {
    final r = await frag(
      'PUT',
      '/api/v1/partner/${max.id}',
      token: erikaToken,
      json: {'mitOrt': mitOrt},
    );
    expect(r.statusCode, lessThan(300));
  }

  test('aus der Partnerfreigabe ohne Ort: Original ohne GPS, Zeit, '
      'Beschreibung und Herkunft; kein zweites Mal; bleibt, wenn Erika '
      'löscht', () async {
    final ids = [
      for (var i = 0; i < 3; i++)
        await ladeHoch(erikaToken, 'hafen$i.jpg', jpegMitOrt(20 + 60 * i)),
    ];
    await befehl(erikaToken, 'beschreibungSetzen', {
      'ids': [ids.first],
      'beschreibung': 'Am Hafen',
    });
    await befehl(erikaToken, 'aufnahmedatenSetzen', {
      'daten': [
        {'id': ids.first, 'zeitpunkt': '2020-01-02T03:04:05Z'},
      ],
    });
    await befehl(erikaToken, 'favoritSetzen', {
      'ids': [ids.first],
      'favorit': true,
    });
    await teilePartner(mitOrt: false);

    final quelle = (await bibliotheken.fuer(erika.id)).bibliothek.db;
    expect((await quelle.assetById(ids.first))!.latitude, isNotNull);

    final erstes = await uebernimm(partnerweg(), ids);
    expect(
      [for (final e in erstes) e['ausgang']],
      ['imported', 'imported', 'imported'],
    );
    final b = await beiMax();
    final kopie = (await b.db.assetById(erstes.first['aufnahme']! as String))!;
    expect(kopie.latitude, isNull);
    expect(kopie.longitude, isNull);
    expect(kopie.description, 'Am Hafen');
    expect(kopie.isFavorite, isFalse, reason: 'Marken bleiben bei Erika');
    expect(
      kopie.fileCreatedAt,
      (await quelle.assetById(ids.first))!.fileCreatedAt,
    );
    final h = Herkunft.aus(kopie.herkunft)!;
    expect(
      (h.art, h.konto, h.name, h.aufnahme),
      (Herkunft.partner, erika.id, erika.name, ids.first),
    );
    for (final e in erstes) {
      final a = (await b.db.assetById(e['aufnahme']! as String))!;
      final datei = b.pfade.absolute(a.relativePath);
      expect(
        img.decodeJpgExif(await datei.readAsBytes())!.gpsIfd.isEmpty,
        isTrue,
        reason: 'ohne Ortsfreigabe kein GPS in der Datei',
      );
    }

    // Noch einmal: keine Dublette.
    final zweites = await uebernimm(partnerweg(), ids);
    expect({for (final e in zweites) e['ausgang']}, {'schonDa'});
    expect(
      [for (final e in zweites) e['aufnahme']],
      [for (final e in erstes) e['aufnahme']],
    );
    expect(await b.db.select(b.db.assets).get(), hasLength(3));

    // Erika löscht ein Original endgültig: Max behält seine Kopie.
    await befehl(erikaToken, 'inDenPapierkorb', {
      'ids': [ids.first],
    });
    final leer = await frag(
      'POST',
      '/api/v1/papierkorb/leeren',
      token: erikaToken,
      json: {
        'ids': [ids.first],
      },
    );
    expect(leer.statusCode, lessThan(300));
    expect(await quelle.assetById(ids.first), isNull);
    final bleibt = (await b.db.assetById(erstes.first['aufnahme']! as String))!;
    expect(await b.pfade.absolute(bleibt.relativePath).exists(), isTrue);
    expect(
      (await uebernimm(partnerweg(), [ids.first])).single['ausgang'],
      'fehlt',
    );
  });

  test('mit Ortsfreigabe kommt der Ort mit', () async {
    final id = await ladeHoch(erikaToken, 'berg.jpg', jpegMitOrt(200));
    await teilePartner(mitOrt: true);
    final e = (await uebernimm(partnerweg(), [id])).single;
    expect(e['ausgang'], 'imported');
    final b = await beiMax();
    final kopie = (await b.db.assetById(e['aufnahme']! as String))!;
    expect(kopie.latitude, closeTo(54.3167, 0.001));
    expect(kopie.longitude, closeTo(10.1167, 0.001));
    final exif = img.decodeJpgExif(
      await b.pfade.absolute(kopie.relativePath).readAsBytes(),
    )!;
    expect(exif.gpsIfd.isEmpty, isFalse);
  });

  test('die Kopie zählt zur Grenze von Max (#698)', () async {
    final id = await ladeHoch(erikaToken, 'see.jpg', jpegMitOrt(150));
    await teilePartner(mitOrt: false);
    konten.setzeKontingent(max.id, 1);
    final abgelehnt = (await uebernimm(partnerweg(), [id])).single;
    expect(abgelehnt['ausgang'], 'voll');
    expect(abgelehnt['code'], kontingentVollCode);
    expect(await (await beiMax()).db.allAssetsForIntegrityCheck(), isEmpty);

    konten.setzeKontingent(max.id, null);
    final e = (await uebernimm(partnerweg(), [id])).single;
    expect(e['ausgang'], 'imported');
  });

  test('was Max schon selbst hat, bleibt seins', () async {
    final bytes = jpegMitOrt(90);
    final eigene = await ladeHoch(maxToken, 'selbst.jpg', bytes);
    final id = await ladeHoch(erikaToken, 'selbst.jpg', bytes);
    await befehl(erikaToken, 'beschreibungSetzen', {
      'ids': [id],
      'beschreibung': 'Von Erika',
    });
    await teilePartner(mitOrt: true);
    final e = (await uebernimm(partnerweg(), [id])).single;
    expect((e['ausgang'], e['aufnahme']), ('duplicateSkipped', eigene));
    final a = (await (await beiMax()).db.assetById(eigene))!;
    expect((a.herkunft, a.description), (null, null));
  });

  test('ohne Freigabe nichts, unlesbare Anfragen 400', () async {
    final id = await ladeHoch(erikaToken, 'a.jpg', jpegMitOrt(40));
    final r = await frag(
      'POST',
      partnerweg(),
      token: moritzToken,
      json: {
        'aufnahmen': [id],
      },
    );
    expect(r.statusCode, 404);
    await teilePartner(mitOrt: false);
    for (final inhalt in [
      <String, Object?>{},
      {'aufnahmen': <String>[]},
      {
        'aufnahmen': [1],
      },
      {'aufnahmen': List.filled(51, 'x')},
    ]) {
      final r = await frag('POST', partnerweg(), token: maxToken, json: inhalt);
      expect(r.statusCode, 400, reason: '$inhalt');
    }
    expect(
      (await uebernimm(partnerweg(), ['gibt-es-nicht'])).single['ausgang'],
      'fehlt',
    );
  });

  test('aus einem geteilten Album: nur, was darin liegt', () async {
    final strand = await ladeHoch(erikaToken, 'strand.jpg', jpegMitOrt(10));
    final daneben = await ladeHoch(erikaToken, 'daneben.jpg', jpegMitOrt(70));
    await befehl(erikaToken, 'albumAnlegen', {
      'albumId': 'urlaub',
      'name': 'Urlaub',
      'angelegtAm': '2026-10-17T10:00:00Z',
    });
    await befehl(erikaToken, 'albumFuellen', {
      'albumId': 'urlaub',
      'ids': [strand],
    });
    final t = await frag(
      'PUT',
      '/api/v1/alben/urlaub/teilungen/${max.id}',
      token: erikaToken,
      json: {'beitragen': false},
    );
    expect(t.statusCode, 200);
    final teilung =
        ((await jsonAus(
                      await frag('GET', '/api/v1/geteilt', token: maxToken),
                    ))['alben']!
                    as List)
                .cast<Map>()
                .single['id']
            as String;
    final weg = '/api/v1/geteilt/$teilung/uebernehmen';
    final e = await uebernimm(weg, [strand, daneben]);
    expect([for (final x in e) x['ausgang']], ['imported', 'fehlt']);
    final b = await beiMax();
    final kopie = (await b.db.assetById(e.first['aufnahme']! as String))!;
    expect(kopie.latitude, isNull, reason: 'ohne Ortsfreigabe');
    final h = Herkunft.aus(kopie.herkunft)!;
    expect(
      (h.art, h.album, h.albumName, h.aufnahme),
      (Herkunft.geteiltesAlbum, teilung, 'Urlaub', strand),
    );
    // Moritz sieht das Album nicht.
    final fremd = await frag(
      'POST',
      weg,
      token: moritzToken,
      json: {
        'aufnahmen': [strand],
      },
    );
    expect(fremd.statusCode, 404);
  });
}
