import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/heikle_fotos.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Heikle Fotos vor dem Teilen (#727): was der Server nennt, was
/// „trotzdem“ sich merkt und was ein Link nach „Weglassen“ nicht mehr
/// zeigt. Die Prüfung rechnet mit erfundenen Vektoren statt mit dem
/// Textmodell; die Bilder sind einfarbige Flächen.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Konto erika;
  late Handler api;
  late String token;
  late bool mitModell;

  /// Zwei Sätze, zwei Achsen: heikel gegen neutral.
  final pruefung = Heikelpruefung([
    (
      heikel: [
        Float32List.fromList([1, 0, 0]),
      ],
      neutral: [
        Float32List.fromList([0, 1, 0]),
      ],
    ),
  ]);
  final heikel = Float32List.fromList([0.35, 0.25, 0.9]);
  final harmlos = Float32List.fromList([0.25, 0.35, 0.9]);

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_heikel_');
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
    final web = Directory('${ordner.path}/web')..createSync();
    File('${web.path}/teilen.html').writeAsStringSync('<html>Freigabe</html>');
    mitModell = true;
    api = baueApi(
      konten: konten,
      bibliotheken: bibliotheken,
      web: web,
      heikelpruefung: (_) async => mitModell ? pruefung : null,
    );
    erika = await konten.legeAn('erika', 'ein langes passwort');
    token = konten.meldeAn(erika.id, 'Rechner', 'x').token;
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<Response> frag(String methode, String pfad, {Object? json}) async =>
      api(
        Request(
          methode,
          Uri.parse('http://fotos.example$pfad'),
          headers: {
            'authorization': 'Bearer $token',
            if (json != null) 'content-type': 'application/json',
          },
          body: json == null ? null : jsonEncode(json),
        ),
      );

  Future<Map<String, Object?>> jsonAus(Response r) async =>
      (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();

  Future<AppDatabase> db() async =>
      (await bibliotheken.fuer(erika.id)).bibliothek.db;

  var farbe = 0;

  /// Ein einfarbiges JPEG über den gewöhnlichen Weg hinauf, danach mit
  /// [vektor] als Bildeinbettung.
  Future<String> ladeHoch(Float32List vektor) async {
    final bild = img.Image(width: 32, height: 24);
    img.fill(bild, color: img.ColorRgb8(farbe += 20, 120, 80));
    final bytes = Uint8List.fromList(img.encodeJpg(bild));
    final tus = {'tus-resumable': '1.0.0', 'authorization': 'Bearer $token'};
    final angelegt = await api(
      Request(
        'POST',
        Uri.parse('http://fotos.example/api/v1/hochladen'),
        headers: {
          ...tus,
          'upload-length': '${bytes.length}',
          'upload-metadata':
              'filename ${base64.encode(utf8.encode('f$farbe.jpg'))}',
        },
      ),
    );
    final fertig = await api(
      Request(
        'PATCH',
        Uri.parse('http://fotos.example${angelegt.headers['location']!}'),
        headers: {
          ...tus,
          'content-type': 'application/offset+octet-stream',
          'upload-offset': '0',
        },
        body: bytes,
      ),
    );
    final id = fertig.headers['pv-aufnahme']!;
    await (await db()).saveEmbedding(id, vektor);
    return id;
  }

  Future<void> befehl(String art, Map<String, Object?> werte) async {
    final r = await frag(
      'POST',
      '/api/v1/befehle',
      json: {'art': art, 'werte': werte},
    );
    expect(r.statusCode, 200, reason: await r.readAsString());
  }

  Future<List<Object?>> genannt(Map<String, Object?> anfrage) async {
    final r = await frag('POST', '/api/v1/heikel', json: anfrage);
    final text = await r.readAsString();
    expect(r.statusCode, 200, reason: text);
    final d = jsonDecode(text) as Map;
    expect(d['geprueft'], isTrue);
    return [for (final z in (d['aufnahmen']! as List).cast<Map>()) z['id']];
  }

  Future<Map<String, Object?>> teile(Map<String, Object?> werte) async {
    final r = await frag('POST', '/api/v1/freigaben', json: werte);
    final text = await r.readAsString();
    expect(r.statusCode, 201, reason: text);
    return (jsonDecode(text) as Map).cast<String, Object?>();
  }

  Future<Set<Object?>> imLink(Map<String, Object?> f) async {
    final link = Uri.parse(f['link']! as String).pathSegments.last;
    final d = await jsonAus(await frag('GET', '/api/v1/teilen/$link'));
    return {for (final x in (d['aufnahmen']! as List).cast<Map>()) x['id']};
  }

  test('eine Auswahl: genannt wird nur, was heikel wirkt', () async {
    final a = await ladeHoch(harmlos);
    final b = await ladeHoch(heikel);
    expect(
      await genannt({
        'ids': [a, b],
      }),
      [b],
    );
    // Die Zeile reicht für eine Miniatur in der Liste.
    final d = await jsonAus(
      await frag(
        'POST',
        '/api/v1/heikel',
        json: {
          'ids': [b],
        },
      ),
    );
    expect(((d['aufnahmen']! as List).single as Map)['id'], b);
  });

  test('ohne Textmodell: nicht geprüft, niemand wird gefragt', () async {
    final b = await ladeHoch(heikel);
    mitModell = false;
    final d = await jsonAus(
      await frag(
        'POST',
        '/api/v1/heikel',
        json: {
          'ids': [b],
        },
      ),
    );
    expect(d, {'geprueft': false, 'aufnahmen': <Object?>[]});
  });

  test('„trotzdem teilen“ fragt danach nirgends mehr', () async {
    final b = await ladeHoch(heikel);
    await befehl('trotzdemTeilen', {
      'ids': [b],
      'am': '2026-12-28T09:00:00Z',
    });
    expect(
      await genannt({
        'ids': [b],
      }),
      isEmpty,
    );
  });

  test('eine Auswahl mit „Weglassen“ zeigt das Foto nicht', () async {
    final a = await ladeHoch(harmlos);
    final b = await ladeHoch(heikel);
    final f = await teile({
      'titel': 'Strand',
      'ids': [a, b],
      'ohne': [b],
    });
    expect(f['anzahl'], 1);
    expect(f['heikel'], 0);
    expect(await imLink(f), {a});
  });

  test('ein Album: „Weglassen“ gilt für den Link, nicht fürs Album – und '
      'was später dazukommt, wird in der Liste genannt', () async {
    final a = await ladeHoch(harmlos);
    final b = await ladeHoch(heikel);
    await befehl('albumAnlegen', {
      'albumId': 'sommer',
      'name': 'Sommer',
      'angelegtAm': '2026-07-01T10:00:00Z',
    });
    await befehl('albumFuellen', {
      'albumId': 'sommer',
      'ids': [a, b],
    });
    expect(await genannt({'album': 'sommer'}), [b]);
    final f = await teile({
      'titel': 'Sommer',
      'album': 'sommer',
      'hochladen': true,
      'ohne': [b],
    });
    expect(f['anzahl'], 1);
    expect(await imLink(f), {a});
    final link = Uri.parse(f['link']! as String).pathSegments.last;
    expect(
      (await frag('GET', '/api/v1/teilen/$link/$b/miniatur')).statusCode,
      404,
    );
    // Im Album bleibt es.
    expect((await (await db()).albumAufnahmen('sommer')).length, 2);

    // Später ins Album gelegt: Die Liste der Links sagt es.
    final c = await ladeHoch(heikel);
    await befehl('albumFuellen', {
      'albumId': 'sommer',
      'ids': [c],
    });
    Future<Map> eintrag() async =>
        ((await jsonAus(await frag('GET', '/api/v1/freigaben')))['freigaben']!
                as List)
            .cast<Map>()
            .single;
    expect((await eintrag())['heikel'], 1);
    expect(await genannt({'freigabe': f['id']}), [c]);

    // Nachträglich weggelassen.
    final r = await frag(
      'POST',
      '/api/v1/freigaben/${f['id']}/weglassen',
      json: {
        'ids': [c],
      },
    );
    expect(r.statusCode, 200);
    expect(await imLink(f), {a});
    expect((await eintrag())['heikel'], 0);
    expect((await eintrag())['anzahl'], 1);

    // Mit dem Link gehen auch seine Ausnahmen.
    expect(
      (await frag('DELETE', '/api/v1/freigaben/${f['id']}')).statusCode,
      200,
    );
    expect(
      await (await db()).freigabeAusnahmenVon(f['id']! as String),
      isEmpty,
    );
  });

  test('fremde und unbekannte Links lassen sich nicht ändern', () async {
    final r = await frag(
      'POST',
      '/api/v1/freigaben/gibtsnicht/weglassen',
      json: {
        'ids': ['x'],
      },
    );
    expect(r.statusCode, 404);
    expect(
      (await frag(
        'POST',
        '/api/v1/heikel',
        json: {'freigabe': 'gibtsnicht'},
      )).statusCode,
      404,
    );
    expect(
      (await frag(
        'POST',
        '/api/v1/heikel',
        json: <String, Object?>{},
      )).statusCode,
      400,
    );
  });
}
