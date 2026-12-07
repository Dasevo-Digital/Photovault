import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Die KI-Beschreibung als eigene übernehmen (#541), im Browser: einzeln
/// im Betrachter, für eine Auswahl über den Server. Nur die eigene
/// Beschreibung geht in XMP, Export, Fotobuch und Sicherung.
///
/// Dazu, was der Betrachter einem Bildschirmleser sagt (#537): die eigene
/// Beschreibung, sonst die KI-Beschreibung.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Handler api;
  late String token;
  late Bibliothek b;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_ki_beschreibung_');
    sdb = Serverdatenbank.imSpeicher();
    konten = Kontodienst(
      sdb,
      Tresorschluessel(List.filled(32, 5)),
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
    );
    bibliotheken = Bibliotheken(
      wurzel: Directory('${ordner.path}/bibliotheken'),
      eingang: Directory('${ordner.path}/eingang'),
      ruhe: const Duration(hours: 1),
    );
    api = baueApi(konten: konten, bibliotheken: bibliotheken);
    final erika = await konten.legeAn('erika', 'ein langes passwort');
    token = konten.meldeAn(erika.id, 'Rechner', 'x').token;
    b = (await bibliotheken.fuer(erika.id)).bibliothek;
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<Response> frag(String pfad, {Object? json}) async => api(
    Request(
      json == null ? 'GET' : 'POST',
      Uri.parse('http://server$pfad'),
      headers: {
        'authorization': 'Bearer $token',
        if (json != null) 'content-type': 'application/json',
      },
      body: json == null ? null : jsonEncode(json),
    ),
  );

  Future<Map<String, Object?>> jsonAus(Response r) async =>
      (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();

  Future<void> aufnahme(
    String id, {
    String? eigene,
    String? ki,
    String? kiDe,
    bool gesperrt = false,
  }) => b.db
      .into(b.db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'c_$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2026, 10, 1),
          importedAt: DateTime(2026, 10, 1),
          description: Value(eigene),
          aiCaption: Value(ki),
          aiCaptionDe: Value(kiDe),
          isLocked: Value(gesperrt),
        ),
      );

  Future<String?> beschreibung(String id) async =>
      (await b.db.assetById(id))!.description;

  test(
    'übernimmt, wo keine eigene steht – in der Sprache der Oberfläche',
    () async {
      await aufnahme('a', ki: 'A dog on a beach', kiDe: 'Ein Hund am Strand');
      await aufnahme('b', ki: 'A red car');
      await aufnahme('c', eigene: 'Bello im Urlaub', kiDe: 'Ein Hund');
      await aufnahme('d', eigene: '   ', kiDe: 'Ein Baum');
      await aufnahme('e');
      await aufnahme('f', kiDe: 'Gesperrt', gesperrt: true);
      final stand = await b.protokoll.stand();

      final r = await frag(
        '/api/v1/aufnahmen/ki-beschreibungen',
        json: {
          'ids': ['a', 'b', 'c', 'd', 'e', 'f', 'gibts-nicht'],
          'sprache': 'de',
        },
      );
      expect(r.statusCode, 200);
      final d = await jsonAus(r);
      expect(
        {
          for (final u in (d['uebernommen']! as List).cast<Map>())
            u['id']: u['beschreibung'],
        },
        {
          'a': 'Ein Hund am Strand',
          // Noch nicht übersetzt: die englische, wie der Betrachter sie zeigt.
          'b': 'A red car',
          'd': 'Ein Baum',
        },
      );
      expect(d['vorhanden'], 1);
      expect(d['ohne'], 3, reason: 'e ohne KI, f gesperrt, eine unbekannt');

      expect(await beschreibung('a'), 'Ein Hund am Strand');
      expect(await beschreibung('b'), 'A red car');
      expect(await beschreibung('c'), 'Bello im Urlaub', reason: 'bleibt');
      expect(await beschreibung('d'), 'Ein Baum');
      expect(await beschreibung('e'), isNull);
      expect(await beschreibung('f'), isNull);
      // Als Änderung im Protokoll: Die Geräte erfahren es beim Abgleich.
      expect(await b.protokoll.stand(), greaterThan(stand));

      // Ein zweites Mal ändert nichts mehr.
      final noch = await jsonAus(
        await frag(
          '/api/v1/aufnahmen/ki-beschreibungen',
          json: {
            'ids': ['a', 'b'],
            'sprache': 'en',
          },
        ),
      );
      expect(noch['uebernommen'], isEmpty);
      expect(noch['vorhanden'], 2);
      expect(await beschreibung('a'), 'Ein Hund am Strand');
    },
  );

  test('auf Englisch die englische Fassung', () async {
    await aufnahme('a', ki: 'A dog on a beach', kiDe: 'Ein Hund am Strand');
    final d = await jsonAus(
      await frag(
        '/api/v1/aufnahmen/ki-beschreibungen',
        json: {
          'ids': ['a'],
          'sprache': 'en',
        },
      ),
    );
    expect((d['uebernommen']! as List).single, {
      'id': 'a',
      'beschreibung': 'A dog on a beach',
    });
  });

  test('ohne brauchbare Kennungen: 400', () async {
    for (final k in [
      <String, Object?>{},
      {'ids': <String>[]},
      {
        'ids': [1, 2],
      },
      {'ids': List.filled(5001, 'x')},
    ]) {
      expect(
        (await frag('/api/v1/aufnahmen/ki-beschreibungen', json: k)).statusCode,
        400,
        reason: '$k',
      );
    }
  });

  test('für den Betrachter: eigene und KI-Beschreibung', () async {
    await aufnahme('a', ki: 'A dog', kiDe: 'Ein Hund');
    await aufnahme('c', eigene: 'Bello', ki: 'A dog');
    await aufnahme('f', eigene: 'Geheim', gesperrt: true);
    expect(await jsonAus(await frag('/api/v1/aufnahmen/a/beschreibungen')), {
      'beschreibung': null,
      'kiBeschreibung': 'Ein Hund',
    });
    expect(
      await jsonAus(
        await frag('/api/v1/aufnahmen/a/beschreibungen?sprache=en'),
      ),
      {'beschreibung': null, 'kiBeschreibung': 'A dog'},
    );
    expect(
      (await jsonAus(
        await frag('/api/v1/aufnahmen/c/beschreibungen'),
      ))['beschreibung'],
      'Bello',
    );
    expect((await frag('/api/v1/aufnahmen/f/beschreibungen')).statusCode, 404);
    // Und angaben sagt dasselbe wie bisher.
    expect(
      (await jsonAus(
        await frag('/api/v1/aufnahmen/a/angaben'),
      ))['kiBeschreibung'],
      'Ein Hund',
    );
  });

  group('Browser', () {
    late String app;
    setUpAll(() => app = File('web/app.js').readAsStringSync());

    String funktion(String name) {
      final beginn = app.indexOf(RegExp('(async )?function $name\\('));
      expect(beginn, isNonNegative, reason: name);
      final ende = app.indexOf(RegExp(r'\n(async )?function '), beginn + 1);
      return app.substring(beginn, ende < 0 ? app.length : ende);
    }

    test('der Knopf schreibt sie ins Feld, setzt den Fokus, speichert wie '
        'sonst', () {
      final knopf = funktion('kiUebernehmenKnopf');
      expect(knopf, contains("t('Als Beschreibung übernehmen')"));
      final setzen = knopf.indexOf('text.value = ki;');
      expect(setzen, isNonNegative);
      // Erst nachfragen, wenn eine andere eigene dasteht.
      expect(knopf.indexOf('confirm('), lessThan(setzen));
      // Das Feld erfährt es wie von einer Eingabe – Speichern-Knopf,
      // Entwurf und das automatische Speichern beim Verlassen (#462).
      expect(knopf, contains("text.dispatchEvent(new Event('input'));"));
      expect(knopf, contains('text.focus();'));
      expect(knopf, isNot(contains('beschreibungSetzen')));
      expect(
        funktion('zeigeAngaben'),
        contains('kiUebernehmenKnopf(beschreibung, d.kiBeschreibung)'),
      );
    });

    test('für die Auswahl über den Server, mit der Sprache', () {
      final html = File('web/index.html').readAsStringSync();
      expect(html, contains('id="auswahl-ki-beschreibung"'));
      final start = app.indexOf(
        "\$('auswahl-ki-beschreibung').addEventListener('click'",
      );
      expect(start, isNonNegative);
      final klick = app.substring(start, app.indexOf('\n});', start));
      expect(klick, contains("'/api/v1/aufnahmen/ki-beschreibungen'"));
      expect(klick, contains('sprache: SPRACHE'));
      expect(klick, contains('await eingabenFreigeben()'));
      // Nicht im Papierkorb.
      expect(app, contains("'auswahl-link', 'auswahl-ki-beschreibung']"));
    });

    test('die neuen Texte gibt es auch auf Englisch', () {
      final texte = File('web/texte.js').readAsStringSync();
      final html = File('web/index.html').readAsStringSync();
      final knopf = RegExp(
        r'<button id="auswahl-ki-beschreibung"[^>]*title="([^"]+)"[^>]*>.*?</svg>([^<]+)</button>',
      ).firstMatch(html)!;
      for (final d in {
        knopf[1]!,
        knopf[2]!,
        for (final m in RegExp(r"(?<![\w$.])t\('([^']+)'").allMatches(
          funktion('kiUebernehmenKnopf') +
              app.substring(
                app.indexOf("\$('auswahl-ki-beschreibung')"),
                app.indexOf("\$('auswahl-archiv').addEventListener"),
              ),
        ))
          m[1]!,
      }) {
        expect(texte, contains("  '$d': '"), reason: d);
      }
    });
  });
}
