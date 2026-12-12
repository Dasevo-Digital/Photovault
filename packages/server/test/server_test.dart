import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/beilagenangaben.dart';
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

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
    ordner = await Directory.systemTemp.createTemp('pv_server_');
    sdb = Serverdatenbank.imSpeicher();
    konten = Kontodienst(
      sdb,
      Tresorschluessel(List.filled(32, 7)),
      // Billig gerechnet: Hier geht es nicht um das Passwort.
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
    );
    // Ohne Ruhezeit, damit ein Test den Lauf gleich abwarten kann.
    bibliotheken = Bibliotheken(
      wurzel: Directory('${ordner.path}/bibliotheken'),
      eingang: Directory('${ordner.path}/eingang'),
      ruhe: Duration.zero,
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

  Future<Kontobereich> bereich() => bibliotheken.fuer(konto.id);

  /// Wartet einen vollständigen Durchgang der Auswertung ab, der erst jetzt
  /// beginnt, und danach jeden angemeldeten Folgelauf.
  ///
  /// Das Öffnen der Bibliothek stösst selbst einen Durchgang an. Läuft der
  /// noch, während ein Test hochlädt, hat er die neue Aufnahme vielleicht
  /// schon hinter sich; der Upload meldet dann nur einen Folgelauf an.
  /// `jetzt()` allein gab unter Last diesen alten Durchgang zurück, und
  /// die Schärfe fehlte noch (#496).
  Future<void> ausgewertet() async {
    final d = (await bereich()).auswertung;
    if (d.laeuft) await d.jetzt();
    do {
      await d.jetzt();
    } while (d.laeuft);
  }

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

  Uint8List jpeg(int farbe) {
    final bild = img.Image(width: 64, height: 48);
    img.fill(bild, color: img.ColorRgb8(farbe, 90, 200 - farbe));
    return Uint8List.fromList(img.encodeJpg(bild));
  }

  String meta(Map<String, String> werte) => [
    for (final e in werte.entries)
      '${e.key} ${base64.encode(utf8.encode(e.value))}',
  ].join(',');

  /// Lädt [bytes] in zwei Stücken hoch und gibt die Antwort aufs letzte.
  Future<Response> hochladen(
    Uint8List bytes,
    String name, {
    DateTime? geaendert,
  }) async {
    final angelegt = await frag(
      'POST',
      '/api/v1/hochladen',
      kopf: {
        ...tus,
        'upload-length': '${bytes.length}',
        'upload-metadata': meta({
          'filename': name,
          if (geaendert != null)
            'geaendert': '${geaendert.millisecondsSinceEpoch}',
        }),
      },
    );
    expect(angelegt.statusCode, 201);
    final ort = angelegt.headers['location']!;
    final mitte = bytes.length ~/ 2;
    final erstes = await frag(
      'PATCH',
      ort,
      kopf: {
        ...tus,
        'content-type': 'application/offset+octet-stream',
        'upload-offset': '0',
      },
      inhalt: bytes.sublist(0, mitte),
    );
    expect(erstes.statusCode, 204);
    expect(erstes.headers['upload-offset'], '$mitte');
    return frag(
      'PATCH',
      ort,
      kopf: {
        ...tus,
        'content-type': 'application/offset+octet-stream',
        'upload-offset': '$mitte',
      },
      inhalt: bytes.sublist(mitte),
    );
  }

  test('ohne Anmeldung nur das Lebenszeichen', () async {
    expect(
      (await frag('GET', '/api/v1/zustand', schluessel: false)).statusCode,
      200,
    );
    final start = await frag('GET', '/', schluessel: false);
    expect(start.statusCode, 200);
    expect(start.headers['content-type'], startsWith('text/html'));
    expect(await start.readAsString(), contains('Einstellungen → Server'));
    final ohne = await frag('GET', '/api/v1/aufnahmen', schluessel: false);
    expect(ohne.statusCode, 401);
    final falsch = await frag(
      'GET',
      '/api/v1/aufnahmen',
      schluessel: false,
      kopf: {'authorization': 'Bearer pv1_${'x' * 43}'},
    );
    expect(falsch.statusCode, 401);
    expect((await frag('GET', '/api/v1/aufnahmen')).statusCode, 200);
  });

  test('hochladen in Stücken, importieren, Dublette erkennen', () async {
    final bytes = jpeg(40);
    final datum = DateTime(2019, 5, 17, 14, 30);
    final r = await hochladen(bytes, 'strand.jpg', geaendert: datum);
    expect(r.statusCode, 204);
    expect(r.headers['pv-ausgang'], 'imported');
    final id = r.headers['pv-aufnahme']!;

    final seite = await jsonAus(await frag('GET', '/api/v1/aufnahmen'));
    final liste = (seite['aufnahmen']! as List).cast<Map>();
    expect(liste, hasLength(1));
    expect(liste.single['id'], id);
    expect(liste.single['name'], 'strand.jpg');
    expect(
      DateTime.parse(liste.single['aufgenommen']! as String),
      datum,
      reason: 'ohne EXIF zählt die Änderungszeit aus den Metadaten',
    );

    final nochmal = await hochladen(bytes, 'kopie.jpg');
    expect(nochmal.headers['pv-ausgang'], 'duplicateSkipped');
    expect(nochmal.headers['pv-aufnahme'], id);
  });

  test(
    'ein Format, das der Import nicht kennt: Absage vor dem ersten Byte',
    () async {
      final r = await frag(
        'POST',
        '/api/v1/hochladen',
        kopf: {
          ...tus,
          'upload-length': '1000',
          'upload-metadata': meta({'filename': 'IMG_0001.xyz'}),
        },
      );
      expect(r.statusCode, 415);
      expect(await r.readAsString(), contains('.xyz'));
      final eingang = Directory('${ordner.path}/eingang');
      expect(!eingang.existsSync() || eingang.listSync().isEmpty, isTrue);
    },
  );

  test('Monate der Zeitleiste für den Ziehregler (#278)', () async {
    var farbe = 10;
    for (final d in [
      DateTime(2024, 7, 3, 12),
      DateTime(2024, 7, 20, 12),
      DateTime(2023, 1, 9, 12),
    ]) {
      final r = await hochladen(jpeg(farbe += 40), 'f$farbe.jpg', geaendert: d);
      expect(r.headers['pv-ausgang'], 'imported');
    }
    final d = await jsonAus(await frag('GET', '/api/v1/zeitleiste/monate'));
    expect(d['monate'], [
      {'monat': '2024-07', 'anzahl': 2},
      {'monat': '2023-01', 'anzahl': 1},
    ]);
    final ohne = await frag(
      'GET',
      '/api/v1/zeitleiste/monate',
      schluessel: false,
    );
    expect(ohne.statusCode, 401);
  });

  test('JPEG XL: aufgenommen, Vorschau als JPEG (#276)', () async {
    // Gewandelt wird über libvips oder djxl; ohne beides gibt es keine
    // Vorschau, und das prüft dann jpeg_xl_test.dart im Wurzelordner.
    final werkzeug =
        await DesktopImageTools.aufruf('djxl') ??
        await DesktopImageTools.aufruf('vipsthumbnail');
    if (werkzeug == null) {
      markTestSkipped('weder djxl noch libvips auf dieser Maschine');
      return;
    }
    final jxl = File(
      '../../test/fixtures/jxl/kasten_exif_64x48.jxl',
    ).readAsBytesSync();
    final r = await hochladen(jxl, 'foto.jxl');
    expect(r.headers['pv-ausgang'], 'imported');
    final id = r.headers['pv-aufnahme']!;
    final zeile =
        ((await jsonAus(await frag('GET', '/api/v1/aufnahmen')))['aufnahmen']!
                as List)
            .cast<Map>()
            .single;
    expect(zeile['format'], 'JXL');
    expect(
      DateTime.parse(zeile['aufgenommen']! as String),
      DateTime(2019, 7, 14, 16, 20, 5),
      reason: 'aus dem EXIF-Kasten',
    );
    final v = await frag('GET', '/api/v1/aufnahmen/$id/vorschau');
    expect(v.statusCode, 200);
    final bytes = await v.read().expand((b) => b).toList();
    final bild = img.decodeJpg(Uint8List.fromList(bytes))!;
    expect((bild.width, bild.height), (64, 48));
  });

  test('PSD aus der Kamerarolle: aufgenommen, Vorschau als JPEG', () async {
    final psd = File('../../test/fixtures/psd/probe.psd').readAsBytesSync();
    final r = await hochladen(psd, 'IMG_2258.psd');
    expect(r.headers['pv-ausgang'], 'imported');
    final id = r.headers['pv-aufnahme']!;
    final v = await frag('GET', '/api/v1/aufnahmen/$id/vorschau');
    expect(v.statusCode, 200);
    final bytes = await v.read().expand((b) => b).toList();
    expect(bytes.take(3), [0xFF, 0xD8, 0xFF], reason: 'JPEG erwartet');
    final bild = img.decodeJpg(Uint8List.fromList(bytes))!;
    expect((bild.width, bild.height), (48, 32));
  });

  test('ein Stück an falscher Stelle wird abgewiesen, Stand bleibt', () async {
    final bytes = jpeg(80);
    final angelegt = await frag(
      'POST',
      '/api/v1/hochladen',
      kopf: {
        ...tus,
        'upload-length': '${bytes.length}',
        'upload-metadata': meta({'filename': 'a.jpg'}),
      },
    );
    final ort = angelegt.headers['location']!;
    final falsch = await frag(
      'PATCH',
      ort,
      kopf: {
        ...tus,
        'content-type': 'application/offset+octet-stream',
        'upload-offset': '10',
      },
      inhalt: bytes,
    );
    expect(falsch.statusCode, 409);
    final stand = await frag('HEAD', ort, kopf: tus);
    expect(stand.headers['upload-offset'], '0');
    expect(stand.headers['upload-length'], '${bytes.length}');
  });

  test('Dateien: Miniatur, Original im Teilabruf', () async {
    final bytes = jpeg(120);
    final id = (await hochladen(bytes, 'b.jpg')).headers['pv-aufnahme']!;
    final miniatur = await frag('GET', '/api/v1/aufnahmen/$id/miniatur');
    expect(miniatur.statusCode, 200);
    expect(miniatur.headers['content-type'], 'image/jpeg');

    final teil = await frag(
      'GET',
      '/api/v1/aufnahmen/$id/original',
      kopf: {'range': 'bytes=2-9'},
    );
    expect(teil.statusCode, 206);
    expect(teil.headers['content-range'], 'bytes 2-9/${bytes.length}');
    final gelesen = await teil.read().expand((x) => x).toList();
    expect(gelesen, bytes.sublist(2, 10));
  });

  test('ein Befehl über die Schnittstelle', () async {
    final id = (await hochladen(jpeg(160), 'c.jpg')).headers['pv-aufnahme']!;
    final r = await frag(
      'POST',
      '/api/v1/befehle',
      inhalt: jsonEncode({
        'art': 'bewertungSetzen',
        'werte': {
          'ids': [id],
          'bewertung': 4,
        },
      }),
    );
    expect(r.statusCode, 200);
    final seite = await jsonAus(await frag('GET', '/api/v1/aufnahmen'));
    expect(((seite['aufnahmen']! as List).single as Map)['bewertung'], 4);

    final kaputt = await frag(
      'POST',
      '/api/v1/befehle',
      inhalt: '{"art":"gibtEsNicht","werte":{}}',
    );
    expect(kaputt.statusCode, 400);
  });

  test('blättern über das Lesezeichen', () async {
    for (var i = 0; i < 5; i++) {
      await hochladen(
        jpeg(10 + i * 30),
        'f$i.jpg',
        geaendert: DateTime(2020, 1, 1 + i),
      );
    }
    final gesehen = <String>[];
    String? nach;
    do {
      final seite = await jsonAus(
        await frag(
          'GET',
          '/api/v1/aufnahmen?anzahl=2${nach == null ? '' : '&nach=$nach'}',
        ),
      );
      gesehen.addAll([
        for (final a in (seite['aufnahmen']! as List).cast<Map>())
          a['name']! as String,
      ]);
      nach = seite['weiter'] as String?;
    } while (nach != null);
    expect(gesehen, ['f4.jpg', 'f3.jpg', 'f2.jpg', 'f1.jpg', 'f0.jpg']);
  });

  test('nach dem Hochladen: Regeln und Live Photos wie in der App', () async {
    await (await bereich()).bibliothek.db.upsertAutomationRule(
      AutomationRulesCompanion.insert(
        id: 'regel',
        name: 'Urlaub',
        triggerType: 'dateRange',
        dateFrom: Value(DateTime(2021, 7, 1)),
        dateTo: Value(DateTime(2021, 7, 31)),
        autoFavorite: const Value(true),
      ),
    );
    final foto = (await hochladen(
      jpeg(30),
      'IMG_0007.JPG',
      geaendert: DateTime(2021, 7, 12, 9),
    )).headers['pv-aufnahme']!;
    // Die Hälfte eines Live Photos: Ob sich ein Standbild daraus ziehen
    // lässt, spielt für die Zuordnung keine Rolle, nur der Name.
    final film = await hochladen(
      Uint8List.fromList(List.generate(4096, (i) => i * 7 % 256)),
      'IMG_0007.MOV',
      geaendert: DateTime(2021, 7, 12, 9),
    );
    expect(film.headers['pv-ausgang'], 'imported');
    final filmId = film.headers['pv-aufnahme']!;

    final a = await jsonAus(await frag('GET', '/api/v1/aufnahmen/$foto'));
    expect(a['isFavorite'], isTrue, reason: 'die Regel greift beim Import');
    expect(
      a['linkedAssetId'],
      filmId,
      reason: 'Foto und Film gehören zusammen',
    );
  });

  test(
    'ausgewertet wird nach dem Hochladen – ohne Modelle die Schärfe',
    () async {
      final id = (await hochladen(jpeg(200), 'd.jpg')).headers['pv-aufnahme']!;
      await ausgewertet();
      final a = await jsonAus(await frag('GET', '/api/v1/aufnahmen/$id'));
      expect(
        a['sharpnessScore'],
        isNotNull,
        reason: 'die Bildanalyse braucht für die Schärfe kein Modell',
      );
      expect(a['facesScanned'], isFalse, reason: 'ohne Modell kein Vermerk');

      final stand = await jsonAus(await frag('GET', '/api/v1/auswertung'));
      expect(stand['laeuft'], isFalse);
      final angestossen = await frag('POST', '/api/v1/auswertung');
      expect(angestossen.statusCode, 202);
    },
  );

  test('Bildsuche nach Inhalt: ohne Modell eine klare Absage', () async {
    final r = await frag(
      'POST',
      '/api/v1/suche/text',
      inhalt: jsonEncode({'text': 'Strand bei Sonnenuntergang'}),
    );
    expect(r.statusCode, 404);
    final leer = await frag('POST', '/api/v1/suche/text', inhalt: '{}');
    expect(leer.statusCode, 400);
    // Kaputtes JSON ist ein Fehler der Anfrage, kein 500 (#594).
    final kaputt = await frag('POST', '/api/v1/suche/text', inhalt: '{text');
    expect(kaputt.statusCode, 400);
  });

  test('Datierung alter Fotos: ohne Modell eine klare Absage (#279)', () async {
    expect((await frag('GET', '/api/v1/datierung')).statusCode, 404);
    final ohne = await frag('GET', '/api/v1/datierung', schluessel: false);
    expect(ohne.statusCode, 401);
  });

  test('Prüfsummen: was schon da ist, auch im Papierkorb', () async {
    final bytes = jpeg(120);
    final r = await hochladen(bytes, 'hafen.jpg');
    final id = r.headers['pv-aufnahme']!;
    final summe = sha256.convert(bytes).toString();
    final fremd = sha256.convert(jpeg(121)).toString();

    Future<Map<String, Object?>> frage(Object? summen) async {
      final a = await frag(
        'POST',
        '/api/v1/pruefsummen',
        inhalt: jsonEncode({'pruefsummen': summen}),
      );
      expect(a.statusCode, 200);
      return ((await jsonAus(a))['vorhanden']! as Map).cast<String, Object?>();
    }

    expect(await frage([summe, fremd, 'kein-hex']), {summe: id});

    final db = (await bibliotheken.fuer(konto.id)).bibliothek.db;
    await db.fuehreAus(InDenPapierkorb([id]));
    expect(await frage([summe]), {summe: id});

    final zuViele = await frag(
      'POST',
      '/api/v1/pruefsummen',
      inhalt: jsonEncode({'pruefsummen': List.filled(1001, fremd)}),
    );
    expect(zuViele.statusCode, 400);
    final keinJson = await frag(
      'POST',
      '/api/v1/pruefsummen',
      inhalt: '{"pruefsummen": [',
    );
    expect(keinJson.statusCode, 400, reason: 'kaputtes JSON ist keine 500');
  });

  test('Beilage: XMP aus dem Browser gelesen wie beim Import (#524)', () async {
    Future<Response> frage(Object? xmp) =>
        frag('POST', '/api/v1/beilage', inhalt: jsonEncode({'xmp': xmp}));
    const xmp = '''<x:xmpmeta xmlns:x="adobe:ns:meta/">
<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
<rdf:Description xmlns:xmp="http://ns.adobe.com/xap/1.0/"
  xmlns:darktable="http://darktable.sf.net/"
  xmp:Rating="4" xmp:Label="Red">
<dc:subject xmlns:dc="http://purl.org/dc/elements/1.1/">
<rdf:Bag><rdf:li>Hafen</rdf:li><rdf:li>Abend</rdf:li></rdf:Bag>
</dc:subject>
<darktable:history><rdf:Seq/></darktable:history>
</rdf:Description></rdf:RDF></x:xmpmeta>''';
    final r = await frage(xmp);
    expect(r.statusCode, 200);
    final j = await jsonAus(r);
    expect(j['darktable'], isTrue);
    final angaben = Beilagenangaben.ausText(j['angaben'])!;
    expect(angaben.sterne, 4);
    expect(angaben.farbe, 'red');
    expect(angaben.schlagwoerter, ['Hafen', 'Abend']);

    final leer = await jsonAus(await frage('<x:xmpmeta/>'));
    expect(leer, {'angaben': null, 'darktable': false});
    final kaputt = await jsonAus(await frage('<x:xmpmeta'));
    expect(kaputt['angaben'], isNull);

    expect((await frage(null)).statusCode, 400);
    expect((await frage('x' * (2 * 1024 * 1024 + 1))).statusCode, 400);
    final ohne = await frag(
      'POST',
      '/api/v1/beilage',
      inhalt: jsonEncode({'xmp': xmp}),
      schluessel: false,
    );
    expect(ohne.statusCode, 401);
  });

  test('Aufräumen verwirft nur, was nicht mehr weitergeht', () async {
    final bytes = jpeg(140);
    final angelegt = await frag(
      'POST',
      '/api/v1/hochladen',
      kopf: {
        ...tus,
        'upload-length': '${bytes.length}',
        'upload-metadata': meta({'filename': 'lang.jpg'}),
      },
    );
    final ort = angelegt.headers['location']!;
    await frag(
      'PATCH',
      ort,
      kopf: {
        ...tus,
        'content-type': 'application/offset+octet-stream',
        'upload-offset': '0',
      },
      inhalt: bytes.sublist(0, 100),
    );
    final hochladen = (await bibliotheken.fuer(konto.id)).hochladen;
    final id = ort.split('/').last;
    final alt = DateTime.now().subtract(const Duration(days: 8));
    await File('${hochladen.eingang.path}/$id.json').setLastModified(alt);

    expect(await hochladen.raeumeAuf(), 0, reason: 'der Teil wuchs gerade');
    expect(
      (await frag('HEAD', ort, kopf: tus)).headers['upload-offset'],
      '100',
    );

    await File('${hochladen.eingang.path}/$id.teil').setLastModified(alt);
    expect(await hochladen.raeumeAuf(), 1);
    expect((await frag('HEAD', ort, kopf: tus)).statusCode, 404);
  });
}
