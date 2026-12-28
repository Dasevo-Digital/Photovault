import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// #723 am Server: die Aufräumlisten für Browser und Telefon. Entschieden
/// wird über die Befehle, darum sieht jedes Gerät denselben Stand.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late AppDatabase db;
  late Handler api;
  late String token;

  Future<Response> frag(String m, String pfad, [Object? j]) async => api(
    Request(
      m,
      Uri.parse('http://server/api/v1/$pfad'),
      headers: {
        'authorization': 'Bearer $token',
        'content-type': 'application/json',
      },
      body: j == null ? null : jsonEncode(j),
    ),
  );

  Future<Map<String, Object?>> liesJson(
    String m,
    String pfad, [
    Object? j,
  ]) async {
    final r = await frag(m, pfad, j);
    final text = await r.readAsString();
    expect(r.statusCode, lessThan(300), reason: text);
    return text.isEmpty ? {} : (jsonDecode(text) as Map).cast();
  }

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_aufraeumen_');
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
    final erika = await konten.legeAn('erika', 'ein langes passwort');
    db = (await bibliotheken.fuer(erika.id)).bibliothek.db;
    api = baueApi(konten: konten, bibliotheken: bibliotheken);
    token = konten.meldeAn(erika.id, 'Rechner', 'x').token;
    for (final (id, name, make, typ, bytes) in [
      ('kamera', 'IMG_0001.HEIC', 'Apple', 'IMAGE', 4000),
      ('bild1', 'Screenshot_1.png', null, 'IMAGE', 2000),
      ('bild2', 'Screenshot_2.png', null, 'IMAGE', 3000),
      ('film', 'IMG_0002.MOV', 'Apple', 'VIDEO', 90000),
    ]) {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: name,
              relativePath: 'originals/$name',
              checksum: 'p-$id',
              type: typ,
              fileCreatedAt: DateTime(2026, 6, 1, 12),
              importedAt: DateTime(2026, 6, 1),
              cameraMake: Value(make),
              fileSizeBytes: Value(bytes),
            ),
          );
    }
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  test('Übersicht, Liste und Behalten über die Befehle', () async {
    final u = await liesJson('GET', 'aufraeumen');
    final listen = (u['listen']! as Map).cast<String, Object?>();
    expect(listen['bildschirmfotos'], {'anzahl': 2, 'bytes': 5000});
    expect(listen['grosseVideos'], {'anzahl': 1, 'bytes': 90000});
    expect(u['monate'], [
      {'jahr': 2026, 'monat': 6, 'anzahl': 4},
    ]);

    final l = await liesJson('GET', 'aufraeumen/bildschirmfotos');
    final aufnahmen = (l['aufnahmen']! as List).cast<Map>();
    expect(aufnahmen.map((a) => a['id']).toSet(), {'bild1', 'bild2'});
    expect(aufnahmen.first['bytes'], isA<int>());
    expect(aufnahmen.first['miniatur'], isFalse);

    // So schickt es der Browser.
    await liesJson('POST', 'befehle', {
      'art': 'aufraeumenBehalten',
      'werte': {
        'ids': ['bild1'],
        'liste': 'bildschirmfotos',
      },
    });
    await liesJson('POST', 'befehle', {
      'art': 'inDenPapierkorb',
      'werte': {
        'ids': ['bild2'],
      },
    });
    final danach = await liesJson('GET', 'aufraeumen/bildschirmfotos');
    expect(danach['aufnahmen'], isEmpty);

    // Rückgängig
    await liesJson('POST', 'befehle', {
      'art': 'aufraeumenBehalten',
      'werte': {
        'ids': ['bild1'],
        'liste': 'bildschirmfotos',
        'an': false,
      },
    });
    final zurueck = await liesJson('GET', 'aufraeumen/bildschirmfotos');
    expect((zurueck['aufnahmen']! as List).map((a) => (a as Map)['id']), [
      'bild1',
    ]);
  });

  test('Monat für Monat und eine unbekannte Liste', () async {
    final m = await liesJson('GET', 'aufraeumen/monat?jahr=2026&monat=6');
    expect((m['aufnahmen']! as List).length, 4);
    final leer = await liesJson('GET', 'aufraeumen/monat');
    expect(leer['aufnahmen'], isEmpty);
    expect((await frag('GET', 'aufraeumen/gibtsnicht')).statusCode, 404);
  });

  test('die Seite im Browser: Eintrag, Bereich, Skript und Texte', () {
    final app = File('web/app.js').readAsStringSync();
    final seite = File('web/index.html').readAsStringSync();
    final skript = File('web/aufraeumen.js').readAsStringSync();
    final texte = File('web/texte.js').readAsStringSync();
    expect(app, contains("bereich: 'aufraeumen', weg: '#/aufraeumen'"));
    expect(app, contains("await ladeSkript('aufraeumen.js')"));
    expect(seite, contains('<section id="bereich-aufraeumen" hidden>'));
    expect(seite, contains('<symbol id="i-aufraeumen"'));
    // Der Papierkorb erst nach der Rückfrage.
    final papierkorb = skript.indexOf("befehl('inDenPapierkorb'");
    expect(papierkorb, greaterThan(0));
    expect(skript.lastIndexOf('confirm(', papierkorb), greaterThan(0));
    for (final m in RegExp(r"t\('((?:[^'\\]|\\.)*)'").allMatches(skript)) {
      expect(texte, contains("  '${m[1]}': '"), reason: m[1]);
    }
  });
}
