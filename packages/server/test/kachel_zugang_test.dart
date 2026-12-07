import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Barrierefreiheit der Kacheln im Browser (#537): Eine Kachel war eine
/// Schaltfläche ohne Namen (das Bild darin hat `alt = ''`), die Auswahl
/// sagte nichts, und der Betrachter zeigte ein Bild ohne Text.
void main() {
  group('Zeilen der Schnittstelle', () {
    late Directory ordner;
    late Serverdatenbank sdb;
    late Kontodienst konten;
    late Bibliotheken bibliotheken;
    late Handler api;
    late Konto max;
    late String erikaToken;
    late String maxToken;
    late Bibliothek b;

    setUp(() async {
      ordner = await Directory.systemTemp.createTemp('pv_kachel_zugang_');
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
      max = await konten.legeAn('max', 'noch ein passwort');
      erikaToken = konten.meldeAn(erika.id, 'Rechner', 'x').token;
      maxToken = konten.meldeAn(max.id, 'Telefon', 'x').token;
      b = (await bibliotheken.fuer(erika.id)).bibliothek;
      await b.db
          .into(b.db.assets)
          .insert(
            AssetsCompanion.insert(
              id: 'a',
              originalFileName: 'a.jpg',
              relativePath: 'originals/a.jpg',
              checksum: 'c_a',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2026, 10, 1),
              importedAt: DateTime(2026, 10, 1),
              description: const Value('Oma am Hafen'),
              locationCity: const Value('Kiel'),
              latitude: const Value(54.3),
              longitude: const Value(10.1),
            ),
          );
    });

    tearDown(() async {
      await bibliotheken.schliesseAlle();
      sdb.schliesse();
      await ordner.delete(recursive: true);
    });

    Future<Map<String, Object?>> hole(
      String pfad,
      String token, {
      String methode = 'GET',
      Object? json,
    }) async {
      final r = await api(
        Request(
          methode,
          Uri.parse('http://server$pfad'),
          headers: {
            'authorization': 'Bearer $token',
            if (json != null) 'content-type': 'application/json',
          },
          body: json == null ? null : jsonEncode(json),
        ),
      );
      expect(r.statusCode, lessThan(300), reason: pfad);
      final text = await r.readAsString();
      return text.isEmpty
          ? const {}
          : (jsonDecode(text) as Map).cast<String, Object?>();
    }

    test('eigene Zeilen tragen Beschreibung und Ort in Worten', () async {
      final zeile =
          ((await hole('/api/v1/aufnahmen', erikaToken))['aufnahmen']! as List)
                  .single
              as Map;
      expect(zeile['beschreibung'], 'Oma am Hafen');
      expect(zeile['stadt'], 'Kiel');
      // Dieselben Schlüssel über den anderen Weg (aus AssetData).
      final angaben = await hole('/api/v1/aufnahmen/a/angaben', erikaToken);
      expect(angaben['stadt'], 'Kiel');
    });

    test('für andere Konten ohne Beschreibung, ohne Ortsfreigabe auch ohne '
        'Ort', () async {
      await hole(
        '/api/v1/befehle',
        erikaToken,
        methode: 'POST',
        json: {
          'art': 'albumAnlegen',
          'werte': {
            'albumId': 'urlaub',
            'name': 'Urlaub',
            'angelegtAm': '2026-10-17T10:00:00Z',
          },
        },
      );
      await hole(
        '/api/v1/befehle',
        erikaToken,
        methode: 'POST',
        json: {
          'art': 'albumFuellen',
          'werte': {
            'albumId': 'urlaub',
            'ids': ['a'],
          },
        },
      );
      Future<Map> zeile({required bool mitOrt}) async {
        await hole(
          '/api/v1/alben/urlaub/teilungen/${max.id}',
          erikaToken,
          methode: 'PUT',
          json: {'beitragen': false, 'mitOrt': mitOrt},
        );
        final id =
            ((await hole('/api/v1/geteilt', maxToken))['alben']! as List)
                    .cast<Map>()
                    .single['id']
                as String;
        return ((await hole('/api/v1/geteilt/$id', maxToken))['aufnahmen']!
                    as List)
                .single
            as Map;
      }

      final ohne = await zeile(mitOrt: false);
      expect(ohne.containsKey('beschreibung'), isFalse);
      expect(ohne.containsKey('stadt'), isFalse);
      final mit = await zeile(mitOrt: true);
      expect(mit.containsKey('beschreibung'), isFalse);
      expect(mit['stadt'], 'Kiel');
    });
  });

  group('Browser', () {
    late String app;
    late String texte;
    setUpAll(() {
      app = File('web/app.js').readAsStringSync();
      texte = File('web/texte.js').readAsStringSync();
    });

    String funktion(String name) {
      final beginn = app.indexOf(RegExp('(async )?function $name\\('));
      expect(beginn, isNonNegative, reason: name);
      final ende = app.indexOf(RegExp(r'\n(async )?function '), beginn + 1);
      return app.substring(beginn, ende < 0 ? app.length : ende);
    }

    test('jede Kachel hat einen Namen aus Art, Datum, Favorit, Ort und '
        'Beschreibung', () {
      final kachel = funktion('kachel');
      expect(kachel, contains("k.setAttribute('aria-label', kachelName(a));"));
      // Das Bild darin bleibt ohne Text – sonst hörte man alles zweimal.
      expect(kachel, contains("img.alt = '';"));
      final name = funktion('kachelName');
      for (final teil in [
        "t('Video')",
        "t('Live Photo')",
        "t('Foto')",
        'aufnahmedatumText(a, datumZeit)',
        "t('Favorit')",
        'a.stadt',
        'a.beschreibung',
      ]) {
        expect(name, contains(teil), reason: teil);
      }
      for (final d in ['Video', 'Live Photo', 'Foto', 'Favorit']) {
        expect(texte, contains("  '$d': '"), reason: d);
      }
    });

    test('beim Auswählen sagt aria-pressed, ob eine Kachel gewählt ist', () {
      final setze = funktion('setzeGewaehlt');
      expect(setze, contains("k.setAttribute('aria-pressed', String(an))"));
      expect(setze, contains("k.removeAttribute('aria-pressed')"));
      expect(setze, contains('waehltGerade()'));
      // Überall, wo sich die Auswahl einer Kachel ändert.
      expect(funktion('kachel'), contains('setzeGewaehlt(k, a);'));
      expect(funktion('schalteAuswahl'), contains('setzeGewaehlt(k, a);'));
      expect(
        funktion('zeichneAuswahl'),
        contains('setzeGewaehlt(liste.kacheln[i], a);'),
      );
      expect(
        app,
        isNot(contains("classList.toggle('gewaehlt', !!a && auswahl.has")),
      );
      // Beginnt oder endet das Auswählen, alle.
      final zeige = funktion('zeigeAuswahl');
      expect(
        zeige,
        contains(
          'liste.kacheln.forEach((k, i) => setzeGewaehlt(k, liste.aufnahmen[i]));',
        ),
      );
      expect(
        zeige,
        contains(
          "\$('auswaehlen').setAttribute('aria-pressed', String(auswahlModus));",
        ),
      );
    });

    test('der Betrachter gibt dem Bild die Beschreibung als Text', () {
      expect(funktion('oeffne'), contains('setzeBildtext(a, fremd);'));
      final text = funktion('setzeBildtext');
      expect(
        text,
        contains("bild.alt = (a.beschreibung || '').trim() || kachelName(a);"),
      );
      expect(text, contains('/beschreibungen?sprache=\${SPRACHE}'));
      expect(text, contains('d.beschreibung || d.kiBeschreibung'));
      // Wer weiterblättert, bekommt nicht den Text des vorigen Fotos.
      expect(text, contains('if (lauf !== bildtextLauf) return;'));
      // Nach dem Speichern gilt die neue.
      expect(
        funktion('beschreibungsfeld'),
        contains('beschreibungGesetzt(a, wert);'),
      );
      expect(funktion('beschreibungGesetzt'), contains('setzeBildtext(a'));
    });
  });
}
