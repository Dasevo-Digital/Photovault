import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/abgleich_api.dart' show Abgleichsapi;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Eigene Uploads (#534): Frist für stehende Stücke, Zusage von Platz,
/// Beenden mit Warten auf laufende Anfragen und Zwischendateien unter
/// `PV_DATEN/tmp`.
void main() {
  late Directory ordner;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_leerlauf_');
  });
  tearDown(() async {
    IOOverrides.global = null;
    await ordner.delete(recursive: true);
  });

  const tus = {'tus-resumable': '1.0.0'};
  const kurz = Duration(milliseconds: 200);

  Future<Speicherwaechter> speicherMit(int frei) async {
    final s = Speicherwaechter(
      ordner,
      mindestFrei: 0,
      messung: (_) async => Speicherstand(gesamt: 1 << 30, frei: frei),
    );
    await s.pruefe();
    return s;
  }

  Hochladen hochladen({Speicherwaechter? speicher}) => Hochladen(
    Directory(p.join(ordner.path, 'eingang')),
    null,
    abschluss: (datei, a) async => {'ausgang': 'imported'},
    speicher: speicher,
    leerlauf: kurz,
  );

  Future<Response> anlegen(Hochladen h, int laenge, [String pfad = 'a.bin']) =>
      h.anlegen(
        Request(
          'POST',
          Uri.parse('http://server/api/v1/hochladen'),
          headers: {
            ...tus,
            'upload-length': '$laenge',
            'upload-metadata': 'pfad ${base64.encode(utf8.encode(pfad))}',
          },
        ),
      );

  Future<String> neu(Hochladen h, int laenge, [String pfad = 'a.bin']) async {
    final r = await anlegen(h, laenge, pfad);
    expect(r.statusCode, 201);
    return r.headers['location']!.split('/').last;
  }

  Future<Response> patch(
    Hochladen h,
    String id,
    int versatz,
    Stream<List<int>> koerper,
  ) => h.anhaengen(
    Request(
      'PATCH',
      Uri.parse('http://server/api/v1/hochladen/$id'),
      headers: {
        ...tus,
        'upload-offset': '$versatz',
        'content-type': 'application/offset+octet-stream',
      },
      body: koerper,
    ),
    id,
  );

  Future<int> versatz(Hochladen h, String id) async => int.parse(
    (await h.stand(
      Request('HEAD', Uri.parse('http://server/api/v1/hochladen/$id')),
      id,
    )).headers['upload-offset']!,
  );

  group('tus', () {
    test('ein stehendes Stück endet mit 408, und es geht weiter', () async {
      final h = hochladen();
      final id = await neu(h, 100);
      final haengt = StreamController<List<int>>()..add(List.filled(30, 1));
      final erstes = patch(h, id, 0, haengt.stream);
      // Die Fortsetzung kommt, während das alte Stück noch hängt – wie ein
      // Telefon nach einem Netzwechsel. Bis 3.80 wartete sie hinter ihm,
      // bis dessen Verbindung von selbst endete.
      while (await versatz(h, id) < 30) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      final zweites = patch(h, id, 30, Stream.value(List.filled(70, 2)));
      final r1 = await erstes.timeout(const Duration(seconds: 5));
      expect(r1.statusCode, 408);
      expect(r1.headers['upload-offset'], '30');
      final r2 = await zweites.timeout(const Duration(seconds: 5));
      expect(r2.statusCode, 204);
      expect(r2.headers['pv-ausgang'], 'imported');
      unawaited(haengt.close());
    });

    test('ohne Platz kein Anlegen und kein Stück (507)', () async {
      final s = await speicherMit(150);
      final h = hochladen(speicher: s);
      expect((await anlegen(h, 200)).statusCode, 507);

      // Zwei Uploads passen einzeln, aber nicht zusammen.
      final a = await neu(h, 100, 'a.bin');
      final b = await neu(h, 100, 'b.bin');
      final haengt = StreamController<List<int>>()..add(List.filled(10, 1));
      final erstes = patch(h, a, 0, haengt.stream);
      while (s.reserviert == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(s.reserviert, 100);
      final r = await patch(h, b, 0, Stream.value(List.filled(100, 2)));
      expect(r.statusCode, 507);
      expect(r.headers['upload-offset'], '0');
      expect((await erstes).statusCode, 408);
      unawaited(haengt.close());
      // Die Zusage geht mit der nächsten Messung zurück.
      await s.pruefe();
      expect(s.reserviert, 0);
    });

    test('ein Stück schreibt nicht über die angekündigte Länge', () async {
      final h = hochladen();
      final id = await neu(h, 10);
      final r = await patch(h, id, 0, Stream.value(List.filled(12, 1)));
      expect(r.statusCode, 413);
      expect(await versatz(h, id), lessThanOrEqualTo(10));
    });
  });

  group('in einem Stück (/sofort)', () {
    Future<Response> sofort(Hochladen h, Stream<List<int>> koerper) =>
        h.inEinemStueck(
          Request(
            'PUT',
            Uri.parse('http://server/api/v1/sofort?name=a.jpg'),
            body: koerper,
          ),
        );

    test('ein stehender Körper endet mit 408 und hinterlässt nichts', () async {
      final h = hochladen();
      final haengt = StreamController<List<int>>()..add(List.filled(30, 1));
      final r = await sofort(
        h,
        haengt.stream,
      ).timeout(const Duration(seconds: 5));
      expect(r.statusCode, 408);
      expect(
        Directory(p.join(ordner.path, 'eingang')).listSync(recursive: true),
        isEmpty,
      );
      unawaited(haengt.close());
    });

    test('was nicht mehr passt, wird abgewiesen (507)', () async {
      final s = await speicherMit(10);
      final h = hochladen(speicher: s);
      final r = await h.inEinemStueck(
        Request(
          'PUT',
          Uri.parse('http://server/api/v1/sofort?name=a.jpg'),
          headers: {'content-length': '100'},
          body: List.filled(100, 1),
        ),
      );
      expect(r.statusCode, 507);
      expect(s.reserviert, 0);
    });
  });

  group('abgeleitete Dateien (PUT /dateien)', () {
    late Serverdatenbank sdb;
    late Kontodienst konten;
    late Bibliotheken bibliotheken;
    late Konto konto;

    setUp(() async {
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
      konto = await konten.legeAn('erika', 'ein langes passwort');
    });
    tearDown(() async {
      await bibliotheken.schliesseAlle();
      sdb.schliesse();
    });

    test('mit Zusage von Platz über die Schnittstelle', () async {
      final s = await speicherMit(50);
      final api = baueApi(
        konten: konten,
        bibliotheken: bibliotheken,
        speicher: s,
      );
      final token = konten.meldeAn(konto.id, 'Rechner', 'x').token;
      final r = await api(
        Request(
          'PUT',
          Uri.parse('http://server/api/v1/dateien/developed/a.jpg'),
          headers: {'authorization': 'Bearer $token', 'content-length': '100'},
          body: List.filled(100, 1),
        ),
      );
      // Voll ist der Speicher nicht – aber 100 Bytes passen nicht mehr.
      expect(s.voll, isFalse);
      expect(r.statusCode, 507);
    });

    test('ein stehender Körper endet mit 408', () async {
      final abgleich = Abgleichsapi(bibliotheken, leerlauf: kurz);
      final haengt = StreamController<List<int>>()..add(List.filled(30, 1));
      final r = await abgleich
          .dateiAblegen(
            Request(
              'PUT',
              Uri.parse('http://server/api/v1/dateien/developed/a.jpg'),
              headers: {'content-length': '100'},
              body: haengt.stream,
              context: {'pv.konto': konto},
            ),
            'developed/a.jpg',
          )
          .timeout(const Duration(seconds: 5));
      expect(r.statusCode, 408);
      final b = (await bibliotheken.fuer(konto.id)).bibliothek;
      final developed = Directory(p.join(b.pfade.root.path, 'developed'));
      expect(developed.listSync(), isEmpty);
      unawaited(haengt.close());
    });

    test('wer auf Änderungen wartet, hält das Beenden nicht auf', () async {
      final api = baueApi(konten: konten, bibliotheken: bibliotheken);
      final token = konten.meldeAn(konto.id, 'Rechner', 'x').token;
      await bibliotheken.fuer(konto.id);
      final wartet = Future.sync(
        () => api(
          Request(
            'GET',
            Uri.parse(
              'http://server/api/v1/abgleich/aenderungen?nach=999999&warten=30',
            ),
            headers: {'authorization': 'Bearer $token'},
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final vorher = DateTime.now();
      await bibliotheken.kuendigeEndeAn();
      final r = await wartet.timeout(const Duration(seconds: 5));
      expect(r.statusCode, 503);
      expect(
        DateTime.now().difference(vorher),
        lessThan(const Duration(seconds: 3)),
      );
    });
  });

  group('Beenden', () {
    test('wartet auf laufende Anfragen und nimmt nichts Neues an', () async {
      final laufende = LaufendeAnfragen();
      final halt = Completer<void>();
      final handler = laufende.middleware((r) async {
        await halt.future;
        return Response.ok('fertig');
      });
      final erste = handler(Request('GET', Uri.parse('http://server/x')));
      await Future<void>.delayed(Duration.zero);
      expect(laufende.anzahl, 1);
      var beendet = false;
      final ende = laufende
          .beende(const Duration(seconds: 5))
          .then((ok) => beendet = ok);
      final spaet = await handler(Request('GET', Uri.parse('http://server/y')));
      expect(spaet.statusCode, 503);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(beendet, isFalse, reason: 'die erste läuft noch');
      halt.complete();
      expect((await erste).statusCode, 200);
      await ende;
      expect(beendet, isTrue);
    });

    test('höchstens bis zur Frist', () async {
      final laufende = LaufendeAnfragen();
      final handler = laufende.middleware((r) => Completer<Response>().future);
      unawaited(
        Future.sync(
          () => handler(Request('GET', Uri.parse('http://server/x'))),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(await laufende.beende(const Duration(milliseconds: 50)), isFalse);
    });
  });

  test(
    'Zwischendateien unter PV_DATEN/tmp, Reste vom letzten Lauf weg',
    () async {
      final daten = Directory(p.join(ordner.path, 'daten'));
      final tmp = Directory(p.join(daten.path, 'tmp'));
      Directory(p.join(tmp.path, 'pv_abzug_alt')).createSync(recursive: true);
      File(p.join(tmp.path, 'pv_collage_rest.jpg')).writeAsStringSync('x');
      final system = Directory.systemTemp.path;

      expect(await Zwischenordner.richteEin(daten), 2);
      expect(Directory.systemTemp.path, tmp.absolute.path);
      final neu = await Directory.systemTemp.createTemp('pv_wandeln_');
      expect(p.isWithin(tmp.path, neu.path), isTrue);
      // Die Prüfung der Gastdateien bleibt draussen.
      expect(Zwischenordner.systemTemp.path, system);
      IOOverrides.global = null;
      expect(Directory.systemTemp.path, system);
    },
  );
}
