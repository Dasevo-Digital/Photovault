import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Halbe Uploads, die nicht mehr weitergehen (#703): Bis 3.89 räumte der
/// Server sie nur beim Start weg und erst nach sieben Tagen. Im Browser
/// abgebrochene Videos lagen so als halbe Dateien im Eingang, und bei fast
/// voller Platte fand jeder neue Versuch noch weniger Platz.
void main() {
  late Directory ordner;
  late Directory eingang;
  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_tus_rest_');
    eingang = Directory(p.join(ordner.path, 'eingang'));
  });
  tearDown(() => ordner.deleteSync(recursive: true));

  const tus = {'tus-resumable': '1.0.0'};

  Hochladen hochlader({Speicherwaechter? speicher}) => Hochladen(
    eingang,
    null,
    abschluss: (datei, _) async {
      await datei.delete();
      return {'ausgang': 'imported'};
    },
    speicher: speicher,
  );

  Future<String> lege(Hochladen h, {int laenge = 10}) async {
    final angelegt = await h.anlegen(
      Request(
        'POST',
        Uri.parse('http://s/api/v1/hochladen'),
        headers: {
          ...tus,
          'upload-length': '$laenge',
          'upload-metadata': 'pfad ${base64.encode(utf8.encode('a/b.jpg'))}',
        },
      ),
    );
    return p.basename(angelegt.headers['location']!);
  }

  Request stueck(String id, int ab, Object koerper) => Request(
    'PATCH',
    Uri.parse('http://s/api/v1/hochladen/$id'),
    headers: {
      ...tus,
      'content-type': 'application/offset+octet-stream',
      'upload-offset': '$ab',
    },
    body: koerper,
  );

  Future<int> stand(Hochladen h, String id) async => (await h.stand(
    Request('HEAD', Uri.parse('http://s/api/v1/hochladen/$id'), headers: tus),
    id,
  )).statusCode;

  test('ein halber Upload bleibt zwei Tage, dann geht er weg', () async {
    final h = hochlader();
    final id = await lege(h);
    expect((await h.anhaengen(stueck(id, 0, [1, 2, 3]), id)).statusCode, 204);

    final jetzt = DateTime.now();
    expect(await h.raeumeAuf(jetzt: jetzt.add(const Duration(days: 1))), 0);
    expect(await stand(h, id), 200, reason: 'er kann noch weitergehen');

    expect(await h.raeumeAuf(jetzt: jetzt.add(const Duration(days: 3))), 1);
    expect(await stand(h, id), 404);
    expect(eingang.listSync(), isEmpty);
  });

  test('bei knappem Speicher genügen zwölf Stunden', () async {
    final s = Speicherwaechter(
      ordner,
      messung: (_) async => const Speicherstand(
        gesamt: 1000 * 1000 * 1000 * 1000,
        frei: 5 * 1000 * 1000 * 1000,
      ),
    );
    await s.pruefe();
    expect(s.stufe, Speicherstufe.knapp);
    final h = hochlader(speicher: s);
    final id = await lege(h);
    await h.anhaengen(stueck(id, 0, [1, 2, 3]), id);
    expect(
      await h.raeumeAuf(jetzt: DateTime.now().add(const Duration(hours: 13))),
      1,
    );
    expect(await stand(h, id), 404);
  });

  test('was gerade läuft, bleibt – auch wenn es alt aussieht', () async {
    final h = hochlader();
    final id = await lege(h);
    final koerper = StreamController<List<int>>();
    final patch = h.anhaengen(stueck(id, 0, koerper.stream), id);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(
      await h.raeumeAuf(jetzt: DateTime.now().add(const Duration(days: 3))),
      0,
    );
    koerper.add(List.filled(10, 7));
    await koerper.close();
    expect((await patch).headers['pv-ausgang'], 'imported');
  });

  test('ein Teil ohne Angaben und der Ordner eines abgebrochenen Imports '
      'gehen auch', () async {
    eingang.createSync(recursive: true);
    final teil = File(
      p.join(eingang.path, '22222222-2222-4222-8222-222222222222.teil'),
    )..writeAsBytesSync([1, 2, 3]);
    final import = Directory(
      p.join(eingang.path, '33333333-3333-4333-8333-333333333333'),
    )..createSync();
    File(p.join(import.path, 'IMG_1.jpg')).writeAsBytesSync([1]);
    final fremd = File(p.join(eingang.path, 'notiz.txt'))
      ..writeAsStringSync('x');

    final h = hochlader();
    expect(await h.raeumeAuf(), 1, reason: 'der Ordner sofort');
    expect(import.existsSync(), isFalse);
    expect(teil.existsSync(), isTrue, reason: 'der Teil erst nach der Frist');
    expect(
      await h.raeumeAuf(jetzt: DateTime.now().add(const Duration(days: 3))),
      1,
    );
    expect(teil.existsSync(), isFalse);
    expect(fremd.existsSync(), isTrue);
  });

  test('der Takt des Papierkorbs räumt die Uploads aller Konten', () async {
    final sdb = Serverdatenbank.imSpeicher();
    final konten = Kontodienst(
      sdb,
      Tresorschluessel(List.filled(32, 5)),
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
    );
    final bibliotheken = Bibliotheken(
      wurzel: Directory(p.join(ordner.path, 'bibliotheken')),
      eingang: eingang,
      ruhe: const Duration(hours: 1),
      selbst: const {},
    );
    try {
      final erika = await konten.legeAn('erika', 'ein langes passwort');
      final h = (await bibliotheken.fuer(erika.id)).hochladen;
      final id = await lege(h);
      await h.anhaengen(stueck(id, 0, [1, 2, 3]), id);

      await Papierkorbablauf(
        konten: konten,
        bibliotheken: bibliotheken,
        uhr: () => DateTime.now().add(const Duration(days: 3)),
      ).pruefe();
      expect(await stand(h, id), 404);
    } finally {
      await bibliotheken.schliesseAlle();
      sdb.schliesse();
    }
  });
}
