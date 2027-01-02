// #708: Bei langsamem Upload kam kein Stück von 32 MB innerhalb der festen
// Frist von fünf Minuten durch, und sechs Abbrüche beendeten den Lauf,
// auch wenn jeder ein Stück weiterkam.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:kern/abgleich/tus.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:test/test.dart';

/// Ein tus-Server im Speicher hinter einer gedrosselten Leitung: Er liest
/// den Körper eines PATCH in Teilen und wartet nach jedem [takt]. Was er
/// gelesen hat, behält er auch bei einem Abbruch (wie der eigene Server
/// ohne puffernden Proxy).
class _LangsamerServer extends http.BaseClient {
  _LangsamerServer({required this.takt, this.stocktNach = const []});

  final Duration takt;

  /// Beim wievielten PATCH (ab 0) die Leitung nach der Hälfte des Stücks
  /// stehen bleibt, bis die Anfrage abgebrochen wird.
  final List<int> stocktNach;

  int laenge = 0;
  int versatz = 0;
  var patches = 0;
  final stuecke = <int>[];
  final methoden = <String>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    methoden.add(request.method);
    final abbruch = request is http.Abortable ? request.abortTrigger : null;
    var abgebrochen = false;
    unawaited(abbruch?.then((_) => abgebrochen = true));
    switch (request.method) {
      case 'POST':
        laenge = int.parse(request.headers['upload-length']!);
        return _antwort(201, {'location': 'api/v1/hochladen/eins'});
      case 'HEAD':
        return _antwort(200, {
          'upload-offset': '$versatz',
          'upload-length': '$laenge',
        });
      case 'PATCH':
        final nr = patches++;
        expect(int.parse(request.headers['upload-offset']!), versatz);
        final soll = request.contentLength!;
        stuecke.add(soll);
        var gelesen = 0;
        await for (final teil in request.finalize()) {
          if (abgebrochen) break;
          gelesen += teil.length;
          versatz += teil.length;
          if (stocktNach.contains(nr) && gelesen >= soll ~/ 2) {
            await abbruch!;
            break;
          }
          await Future<void>.delayed(takt);
        }
        if (abgebrochen) throw http.RequestAbortedException(request.url);
        return _antwort(204, {'upload-offset': '$versatz'});
    }
    throw StateError(request.method);
  }

  http.StreamedResponse _antwort(int status, Map<String, String> kopf) =>
      http.StreamedResponse(const Stream.empty(), status, headers: kopf);
}

void main() {
  late Directory ordner;
  setUp(() => ordner = Directory.systemTemp.createTempSync('pv_tus_langsam_'));
  tearDown(() => ordner.deleteSync(recursive: true));

  File datei(int bytes) =>
      File('${ordner.path}/video.mov')
        ..writeAsBytesSync(Uint8List(bytes)..fillRange(0, bytes, 7));

  Serververbindung verbindung(http.Client c) =>
      Serververbindung(Uri.parse('http://server/'), 'token', client: c);

  test('#708 ein Stück, das länger braucht als die Frist ohne Fortschritt, '
      'kommt an, solange es vorangeht', () async {
    const stueck = 1024 * 1024;
    final server = _LangsamerServer(takt: const Duration(milliseconds: 20));
    final tus = TusHochladen(
      verbindung(server),
      stueck: stueck,
      kleinstesStueck: stueck,
      stille: const Duration(milliseconds: 150),
      antwortFrist: const Duration(milliseconds: 150),
    );
    final uhr = Stopwatch()..start();
    final stellen = <int>[];
    await tus.lade(
      datei(2 * stueck),
      'api/v1/hochladen',
      {},
      fortschritt: (erledigt, _) => stellen.add(erledigt),
    );
    // 16 Teile zu 64 KB je Stück, jeder 20 ms: deutlich über der Frist.
    expect(uhr.elapsed, greaterThan(const Duration(milliseconds: 500)));
    expect(server.versatz, 2 * stueck);
    expect(server.methoden, ['POST', 'PATCH', 'PATCH']);
    expect(stellen.last, 2 * stueck);
  });

  test('#708 stockt ein Stück, bricht es nach der Frist ab und geht an der '
      'Stelle weiter, die der Server hat', () async {
    const stueck = 512 * 1024;
    final server = _LangsamerServer(takt: Duration.zero, stocktNach: const [0]);
    final gewartet = <Duration>[];
    final tus = TusHochladen(
      verbindung(server),
      stueck: stueck,
      kleinstesStueck: stueck,
      stille: const Duration(milliseconds: 100),
      warte: (d) async => gewartet.add(d),
    );
    await tus.lade(datei(stueck), 'api/v1/hochladen', {});
    expect(server.versatz, stueck);
    expect(server.methoden, ['POST', 'PATCH', 'HEAD', 'PATCH']);
    expect(gewartet, hasLength(1));
  });

  test('#708 Abbrüche mit Fortschritt beenden den Upload nicht; ohne '
      'Fortschritt nach sechs schon', () async {
    const stueck = 256 * 1024;
    // Acht Abbrüche hintereinander, jeder nach dem halben Stück.
    final server = _LangsamerServer(
      takt: Duration.zero,
      stocktNach: List.generate(8, (i) => i),
    );
    final tus = TusHochladen(
      verbindung(server),
      stueck: stueck,
      kleinstesStueck: stueck,
      stille: const Duration(milliseconds: 50),
      warte: (_) async {},
    );
    await tus.lade(datei(4 * stueck), 'api/v1/hochladen', {});
    expect(server.versatz, 4 * stueck);

    // Kommt gar nichts mehr an, ist nach sechs Versuchen Schluss.
    final tot = _Tot();
    await expectLater(
      TusHochladen(
        verbindung(tot),
        stille: const Duration(milliseconds: 50),
        warte: (_) async {},
      ).lade(datei(1000), 'api/v1/hochladen', {}),
      throwsA(isA<KeineVerbindung>()),
    );
    expect(tot.patches, 6);
  });

  test('#708 bei langsamem Upload werden die Stücke kleiner, nie kleiner als '
      'das kleinste', () async {
    const stueck = 1024 * 1024;
    final server = _LangsamerServer(takt: const Duration(milliseconds: 20));
    final tus = TusHochladen(
      verbindung(server),
      stueck: stueck,
      kleinstesStueck: 64 * 1024,
      stueckDauer: const Duration(milliseconds: 100),
    );
    await tus.lade(datei(2 * stueck), 'api/v1/hochladen', {});
    expect(server.versatz, 2 * stueck);
    expect(server.stuecke.first, stueck);
    // 1 MB in gut 320 ms: In 100 ms geht etwa ein Drittel davon.
    expect(server.stuecke[1], lessThan(stueck ~/ 2));
    // Das letzte Stück ist der Rest der Datei und darf kleiner sein. Bis
    // hierher prüfte der Test alle: Unter Last wurden die Stücke kleiner,
    // der Rest fiel unter 64 KB, und der Test schlug ab und zu fehl.
    final vorDemRest = server.stuecke.take(server.stuecke.length - 1);
    expect(vorDemRest.every((s) => s >= 64 * 1024), isTrue);
    expect(server.stuecke.last, lessThanOrEqualTo(stueck));
  });

  test(
    '#710 der Fortschritt kommt auch innerhalb eines Stücks, gedrosselt',
    () async {
      const stueck = 1024 * 1024;
      final server = _LangsamerServer(takt: const Duration(milliseconds: 20));
      final tus = TusHochladen(
        verbindung(server),
        stueck: stueck,
        kleinstesStueck: stueck,
        meldeTakt: const Duration(milliseconds: 60),
      );
      final stellen = <int>[];
      await tus.lade(
        datei(stueck),
        'api/v1/hochladen',
        {},
        fortschritt: (erledigt, gesamt) {
          expect(gesamt, stueck);
          stellen.add(erledigt);
        },
      );
      // 16 Teile in gut 320 ms, gemeldet höchstens alle 60 ms: einige
      // Zwischenstände, aber nicht jeder Teil.
      final zwischen = stellen.where((s) => s < stueck).toList();
      expect(zwischen.length, inInclusiveRange(2, 8));
      expect(stellen.last, stueck);
      for (var i = 1; i < stellen.length; i++) {
        expect(stellen[i], greaterThan(stellen[i - 1]));
      }
    },
  );

  test('#708 naechstesStueck: so viel, wie in der Stückdauer hinausgeht', () {
    final tus = TusHochladen(
      Serververbindung(Uri.parse('http://server/'), 'token'),
    );
    const mb = 1024 * 1024;
    // Schnell (Heimnetz): bleibt beim grössten Stück wie bisher.
    expect(tus.naechstesStueck(32 * mb, const Duration(seconds: 1)), 32 * mb);
    // 1 MB/s: eine Minute sind 60 MB, also das grösste.
    expect(tus.naechstesStueck(mb, const Duration(seconds: 1)), 32 * mb);
    // 0,5 Mbit/s ≈ 62 KB/s: das kleinste von 4 MB.
    expect(tus.naechstesStueck(32 * mb, const Duration(minutes: 9)), 4 * mb);
    // Dazwischen: 160 KB/s → rund 9,4 MB.
    final mitte = tus.naechstesStueck(16 * mb, const Duration(seconds: 100));
    expect(mitte, inInclusiveRange(9 * mb, 10 * mb));
    // Ein kleines grösstes Stück begrenzt auch das kleinste.
    final klein = TusHochladen(
      Serververbindung(Uri.parse('http://server/'), 'token'),
      stueck: 200,
    );
    expect(klein.naechstesStueck(200, const Duration(hours: 1)), 200);
  });
}

/// Ein Server, bei dem nach dem Anlegen kein Byte mehr ankommt.
class _Tot extends http.BaseClient {
  var patches = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    switch (request.method) {
      case 'POST':
        return http.StreamedResponse(
          const Stream.empty(),
          201,
          headers: {'location': 'api/v1/hochladen/eins'},
        );
      case 'HEAD':
        return http.StreamedResponse(
          const Stream.empty(),
          200,
          headers: {'upload-offset': '0', 'upload-length': '1000'},
        );
      default:
        patches++;
        throw const SocketException('Leitung weg');
    }
  }
}
