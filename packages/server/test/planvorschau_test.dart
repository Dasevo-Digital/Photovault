import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Vor dem Hochladen im Browser zeigen, welche Regeln greifen werden, und
/// danach belegen, welche gegriffen haben (#528).
///
/// Der Browser liest keine Aufnahmedaten. Er schickt Auszüge – Anfang und
/// Ende einer Datei –, und der Server rechnet daraus denselben Plan wie die
/// Rechner-App. Der Upload trägt dann dessen Regelstand, und das Ergebnis
/// nennt, was die Regeln getan haben.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Konto konto;
  late Handler api;
  late Map<String, String> mitSchluessel;
  const tus = {'tus-resumable': '1.0.0'};

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_planvorschau_');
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
    konto = await konten.legeAn('erika', 'ein langes passwort');
    final a = konten.meldeAn(konto.id, 'Prüfstand', 'lokal');
    mitSchluessel = {'authorization': 'Bearer ${a.token}'};
    api = baueApi(konten: konten, bibliotheken: bibliotheken);
  });
  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<AppDatabase> db() async =>
      (await bibliotheken.fuer(konto.id)).bibliothek.db;

  Future<Response> frag(
    String methode,
    String pfad, {
    Map<String, String> kopf = const {},
    Object? inhalt,
    bool schluessel = true,
  }) async => api(
    Request(
      methode,
      Uri.parse('http://server$pfad'),
      headers: {if (schluessel) ...mitSchluessel, ...kopf},
      body: inhalt,
    ),
  );

  Future<Map<String, Object?>> jsonAus(Response r) async =>
      (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();

  /// Ein JPEG der Testkamera mit Aufnahmezeit – gross genug, dass zwischen
  /// Anfang und Ende eine Lücke bleibt.
  Uint8List foto(int saat) {
    final zufall = Random(saat);
    final bild = img.Image(width: 400, height: 300);
    for (final px in bild) {
      px
        ..r = zufall.nextInt(256)
        ..g = zufall.nextInt(256)
        ..b = zufall.nextInt(256);
    }
    bild.exif.imageIfd['Make'] = 'Testkamera';
    bild.exif.imageIfd['Model'] = 'T1';
    bild.exif.exifIfd['DateTimeOriginal'] = '2024:07:14 10:20:30';
    return Uint8List.fromList(img.encodeJpg(bild, quality: 95));
  }

  /// Wie der Browser: Anfang und Ende, je [kb] KB.
  Map<String, Object?> auszug(String name, Uint8List bytes, {int kb = 16}) {
    final n = kb * 1024;
    return {
      'name': name,
      'groesse': bytes.length,
      'geaendert': DateTime(2020).millisecondsSinceEpoch,
      'sha256': sha256.convert(bytes).toString(),
      'stuecke': [
        [0, base64.encode(bytes.sublist(0, n))],
        [bytes.length - n, base64.encode(bytes.sublist(bytes.length - n))],
      ],
    };
  }

  Future<Response> plane(List<Object?> dateien) => frag(
    'POST',
    '/api/v1/importplan',
    inhalt: jsonEncode({'dateien': dateien}),
  );

  Future<void> regeln() async {
    final d = await db();
    await d.fuehreAus(AlbumAnlegen('a1', 'Hafen', DateTime(2026)));
    await d.fuehreAus(AlbumAnlegen('a2', 'Sommer 2024', DateTime(2026)));
    await d.fuehreAus(
      RegelSpeichern(
        AutomationRulesCompanion.insert(
          id: 'r1',
          name: 'Hafenbilder',
          triggerType: 'dateiname',
          aiTagTerm: const Value('hafen'),
          targetAlbumId: const Value('a1'),
        ),
      ),
    );
    await d.fuehreAus(
      RegelSpeichern(
        AutomationRulesCompanion.insert(
          id: 'r2',
          name: 'Juli',
          triggerType: 'dateRange',
          dateFrom: Value(DateTime(2024, 7)),
          dateTo: Value(DateTime(2024, 7, 31)),
          targetAlbumId: const Value('a2'),
        ),
      ),
    );
    await d.upsertCameraPreset(
      CameraPresetsCompanion.insert(
        id: 'k1',
        cameraMake: 'Testkamera',
        cameraModel: 'T1',
        autoFavorite: const Value(true),
      ),
    );
  }

  test('ohne Regeln braucht es keine Vorschau; der Stand sagt es', () async {
    final z = await jsonAus(await frag('GET', '/api/v1/zustand'));
    expect((z['funktionen']! as Map)['planvorschau'], 1);

    final leer = await jsonAus(await frag('GET', '/api/v1/importplan'));
    expect(leer['regeln'], 0);
    expect(leer['vorgaben'], 0);
    expect(leer['regelstand'], isA<String>());

    await regeln();
    final mit = await jsonAus(await frag('GET', '/api/v1/importplan'));
    expect(mit['regeln'], 2);
    expect(mit['vorgaben'], 1);
    expect(mit['regelstand'], isNot(leer['regelstand']));
  });

  test(
    'aus Anfang und Ende: Datum, Kamera und Regeln wie beim Import',
    () async {
      await regeln();
      final bytes = foto(1);
      expect(bytes.length, greaterThan(64 * 1024), reason: 'mit Lücke');
      final r = await plane([
        auszug('hafen_1.jpg', bytes),
        {'name': 'notiz.txt', 'groesse': 10},
      ]);
      expect(r.statusCode, 200);
      final j = await jsonAus(r);
      final stand = await jsonAus(await frag('GET', '/api/v1/importplan'));
      expect(j['regelstand'], stand['regelstand']);
      final [foto1, notiz] = (j['dateien']! as List).cast<Map>();
      expect(foto1['art'], 'neu');
      expect(foto1['datum'], '2024-07-14T10:20:30.000');
      expect(foto1['geschaetzt'], isFalse);
      expect(foto1['regeln'], unorderedEquals(['Hafenbilder', 'Juli']));
      expect(foto1['alben'], unorderedEquals(['Hafen', 'Sommer 2024']));
      expect(foto1['vorgabe'], 'Testkamera T1');
      expect(foto1['favorit'], isTrue);
      expect(notiz['art'], 'format');

      // Nichts bleibt im Eingang liegen.
      final eingang = Directory('${ordner.path}/eingang/${konto.id}');
      expect(
        eingang.existsSync() ? eingang.listSync() : const <FileSystemEntity>[],
        isEmpty,
      );
    },
  );

  test('der Upload mit dem Regelstand meldet, was die Regeln taten', () async {
    await regeln();
    final bytes = foto(2);
    final plan = await jsonAus(await plane([auszug('hafen_2.jpg', bytes)]));
    final angelegt = await frag(
      'POST',
      '/api/v1/hochladen',
      kopf: {
        ...tus,
        'upload-length': '${bytes.length}',
        'upload-metadata': [
          'filename ${base64.encode(utf8.encode('hafen_2.jpg'))}',
          'regelstand ${base64.encode(utf8.encode(plan['regelstand']! as String))}',
          'sha256 ${base64.encode(utf8.encode(sha256.convert(bytes).toString()))}',
        ].join(','),
      },
    );
    expect(angelegt.statusCode, 201);
    final ort = angelegt.headers['location']!;
    final fertig = await frag(
      'PATCH',
      ort,
      kopf: {
        ...tus,
        'content-type': 'application/offset+octet-stream',
        'upload-offset': '0',
      },
      inhalt: bytes,
    );
    expect(fertig.headers['pv-ausgang'], 'imported');
    final beleg =
        jsonDecode(Uri.decodeComponent(fertig.headers['pv-regeln']!)) as Map;
    expect(beleg['regeln'], unorderedEquals(['Hafenbilder', 'Juli']));
    expect(beleg['vorgabe'], 'Testkamera T1');
    expect(beleg['favorit'], isTrue);
    // Dasselbe im Stand, falls die Antwort verloren geht.
    final stand = await jsonAus(await frag('GET', ort));
    expect((stand['ergebnis']! as Map)['regeln'], beleg);

    final id = fertig.headers['pv-aufnahme']!;
    final d = await db();
    expect((await d.assetById(id))!.isFavorite, isTrue);
    expect(
      (await d.select(d.albumAssets).get()).map((z) => z.albumId),
      unorderedEquals(['a1', 'a2']),
    );

    // Dieselbe Datei noch einmal geplant: schon da.
    final noch = await jsonAus(await plane([auszug('hafen_2.jpg', bytes)]));
    expect(((noch['dateien']! as List).single as Map)['art'], 'vorhanden');
  });

  test('ohne Plan kein Beleg: Die Regeln greifen dann erst danach', () async {
    await regeln();
    final bytes = foto(3);
    final angelegt = await frag(
      'POST',
      '/api/v1/hochladen',
      kopf: {
        ...tus,
        'upload-length': '${bytes.length}',
        'upload-metadata': 'filename ${base64.encode(utf8.encode('a.jpg'))}',
      },
    );
    final fertig = await frag(
      'PATCH',
      angelegt.headers['location']!,
      kopf: {
        ...tus,
        'content-type': 'application/offset+octet-stream',
        'upload-offset': '0',
      },
      inhalt: bytes,
    );
    expect(fertig.headers['pv-ausgang'], 'imported');
    expect(fertig.headers.containsKey('pv-regeln'), isFalse);
  });

  test('was nicht taugt, lehnt der Server ab', () async {
    final bytes = foto(4);
    Future<int> status(Object? datei) async =>
        (await plane([datei])).statusCode;
    expect(await status({...auszug('x.jpg', bytes), 'name': 'a/b.jpg'}), 400);
    expect(await status({...auszug('x.jpg', bytes), 'name': '..'}), 400);
    expect(
      await status({
        ...auszug('x.jpg', bytes),
        'stuecke': [
          [bytes.length - 10, base64.encode(List.filled(20, 0))],
        ],
      }),
      400,
      reason: 'Stück ausserhalb der Datei',
    );
    expect(await status({...auszug('x.jpg', bytes), 'sha256': 'abc'}), 400);
    expect(await status({...auszug('x.jpg', bytes), 'groesse': -1}), 400);
    expect(
      (await plane(
        List.filled(101, {'name': 'x.jpg', 'groesse': 1}),
      )).statusCode,
      400,
    );
    final gross = base64.encode(Uint8List(3 * 1024 * 1024));
    expect(
      (await plane([
        for (var i = 0; i < 2; i++)
          {
            'name': 'x$i.jpg',
            'groesse': 3 * 1024 * 1024,
            'stuecke': [
              [0, gross],
            ],
          },
      ])).statusCode,
      413,
    );
    expect(
      (await frag(
        'POST',
        '/api/v1/importplan',
        inhalt: jsonEncode({'dateien': []}),
        schluessel: false,
      )).statusCode,
      401,
    );
    expect(
      (await frag('GET', '/api/v1/importplan', schluessel: false)).statusCode,
      401,
    );
  });
}
