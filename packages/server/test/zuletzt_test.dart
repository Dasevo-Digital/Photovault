import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// #764 am Server: „Zuletzt bearbeitet“ für den Browser und „Zuletzt
/// geteilt“ aus eigenen Links und Albumteilungen für alle.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late AppDatabase db;
  late Handler api;
  late String token;
  late String erika;
  late String max;

  Future<List<Map<String, Object?>>> liste(String pfad) async {
    final r = await api(
      Request(
        'GET',
        Uri.parse('http://server/api/v1/$pfad'),
        headers: {'authorization': 'Bearer $token'},
      ),
    );
    final text = await r.readAsString();
    expect(r.statusCode, 200, reason: text);
    return [
      for (final a in (jsonDecode(text) as Map)['aufnahmen'] as List)
        (a as Map).cast<String, Object?>(),
    ];
  }

  List<Object?> ids(List<Map<String, Object?>> l) => [
    for (final a in l) a['id'],
  ];

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_zuletzt_');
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
    erika = (await konten.legeAn('erika', 'ein langes passwort')).id;
    max = (await konten.legeAn('max', 'ein langes passwort')).id;
    db = (await bibliotheken.fuer(erika)).bibliothek.db;
    api = baueApi(konten: konten, bibliotheken: bibliotheken);
    token = konten.meldeAn(erika, 'Browser', 'x').token;
    for (final id in ['a', 'b', 'c', 'd', 'gesperrt', 'weg']) {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: 'p-$id',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2026, 6, 1, 12),
              importedAt: DateTime(2026, 6, 1),
              isLocked: Value(id == 'gesperrt'),
              isTrashed: Value(id == 'weg'),
            ),
          );
    }
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  test('bearbeitet: neueste zuerst, mit Zeitpunkt, ohne Gesperrtes', () async {
    final t = DateTime.utc(2026, 12, 30, 9);
    for (final (id, stunden) in [('a', 1), ('c', 3), ('gesperrt', 5)]) {
      await db
          .into(db.developSettings)
          .insert(
            DevelopSettingsCompanion.insert(
              assetId: id,
              updatedAt: t.add(Duration(hours: stunden)),
            ),
          );
    }
    final l = await liste('zuletzt/bearbeitet');
    expect(ids(l), ['c', 'a']);
    expect(l.first['wann'], '2026-12-30T12:00:00.000Z');
    expect(l.first['name'], 'c.jpg');
    expect(await liste('zuletzt/bearbeitet?anzahl=1'), hasLength(1));
  });

  test('geteilt: Links und Albumteilungen, zuletzt geteiltes zuerst', () async {
    await db
        .into(db.albums)
        .insert(
          AlbumsCompanion.insert(
            id: 'urlaub',
            name: 'Urlaub',
            createdAt: DateTime(2026, 7, 1),
          ),
        );
    for (final id in ['c', 'd', 'weg']) {
      await db
          .into(db.albumAssets)
          .insert(AlbumAssetsCompanion.insert(albumId: 'urlaub', assetId: id));
    }
    final link = await konten.freigaben.lege(
      konto: erika,
      titel: 'Zwei Fotos',
      aufnahmen: ['a', 'b', 'gesperrt'],
    );
    konten.albumteilungen.teile(
      besitzer: erika,
      album: 'urlaub',
      empfaenger: max,
      beitragen: false,
    );
    // Der Link älter als die Teilung, und ein späterer auf „a“ allein.
    sdb.db.execute('UPDATE freigaben SET angelegt = ? WHERE id = ?', [
      DateTime.utc(2026, 12, 1).millisecondsSinceEpoch,
      link.id,
    ]);
    sdb.db.execute('UPDATE albumteilungen SET angelegt = ?', [
      DateTime.utc(2026, 12, 10).millisecondsSinceEpoch,
    ]);
    final spaeter = await konten.freigaben.lege(
      konto: erika,
      titel: 'Nur eins',
      aufnahmen: ['a'],
    );
    sdb.db.execute('UPDATE freigaben SET angelegt = ? WHERE id = ?', [
      DateTime.utc(2026, 12, 20).millisecondsSinceEpoch,
      spaeter.id,
    ]);

    final l = await liste('zuletzt/geteilt');
    expect(ids(l).first, 'a');
    expect(l.first['wann'], '2026-12-20T00:00:00.000Z');
    expect(ids(l).sublist(1, 3).toSet(), {'c', 'd'});
    expect(ids(l).last, 'b');
    expect(ids(l), isNot(contains('gesperrt')));
    expect(ids(l), isNot(contains('weg')));

    // Ein anderes Konto sieht davon nichts.
    token = konten.meldeAn(max, 'Browser', 'y').token;
    expect(await liste('zuletzt/geteilt'), isEmpty);
  });
}
