import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/dateiantwort.dart';
import 'package:photo_vault_server/src/fassungen_aufraeumen.dart';
import 'package:photo_vault_server/src/ohne_ort.dart';
import 'package:photo_vault_server/src/ohne_ort_fassung.dart';
import 'package:photo_vault_server/src/zeilen_json.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Zwischenspeicher für Bilder (#537): Dateien mit ihrem Stand in der
/// Adresse behält der Browser ein Jahr, und Bilder ohne Ort für andere
/// Konten entstehen einmal und gehen danach wie jede Datei hinaus – mit
/// ETag und Teilabruf.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Handler api;
  late Konto max;
  late String erikaToken;
  late String maxToken;
  late Bibliothek b;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_ohne_ort_fassung_');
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
    final erika = await konten.legeAn('erika', 'ein langes passwort');
    max = await konten.legeAn('max', 'noch ein passwort');
    erikaToken = konten.meldeAn(erika.id, 'Rechner', 'x').token;
    maxToken = konten.meldeAn(max.id, 'Telefon', 'x').token;
    b = (await bibliotheken.fuer(erika.id)).bibliothek;
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<Response> frag(
    String pfad, {
    required String token,
    String methode = 'GET',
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

  Future<Uint8List> bytesAus(Response r) async =>
      Uint8List.fromList(await r.read().expand((x) => x).toList());

  Uint8List jpegMitOrt({int gruen = 160, bool ort = true}) {
    final bild = img.Image(width: 48, height: 32);
    img.fill(bild, color: img.ColorRgb8(40, gruen, 90));
    bild.exif.imageIfd.model = 'Kamera-Modell';
    if (ort) {
      final gps = bild.exif.gpsIfd;
      gps[1] = img.IfdValueAscii('N');
      gps[2] = img.IfdValueRational(54, 1)
        ..value.addAll(img.IfdValueRational(19, 1).value)
        ..value.addAll(img.IfdValueRational(1234, 100).value);
    }
    return Uint8List.fromList(img.encodeJpg(bild, quality: 90));
  }

  /// Eine Aufnahme in Erikas Bibliothek, ohne den Import: Original und
  /// Miniatur als JPEG.
  Future<void> aufnahme(String id, Uint8List original, Uint8List mini) async {
    final relativ = 'originals/$id.jpg', miniatur = 'thumbnails/$id.jpg';
    for (final (pfad, bytes) in [(relativ, original), (miniatur, mini)]) {
      final datei = b.pfade.absolute(pfad);
      await datei.parent.create(recursive: true);
      await datei.writeAsBytes(bytes);
    }
    await b.db
        .into(b.db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: relativ,
            thumbnailRelativePath: Value(miniatur),
            checksum: 'c_$id',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2026, 10, 1),
            importedAt: DateTime(2026, 10, 1),
          ),
        );
  }

  Future<Response> befehl(String art, Map<String, Object?> werte) => frag(
    '/api/v1/befehle',
    token: erikaToken,
    methode: 'POST',
    kopf: {'content-type': 'application/json'},
    inhalt: jsonEncode({'art': art, 'werte': werte}),
  );

  /// Erikas Album „Urlaub“ mit [ids], ohne Ort mit Max geteilt; die
  /// Kennung, unter der Max es sieht.
  Future<String> geteilt(List<String> ids) async {
    await befehl('albumAnlegen', {
      'albumId': 'urlaub',
      'name': 'Urlaub',
      'angelegtAm': '2026-10-17T10:00:00Z',
    });
    await befehl('albumFuellen', {'albumId': 'urlaub', 'ids': ids});
    final t = await frag(
      '/api/v1/alben/urlaub/teilungen/${max.id}',
      token: erikaToken,
      methode: 'PUT',
      kopf: {'content-type': 'application/json'},
      inhalt: jsonEncode({'beitragen': false}),
    );
    expect(t.statusCode, 200);
    final liste =
        jsonDecode(
              await (await frag(
                '/api/v1/geteilt',
                token: maxToken,
              )).readAsString(),
            )
            as Map;
    return ((liste['alben'] as List).single as Map)['id'] as String;
  }

  Directory ohneOrt() => OhneOrtFassungen.ordnerIn(b.ordner);

  List<String> namen() => ohneOrt().existsSync()
      ? (ohneOrt().listSync().map((e) => e.uri.pathSegments.last).toList()
          ..sort())
      : const [];

  group('Zwischenspeicher im Browser', () {
    test('mit dem Stand in der Adresse: ein Jahr, unveränderlich', () async {
      await aufnahme('a', jpegMitOrt(), jpegMitOrt(ort: false));
      final stand = bildstand(Rasterzeile.aus((await b.db.assetById('a'))!));

      final mit = await frag(
        '/api/v1/aufnahmen/a/miniatur?v=$stand',
        token: erikaToken,
      );
      expect(mit.statusCode, 200);
      expect(mit.headers['cache-control'], unveraenderlichZwischenspeicher);
      expect(mit.headers['cache-control'], startsWith('private,'));

      // Auch das 304 auf die Nachfrage und ein Teilabruf.
      final etag = mit.headers['etag']!;
      final nochmal = await frag(
        '/api/v1/aufnahmen/a/ansicht?v=$stand',
        token: erikaToken,
        kopf: {'if-none-match': etag, 'range': 'bytes=0-3'},
      );
      expect(nochmal.headers['cache-control'], unveraenderlichZwischenspeicher);

      // Ohne Stand wie bisher – und mit einem fremden (einer Liste von
      // gestern) ebenso: Unter dieser Adresse kann einmal anderes liegen.
      for (final q in ['', '?v=', '?v=0123456789']) {
        final r = await frag(
          '/api/v1/aufnahmen/a/miniatur$q',
          token: erikaToken,
        );
        expect(r.statusCode, 200, reason: q);
        expect(r.headers['cache-control'], 'private, max-age=86400', reason: q);
      }

      // Was nie aufgehoben werden soll, bleibt so.
      final jpeg = await frag(
        '/api/v1/aufnahmen/a/jpeg?v=$stand',
        token: erikaToken,
      );
      expect(jpeg.headers['cache-control'], isNot(contains('immutable')));
    });

    test('ohne Ort ist es eine andere Adresse – auch die ein Jahr', () async {
      await aufnahme('a', jpegMitOrt(), jpegMitOrt(ort: false));
      final id = await geteilt(['a']);
      final album =
          jsonDecode(
                await (await frag(
                  '/api/v1/geteilt/$id',
                  token: maxToken,
                )).readAsString(),
              )
              as Map;
      final zeile = (album['aufnahmen'] as List).single as Map;
      final eigen = bildstand(Rasterzeile.aus((await b.db.assetById('a'))!));
      expect(zeile['ohneOrt'], isTrue);
      expect(zeile['stand'], '$eigen-o');

      final r = await frag(
        '/api/v1/geteilt/$id/aufnahmen/a/voll?v=${zeile['stand']}',
        token: maxToken,
      );
      expect(r.statusCode, 200);
      expect(r.headers['cache-control'], unveraenderlichZwischenspeicher);
      // Mit dem Stand der Fassung mit Ort nicht.
      final mitOrt = await frag(
        '/api/v1/geteilt/$id/aufnahmen/a/voll?v=$eigen',
        token: maxToken,
      );
      expect(mitOrt.headers['cache-control'], 'private, max-age=86400');
    });

    test('mitStand lässt Fehler und andere Köpfe in Ruhe', () {
      final anfrage = Request('GET', Uri.parse('http://server/x?v=s'));
      for (final r in [
        Response.notFound(null),
        Response.ok('x', headers: {'cache-control': 'private, no-store'}),
        Response.ok('x'),
      ]) {
        expect(
          mitStand(anfrage, r, 's').headers['cache-control'],
          r.headers['cache-control'],
        );
      }
      expect(
        mitStand(
          anfrage,
          Response(206, headers: {'cache-control': dateiZwischenspeicher}),
          's',
        ).headers['cache-control'],
        unveraenderlichZwischenspeicher,
      );
    });
  });

  group('Bilder ohne Ort für andere Konten', () {
    test('einmal erzeugt, mit Teilabruf und ETag', () async {
      final roh = jpegMitOrt();
      await aufnahme('a', roh, jpegMitOrt(ort: false));
      final id = await geteilt(['a']);
      final erwartet = jpegOhneOrt(roh);
      expect(erwartet, isNot(roh));

      Future<Response> voll({Map<String, String> kopf = const {}}) => frag(
        '/api/v1/geteilt/$id/aufnahmen/a/voll',
        token: maxToken,
        kopf: kopf,
      );

      final erste = await voll();
      expect(erste.statusCode, 200);
      expect(erste.headers['accept-ranges'], 'bytes');
      expect(erste.headers['content-length'], '${erwartet.length}');
      expect(await bytesAus(erste), erwartet);
      final abgelegt = namen();
      expect(abgelegt, hasLength(1));
      expect(abgelegt.single, endsWith('.jpg'));
      final datei = File('${ohneOrt().path}/${abgelegt.single}');
      final geschrieben = datei.lastModifiedSync();

      // Ein Teil davon – vorher kam immer alles.
      final teil = await voll(kopf: {'range': 'bytes=10-29'});
      expect(teil.statusCode, 206);
      expect(teil.headers['content-range'], 'bytes 10-29/${erwartet.length}');
      expect(await bytesAus(teil), erwartet.sublist(10, 30));

      // Nachfragen: 304, und die Fassung wird nicht neu geschrieben.
      final etag = erste.headers['etag']!;
      expect((await voll(kopf: {'if-none-match': etag})).statusCode, 304);
      expect(datei.lastModifiedSync(), geschrieben);
      expect(namen(), abgelegt);
    });

    test('ändert sich die Quelle, gilt die alte Fassung nicht mehr', () async {
      await aufnahme('a', jpegMitOrt(), jpegMitOrt(ort: false));
      final id = await geteilt(['a']);
      Future<Uint8List> voll() async => bytesAus(
        await frag('/api/v1/geteilt/$id/aufnahmen/a/voll', token: maxToken),
      );
      await voll();
      final alt = namen().single;

      // Dieselbe Datei, neu geschrieben (etwa mit neuen Angaben).
      final neu = jpegMitOrt(gruen: 20);
      final quelle = b.pfade.absolute('originals/a.jpg');
      await quelle.writeAsBytes(neu);
      await quelle.setLastModified(
        DateTime.now().add(const Duration(minutes: 1)),
      );
      expect(await voll(), jpegOhneOrt(neu));
      expect(namen(), hasLength(2));

      expect(await raeumeFassungenAuf(b), 1);
      expect(namen(), hasLength(1));
      expect(namen().single, isNot(alt));
      expect(await voll(), jpegOhneOrt(neu), reason: 'die neue bleibt');
    });

    test('mit der Aufnahme gehen auch ihre Fassungen', () async {
      await aufnahme('a', jpegMitOrt(), jpegMitOrt(ort: false));
      await aufnahme('b', jpegMitOrt(gruen: 30), jpegMitOrt(ort: false));
      final id = await geteilt(['a', 'b']);
      for (final x in ['a', 'b']) {
        final r = await frag(
          '/api/v1/geteilt/$id/aufnahmen/$x/voll',
          token: maxToken,
        );
        expect(r.statusCode, 200);
        await r.read().drain<void>();
      }
      expect(namen(), hasLength(2));

      // b gesperrt, a fort: Beide Fassungen gehen.
      await (b.db.update(b.db.assets)..where((t) => t.id.equals('b'))).write(
        const AssetsCompanion(isLocked: Value(true)),
      );
      await (b.db.delete(b.db.assets)..where((t) => t.id.equals('a'))).go();
      expect(await raeumeFassungenAuf(b), 2);
      expect(namen(), isEmpty);
    });

    test('schon ohne Ort: keine Kopie, die Quelle selbst', () async {
      final mini = jpegMitOrt(ort: false);
      expect(jpegOhneOrt(mini), mini, reason: 'Voraussetzung');
      await aufnahme('a', jpegMitOrt(), mini);
      final id = await geteilt(['a']);

      final r = await frag(
        '/api/v1/geteilt/$id/aufnahmen/a/miniatur',
        token: maxToken,
      );
      expect(r.statusCode, 200);
      expect(await bytesAus(r), mini);
      expect(namen(), hasLength(1));
      expect(namen().single, endsWith('.gleich'));
      expect(File('${ohneOrt().path}/${namen().single}').lengthSync(), 0);

      // Die Marke überlebt das Aufräumen, solange sie stimmt.
      expect(await raeumeFassungenAuf(b), 0);
      expect(namen(), hasLength(1));
    });

    test(
      'ein JPEG, das sich nicht lesen lässt: null, einmal versucht',
      () async {
        final speicher = Directory('${ordner.path}/speicher');
        final kaputt = File('${ordner.path}/kaputt.jpg')
          ..writeAsBytesSync([0xFF, 0xD8, 0x00, 0x01, 0x02]);
        final f = OhneOrtFassungen();
        expect(await f.bereit(speicher, 'k', kaputt), isNull);
        expect(await f.bereit(speicher, 'k', kaputt), isNull);
        expect(speicher.existsSync() ? speicher.listSync() : const [], isEmpty);
      },
    );

    test('gleichzeitige Abrufe erzeugen sie nur einmal', () async {
      final speicher = Directory('${ordner.path}/speicher');
      final quelle = File('${ordner.path}/q.jpg')
        ..writeAsBytesSync(jpegMitOrt());
      final f = OhneOrtFassungen();
      final alle = await Future.wait([
        for (var i = 0; i < 8; i++) f.bereit(speicher, 'q', quelle),
      ]);
      expect(alle.map((d) => d!.path).toSet(), hasLength(1));
      expect(speicher.listSync(), hasLength(1));
    });
  });
}
