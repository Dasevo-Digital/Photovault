import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/bildwerkzeuge.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/zeilen_json.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// HDR-Fotos mit Gain Map (#669): Die Liste sagt, welche Fotos eine tragen,
/// und `hdr` gibt das Original unverändert heraus – für einen Browser oder
/// ein Handy mit HDR-Bildschirm. Vorschau und `voll` eines HEIC rechnet der
/// Wandler auf SDR.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Handler api;
  late String token;
  late Bibliothek b;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_hdr_');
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
      bildwerkzeuge: const KeineBildwerkzeuge(),
      ruhe: const Duration(hours: 1),
    );
    api = baueApi(konten: konten, bibliotheken: bibliotheken);
    final erika = await konten.legeAn('erika', 'ein langes passwort');
    token = konten.meldeAn(erika.id, 'Telefon', 'x').token;
    b = (await bibliotheken.fuer(erika.id)).bibliothek;
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<Response> abruf(String id, String art) async => api(
    Request(
      'GET',
      Uri.parse('http://server/api/v1/aufnahmen/$id/$art'),
      headers: {'authorization': 'Bearer $token'},
    ),
  );

  Future<Uint8List> inhalt(Response r) async =>
      Uint8List.fromList(await r.read().expand((x) => x).toList());

  Future<void> aufnahme(
    String id,
    String endung, {
    bool? gainMap = true,
    String? entwickelt,
    String? dateiformat,
  }) async {
    final relativ = 'originals/$id.$endung';
    final datei = b.pfade.absolute(relativ);
    await datei.parent.create(recursive: true);
    await datei.writeAsBytes(List.filled(100, id.codeUnitAt(0)));
    await b.db
        .into(b.db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.$endung',
            relativePath: relativ,
            checksum: 'c_$id',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2026, 10, 1),
            importedAt: DateTime(2026, 10, 1),
            hatGainMap: Value(gainMap),
            developedRelativePath: Value(entwickelt),
            dateiformat: Value(dateiformat),
          ),
        );
  }

  test('ein HEIC mit Gain Map kommt unverändert als image/heic', () async {
    await aufnahme('h', 'heic');
    final r = await abruf('h', 'hdr');
    expect(r.statusCode, 200);
    expect(r.headers['content-type'], 'image/heic');
    expect(await inhalt(r), List.filled(100, 'h'.codeUnitAt(0)));
  });

  test('ein JPEG und ein AVIF mit ihrem Medientyp', () async {
    await aufnahme('j', 'jpg');
    await aufnahme('a', 'avif');
    expect((await abruf('j', 'hdr')).headers['content-type'], 'image/jpeg');
    expect((await abruf('a', 'hdr')).headers['content-type'], 'image/avif');
  });

  test(
    'ein HEIC unter einem Videonamen nach dem Format seines Inhalts',
    () async {
      await aufnahme('m', 'mov', dateiformat: 'heic');
      expect((await abruf('m', 'hdr')).headers['content-type'], 'image/heic');
    },
  );

  test('ohne Gain Map, noch nicht nachgesehen oder entwickelt: 404', () async {
    await aufnahme('o', 'heic', gainMap: false);
    await aufnahme('n', 'heic', gainMap: null);
    await aufnahme('e', 'heic', entwickelt: 'developed/e.jpg');
    for (final id in ['o', 'n', 'e']) {
      expect((await abruf(id, 'hdr')).statusCode, 404, reason: id);
    }
  });

  test('die Zeile der Liste trägt hdr nur, wo es eins gibt', () async {
    await aufnahme('h', 'heic');
    await aufnahme('o', 'heic', gainMap: false);
    await aufnahme('e', 'heic', entwickelt: 'developed/e.jpg');
    Future<Map<String, Object?>> zeile(String id) async =>
        zeileAlsJson(Rasterzeile.aus((await b.db.assetById(id))!));
    expect((await zeile('h'))['hdr'], isTrue);
    expect((await zeile('o')).containsKey('hdr'), isFalse);
    expect((await zeile('e')).containsKey('hdr'), isFalse);
  });
}
