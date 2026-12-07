import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/ohne_ort.dart';
import 'package:photo_vault_server/src/ohne_ort_fassung.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Das eigene Original ohne Ort (#542): `GET /api/v1/aufnahmen/<id>/ohneort`
/// – damit das Telefon ein Foto aus einer Privatzone teilen kann, ohne den
/// Ort mitzugeben.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Konto erika;
  late Handler api;
  late String erikaToken;
  late String maxToken;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_ohne_ort_eigen_');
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
    final max = await konten.legeAn('max', 'noch ein passwort');
    erikaToken = konten.meldeAn(erika.id, 'Telefon', 'x').token;
    maxToken = konten.meldeAn(max.id, 'Telefon', 'x').token;
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<Response> hole(String pfad, {String? token}) async => api(
    Request(
      'GET',
      Uri.parse('http://fotos.example$pfad'),
      headers: {if (token != null) 'authorization': 'Bearer $token'},
    ),
  );

  Future<Uint8List> bytesAus(Response r) async =>
      Uint8List.fromList(await r.read().expand((x) => x).toList());

  /// Ein JPEG mit Kamera und Ort im EXIF, wie vom Telefon.
  Uint8List jpegMitOrt() {
    final bild = img.Image(width: 48, height: 32);
    img.fill(bild, color: img.ColorRgb8(40, 160, 90));
    bild.exif.imageIfd.model = 'Kamera-Modell';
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

  /// Legt eine Aufnahme ohne Import direkt in Erikas Bibliothek.
  Future<void> lege(
    String id,
    String name,
    String typ,
    List<int> inhalt,
  ) async {
    final b = (await bibliotheken.fuer(erika.id)).bibliothek;
    final relativ = 'originals/$name';
    final datei = b.pfade.absolute(relativ);
    await datei.parent.create(recursive: true);
    await datei.writeAsBytes(inhalt);
    await b.db
        .into(b.db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: name,
            relativePath: relativ,
            checksum: 'c_$id',
            type: typ,
            fileCreatedAt: DateTime(2025, 9, 11),
            importedAt: DateTime(2025, 9, 11),
            latitude: const Value(54 + 19 / 60),
            longitude: const Value(10 + 7 / 60),
          ),
        );
  }

  test('ein JPEG kommt Bit für Bit, nur ohne Ort – einmal erzeugt und '
      'aufgehoben; das Original und das JPEG zum Teilen bleiben, wie sie '
      'sind', () async {
    final roh = jpegMitOrt();
    expect(mitGps(roh), isTrue);
    final id = await ladeHoch('zuhause.jpg', roh);

    final r = await hole('/api/v1/aufnahmen/$id/ohneort', token: erikaToken);
    expect(r.statusCode, 200);
    final ohne = await bytesAus(r);
    expect(mitGps(ohne), isFalse);
    expect(ohne, jpegOhneOrt(roh), reason: 'nichts neu gerechnet');
    expect(img.decodeJpgExif(ohne)!.imageIfd.model, 'Kamera-Modell');
    expect(img.decodeJpg(ohne), isNotNull);

    // Aufgehoben wie für ein Konto ohne Ortsfreigabe.
    final b = (await bibliotheken.fuer(erika.id)).bibliothek;
    final fassungen = OhneOrtFassungen.ordnerIn(b.ordner);
    expect(fassungen.listSync().whereType<File>(), hasLength(1));
    expect(
      await bytesAus(
        await hole('/api/v1/aufnahmen/$id/ohneort', token: erikaToken),
      ),
      ohne,
    );
    expect(fassungen.listSync().whereType<File>(), hasLength(1));

    // Das Original bleibt das Original – ausserhalb einer Privatzone teilt
    // das Telefon es weiter so.
    expect(
      await bytesAus(
        await hole('/api/v1/aufnahmen/$id/original', token: erikaToken),
      ),
      roh,
    );
    // „Als JPEG“ trägt ohnehin keinen Ort.
    final jpeg = await hole('/api/v1/aufnahmen/$id/jpeg', token: erikaToken);
    expect(jpeg.statusCode, 200);
    expect(mitGps(await bytesAus(jpeg)), isFalse);
  });

  test('nur für den Besitzer, nur mit Anmeldung', () async {
    final id = await ladeHoch('zuhause.jpg', jpegMitOrt());
    expect((await hole('/api/v1/aufnahmen/$id/ohneort')).statusCode, 401);
    expect(
      (await hole('/api/v1/aufnahmen/$id/ohneort', token: maxToken)).statusCode,
      404,
    );
  });

  test('GIF geht, wie es ist; ein Video und ein unlesbares JPEG nie als '
      'Original', () async {
    final gif = img.encodeGif(img.Image(width: 8, height: 8));
    await lege('gif', 'bild.gif', 'IMAGE', gif);
    final g = await hole('/api/v1/aufnahmen/gif/ohneort', token: erikaToken);
    expect(g.statusCode, 200);
    expect(await bytesAus(g), gif);

    await lege('film', 'Film am Hafen.mov', 'VIDEO', List.filled(64, 7));
    expect(
      (await hole(
        '/api/v1/aufnahmen/film/ohneort',
        token: erikaToken,
      )).statusCode,
      404,
    );

    // Beginnt wie ein JPEG, lässt sich aber nicht lesen: Herausschneiden
    // geht nicht, und wandeln lässt es sich auch nicht – dann gar nichts,
    // nie die Datei selbst.
    final kaputt = [0xFF, 0xD8, 0xFF, 0xE1, 0x00, ...utf8.encode('GPS 54N')];
    await lege('kaputt', 'kaputt.jpg', 'IMAGE', kaputt);
    final k = await hole('/api/v1/aufnahmen/kaputt/ohneort', token: erikaToken);
    expect(k.statusCode, isNot(200));
    expect(await bytesAus(k), isNot(kaputt));
  });
}
