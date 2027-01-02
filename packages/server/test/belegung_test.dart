import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/belegung.dart';
import 'package:photo_vault_server/src/ordnermass.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Belegung je Konto und eine Grenze (#698): Das Konto „eins“ bekommt
/// eine knappe Grenze, „zwei“ keine.
void main() {
  group('Belegung.messe', () {
    late Directory ordner;
    setUp(() async {
      ordner = await Directory.systemTemp.createTemp('pv_belegung_');
    });
    tearDown(() => ordner.delete(recursive: true));

    Future<void> lege(String relativ, int bytes) async {
      final f = File(p.joinAll([ordner.path, ...relativ.split('/')]));
      await f.parent.create(recursive: true);
      await f.writeAsBytes(List.filled(bytes, 1));
    }

    test('trennt Originale, Papierkorb, Fassungen und den Rest; die Summe '
        'ist der Ordner', () async {
      await lege('library/originals/2026/01/a.jpg', 100);
      await lege('library/originals/2026/01/b.jpg', 50);
      await lege('library/trash/alt.jpg', 3);
      await lege('library/thumbnails/a.jpg', 10);
      await lege('library/previews/a.jpg', 11);
      await lege('vollbild/a.jpg', 20);
      await lege('abspielbar/v.mp4', 30);
      await lege('library.sqlite', 5);
      await lege('fotokammer/x.jpg', 7);

      final b = await Belegung.messe(
        ordner,
        imPapierkorb: {'originals/2026/01/b.jpg'},
        jetzt: DateTime.utc(2026, 12, 1),
      );
      expect(b.originale, 100);
      expect(b.papierkorb, 53);
      expect(b.fassungen, 71);
      expect(b.sonstiges, 12);
      expect(b.gesamt, (await vermesse(ordner)).bytes);
      expect(b.dateien, 9);
    });

    test('JPEGs zum Herunterladen und Entwicklungen aus dem Original sind '
        'Fassungen (#594, #793)', () async {
      await lege('jpeg/a-k0-q90-0123456789ab.jpg', 40);
      await lege('entwicklung/a-q90-0123456789abcdef.jpg', 60);
      await lege('library.sqlite', 5);

      final b = await Belegung.messe(ordner, jetzt: DateTime.utc(2027, 1, 2));
      expect(b.fassungen, 100);
      expect(b.sonstiges, 5);
    });

    test('die Kopien vor dem Umstufen zählen nicht zum Konto (#789)', () async {
      await lege('library.sqlite', 5);
      await lege('library.vor-109.sqlite', 400);
      await lege('library.vor-108.sqlite', 300);
      await lege('library.vor-wiederherstellung.sqlite', 200);
      // Nur die Kopien neben der Datenbank; ähnliche Namen zählen weiter.
      await lege('library.vor-109.sqlite.teil', 1);
      await lege('fotokammer/library.vor-109.sqlite', 2);

      final b = await Belegung.messe(ordner, jetzt: DateTime.utc(2027, 1, 2));
      expect(b.sonstiges, 5 + 1 + 2);
      expect(b.gesamt, 8);
    });

    test('ein fehlender Ordner belegt nichts', () async {
      final b = await Belegung.messe(Directory('${ordner.path}/fehlt'));
      expect(b.gesamt, 0);
    });

    test('Kontostand: knapp ab 90 %, voll ab der Grenze', () {
      final b = Belegung(originale: 90, gemessen: DateTime.utc(2026));
      expect(Kontostand(b).stufe, 'ausreichend');
      expect(Kontostand(b, grenze: 1000).stufe, 'ausreichend');
      expect(Kontostand(b, grenze: 100).stufe, 'knapp');
      expect(Kontostand(b, seither: 10, grenze: 100).stufe, 'voll');
      expect(Kontostand(b, grenze: 100).alsJson()['anteil'], 0.9);
      expect(Kontostand(b).alsJson().containsKey('grenze'), isFalse);
    });
  });

  group('über die Schnittstelle', () {
    late Directory ordner;
    late Serverdatenbank sdb;
    late Kontodienst konten;
    late Bibliotheken bibliotheken;
    late Handler api;
    late Konto eins, zwei;
    late String verwalterToken, einsToken, zweiToken;

    setUp(() async {
      ordner = await Directory.systemTemp.createTemp('pv_kontingent_');
      sdb = Serverdatenbank.imSpeicher();
      konten = Kontodienst(
        sdb,
        Tresorschluessel(List.filled(32, 6)),
        passwort: const Passwort(speicher: 64, durchgaenge: 1),
        totpPflicht: false,
      );
      bibliotheken = Bibliotheken(
        wurzel: Directory('${ordner.path}/bibliotheken'),
        eingang: Directory('${ordner.path}/eingang'),
        ruhe: const Duration(hours: 1),
      );
      api = baueApi(konten: konten, bibliotheken: bibliotheken);
      final chef = await konten.legeAn(
        'verwaltung',
        'ein langes passwort',
        verwalter: true,
      );
      eins = await konten.legeAn('eins', 'noch ein passwort');
      zwei = await konten.legeAn('zwei', 'ein drittes passwort');
      verwalterToken = konten.meldeAn(chef.id, 'Rechner', 'x').token;
      einsToken = konten.meldeAn(eins.id, 'Telefon', 'x').token;
      zweiToken = konten.meldeAn(zwei.id, 'Telefon', 'x').token;
    });

    tearDown(() async {
      await bibliotheken.schliesseAlle();
      sdb.schliesse();
      await ordner.delete(recursive: true);
    });

    Future<Response> frag(
      String methode,
      String pfad, {
      required String token,
      Map<String, String> kopf = const {},
      Object? inhalt,
    }) async => api(
      Request(
        methode,
        Uri.parse('http://server$pfad'),
        headers: {'authorization': 'Bearer $token', ...kopf},
        body: inhalt is Map ? jsonEncode(inhalt) : inhalt,
      ),
    );

    Future<Map<String, Object?>> jsonAus(Response r) async =>
        (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();

    /// Rauschen packt JPEG kaum – so wird das Foto gross genug, dass sein
    /// Fehlen auffällt.
    Uint8List jpeg(int kante, int saat) {
      final zufall = Random(saat);
      final bild = img.Image(width: kante, height: kante);
      for (final px in bild) {
        px
          ..r = zufall.nextInt(256)
          ..g = zufall.nextInt(256)
          ..b = zufall.nextInt(256);
      }
      return Uint8List.fromList(img.encodeJpg(bild, quality: 95));
    }

    final tus = {'tus-resumable': '1.0.0'};

    /// Legt einen Upload an und schickt ihn; gibt die Antwort des Anlegens
    /// zurück, wenn es nicht klappt, sonst die Kennung der Aufnahme.
    Future<(Response?, String?)> ladeHoch(
      String token,
      Uint8List bytes,
      String name,
    ) async {
      final angelegt = await frag(
        'POST',
        '/api/v1/hochladen',
        token: token,
        kopf: {
          ...tus,
          'upload-length': '${bytes.length}',
          'upload-metadata': 'filename ${base64.encode(utf8.encode(name))}',
        },
      );
      if (angelegt.statusCode != 201) return (angelegt, null);
      final fertig = await frag(
        'PATCH',
        angelegt.headers['location']!,
        token: token,
        kopf: {
          ...tus,
          'content-type': 'application/offset+octet-stream',
          'upload-offset': '0',
        },
        inhalt: bytes,
      );
      expect(fertig.headers['pv-ausgang'], 'imported', reason: name);
      return (null, fertig.headers['pv-aufnahme']);
    }

    Future<Map<String, Object?>> belegung(String token) async =>
        jsonAus(await frag('GET', '/api/v1/konto/belegung', token: token));

    test('über der Grenze ein eigener Fehler, das andere Konto lädt weiter; '
        'den Papierkorb leeren gibt Platz frei', () async {
      final gross = await ladeHoch(einsToken, jpeg(700, 1), 'gross.jpg');
      final grossId = gross.$2!;
      final vorher = await belegung(einsToken);
      expect(vorher['gesamt'], greaterThan(0));
      expect(vorher['originale'], greaterThan(0));
      expect(vorher.containsKey('grenze'), isFalse);
      // Die Summe ist der Kontoordner.
      expect(
        vorher['gesamt'],
        (await vermesse(bibliotheken.kontoordner(eins.id))).bytes,
      );

      // Knapp über dem, was schon liegt.
      final grenze = (vorher['belegt']! as int) + 10;
      final gesetzt = await frag(
        'POST',
        '/api/v1/konten/${eins.id}/kontingent',
        token: verwalterToken,
        inhalt: {'bytes': grenze},
      );
      expect(gesetzt.statusCode, 200);
      final konto = await jsonAus(gesetzt);
      expect(konto['kontingent'], grenze);
      expect((konto['belegung']! as Map)['stufe'], 'knapp');
      expect(konten.konto(eins.id)!.kontingent, grenze);

      final klein = jpeg(48, 2);
      final abgelehnt = await ladeHoch(einsToken, klein, 'klein.jpg');
      expect(abgelehnt.$1?.statusCode, 507);
      expect((await jsonAus(abgelehnt.$1!))['code'], kontingentVollCode);
      // Auch in einem Stück, wie iOS im Hintergrund schickt.
      final sofort = await frag(
        'PUT',
        '/api/v1/sofort?name=klein.jpg',
        token: einsToken,
        kopf: {'content-length': '${klein.length}'},
        inhalt: klein,
      );
      expect(sofort.statusCode, 507);
      expect((await jsonAus(sofort))['code'], kontingentVollCode);

      // Das andere Konto hat keine Grenze.
      expect((await ladeHoch(zweiToken, klein, 'klein.jpg')).$2, isNotNull);

      // Die Handy-Sicherung erfährt es vorher.
      final speicher = await jsonAus(
        await frag('GET', '/api/v1/speicher', token: einsToken),
      );
      expect((speicher['konto']! as Map)['stufe'], 'knapp');
      expect((speicher['konto']! as Map)['grenze'], grenze);
      expect(
        (await jsonAus(
          await frag('GET', '/api/v1/speicher', token: zweiToken),
        )).containsKey('konto'),
        isFalse,
      );

      // In den Papierkorb: zählt weiter mit, nur an anderer Stelle.
      await frag(
        'POST',
        '/api/v1/befehle',
        token: einsToken,
        kopf: {'content-type': 'application/json'},
        inhalt: jsonEncode({
          'art': 'inDenPapierkorb',
          'werte': {
            'ids': [grossId],
          },
        }),
      );
      bibliotheken.belegungen!.vergiss(eins.id);
      final imKorb = await belegung(einsToken);
      expect(imKorb['papierkorb'], greaterThan(0));
      expect(imKorb['originale'], 0);
      expect(
        (await ladeHoch(einsToken, klein, 'klein.jpg')).$1?.statusCode,
        507,
      );

      final geleert = await frag(
        'POST',
        '/api/v1/papierkorb/leeren',
        token: einsToken,
        inhalt: {'alle': true},
      );
      expect(geleert.statusCode, 200);
      expect((await ladeHoch(einsToken, klein, 'klein.jpg')).$2, isNotNull);
      final danach = await belegung(einsToken);
      expect(danach['papierkorb'], 0);
      expect(danach['stufe'], 'ausreichend');
    });

    test('ein angekündigter Upload zählt auch nach einer neuen Messung '
        '(#698)', () async {
      // Die leere Bibliothek belegt schon etwas (Datenbank).
      await bibliotheken.fuer(eins.id);
      final leer = (await belegung(einsToken))['belegt']! as int;
      final gesetzt = await frag(
        'POST',
        '/api/v1/konten/${eins.id}/kontingent',
        token: verwalterToken,
        inhalt: {'bytes': leer + 1000000},
      );
      expect(gesetzt.statusCode, 200);
      Future<Response> kuendigeAn(String name) => frag(
        'POST',
        '/api/v1/hochladen',
        token: einsToken,
        kopf: {
          ...tus,
          'upload-length': '600000',
          'upload-metadata': 'filename ${base64.encode(utf8.encode(name))}',
        },
      );
      // Angekündigt, aber noch kein Byte geschickt – so liegt ein langes
      // Video, während es hochlädt.
      expect((await kuendigeAn('video.jpg')).statusCode, 201);
      // Eine neue Messung sieht die Bibliothek, nicht den Eingang.
      bibliotheken.belegungen!.vergiss(eins.id);
      final belegt = (await belegung(einsToken))['belegt']! as int;
      expect(belegt, greaterThanOrEqualTo(leer + 600000));
      final zweiter = await kuendigeAn('noch.jpg');
      expect(zweiter.statusCode, 507);
      expect((await jsonAus(zweiter))['code'], kontingentVollCode);
    });

    test('gleichzeitige Uploads sehen einander; ein abgebrochener gibt '
        'seinen Platz frei (#754)', () async {
      await bibliotheken.fuer(eins.id);
      final leer = (await belegung(einsToken))['belegt']! as int;
      final foto = jpeg(160, 4);
      // Platz für ein Foto, nicht für zwei.
      final gesetzt = await frag(
        'POST',
        '/api/v1/konten/${eins.id}/kontingent',
        token: verwalterToken,
        inhalt: {'bytes': leer + foto.length + foto.length ~/ 2},
      );
      expect(gesetzt.statusCode, 200);
      final b = bibliotheken.belegungen!;
      Future<Response> sofort(
        String name,
        Stream<List<int>> inhalt, [
        int? laenge,
      ]) => frag(
        'PUT',
        '/api/v1/sofort?name=$name',
        token: einsToken,
        kopf: {
          'content-type': 'application/octet-stream',
          'content-length': '${laenge ?? foto.length}',
        },
        inhalt: inhalt,
      );

      // Abgebrochen: Die Reservierung ist danach wieder frei.
      final kurz = await sofort('kurz.jpg', Stream.value(foto.sublist(0, 10)));
      expect(kurz.statusCode, 400);
      expect(b.reserviert(eins.id), 0);

      // Der erste schickt noch …
      final erster = StreamController<List<int>>();
      final laeuft = sofort('a.jpg', erster.stream);
      for (var i = 0; i < 400 && b.reserviert(eins.id) == 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(b.reserviert(eins.id), foto.length);
      // … der zweite sah ihn bis #754 nicht und kam mit durch.
      final noch = jpeg(160, 5);
      final zweiter = await sofort('b.jpg', Stream.value(noch), noch.length);
      expect(zweiter.statusCode, 507);
      expect((await jsonAus(zweiter))['code'], kontingentVollCode);

      erster.add(foto);
      await erster.close();
      expect((await laeuft).statusCode, 201);
      expect(b.reserviert(eins.id), 0);
      final danach = await belegung(einsToken);
      expect(
        danach['belegt']! as int,
        lessThanOrEqualTo(danach['grenze']! as int),
      );
    });

    test('der Sofort-Weg braucht mit Grenze eine Länge, und es zählt, was '
        'ankam – eine Dublette nicht (#774)', () async {
      await bibliotheken.fuer(eins.id);
      final leer = (await belegung(einsToken))['belegt']! as int;
      final gesetzt = await frag(
        'POST',
        '/api/v1/konten/${eins.id}/kontingent',
        token: verwalterToken,
        inhalt: {'bytes': leer + 10000000},
      );
      expect(gesetzt.statusCode, 200);
      final foto = jpeg(160, 7);
      Future<Response> sofort(
        String token,
        String name, {
        bool laenge = true,
      }) => frag(
        'PUT',
        '/api/v1/sofort?name=$name',
        token: token,
        kopf: {
          'content-type': 'application/octet-stream',
          if (laenge) 'content-length': '${foto.length}',
        },
        // In Stücken, wie `curl -T -`: ohne Länge.
        inhalt: Stream.value(foto),
      );

      final ohne = await sofort(einsToken, 'ohne.jpg', laenge: false);
      expect(ohne.statusCode, 411);
      expect((await belegung(einsToken))['belegt'], leer);
      // Ein Konto ohne Grenze braucht keine.
      expect(
        (await sofort(zweiToken, 'frei.jpg', laenge: false)).statusCode,
        201,
      );

      final erst = await sofort(einsToken, 'foto.jpg');
      expect(erst.statusCode, 201);
      expect((await jsonAus(erst))['ausgang'], 'imported');
      expect((await belegung(einsToken))['belegt'], leer + foto.length);
      final nochmal = await sofort(einsToken, 'foto.jpg');
      expect(nochmal.statusCode, 201);
      expect((await jsonAus(nochmal))['ausgang'], 'duplicateSkipped');
      expect(
        (await belegung(einsToken))['belegt'],
        leer + foto.length,
        reason: 'die Dublette belegt nichts',
      );
    });

    test('ein Beitrag zum geteilten Album zählt beim Besitzer', () async {
      await ladeHoch(einsToken, jpeg(64, 3), 'erstes.jpg');
      final befehl = {'content-type': 'application/json'};
      await frag(
        'POST',
        '/api/v1/befehle',
        token: einsToken,
        kopf: befehl,
        inhalt: jsonEncode({
          'art': 'albumAnlegen',
          'werte': {
            'albumId': 'urlaub',
            'name': 'Urlaub',
            'angelegtAm': '2026-10-17T10:00:00Z',
          },
        }),
      );
      final geteilt = await frag(
        'PUT',
        '/api/v1/alben/urlaub/teilungen/${zwei.id}',
        token: einsToken,
        kopf: befehl,
        inhalt: jsonEncode({'beitragen': true}),
      );
      expect(geteilt.statusCode, 200);
      final id =
          (((await jsonAus(
                        await frag('GET', '/api/v1/geteilt', token: zweiToken),
                      ))['alben']!
                      as List)
                  .single
              as Map)['id'];
      final belegt = (await belegung(einsToken))['belegt']! as int;
      konten.setzeKontingent(eins.id, belegt + 10);

      final bytes = jpeg(48, 4);
      final r = await frag(
        'POST',
        '/api/v1/geteilt/$id/beitrag?name=see.jpg',
        token: zweiToken,
        kopf: {'content-length': '${bytes.length}'},
        inhalt: bytes,
      );
      expect(r.statusCode, 507);
      expect((await jsonAus(r))['code'], kontingentVollCode);

      konten.setzeKontingent(eins.id, null);
      final ok = await frag(
        'POST',
        '/api/v1/geteilt/$id/beitrag?name=see.jpg',
        token: zweiToken,
        kopf: {'content-length': '${bytes.length}'},
        inhalt: bytes,
      );
      expect(ok.statusCode, 201);
    });

    test('Kontenliste und Grenze nur für Verwalter; die eigene Belegung '
        'sieht jedes Konto', () async {
      await ladeHoch(einsToken, jpeg(64, 5), 'a.jpg');
      final liste = await jsonAus(
        await frag('GET', '/api/v1/konten', token: verwalterToken),
      );
      final eintrag = (liste['konten']! as List).cast<Map>().firstWhere(
        (k) => k['id'] == eins.id,
      );
      expect((eintrag['belegung']! as Map)['originale'], greaterThan(0));
      expect(eintrag.containsKey('kontingent'), isFalse);

      expect(
        (await frag('GET', '/api/v1/konten', token: einsToken)).statusCode,
        403,
      );
      expect(
        (await frag(
          'POST',
          '/api/v1/konten/${zwei.id}/kontingent',
          token: einsToken,
          inhalt: {'bytes': 1000},
        )).statusCode,
        403,
      );
      expect(konten.konto(zwei.id)!.kontingent, isNull);
      expect(
        (await frag(
          'POST',
          '/api/v1/konten/${zwei.id}/kontingent',
          token: verwalterToken,
          inhalt: {'bytes': 'viel'},
        )).statusCode,
        400,
      );
      expect(
        (await frag(
          'POST',
          '/api/v1/konten/${zwei.id}/kontingent',
          token: verwalterToken,
          inhalt: {'bytes': 0},
        )).statusCode,
        200,
      );
      expect(konten.konto(zwei.id)!.kontingent, isNull);

      final eigene = await belegung(einsToken);
      expect(eigene['originale'], greaterThan(0));
      expect(eigene['stufe'], 'ausreichend');
    });

    test('Gesundheit: Warnung ab 90 %, mit Konto nur für Verwalter', () async {
      await ladeHoch(einsToken, jpeg(64, 6), 'a.jpg');
      final belegt = (await belegung(einsToken))['belegt']! as int;
      konten.setzeKontingent(eins.id, (belegt / 0.95).round());

      final g = Gesundheit(konten: konten, bibliotheken: bibliotheken);
      final voll = await g.pruefe();
      final k =
          (voll['bereiche']! as Map)['kontingente']! as Map<String, Object?>;
      expect(k['stufe'], 'warnung');
      expect(k['mitGrenze'], 1);
      final knapp = (k['knapp']! as List).single as Map;
      expect(knapp['konto'], 'eins');
      expect(knapp['voll'], isFalse);

      final kurz = await g.pruefe(ausfuehrlich: false);
      expect(
        ((kurz['bereiche']! as Map)['kontingente']! as Map).containsKey(
          'knapp',
        ),
        isFalse,
      );

      konten.setzeKontingent(eins.id, belegt * 2);
      final ok = await g.pruefe();
      expect(((ok['bereiche']! as Map)['kontingente']! as Map)['stufe'], 'ok');
    });
  });

  test('Schritt 18: die Spalte kommt dazu, bestehende Konten bleiben ohne '
      'Grenze', () async {
    final ordner = await Directory.systemTemp.createTemp('pv_schema18_');
    final datei = File('${ordner.path}/server.sqlite');
    var bank = Serverdatenbank.oeffne(datei);
    try {
      bank.db.execute(
        "INSERT INTO konten (id, name, angelegt) VALUES ('a', 'eins', 1)",
      );
      bank.db.execute('ALTER TABLE konten DROP COLUMN kontingent');
      bank.db.execute('PRAGMA user_version = 17');
      bank.schliesse();
      bank = Serverdatenbank.oeffne(datei);
      expect(
        bank.db.select('PRAGMA user_version').single.columnAt(0),
        Serverdatenbank.schema,
      );
      expect(
        bank.db.select('SELECT kontingent FROM konten').single['kontingent'],
        isNull,
      );
    } finally {
      bank.schliesse();
      await ordner.delete(recursive: true);
    }
  });
}
