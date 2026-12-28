import 'dart:convert';
import 'dart:io';

import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Fotorituale (#725): Das Ritual eines Albums kommt mit dem Album in den
/// Browser, der es dann als Reihe zeigt. Angelegt wird es in der Handy-App;
/// hier genügt der Befehl, den sie schickt.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Bibliotheken bibliotheken;
  late Handler api;
  late String token;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_rituale_');
    sdb = Serverdatenbank.imSpeicher();
    final konten = Kontodienst(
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
    api = baueApi(konten: konten, bibliotheken: bibliotheken);
    final konto = await konten.legeAn('besitzer', 'ein langes passwort');
    token = konten.meldeAn(konto.id, 'Telefon', 'x').token;
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<Response> frag(String methode, String pfad, {Object? inhalt}) =>
      Future.value(
        api(
          Request(
            methode,
            Uri.parse('http://fotos.example$pfad'),
            headers: {
              'authorization': 'Bearer $token',
              if (inhalt != null) 'content-type': 'application/json',
            },
            body: inhalt == null ? null : jsonEncode(inhalt),
          ),
        ),
      );

  Future<Map<String, Object?>> jsonAus(Response r) async =>
      (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();

  Future<Response> befehl(String art, Map<String, Object?> werte) =>
      frag('POST', '/api/v1/befehle', inhalt: {'art': art, 'werte': werte});

  Future<Map<String, Object?>> albumAusListe(String id) async {
    final alben =
        (await jsonAus(await frag('GET', '/api/v1/alben')))['alben'] as List;
    return (alben.cast<Map<String, Object?>>()).singleWhere(
      (a) => a['id'] == id,
    );
  }

  test('das Ritual kommt mit dem Album – in der Liste und im Album', () async {
    expect(
      (await befehl('albumAnlegen', {
        'albumId': 'fenster',
        'name': 'Blick aus dem Fenster',
        'angelegtAm': '2026-12-06T09:00:00Z',
      })).statusCode,
      200,
    );
    // Ohne Ritual fehlt der Eintrag ganz.
    expect((await albumAusListe('fenster')).containsKey('ritual'), isFalse);

    final r = await befehl('albumRitualSetzen', {
      'albumId': 'fenster',
      'ritual': {
        'rhythmus': 'woche',
        'wochentage': [7],
        'stunde': 10,
        'minute': 0,
      },
    });
    expect(r.statusCode, 200, reason: await r.readAsString());

    const erwartet = {
      'rhythmus': 'woche',
      'wochentage': [7],
      'stunde': 10,
      'minute': 0,
    };
    expect((await albumAusListe('fenster'))['ritual'], erwartet);
    final album = await jsonAus(await frag('GET', '/api/v1/alben/fenster'));
    expect((album['album'] as Map)['ritual'], erwartet);

    // Beendet: Das Album bleibt, das Ritual ist weg.
    await befehl('albumRitualSetzen', {'albumId': 'fenster', 'ritual': null});
    final danach = await jsonAus(await frag('GET', '/api/v1/alben/fenster'));
    expect((danach['album'] as Map).containsKey('ritual'), isFalse);
    expect((danach['album'] as Map)['name'], 'Blick aus dem Fenster');
  });

  test('ein kaputtes Ritual nimmt der Server nicht an', () async {
    await befehl('albumAnlegen', {
      'albumId': 'fenster',
      'name': 'Fenster',
      'angelegtAm': '2026-12-06T09:00:00Z',
    });
    final r = await befehl('albumRitualSetzen', {
      'albumId': 'fenster',
      'ritual': {'rhythmus': 'woche', 'wochentage': <int>[], 'stunde': 10},
    });
    expect(r.statusCode, isNot(200));
    expect((await albumAusListe('fenster')).containsKey('ritual'), isFalse);
  });

  test('der Browser zeigt das Album als Reihe mit Datum', () {
    // Am Quelltext wie in web_ablaeufe_test.dart: Ein Browser läuft hier
    // nicht.
    final app = File('web/app.js').readAsStringSync();
    final texte = File('web/texte.js').readAsStringSync();
    final css = File('web/app.css').readAsStringSync();
    final beginn = app.indexOf('async function zeigeAlbum(');
    final album = app.substring(
      beginn,
      app.indexOf(RegExp(r'\n(async )?function '), beginn + 1),
    );
    expect(album, contains('d.album.ritual'));
    expect(album, contains('ritual: !!ritual'));
    expect(app, contains("el('span', 'ritualdatum'"));
    expect(app, contains("classList.toggle('ritualreihe', !!liste.ritual)"));
    expect(css, contains('#raster.ritualreihe'));
    // Jeder Text der Reihe auch auf Englisch.
    final ritualtexte = RegExp(r"t\('(Fotoritual:[^']*)'").allMatches(app);
    expect(ritualtexte, hasLength(4));
    for (final m in ritualtexte) {
      expect(texte, contains("'${m[1]}':"), reason: m[1]);
    }
  });
}
