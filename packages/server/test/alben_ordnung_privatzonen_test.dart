import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Albenordner, Beschreibung und eigene Reihenfolge im Browser (#542) und
/// Privatzonen: Was in einer liegt, geht ohne Ort hinaus – auch wenn der
/// Besitzer den Ort sonst mitgibt.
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

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_alben_orte_');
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
    api = baueApi(konten: konten, bibliotheken: bibliotheken);
    erika = await konten.legeAn('erika', 'ein langes passwort');
    max = await konten.legeAn('max', 'noch ein passwort');
    erikaToken = konten.meldeAn(erika.id, 'Rechner', 'x').token;
    maxToken = konten.meldeAn(max.id, 'Telefon', 'x').token;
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
    Object? inhalt,
  }) async => api(
    Request(
      methode,
      Uri.parse('http://fotos.example$pfad'),
      headers: {
        if (token != null) 'authorization': 'Bearer $token',
        if (inhalt != null) 'content-type': 'application/json',
      },
      body: inhalt == null ? null : jsonEncode(inhalt),
    ),
  );

  Future<Map<String, Object?>> jsonAus(Response r) async =>
      (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();

  Future<Uint8List> bytesAus(Response r) async =>
      Uint8List.fromList(await r.read().expand((x) => x).toList());

  Future<void> befehl(String art, Map<String, Object?> werte) async {
    final r = await frag(
      'POST',
      '/api/v1/befehle',
      token: erikaToken,
      inhalt: {'art': art, 'werte': werte},
    );
    expect(r.statusCode, 200, reason: '$art: ${await r.readAsString()}');
  }

  /// Ein JPEG mit Ort im EXIF ([breite]/[laenge] in ganzen Grad und
  /// Minuten), wie vom Telefon.
  Uint8List jpegBei(int breite, int bMinuten, int laenge, int lMinuten) {
    final bild = img.Image(width: 48, height: 32);
    img.fill(bild, color: img.ColorRgb8(40, 160, 90));
    bild.exif.imageIfd.model = 'Kamera-Modell';
    final gps = bild.exif.gpsIfd;
    gps[1] = img.IfdValueAscii('N');
    gps[2] = img.IfdValueRational(breite, 1)
      ..value.addAll(img.IfdValueRational(bMinuten, 1).value)
      ..value.addAll(img.IfdValueRational(0, 1).value);
    gps[3] = img.IfdValueAscii('E');
    gps[4] = img.IfdValueRational(laenge, 1)
      ..value.addAll(img.IfdValueRational(lMinuten, 1).value)
      ..value.addAll(img.IfdValueRational(0, 1).value);
    return Uint8List.fromList(img.encodeJpg(bild, quality: 90));
  }

  bool mitGps(Uint8List bytes) =>
      !(img.decodeJpgExif(bytes)?.gpsIfd.isEmpty ?? true);

  Future<String> ladeHoch(String name, Uint8List bytes) async {
    final tus = {'tus-resumable': '1.0.0'};
    Future<Response> tusFrag(
      String m,
      String pfad,
      Map<String, String> k,
    ) async => api(
      Request(
        m,
        Uri.parse('http://fotos.example$pfad'),
        headers: {'authorization': 'Bearer $erikaToken', ...tus, ...k},
        body: m == 'PATCH' ? bytes : null,
      ),
    );
    final angelegt = await tusFrag('POST', '/api/v1/hochladen', {
      'upload-length': '${bytes.length}',
      'upload-metadata': 'filename ${base64.encode(utf8.encode(name))}',
    });
    final fertig = await tusFrag('PATCH', angelegt.headers['location']!, {
      'content-type': 'application/offset+octet-stream',
      'upload-offset': '0',
    });
    expect(fertig.headers['pv-ausgang'], 'imported', reason: name);
    return fertig.headers['pv-aufnahme']!;
  }

  Future<void> albumMit(String id, String name, List<String> ids) async {
    await befehl('albumAnlegen', {
      'albumId': id,
      'name': name,
      'angelegtAm': '2026-10-17T10:00:00Z',
    });
    await befehl('albumFuellen', {'albumId': id, 'ids': ids});
  }

  test('Ordner, Beschreibung und eigene Reihenfolge kommen im Browser an – '
      'für den Besitzer, im geteilten Album und am Link', () async {
    final a = await ladeHoch('a.jpg', jpegBei(50, 1, 8, 1));
    final b = await ladeHoch('b.jpg', jpegBei(50, 2, 8, 2));
    final c = await ladeHoch('c.jpg', jpegBei(50, 3, 8, 3));
    await albumMit('urlaub', 'Urlaub', [a, b, c]);
    await albumMit('feier', 'Feier', [a]);
    await befehl('albumOrdnerAnlegen', {
      'ordnerId': 'reisen',
      'name': 'Reisen',
      'angelegtAm': '2026-12-07T10:00:00Z',
    });
    // Aus dem Browser kommen Stellen als ganze Zahlen.
    await befehl('albenEinordnen', {
      'alben': {
        'urlaub': {'ordnerId': 'reisen', 'position': 1024},
      },
    });
    await befehl('albumBeschreibungSetzen', {
      'albumId': 'urlaub',
      'beschreibung': '  Zwei Wochen am Meer  ',
    });
    await befehl('albumSortierungSetzen', {
      'albumId': 'urlaub',
      'sortierung': 'eigene',
    });
    await befehl('albumReihenfolgeSetzen', {
      'albumId': 'urlaub',
      'stellen': {b: 1, c: 2, a: 3},
    });
    // Eine Sortierung, die niemand kennt, nimmt der Server nicht an.
    expect(
      (await frag(
        'POST',
        '/api/v1/befehle',
        token: erikaToken,
        inhalt: {
          'art': 'albumSortierungSetzen',
          'werte': {'albumId': 'urlaub', 'sortierung': 'zufall'},
        },
      )).statusCode,
      400,
    );

    final liste = await jsonAus(
      await frag('GET', '/api/v1/alben', token: erikaToken),
    );
    expect(liste['ordner'], [
      {'id': 'reisen', 'name': 'Reisen'},
    ]);
    final alben = {
      for (final x in (liste['alben']! as List).cast<Map>()) x['id']: x,
    };
    expect(alben['urlaub'], containsPair('ordner', 'reisen'));
    expect(alben['urlaub'], containsPair('position', 1024));
    expect(
      alben['urlaub'],
      containsPair('beschreibung', 'Zwei Wochen am Meer'),
    );
    expect(alben['urlaub'], containsPair('sortierung', 'eigene'));
    expect(alben['feier']!.containsKey('ordner'), isFalse);
    expect(alben['feier']!.containsKey('beschreibung'), isFalse);

    final album = await jsonAus(
      await frag('GET', '/api/v1/alben/urlaub', token: erikaToken),
    );
    expect(album['album'], {
      'id': 'urlaub',
      'name': 'Urlaub',
      'beschreibung': 'Zwei Wochen am Meer',
      'ordner': 'reisen',
      'sortierung': 'eigene',
    });
    List<Object?> ids(Map<String, Object?> j) => [
      for (final z in (j['aufnahmen']! as List).cast<Map>()) z['id'],
    ];
    expect(ids(album), [b, c, a]);

    // Max, mit dem das Album geteilt ist, sieht dieselbe Reihenfolge und
    // die Beschreibung.
    await frag(
      'PUT',
      '/api/v1/alben/urlaub/teilungen/${max.id}',
      token: erikaToken,
      inhalt: {'beitragen': false},
    );
    final geteilt = await jsonAus(
      await frag('GET', '/api/v1/geteilt', token: maxToken),
    );
    final teilung = ((geteilt['alben']! as List).single as Map)['id']!;
    final beiMax = await jsonAus(
      await frag('GET', '/api/v1/geteilt/$teilung', token: maxToken),
    );
    expect((beiMax['album']! as Map)['beschreibung'], 'Zwei Wochen am Meer');
    expect(ids(beiMax), [b, c, a]);

    // Am Link ebenso.
    final angelegt = await frag(
      'POST',
      '/api/v1/freigaben',
      token: erikaToken,
      inhalt: {'titel': 'Urlaub', 'album': 'urlaub'},
    );
    expect(angelegt.statusCode, 201);
    final freigaben = await jsonAus(
      await frag('GET', '/api/v1/freigaben', token: erikaToken),
    );
    final link = Uri.parse(
      ((freigaben['freigaben']! as List).single as Map)['link']! as String,
    ).pathSegments.last;
    final amLink = await jsonAus(await frag('GET', '/api/v1/teilen/$link'));
    expect(amLink['beschreibung'], 'Zwei Wochen am Meer');
    expect(ids(amLink), [b, c, a]);
  });

  test('Privatzone: am Link, im geteilten Album und für den Partner ohne Ort '
      '– auch mit Erlaubnis; ein Foto daneben behält ihn', () async {
    // Zuhause bei 54°19' N, 10°7' E; der Urlaub weit weg in den Alpen.
    final rohZuhause = jpegBei(54, 19, 10, 7);
    final rohUrlaub = jpegBei(47, 25, 10, 59);
    final zuhause = await ladeHoch('zuhause.jpg', rohZuhause);
    final urlaub = await ladeHoch('urlaub.jpg', rohUrlaub);
    expect(mitGps(rohZuhause) && mitGps(rohUrlaub), isTrue);
    await albumMit('jahr', 'Das Jahr', [zuhause, urlaub]);
    await befehl('eigenenOrtSpeichern', {
      'ortId': 'heim',
      'name': 'Zuhause',
      'breite': 54 + 19 / 60,
      'laenge': 10 + 7 / 60,
      'radiusM': 300,
      'angelegtAm': '2026-12-07T10:00:00Z',
      'privatzone': true,
    });

    // Erika selbst sieht den Ort überall.
    final eigen = await jsonAus(
      await frag('GET', '/api/v1/alben/jahr', token: erikaToken),
    );
    for (final z in (eigen['aufnahmen']! as List).cast<Map>()) {
      expect(z['ort'], isNotNull, reason: z['id'] as String);
    }

    // Geteiltes Album mit Ort.
    await frag(
      'PUT',
      '/api/v1/alben/jahr/teilungen/${max.id}',
      token: erikaToken,
      inhalt: {'beitragen': false, 'mitOrt': true},
    );
    final teilung =
        ((await jsonAus(
                      await frag('GET', '/api/v1/geteilt', token: maxToken),
                    ))['alben']!
                    as List)
                .cast<Map>()
                .single['id']!
            as String;
    final zeilen = {
      for (final z
          in ((await jsonAus(
                    await frag(
                      'GET',
                      '/api/v1/geteilt/$teilung',
                      token: maxToken,
                    ),
                  ))['aufnahmen']!
                  as List)
              .cast<Map>())
        z['id']: z,
    };
    expect(zeilen[zuhause]!.containsKey('ort'), isFalse);
    expect(zeilen[zuhause]!['ohneOrt'], isTrue);
    expect(zeilen[urlaub]!['ort'], isNotNull);
    expect(zeilen[urlaub]!.containsKey('ohneOrt'), isFalse);
    Future<Uint8List> imAlbum(String id) async => bytesAus(
      await frag(
        'GET',
        '/api/v1/geteilt/$teilung/aufnahmen/$id/original',
        token: maxToken,
      ),
    );
    final ausDemAlbum = await imAlbum(zuhause);
    expect(img.decodeJpg(ausDemAlbum), isNotNull);
    expect(mitGps(ausDemAlbum), isFalse);
    expect(await imAlbum(urlaub), rohUrlaub, reason: 'Bit für Bit');

    // Freigabe-Link mit Herunterladen: Originale – aus der Zone ohne Ort.
    expect(
      (await frag(
        'POST',
        '/api/v1/freigaben',
        token: erikaToken,
        inhalt: {'titel': 'Jahr', 'album': 'jahr', 'herunterladen': true},
      )).statusCode,
      201,
    );
    final link = Uri.parse(
      (((await jsonAus(
                        await frag(
                          'GET',
                          '/api/v1/freigaben',
                          token: erikaToken,
                        ),
                      ))['freigaben']!
                      as List)
                  .single
              as Map)['link']!
          as String,
    ).pathSegments.last;
    final amLink = await frag('GET', '/api/v1/teilen/$link/$zuhause/original');
    expect(amLink.statusCode, 200);
    expect(amLink.headers['content-disposition'], contains('attachment'));
    final ohne = await bytesAus(amLink);
    expect(img.decodeJpg(ohne), isNotNull);
    expect(mitGps(ohne), isFalse);
    // Die aufgehobene Fassung ohne Ort, Bit für Bit gleich bei jedem Abruf;
    // Grösse und Qualität bestimmt der Gast nicht (#594).
    final mitWunsch = await frag(
      'GET',
      '/api/v1/teilen/$link/$zuhause/original?kante=8&qualitaet=1',
    );
    expect(await bytesAus(mitWunsch), ohne);
    expect(
      await bytesAus(
        await frag('GET', '/api/v1/teilen/$link/$urlaub/original'),
      ),
      rohUrlaub,
    );

    // Partnerfreigabe mit Ort: dieselbe Grenze.
    expect(
      (await frag(
        'PUT',
        '/api/v1/partner/${max.id}',
        token: erikaToken,
        inhalt: {'mitOrt': true},
      )).statusCode,
      204,
    );
    final partner = {
      for (final z
          in ((await jsonAus(
                    await frag(
                      'GET',
                      '/api/v1/partner/von/${erika.id}/aufnahmen',
                      token: maxToken,
                    ),
                  ))['aufnahmen']!
                  as List)
              .cast<Map>())
        z['id']: z,
    };
    expect(partner[zuhause]!.containsKey('ort'), isFalse);
    expect(partner[urlaub]!['ort'], isNotNull);
    final vomPartner = await bytesAus(
      await frag(
        'GET',
        '/api/v1/partner/von/${erika.id}/aufnahmen/$zuhause/original',
        token: maxToken,
      ),
    );
    expect(mitGps(vomPartner), isFalse);

    // Ist die Zone keine Privatzone mehr, geht der Ort wieder mit.
    await befehl('eigenenOrtSpeichern', {
      'ortId': 'heim',
      'name': 'Zuhause',
      'breite': 54 + 19 / 60,
      'laenge': 10 + 7 / 60,
      'radiusM': 300,
      'angelegtAm': '2026-12-07T10:00:00Z',
      'privatzone': false,
    });
    expect(await imAlbum(zuhause), rohZuhause);
  });
}
