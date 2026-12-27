import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/tus.dart';
import 'package:kern/abgleich/umzug.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';

/// Eine Bibliothek, die bisher nur auf einem Rechner lag, zieht auf den
/// Server (Stufe 2).
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late HttpServer server;
  late Konto erika;
  late Serververbindung v;
  late AppDatabase rechner;
  late Directory rechnerOrdner;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_umzug_');
    sdb = Serverdatenbank.imSpeicher();
    konten = Kontodienst(
      sdb,
      Tresorschluessel(List.filled(32, 2)),
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
    );
    bibliotheken = Bibliotheken(
      wurzel: Directory('${ordner.path}/bibliotheken'),
      eingang: Directory('${ordner.path}/eingang'),
      ruhe: const Duration(hours: 1),
    );
    server = await shelf_io.serve(
      baueApi(konten: konten, bibliotheken: bibliotheken),
      '127.0.0.1',
      0,
    );
    erika = await konten.legeAn('erika', 'ein langes passwort');
    v = Serververbindung(
      Uri.parse('http://127.0.0.1:${server.port}/'),
      konten.meldeAn(erika.id, 'Rechner', 'x').token,
    );

    // Die Bibliothek des Rechners: Datenbank, Originale, Miniaturen.
    rechnerOrdner = Directory('${ordner.path}/rechner/library');
    await rechnerOrdner.create(recursive: true);
    rechner = AppDatabase(
      NativeDatabase(File('${ordner.path}/rechner/library.sqlite')),
    );
    for (final id in ['a1', 'a2']) {
      await rechner
          .into(rechner.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/2025/01/$id.jpg',
              thumbnailRelativePath: Value('thumbnails/$id.jpg'),
              checksum: 'pruef-$id',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2025),
              importedAt: DateTime(2026),
            ),
          );
      await File('${rechnerOrdner.path}/originals/2025/01/$id.jpg')
          .create(recursive: true)
          .then((f) => f.writeAsBytes(utf8.encode('original $id')));
      await File('${rechnerOrdner.path}/thumbnails/$id.jpg')
          .create(recursive: true)
          .then((f) => f.writeAsBytes(utf8.encode('miniatur $id')));
    }
    await File('${rechnerOrdner.path}/.sperre').writeAsString('x');
    await rechner.fuehreAus(const BewertungSetzen(['a1'], 4));
    await rechner.fuehreAus(const PersonAnlegen('p1', 'Anna'));
    await rechner.fuehreAus(AlbumAnlegen('al1', 'Sommer', DateTime(2025, 7)));
    await rechner.fuehreAus(const AlbumFuellen('al1', ['a1', 'a2']));
  });

  tearDown(() async {
    v.schliesse();
    await rechner.close();
    await server.close(force: true);
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  test('alles kommt an, und ein Gerät liest die Bibliothek danach', () async {
    final staende = await Umzug(
      v,
      rechner,
      rechnerOrdner,
      tus: TusHochladen(v, stueck: 4096),
    ).laufe().toList();
    expect(staende.last.fertig, isTrue);
    expect(staende.last.gesamt, greaterThan(0));
    // Die Anzahl steht von Anfang an fest und zählt hoch – nicht „n von n“
    // mit dem, was bisher geschickt wurde.
    final anzahl = staende.first.dateienGesamt;
    expect(anzahl, greaterThan(1));
    expect(staende.first.dateienErledigt, 0);
    expect(staende.map((s) => s.dateienGesamt).toSet(), {anzahl});
    expect(staende[1].dateienErledigt, 1);
    expect(staende.last.dateienErledigt, anzahl);

    final b = (await bibliotheken.fuer(erika.id)).bibliothek;
    expect((await b.db.assetsByIds(['a1'])).single.rating, 4);
    expect(await b.db.select(b.db.people).get(), hasLength(1));
    expect(
      await b.pfade.absolute('originals/2025/01/a2.jpg').readAsString(),
      'original a2',
    );
    expect(
      await b.pfade.absolute('.sperre').exists(),
      isFalse,
      reason: 'versteckte Dateien gehören nicht zur Bibliothek',
    );
    expect(
      Directory(bibliotheken.wurzel.path)
          .listSync()
          .map((e) => e.path.split('/').last)
          .any((n) => n.startsWith('${erika.id}.vor-umzug-')),
      isTrue,
      reason: 'die leere Bibliothek ist beiseitegelegt, nicht gelöscht',
    );
    expect(
      Directory('${ordner.path}/eingang/${erika.id}.umzug').existsSync(),
      isFalse,
      reason: 'die Notizen zum Hochladen gehen nach dem Abschluss weg (#269)',
    );

    // Ein Gerät verbindet sich und liest, was der Rechner hatte.
    final datei = File('${ordner.path}/telefon/library.sqlite');
    await Abgleich.holeAbzug(v, datei);
    final telefon = AppDatabase(NativeDatabase(datei));
    expect(
      {
        for (final z in await telefon.select(telefon.albumAssets).get())
          z.assetId,
      },
      {'a1', 'a2'},
    );
    await telefon.close();

    // Ein zweiter Umzug in dieselbe, jetzt volle Bibliothek: nein.
    await expectLater(
      Umzug(v, rechner, rechnerOrdner).laufe().toList(),
      throwsA(isA<Serverfehler>().having((f) => f.status, 'status', 409)),
    );
  });

  test(
    'ein unterbrochener Umzug lädt nicht noch einmal, was schon da ist',
    () async {
      await v.schicke('api/v1/umzug/beginnen', const {});
      final datei = File('${rechnerOrdner.path}/originals/2025/01/a1.jpg');
      await TusHochladen(v).lade(datei, 'api/v1/umzug/hochladen', {
        'pfad': 'originals/2025/01/a1.jpg',
        'sha256': (await sha256.bind(datei.openRead()).first).toString(),
      });
      final hochgeladen = <String>[];
      final staende = <Umzugsstand>[];
      await for (final s in Umzug(v, rechner, rechnerOrdner).laufe()) {
        staende.add(s);
        if (s.datei != null) hochgeladen.add(s.datei!);
      }
      // Was schon da war, zählt als erledigt: eine Datei weniger geschickt,
      // und am Ende stehen trotzdem alle da.
      expect(hochgeladen, hasLength(staende.last.dateienGesamt - 1));
      expect(staende.last.dateienErledigt, staende.last.dateienGesamt);
      expect(hochgeladen, isNot(contains('originals/2025/01/a1.jpg')));
      expect(hochgeladen, contains('originals/2025/01/a2.jpg'));
    },
  );

  test('eine Datei mit falscher Prüfsumme wird nicht angenommen', () async {
    await v.schicke('api/v1/umzug/beginnen', const {});
    final datei = File('${rechnerOrdner.path}/thumbnails/a1.jpg');
    final kopf = await TusHochladen(v).lade(datei, 'api/v1/umzug/hochladen', {
      'pfad': 'thumbnails/a1.jpg',
      'sha256': '0' * 64,
    });
    expect(kopf['pv-ausgang'], 'failed');
    final stand = await v.hole('api/v1/umzug/stand');
    expect(stand['dateien'], isEmpty);
  });

  test('ein Umzug zählt zur Grenze des Kontos (#719)', () async {
    await v.schicke('api/v1/umzug/beginnen', const {});
    final erste = File('${rechnerOrdner.path}/originals/2025/01/a1.jpg');
    final kopf = await TusHochladen(v).lade(erste, 'api/v1/umzug/hochladen', {
      'pfad': 'originals/2025/01/a1.jpg',
      'sha256': (await sha256.bind(erste.openRead()).first).toString(),
    });
    expect(kopf['pv-ausgang'], 'imported');
    // Neu gemessen zählt, was der Umzug schon hochgeladen hat – er liegt
    // neben dem Kontoordner.
    final belegungen = bibliotheken.belegungen!..vergiss(erika.id);
    final stand = await belegungen.stand(erika.id, frist: Duration.zero);
    expect(stand.belegt, greaterThanOrEqualTo(await erste.length()));
    konten.setzeKontingent(erika.id, stand.belegt + 1);
    final zweite = File('${rechnerOrdner.path}/originals/2025/01/a2.jpg');
    await expectLater(
      TusHochladen(v).lade(zweite, 'api/v1/umzug/hochladen', {
        'pfad': 'originals/2025/01/a2.jpg',
      }),
      throwsA(
        isA<Serverfehler>()
            .having((f) => f.status, 'status', 507)
            .having((f) => f.text, 'text', contains('pv_kontingent_voll')),
      ),
    );
  });

  group('ein abgebrochener Umzug (#702)', () {
    Future<void> ladeEinenHoch() async {
      await v.schicke('api/v1/umzug/beginnen', const {});
      final datei = File('${rechnerOrdner.path}/originals/2025/01/a1.jpg');
      final kopf = await TusHochladen(v).lade(datei, 'api/v1/umzug/hochladen', {
        'pfad': 'originals/2025/01/a1.jpg',
        'sha256': (await sha256.bind(datei.openRead()).first).toString(),
      });
      expect(kopf['pv-ausgang'], 'imported');
    }

    Directory zwischen() =>
        Directory('${bibliotheken.wurzel.path}/${erika.id}.umzug');
    Directory notizen() =>
        Directory('${ordner.path}/eingang/${erika.id}.umzug');

    Future<void> legeFotoAn() async {
      final db = (await bibliotheken.fuer(erika.id)).bibliothek.db;
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: 'vom-telefon',
              originalFileName: 'IMG_1.jpg',
              relativePath: 'originals/2026/01/IMG_1.jpg',
              checksum: 'pruef-telefon',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2026),
              importedAt: DateTime(2026),
            ),
          );
    }

    test('lässt sich verwerfen, die Bibliothek bleibt', () async {
      await ladeEinenHoch();
      expect(zwischen().existsSync(), isTrue);
      final bibliothek = Directory('${bibliotheken.wurzel.path}/${erika.id}');
      expect(bibliothek.existsSync(), isTrue);

      final r = await v.anfrage('DELETE', 'api/v1/umzug');
      expect(r.statusCode, 200);
      final j = jsonDecode(r.body) as Map;
      expect(j['verworfen'], isTrue);
      expect(j['bytes'], greaterThan(0));
      expect(zwischen().existsSync(), isFalse);
      expect(notizen().existsSync(), isFalse);
      expect(bibliothek.existsSync(), isTrue, reason: 'nie die Bibliothek');
      expect((await v.hole('api/v1/umzug/stand'))['dateien'], isEmpty);

      // Ein zweites Mal, wie der Rechner beim Verbinden: nichts mehr da.
      expect(await Umzug.verwerfe(v), isFalse);

      // Und ein neuer Umzug geht danach ganz durch.
      final staende = await Umzug(v, rechner, rechnerOrdner).laufe().toList();
      expect(staende.last.fertig, isTrue);
    });

    test(
      'was nach dem Verwerfen noch ankommt, legt ihn nicht wieder an',
      () async {
        await v.schicke('api/v1/umzug/beginnen', const {});
        await bibliotheken.verwirfUmzug(erika.id, grund: 'Probe');
        final datei = File('${rechnerOrdner.path}/thumbnails/a1.jpg');
        final kopf = await TusHochladen(
          v,
        ).lade(datei, 'api/v1/umzug/hochladen', {'pfad': 'thumbnails/a1.jpg'});
        expect(kopf['pv-ausgang'], 'failed');
        expect(zwischen().existsSync(), isFalse);
      },
    );

    test('in einer Bibliothek, die nicht mehr leer ist, verwirft ihn '
        'abschliessen und beginnen gleich mit', () async {
      await ladeEinenHoch();
      await legeFotoAn();
      final r = await v.anfrage('POST', 'api/v1/umzug/abschliessen');
      expect(r.statusCode, 409);
      expect((jsonDecode(r.body) as Map)['code'], 'pv_umzug_nicht_leer');
      expect(zwischen().existsSync(), isFalse);
      expect(notizen().existsSync(), isFalse);
      final b = (await bibliotheken.fuer(erika.id)).bibliothek;
      expect(await b.db.assetById('vom-telefon'), isNotNull);

      // Was ein älterer Rechner noch anlegte, räumt beginnen weg.
      Directory('${zwischen().path}/library').createSync(recursive: true);
      final neu = await v.anfrage('POST', 'api/v1/umzug/beginnen');
      expect(neu.statusCode, 409);
      expect(zwischen().existsSync(), isFalse);
    });

    test(
      'der Rechner verwirft ihn, wenn er statt umzuziehen verbindet',
      () async {
        await ladeEinenHoch();
        expect(await Umzug.verwerfe(v), isTrue);
        expect(zwischen().existsSync(), isFalse);
      },
    );

    test('geht mit, wenn das Konto entfernt wird', () async {
      await ladeEinenHoch();
      await bibliotheken.legeBeiseite(erika.id);
      expect(zwischen().existsSync(), isFalse);
      expect(notizen().existsSync(), isFalse);
    });

    test('der Takt verwirft, was nie mehr fertig wird – und nur das', () async {
      await ladeEinenHoch();
      final ohneKonto = Directory(
        '${bibliotheken.wurzel.path}/00000000-0000-4000-8000-000000000000.umzug',
      )..createSync(recursive: true);
      final eingangOhneUmzug = Directory(
        '${ordner.path}/eingang/11111111-1111-4111-8111-111111111111.umzug',
      )..createSync(recursive: true);
      final ids = {erika.id, '11111111-1111-4111-8111-111111111111'};

      // Frisch und die Bibliothek leer: Er läuft noch.
      expect(await bibliotheken.raeumeUmzuegeAuf(gibtEs: ids.contains), 2);
      expect(ohneKonto.existsSync(), isFalse);
      expect(eingangOhneUmzug.existsSync(), isFalse);
      expect(zwischen().existsSync(), isTrue);

      // Einen Monat ohne Änderung: weg.
      expect(
        await bibliotheken.raeumeUmzuegeAuf(
          gibtEs: ids.contains,
          jetzt: DateTime.now().add(const Duration(days: 31)),
        ),
        1,
      );
      expect(zwischen().existsSync(), isFalse);

      // Ein Foto vom Telefon: Der Umzug wird nie mehr fertig.
      await ladeEinenHoch();
      await legeFotoAn();
      expect(await bibliotheken.raeumeUmzuegeAuf(gibtEs: ids.contains), 1);
      expect(zwischen().existsSync(), isFalse);
      expect(
        Directory('${bibliotheken.wurzel.path}/${erika.id}').existsSync(),
        isTrue,
      );
    });

    test('Gesundheit und Kontenliste nennen ihn mit Grösse, nur der '
        'Verwalter verwirft fremde', () async {
      await ladeEinenHoch();
      final liste = await v.hole('api/v1/konten');
      final eintrag = (liste['konten']! as List).cast<Map>().single;
      expect((eintrag['umzug'] as Map)['bytes'], greaterThan(0));

      Gesundheit pruefung(Duration spaeter) => Gesundheit(
        konten: konten,
        bibliotheken: bibliotheken,
        uhr: () => DateTime.now().add(spaeter),
      );
      final frisch = await pruefung(Duration.zero).pruefe();
      final f = (frisch['bereiche']! as Map)['umzuege'] as Map;
      expect(f['stufe'], 'ok', reason: 'ein laufender Umzug ist kein Fehler');
      expect(f['anzahl'], 1);
      final alt = await pruefung(const Duration(days: 2)).pruefe();
      final a = (alt['bereiche']! as Map)['umzuege'] as Map;
      expect(a['stufe'], 'warnung');
      expect(((a['reste'] as List).single as Map)['konto'], 'erika');
      final ohneNamen = await pruefung(
        const Duration(days: 2),
      ).pruefe(ausfuehrlich: false);
      expect(
        ((ohneNamen['bereiche']! as Map)['umzuege'] as Map).containsKey(
          'reste',
        ),
        isFalse,
      );

      final max = await konten.legeAn('max', 'ein langes passwort');
      final w = Serververbindung(
        v.basis,
        konten.meldeAn(max.id, 'Telefon', 'x').token,
      );
      final nein = await w.anfrage('DELETE', 'api/v1/konten/${erika.id}/umzug');
      w.schliesse();
      expect(nein.statusCode, 403);
      expect(zwischen().existsSync(), isTrue);

      final ja = await v.anfrage('DELETE', 'api/v1/konten/${erika.id}/umzug');
      expect(ja.statusCode, 200);
      expect(zwischen().existsSync(), isFalse);
      final danach = await v.hole('api/v1/konten');
      expect(
        (danach['konten']! as List).cast<Map>().every(
          (k) => k['umzug'] == null,
        ),
        isTrue,
      );
    });
  });

  test('ein alter Umzugseingang geht beim Öffnen weg – nur ohne laufenden '
      'Umzug', () async {
    // Bis 3.50.2 blieb er für immer liegen (#269).
    await bibliotheken.schliesseAlle();
    final rest = Directory('${ordner.path}/eingang/${erika.id}.umzug');
    File('${rest.path}/a.json')
      ..createSync(recursive: true)
      ..writeAsStringSync('{}');
    final zwischen = Directory('${bibliotheken.wurzel.path}/${erika.id}.umzug')
      ..createSync(recursive: true);

    await bibliotheken.fuer(erika.id);
    expect(rest.existsSync(), isTrue, reason: 'ein Umzug läuft noch');

    await bibliotheken.schliesseAlle();
    zwischen.deleteSync(recursive: true);
    await bibliotheken.fuer(erika.id);
    expect(rest.existsSync(), isFalse);
  });
}
