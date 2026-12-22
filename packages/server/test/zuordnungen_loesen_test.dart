import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Mehrere Zuordnungen in einem Befehl lösen (#652). Der Rechner schickt
/// den Sammelbefehl nur, wenn der Server ihn im Zustand meldet – ein
/// älterer lehnte die unbekannte Art ab.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Konto erika;
  late Handler api;
  late String token;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_zuordnungen_');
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
    token = konten.meldeAn(erika.id, 'Rechner', 'x').token;
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<Map<String, Object?>> frag(
    String methode,
    String pfad, [
    Object? inhalt,
  ]) async {
    final r = await api(
      Request(
        methode,
        Uri.parse('http://server$pfad'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: inhalt == null ? null : jsonEncode(inhalt),
      ),
    );
    expect(r.statusCode, 200, reason: pfad);
    return (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();
  }

  test('der Server sagt, dass er es kann', () async {
    final z = await frag('GET', '/api/v1/zustand');
    expect((z['funktionen']! as Map)['zuordnungenLoesen'], 1);
  });

  test('der Sammelbefehl im Stapel löst alle genannten Gesichter', () async {
    final db = (await bibliotheken.fuer(erika.id)).bibliothek.db;
    await db.insertAsset(
      AssetsCompanion.insert(
        id: 'a1',
        originalFileName: 'a1.jpg',
        relativePath: 'originals/a1.jpg',
        checksum: 'c1',
        type: 'IMAGE',
        fileCreatedAt: DateTime(2025),
        importedAt: DateTime(2026),
      ),
    );
    await db.createPerson(PeopleCompanion.insert(id: 'p1', name: 'Anna'));
    for (final id in ['g1', 'g2', 'g3']) {
      await db.insertFace(
        FacesCompanion.insert(
          id: id,
          assetId: 'a1',
          personId: const Value('p1'),
          boxX: 0.1,
          boxY: 0.1,
          boxW: 0.1,
          boxH: 0.1,
          embedding: Value(Uint8List(2048)),
        ),
      );
    }

    final antwort = await frag('POST', '/api/v1/befehle', {
      'befehle': [
        {
          'kennung': 'k1',
          ...const ZuordnungenLoesen(['g1', 'g2']).alsJson(),
        },
      ],
    });
    final ergebnis = (antwort['ergebnisse']! as List).single as Map;
    expect(ergebnis['ok'], isTrue, reason: '$ergebnis');
    expect({for (final f in await db.facesForPerson('p1')) f.id}, {'g3'});
  });
}
