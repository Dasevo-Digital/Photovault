import 'dart:convert';
import 'dart:io';

import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/abgleich_api.dart';
import 'package:photo_vault_server/src/anmeldung_api.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Der Abzug der ganzen Bibliothek (#436): Gleichzeitige Anfragen teilen
/// sich eine Kopie, statt dass jede ihre eigene anlegt.
void main() {
  late Directory ordner;
  late Directory ablage;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Abgleichsapi abgleich;
  late Handler api;
  late String token;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_abzug_test_');
    ablage = Directory('${ordner.path}/abzuege')..createSync();
    sdb = Serverdatenbank.imSpeicher();
    konten = Kontodienst(
      sdb,
      Tresorschluessel(List.filled(32, 4)),
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
    );
    bibliotheken = Bibliotheken(
      wurzel: Directory('${ordner.path}/bibliotheken'),
      eingang: Directory('${ordner.path}/eingang'),
      ruhe: const Duration(hours: 1),
    );
    abgleich = Abgleichsapi(
      bibliotheken,
      abzugsordner: ablage,
      // Nicht knapper: Unter Last (voller Testlauf im Hook) verging
      // zwischen zwei Anfragen mehr als eine kurze Frist, und die erste
      // Kopie war frei, bevor der Test sie zählte.
      ohneLeser: const Duration(seconds: 2),
    );
    api = const Pipeline()
        .addMiddleware(anmeldungNoetig(konten, Absender()))
        .addHandler(abgleich.abzug);
    final erika = await konten.legeAn('erika', 'ein langes passwort');
    token = konten.meldeAn(erika.id, 'Rechner', 'x').token;
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<Response> frag() async => api(
    Request(
      'GET',
      Uri.parse('http://server/api/v1/abgleich/abzug'),
      headers: {'authorization': 'Bearer $token'},
    ),
  );

  int kopien() => ablage.listSync().length;

  /// Wartet, bis keine Kopie mehr liegt – statt einer festen Pause, die
  /// unter Last zu kurz sein kann.
  Future<void> bisFrei() async {
    final ende = DateTime.now().add(const Duration(seconds: 15));
    while (kopien() > 0) {
      if (DateTime.now().isAfter(ende)) fail('Kopie nicht freigegeben');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  test('gleichzeitig auf demselben Stand: eine Kopie für alle', () async {
    final antworten = await Future.wait([for (var i = 0; i < 8; i++) frag()]);
    expect(antworten.map((r) => r.statusCode), everyElement(200));
    expect(kopien(), 1);
    final inhalte = await Future.wait([
      for (final r in antworten) r.read().expand((b) => b).toList(),
    ]);
    expect(inhalte.map((b) => b.length).toSet(), {
      int.parse(antworten.first.headers['content-length']!),
    });
    await bisFrei();
  });

  test('mehr als zwei verschiedene zugleich: 503', () async {
    final b = (await bibliotheken.fuer(konten.alle().single.id)).bibliothek;
    final erste = await frag();
    // Eine Änderung später ist es ein anderer Stand.
    await b.db.customStatement(
      "INSERT INTO pv_aenderungen (tabelle, schluessel) VALUES ('x', '[1]')",
    );
    final zweite = await frag();
    await b.db.customStatement(
      "INSERT INTO pv_aenderungen (tabelle, schluessel) VALUES ('x', '[2]')",
    );
    final dritte = await frag();
    expect([erste.statusCode, zweite.statusCode], [200, 200]);
    expect(dritte.statusCode, 503);
    expect(kopien(), 2);
    await erste.read().drain<void>();
    await zweite.read().drain<void>();
    await bisFrei();
    expect((await frag()).statusCode, 200);
  });

  test('eine Antwort, die niemand liest, gibt ihre Kopie frei', () async {
    final r = await frag();
    expect(r.statusCode, 200);
    expect(kopien(), 1);
    await bisFrei();
  });

  // #485: Die Frist endete, sobald jemand der Antwort zuhörte – auch wenn
  // danach nichts mehr gelesen wurde.
  test('ein Leser, der nicht weiterliest, gibt die Kopie frei', () async {
    final b = (await bibliotheken.fuer(konten.alle().single.id)).bibliothek;
    final r1 = await frag();
    await b.db.customStatement(
      "INSERT INTO pv_aenderungen (tabelle, schluessel) VALUES ('x', '[1]')",
    );
    final r2 = await frag();
    final steht = [
      for (final r in [r1, r2]) r.read().listen((_) {})..pause(),
    ];
    addTearDown(() async {
      for (final s in steht) {
        await s.cancel();
      }
    });
    expect(kopien(), 2);
    await b.db.customStatement(
      "INSERT INTO pv_aenderungen (tabelle, schluessel) VALUES ('x', '[2]')",
    );
    expect((await frag()).statusCode, 503);

    await bisFrei();
    final weiter = await frag();
    expect(weiter.statusCode, 200);
    await weiter.read().drain<void>();
  });

  // #736: Die Kopie füllte eine knappe Platte, ohne dass jemand fragte.
  group('mit Speicherwächter', () {
    late Speicherwaechter speicher;
    var frei = 0;
    var messungen = 0;

    setUp(() async {
      speicher = Speicherwaechter(
        ordner,
        mindestFrei: 1000,
        messung: (_) async {
          messungen++;
          return Speicherstand(gesamt: 1 << 40, frei: frei);
        },
      );
      api = const Pipeline()
          .addMiddleware(anmeldungNoetig(konten, Absender()))
          .addHandler(
            Abgleichsapi(
              bibliotheken,
              abzugsordner: ablage,
              ohneLeser: const Duration(seconds: 2),
              speicher: speicher,
            ).abzug,
          );
    });

    test('zu wenig Platz: 507 mit Kennung, keine Kopie', () async {
      frei = 2000;
      await speicher.pruefe();
      final r = await frag();
      expect(r.statusCode, 507);
      final j = jsonDecode(await r.readAsString()) as Map;
      expect(j['kennung'], 'pv_abzug_kein_platz');
      expect(j['noetig'], greaterThan(1000));
      expect(j['fehler'], contains('Platz'));
      expect(kopien(), 0);
      expect(speicher.reserviert, 0);
    });

    test('genug Platz: zugesagt, danach neu gemessen', () async {
      frei = 1 << 30;
      await speicher.pruefe();
      final vorher = messungen;
      final r = await frag();
      expect(r.statusCode, 200);
      await r.read().drain<void>();
      // Die Kopie lag auf der Platte: Eine Messung zählt sie mit und
      // löst die Zusage ab.
      await Future<void>.delayed(Duration.zero);
      expect(messungen, greaterThan(vorher));
      expect(speicher.reserviert, 0);
    });

    test(
      'scheitert der Ordner für die Kopie, gilt die Zusage nicht mehr',
      () async {
        frei = 1 << 30;
        await speicher.pruefe();
        final ohneOrdner = const Pipeline()
            .addMiddleware(anmeldungNoetig(konten, Absender()))
            .addHandler(
              Abgleichsapi(
                bibliotheken,
                abzugsordner: Directory('${ordner.path}/fehlt/tief'),
                speicher: speicher,
              ).abzug,
            );
        int? status;
        try {
          final r = await ohneOrdner(
            Request(
              'GET',
              Uri.parse('http://server/api/v1/abgleich/abzug'),
              headers: {'authorization': 'Bearer $token'},
            ),
          );
          status = r.statusCode;
        } on FileSystemException {
          // Ob der Fehler als Antwort oder als Ausnahme ankommt, ist hier
          // gleich: Es zählt nur, was der Wächter noch hält.
        }
        expect(status, anyOf(isNull, greaterThanOrEqualTo(500)));
        expect(speicher.reserviert, 0);
      },
    );
  });

  test('wer zu Ende liest, bekommt alles', () async {
    final r = await frag();
    final laenge = int.parse(r.headers['content-length']!);
    var gelesen = 0;
    await for (final stueck in r.read()) {
      gelesen += stueck.length;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(gelesen, laenge);
  });
}
