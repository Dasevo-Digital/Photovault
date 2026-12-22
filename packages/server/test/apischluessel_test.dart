import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/protokoll.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/ohne_ort.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// API-Schlüssel mit eingeschränkten Rechten (#542): nur gehasht
/// gespeichert, einmal gezeigt, jeder Weg geprüft – was ein Schlüssel
/// nicht ausdrücklich darf, ist verboten.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Handler api;
  late Konto erika;
  late String token;
  late Bibliothek b;
  late DateTime jetzt;
  late List<String> meldungen;
  final vorher = protokollZiel;

  setUp(() async {
    meldungen = [];
    protokollZiel = meldungen.add;
    jetzt = DateTime(2026, 12, 7, 10);
    ordner = await Directory.systemTemp.createTemp('pv_apischluessel_');
    sdb = Serverdatenbank.imSpeicher();
    konten = Kontodienst(
      sdb,
      Tresorschluessel(List.filled(32, 5)),
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
      uhr: () => jetzt,
    );
    bibliotheken = Bibliotheken(
      wurzel: Directory('${ordner.path}/bibliotheken'),
      eingang: Directory('${ordner.path}/eingang'),
      ruhe: const Duration(hours: 1),
    );
    api = baueApi(konten: konten, bibliotheken: bibliotheken);
    erika = await konten.legeAn('erika', 'ein langes passwort');
    token = konten.meldeAn(erika.id, 'Rechner', 'x').token;
    b = (await bibliotheken.fuer(erika.id)).bibliothek;
  });

  tearDown(() async {
    protokollZiel = vorher;
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<Response> frag(
    String pfad, {
    String? mit,
    String? anmeldung,
    String methode = 'GET',
    Object? json,
    Object? inhalt,
  }) async => api(
    Request(
      methode,
      Uri.parse('http://server$pfad'),
      headers: {
        'authorization': anmeldung ?? 'Bearer ${mit ?? token}',
        if (json != null) 'content-type': 'application/json',
      },
      body: json == null ? inhalt : jsonEncode(json),
    ),
  );

  Future<Map<String, Object?>> jsonAus(Response r) async =>
      (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();

  Future<Uint8List> bytesAus(Response r) async =>
      Uint8List.fromList(await r.read().expand((x) => x).toList());

  Uint8List jpeg({int gruen = 160, bool ort = true}) {
    final bild = img.Image(width: 48, height: 32);
    img.fill(bild, color: img.ColorRgb8(40, gruen, 90));
    if (ort) {
      final gps = bild.exif.gpsIfd;
      gps[1] = img.IfdValueAscii('N');
      gps[2] = img.IfdValueRational(54, 1)
        ..value.addAll(img.IfdValueRational(19, 1).value)
        ..value.addAll(img.IfdValueRational(1234, 100).value);
    }
    return Uint8List.fromList(img.encodeJpg(bild, quality: 90));
  }

  final originale = <String, Uint8List>{};

  /// Eine Aufnahme in Erikas Bibliothek, ohne den Import.
  Future<void> aufnahme(
    String id, {
    DateTime? am,
    String art = 'IMAGE',
    bool archiviert = false,
    bool gesperrt = false,
    String? beschreibung,
  }) async {
    final relativ = 'originals/$id.jpg';
    final bytes = originale[id] = jpeg(gruen: 20 + originale.length * 9);
    final datei = b.pfade.absolute(relativ);
    await datei.parent.create(recursive: true);
    await datei.writeAsBytes(bytes);
    await b.db
        .into(b.db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: relativ,
            checksum: 'c_$id',
            type: art,
            fileCreatedAt: am ?? DateTime(2026, 10, 1),
            importedAt: DateTime(2026, 10, 1),
            isArchived: Value(archiviert),
            isLocked: Value(gesperrt),
            description: Value(beschreibung),
          ),
        );
  }

  Future<void> befehl(String art, Map<String, Object?> werte) async {
    final r = await frag(
      '/api/v1/befehle',
      methode: 'POST',
      json: {'art': art, 'werte': werte},
    );
    expect(r.statusCode, lessThan(300), reason: await r.readAsString());
  }

  Future<void> album(String id, List<String> ids) async {
    await befehl('albumAnlegen', {
      'albumId': id,
      'name': 'Album $id',
      'angelegtAm': '2026-10-17T10:00:00Z',
    });
    if (ids.isNotEmpty) {
      await befehl('albumFuellen', {'albumId': id, 'ids': ids});
    }
  }

  /// Legt über die Schnittstelle einen Schlüssel an → sein Geheimnis.
  Future<String> schluessel(Map<String, Object?> angaben) async {
    final r = await frag(
      '/api/v1/konto/schluessel',
      methode: 'POST',
      json: {'name': 'Probe', ...angaben},
    );
    final text = await r.readAsString();
    expect(r.statusCode, 201, reason: text);
    return (jsonDecode(text) as Map)['geheimnis']! as String;
  }

  group('Verwalten', () {
    test('das Geheimnis nur einmal, gespeichert nur sein Hash', () async {
      final r = await frag(
        '/api/v1/konto/schluessel',
        methode: 'POST',
        json: {
          'name': ' Home Assistant ',
          'rahmen': true,
          'ablauf': '2027-12-07T00:00:00Z',
        },
      );
      expect(r.statusCode, 201);
      expect(r.headers['cache-control'], 'no-store');
      final d = await jsonAus(r);
      final geheimnis = d['geheimnis']! as String;
      expect(geheimnis, matches(RegExp(r'^pvk_[A-Za-z0-9_-]{43}$')));
      final s = d['schluessel']! as Map;
      expect(s['name'], 'Home Assistant');
      expect(s['rahmen'], isTrue);
      expect(s['lesen'], isFalse);
      expect(s['alben'], isNull);
      expect(s['ablauf'], '2027-12-07T00:00:00.000Z');

      final liste = await jsonAus(await frag('/api/v1/konto/schluessel'));
      expect(jsonEncode(liste), isNot(contains(geheimnis)));
      expect((liste['schluessel']! as List).single['id'], s['id']);
      // In der Datenbank steht er nirgends im Klartext.
      for (final z in sdb.db.select('SELECT * FROM apischluessel')) {
        expect(z.values.join('|'), isNot(contains(geheimnis.substring(4))));
      }
      expect(meldungen.join('\n'), isNot(contains(geheimnis)));
      expect(meldungen, contains(contains('„Home Assistant“')));
    });

    test('prüft Name, Rechte, Alben und Ablauf', () async {
      await album('urlaub', const []);
      for (final (angaben, status) in [
        (<String, Object?>{'name': '', 'lesen': true}, 400),
        ({'name': 'x' * 81, 'lesen': true}, 400),
        ({'name': 'ohne Recht'}, 400),
        ({'name': 'x', 'lesen': 'ja'}, 400),
        ({'name': 'x', 'kennzahlen': 'ja'}, 400),
        (
          {
            'name': 'x',
            'lesen': true,
            'alben': ['gibts-nicht'],
          },
          400,
        ),
        ({'name': 'x', 'lesen': true, 'alben': <String>[]}, 400),
        ({'name': 'x', 'hochladen': 'gibts-nicht'}, 400),
        ({'name': 'x', 'lesen': true, 'ablauf': '2026-12-01T00:00:00Z'}, 400),
        ({'name': 'x', 'lesen': true, 'ablauf': 'morgen'}, 400),
      ]) {
        expect(
          (await frag(
            '/api/v1/konto/schluessel',
            methode: 'POST',
            json: angaben,
          )).statusCode,
          status,
          reason: '$angaben',
        );
      }
      expect(sdb.db.select('SELECT * FROM apischluessel'), isEmpty);
      // Nur zum Hochladen gilt keine Auswahl von Alben.
      await schluessel({
        'hochladen': 'urlaub',
        'alben': ['urlaub'],
      });
      expect(konten.apischluessel.liste(erika.id).single.alben, isNull);
    });

    test('höchstens 50 je Konto', () async {
      for (var i = 0; i < Apischluesseldienst.hoechstens; i++) {
        konten.apischluessel.lege(erika.id, name: 's$i', lesen: true);
      }
      final r = await frag(
        '/api/v1/konto/schluessel',
        methode: 'POST',
        json: {'name': 'zu viel', 'lesen': true},
      );
      expect(r.statusCode, 409);
    });

    test('widerrufen gilt sofort, ablaufen auch', () async {
      await aufnahme('a');
      final s = await schluessel({'lesen': true});
      expect((await frag('/api/v1/schluessel/selbst', mit: s)).statusCode, 200);
      final id = konten.apischluessel.liste(erika.id).single.id;
      final weg = await frag('/api/v1/konto/schluessel/$id', methode: 'DELETE');
      expect(weg.statusCode, 200);
      final r = await frag('/api/v1/schluessel/selbst', mit: s);
      expect(r.statusCode, 401);
      expect(meldungen, contains(contains('widerrufen')));
      expect(
        (await frag(
          '/api/v1/konto/schluessel/$id',
          methode: 'DELETE',
        )).statusCode,
        404,
      );

      final bald = await schluessel({
        'lesen': true,
        'ablauf': jetzt.add(const Duration(days: 1)).toIso8601String(),
      });
      expect(
        (await frag('/api/v1/aufnahmen/a/original', mit: bald)).statusCode,
        200,
      );
      jetzt = jetzt.add(const Duration(days: 1, minutes: 1));
      final ab = await frag('/api/v1/aufnahmen/a/original', mit: bald);
      expect(ab.statusCode, 401);
      expect((await jsonAus(ab))['fehler'], contains('abgelaufen'));
      final liste = await jsonAus(await frag('/api/v1/konto/schluessel'));
      expect((liste['schluessel']! as List).single['abgelaufen'], isTrue);
    });

    test('merkt sich, wann und von wo er zuletzt kam', () async {
      final s = await schluessel({'lesen': true});
      expect(konten.apischluessel.liste(erika.id).single.zuletzt, isNull);
      await frag('/api/v1/schluessel/selbst', mit: s);
      expect(konten.apischluessel.liste(erika.id).single.zuletzt, jetzt);
    });

    test('mit dem Konto gehen seine Schlüssel', () async {
      final s = await schluessel({'lesen': true});
      final max = await konten.legeAn('max', 'noch ein passwort');
      konten.apischluessel.lege(max.id, name: 'm', lesen: true);
      konten.entferne(erika.id);
      expect((await frag('/api/v1/schluessel/selbst', mit: s)).statusCode, 401);
      expect(konten.apischluessel.liste(max.id), hasLength(1));
      expect(konten.apischluessel.widerrufeAlle(max.id), 1);
    });
  });

  group('Standard: verboten', () {
    test('kein Weg für Konten, Passwörter, Geräte, Schlüssel – auch mit allen '
        'Rechten', () async {
      await album('urlaub', const []);
      final s = await schluessel({
        'lesen': true,
        'rahmen': true,
        'kennzahlen': true,
        'hochladen': 'urlaub',
      });
      for (final (methode, pfad) in [
        ('GET', '/api/v1/konto'),
        ('POST', '/api/v1/konto/passwort'),
        ('POST', '/api/v1/konto/loeschen'),
        ('POST', '/api/v1/konto/wiederherstellungscodes'),
        ('GET', '/api/v1/geraete'),
        ('DELETE', '/api/v1/geraete/x'),
        ('GET', '/api/v1/konto/schluessel'),
        ('POST', '/api/v1/konto/schluessel'),
        ('DELETE', '/api/v1/konto/schluessel/x'),
        ('GET', '/api/v1/konto/passkeys'),
        ('GET', '/api/v1/konten'),
        ('POST', '/api/v1/konten'),
        ('GET', '/api/v1/freigaben'),
        ('POST', '/api/v1/befehle'),
        ('GET', '/api/v1/aufnahmen'),
        ('GET', '/api/v1/alben'),
        ('GET', '/api/v1/statistik'),
        ('GET', '/api/v1/laender'),
        ('GET', '/api/v1/reisen'),
        ('GET', '/api/v1/abgleich'),
        ('POST', '/api/v1/hochladen'),
        ('GET', '/api/v1/aufnahmen/a/angaben'),
        ('GET', '/api/v1/aufnahmen/a/beschreibungen'),
        ('POST', '/api/v1/web/abmelden'),
        ('GET', '/'),
        ('GET', '/api/v1/zustand'),
      ]) {
        final r = await frag(
          pfad,
          mit: s,
          methode: methode,
          json: methode == 'GET' || methode == 'DELETE' ? null : const {},
        );
        expect(r.statusCode, 403, reason: '$methode $pfad');
      }
      expect(meldungen, contains(contains('verweigert')));
      // Gezählt wird sparsam: ein Eintrag je Weg und zehn Minuten.
      final vorherAnzahl = meldungen.length;
      await frag('/api/v1/geraete', mit: s);
      expect(meldungen, hasLength(vorherAnzahl));
    });

    test('ohne das Recht nicht – jedes Recht für sich', () async {
      await aufnahme('a');
      await album('urlaub', const ['a']);
      final nurRahmen = await schluessel({'rahmen': true});
      final nurLesen = await schluessel({'lesen': true});
      final nurHoch = await schluessel({'hochladen': 'urlaub'});
      final nurZahlen = await schluessel({'kennzahlen': true});
      for (final (s, pfad, status) in [
        (nurRahmen, '/api/v1/schluessel/alben', 403),
        (nurRahmen, '/api/v1/schluessel/aufnahmen', 403),
        (nurRahmen, '/api/v1/aufnahmen/a/original', 403),
        (nurRahmen, '/api/v1/aufnahmen/a/jpeg', 403),
        (nurRahmen, '/api/v1/aufnahmen/a/ansicht', 200),
        (nurLesen, '/api/v1/rahmen/zufall', 403),
        (nurLesen, '/api/v1/rahmen/rueckblick', 403),
        (nurLesen, '/api/v1/aufnahmen/a/original', 200),
        (nurHoch, '/api/v1/schluessel/alben', 403),
        (nurHoch, '/api/v1/aufnahmen/a/miniatur', 403),
        (nurHoch, '/api/v1/rahmen/zufall', 403),
        (nurHoch, '/api/v1/schluessel/selbst', 200),
        (nurRahmen, '/api/v1/schluessel/kennzahlen', 403),
        (nurLesen, '/api/v1/schluessel/kennzahlen', 403),
        (nurHoch, '/api/v1/schluessel/kennzahlen', 403),
        (nurZahlen, '/api/v1/schluessel/kennzahlen', 200),
        (nurZahlen, '/api/v1/schluessel/alben', 403),
        (nurZahlen, '/api/v1/schluessel/aufnahmen', 403),
        (nurZahlen, '/api/v1/aufnahmen/a/miniatur', 403),
        (nurZahlen, '/api/v1/rahmen/zufall', 403),
      ]) {
        expect((await frag(pfad, mit: s)).statusCode, status, reason: pfad);
      }
      final r = await frag(
        '/api/v1/sofort?name=x.jpg',
        mit: nurLesen,
        methode: 'PUT',
        inhalt: jpeg(gruen: 3),
      );
      expect(r.statusCode, 403);
      expect(await b.db.assetById('x'), isNull);
    });

    test('ein unbekannter Schlüssel: 401, viele davon bremsen nur '
        'Schlüssel', () async {
      final s = await schluessel({'lesen': true});
      for (var i = 0; i < 30; i++) {
        final r = await frag(
          '/api/v1/schluessel/selbst',
          mit: 'pvk_${'x' * 42}$i',
        );
        expect(r.statusCode, 401);
      }
      expect((await frag('/api/v1/schluessel/selbst', mit: s)).statusCode, 429);
      // Die Geräte von derselben Adresse merken davon nichts.
      expect((await frag('/api/v1/konto')).statusCode, 200);
      expect(meldungen.where((m) => m.contains('Unbekannter')), hasLength(1));
      jetzt = jetzt.add(const Duration(minutes: 16));
      expect((await frag('/api/v1/schluessel/selbst', mit: s)).statusCode, 200);
    });
  });

  group('Lesen', () {
    test('die ganze Bibliothek – ohne Gesperrtes, Zeitleiste ohne '
        'Archiv', () async {
      await aufnahme('a', am: DateTime(2026, 3, 1));
      await aufnahme('b', am: DateTime(2026, 4, 1), archiviert: true);
      await aufnahme('c', am: DateTime(2026, 5, 1), gesperrt: true);
      await aufnahme('d', am: DateTime(2026, 6, 1));
      await album('urlaub', const ['a', 'b']);
      final s = await schluessel({'lesen': true});

      final alben = await jsonAus(
        await frag('/api/v1/schluessel/alben', mit: s),
      );
      expect(alben['alben'], [
        {'id': 'urlaub', 'name': 'Album urlaub', 'anzahl': 2},
      ]);
      Future<List<String>> ids(String abfrage) async => [
        for (final z
            in (await jsonAus(
                  await frag('/api/v1/schluessel/aufnahmen$abfrage', mit: s),
                ))['aufnahmen']!
                as List)
          (z as Map)['id'] as String,
      ].toList();
      expect(await ids(''), ['d', 'a']);
      expect(await ids('?album=urlaub'), ['b', 'a']);
      final seite = await jsonAus(
        await frag('/api/v1/schluessel/aufnahmen?anzahl=1', mit: s),
      );
      expect(seite['weiter'], '1');
      expect(await ids('?anzahl=1&nach=1'), ['a']);
      expect(
        (await frag(
          '/api/v1/schluessel/aufnahmen?album=gibts-nicht',
          mit: s,
        )).statusCode,
        404,
      );
      // Die Datei wie für ein Gerät: mit Ort.
      final roh = await frag('/api/v1/aufnahmen/a/original', mit: s);
      expect(roh.statusCode, 200);
      expect(await bytesAus(roh), originale['a']);
      expect(
        (await frag('/api/v1/aufnahmen/c/original', mit: s)).statusCode,
        404,
      );
    });

    test('nur ausgewählte Alben', () async {
      await aufnahme('a');
      await aufnahme('b');
      await aufnahme('c');
      await album('urlaub', const ['a']);
      await album('arbeit', const ['b']);
      final s = await schluessel({
        'lesen': true,
        'alben': ['urlaub'],
      });
      final alben = await jsonAus(
        await frag('/api/v1/schluessel/alben', mit: s),
      );
      expect(
        [for (final a in alben['alben']! as List) (a as Map)['id']],
        ['urlaub'],
      );
      final zeilen = await jsonAus(
        await frag('/api/v1/schluessel/aufnahmen', mit: s),
      );
      expect(
        [for (final z in zeilen['aufnahmen']! as List) (z as Map)['id']],
        ['a'],
      );
      expect(
        (await frag(
          '/api/v1/schluessel/aufnahmen?album=arbeit',
          mit: s,
        )).statusCode,
        403,
      );
      for (final (id, status) in [('a', 200), ('b', 404), ('c', 404)]) {
        expect(
          (await frag('/api/v1/aufnahmen/$id/original', mit: s)).statusCode,
          status,
          reason: id,
        );
      }
    });

    test('auch als Passwort einer Basic-Anmeldung (Home Assistant)', () async {
      await aufnahme('a');
      final s = await schluessel({'lesen': true});
      for (final paar in ['rahmen:$s', '$s:', s]) {
        final r = await frag(
          '/api/v1/aufnahmen/a/original',
          anmeldung: 'Basic ${base64.encode(utf8.encode(paar))}',
        );
        expect(r.statusCode, 200, reason: paar);
      }
      // Eine Basic-Anmeldung ohne Schlüssel geht ihren gewohnten Weg.
      final ohne = await frag(
        '/api/v1/aufnahmen/a/original',
        anmeldung: 'Basic ${base64.encode(utf8.encode('erika:passwort'))}',
      );
      expect(ohne.statusCode, 401);
    });
  });

  group('Bilderrahmen', () {
    test('ein Zufallsbild ohne Ort, nichts aufheben', () async {
      await aufnahme('a', beschreibung: 'Oma am Hafen');
      await aufnahme('v', art: 'VIDEO');
      await aufnahme('x', archiviert: true);
      await aufnahme('g', gesperrt: true);
      final s = await schluessel({'rahmen': true});
      for (var i = 0; i < 5; i++) {
        final r = await frag('/api/v1/rahmen/zufall', mit: s);
        expect(r.statusCode, 200);
        expect(r.headers['pv-aufnahme'], 'a');
        expect(r.headers['cache-control'], 'no-store');
        expect(r.headers['content-type'], 'image/jpeg');
        expect(await bytesAus(r), jpegOhneOrt(originale['a']!));
      }
      final j = await jsonAus(
        await frag('/api/v1/rahmen/zufall?format=json&art=voll', mit: s),
      );
      expect(j['id'], 'a');
      expect(j['beschreibung'], 'Oma am Hafen');
      expect(j['bild'], '/api/v1/aufnahmen/a/voll');
      expect(j.containsKey('ort'), isFalse);
      expect(
        (await frag('/api/v1/rahmen/zufall?art=original', mit: s)).statusCode,
        400,
      );
      expect(
        (await frag('/api/v1/rahmen/zufall?wechsel=0', mit: s)).statusCode,
        400,
      );
      // Was der Rahmen bekommt, auch einzeln ohne Ort.
      final einzeln = await frag('/api/v1/aufnahmen/a/ansicht', mit: s);
      expect(await bytesAus(einzeln), jpegOhneOrt(originale['a']!));
    });

    test('mit wechsel dasselbe Bild im selben Zeitfenster', () async {
      for (var i = 0; i < 12; i++) {
        await aufnahme('a$i');
      }
      final s = await schluessel({'rahmen': true});
      Future<String> id() async =>
          (await jsonAus(
                await frag(
                  '/api/v1/rahmen/zufall?wechsel=300&format=json',
                  mit: s,
                ),
              ))['id']!
              as String;
      jetzt = DateTime.utc(2026, 12, 7, 10);
      final erstes = await id();
      jetzt = jetzt.add(const Duration(seconds: 299));
      expect(await id(), erstes);
      final gesehen = <String>{};
      for (var i = 0; i < 20; i++) {
        jetzt = jetzt.add(const Duration(seconds: 300));
        gesehen.add(await id());
      }
      expect(gesehen.length, greaterThan(1));
    });

    test('nur aus den Alben des Schlüssels', () async {
      await aufnahme('a');
      await aufnahme('b');
      await album('urlaub', const ['a']);
      await album('leer', const []);
      final s = await schluessel({
        'rahmen': true,
        'alben': ['urlaub', 'leer'],
      });
      for (var i = 0; i < 5; i++) {
        final r = await frag('/api/v1/rahmen/zufall', mit: s);
        expect(r.headers['pv-aufnahme'], 'a');
      }
      expect(
        (await frag('/api/v1/rahmen/zufall?album=leer', mit: s)).statusCode,
        404,
      );
      expect(
        (await frag('/api/v1/aufnahmen/b/ansicht', mit: s)).statusCode,
        404,
      );
      final ganz = await schluessel({'rahmen': true});
      expect(
        (await frag(
          '/api/v1/rahmen/zufall?album=urlaub',
          mit: ganz,
        )).headers['pv-aufnahme'],
        'a',
      );
    });

    test('Rückblick: an diesem Tag, sonst ein Zufallsbild', () async {
      final s = await schluessel({'rahmen': true});
      jetzt = DateTime(2026, 12, 7, 10);
      await aufnahme('neu', am: DateTime(2026, 11, 2, 14, 12));
      Future<Map<String, Object?>> rueckblick() async =>
          jsonAus(await frag('/api/v1/rahmen/rueckblick?format=json', mit: s));
      final ohne = await rueckblick();
      expect(ohne['id'], 'neu');
      expect(ohne.containsKey('jahreHer'), isFalse);
      await aufnahme('damals', am: DateTime(2023, 12, 7, 15, 21));
      final mit = await rueckblick();
      expect(mit['id'], 'damals');
      expect(mit['jahreHer'], 3);
    });
  });

  group('Hochladen', () {
    test('kommt an und landet im Album des Schlüssels', () async {
      await album('eingang', const []);
      final s = await schluessel({'hochladen': 'eingang'});
      final r = await frag(
        '/api/v1/sofort?name=IMG_1.jpg',
        mit: s,
        methode: 'PUT',
        inhalt: jpeg(gruen: 7),
      );
      expect(r.statusCode, 201);
      final d = await jsonAus(r);
      expect(d['ausgang'], 'imported');
      expect(d['album'], 'eingang');
      final drin = await b.db.albumAufnahmen('eingang');
      expect(drin.single.id, d['aufnahme']);

      // Ist das Album weg, nimmt der Schlüssel nichts mehr an.
      await (b.db.delete(
        b.db.albums,
      )..where((t) => t.id.equals('eingang'))).go();
      final spaeter = await frag(
        '/api/v1/sofort?name=IMG_2.jpg',
        mit: s,
        methode: 'PUT',
        inhalt: jpeg(gruen: 8),
      );
      expect(spaeter.statusCode, 409);
    });
  });

  group('Browser', () {
    late String app;
    late String html;
    late String texte;
    setUpAll(() {
      app = File('web/app.js').readAsStringSync();
      html = File('web/index.html').readAsStringSync();
      texte = File('web/texte.js').readAsStringSync();
    });

    String abschnitt(String text, String von, String bis) {
      final beginn = text.indexOf(von);
      expect(beginn, isNonNegative, reason: von);
      final ende = text.indexOf(bis, beginn);
      expect(ende, greaterThan(beginn), reason: bis);
      return text.substring(beginn, ende);
    }

    test('in den Einstellungen des Kontos: anlegen, einmal zeigen, '
        'widerrufen', () {
      final js = abschnitt(
        app,
        '// --- API-Schlüssel (#542)',
        '// --- Passkeys des Kontos',
      );
      expect(
        app,
        contains("zeigeSchluessel().catch((x) => { \$('schluessel-meldung')"),
      );
      expect(js, contains("api('/api/v1/konto/schluessel', {"));
      for (final feld in [
        'lesen: f.lesen.checked',
        'rahmen: f.rahmen.checked',
        'kennzahlen: f.kennzahlen.checked',
        'hochladen: f.hochladen.checked ? f.hochladenAlbum.value : null',
        "alben: f.bereich.value === 'alben'",
        'ablauf: tage ?',
      ]) {
        expect(js, contains(feld), reason: feld);
      }
      expect(
        js,
        contains("\$('schluessel-geheimnis').textContent = d.geheimnis;"),
      );
      // Nach dem Schliessen steht er nirgends mehr.
      expect(
        js,
        contains(
          "\$('schluessel-dialog').addEventListener('close', () => { "
          "\$('schluessel-geheimnis').textContent = ''; });",
        ),
      );
      expect(js, contains("{ methode: 'DELETE' }"));
      expect(js, contains('kopiereText('));
      for (final id in [
        'schluessel-liste',
        'schluessel-anlegen',
        'schluessel-dialog',
        'form-schluessel',
        'schluessel-alben',
        'schluessel-geheimnis',
      ]) {
        expect(html, contains('id="$id"'), reason: id);
      }
    });

    test('alle Texte auch auf Englisch', () {
      final teile =
          abschnitt(
            html,
            '<h3>API-Schlüssel</h3>',
            '<h3>Passwort ändern</h3>',
          ) +
          abschnitt(html, '<dialog id="schluessel-dialog">', '</dialog>');
      final deutsch = <String>{
        for (final m in RegExp(r'>([^<]+)<').allMatches(teile))
          if (m[1]!.trim().isNotEmpty) m[1]!.trim(),
        for (final m in RegExp(
          r'(?:placeholder|aria-label|title)="([^"]+)"',
        ).allMatches(teile))
          m[1]!,
        for (final m in RegExp(r"(?<![\w$.])t\('([^']+)'").allMatches(
          abschnitt(app, '// --- API-Schlüssel (#542)', '// --- Passkeys'),
        ))
          m[1]!,
      };
      expect(deutsch, contains('Schlüssel anlegen …'));
      for (final d in deutsch) {
        expect(texte, contains("  '$d': '"), reason: d);
      }
    });
  });

  test('Kennzahlen: nur Zahlen, ohne Gesperrtes und Papierkorb', () async {
    Future<void> ort(String id, String land, String? stadt, int groesse) =>
        (b.db.update(b.db.assets)..where((t) => t.id.equals(id))).write(
          AssetsCompanion(
            locationCountry: Value(land),
            locationCity: Value(stadt),
            fileSizeBytes: Value(groesse),
          ),
        );
    await aufnahme('a');
    await aufnahme('b');
    await aufnahme('c', art: 'VIDEO');
    await aufnahme('d', gesperrt: true);
    await aufnahme('e');
    await ort('a', 'Norwegen', 'Bergen', 100);
    await ort('b', 'Norwegen', 'Oslo', 20);
    await ort('c', 'Italien', null, 3);
    await ort('d', 'Japan', 'Tokio', 5000);
    await ort('e', 'Peru', 'Lima', 7000);
    await (b.db.update(b.db.assets)..where((t) => t.id.equals('e'))).write(
      const AssetsCompanion(isTrashed: Value(true)),
    );
    await b.db
        .into(b.db.reisen)
        .insert(
          ReisenCompanion.insert(
            id: 'fjord',
            name: 'Fjordreise',
            von: DateTime(2026, 9, 28),
            bis: DateTime(2026, 10, 2),
            angelegtAm: DateTime(2026, 10, 3),
          ),
        );
    final s = await schluessel({'kennzahlen': true});
    final r = await frag('/api/v1/schluessel/kennzahlen', mit: s);
    expect(r.statusCode, 200);
    expect(await jsonAus(r), {
      'fotos': 2,
      'videos': 1,
      'reisen': 1,
      'laender': 2,
      'staedte': 2,
      'bytes': 123,
    });
  });

  test('server.sqlite: Stufe 16 legt die Tabelle an', () async {
    final datei = File('${ordner.path}/server.sqlite');
    final alt = Serverdatenbank.oeffne(datei);
    alt.db.execute('DROP TABLE apischluessel');
    alt.db.execute('PRAGMA user_version = 15');
    alt.schliesse();
    final neu = Serverdatenbank.oeffne(datei);
    expect(
      neu.db.select('PRAGMA user_version').single.columnAt(0),
      Serverdatenbank.schema,
    );
    expect(Serverdatenbank.schema, greaterThanOrEqualTo(16));
    expect(
      neu.db.select('PRAGMA table_info(apischluessel)').map((z) => z['name']),
      containsAll(['konto', 'pruefwert', 'rechte', 'alben', 'ablauf']),
    );
    neu.schliesse();
  });
}
