import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:image/image.dart' as img;
import 'package:kern/abgleich/tus.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';

/// In Fotos zurückgesetzt (#779): Die Handy-Sicherung macht im
/// Variantenstapel das Original wieder zur Hauptversion, über
/// `POST /api/v1/hauptversion` – nur im eigenen Konto, nur in einem
/// Variantenstapel und nie bei Gesperrtem oder Gelöschtem.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late HttpServer server;
  late Konto erika;
  late Serververbindung telefon;

  Serververbindung verbinde(Konto k) => Serververbindung(
    Uri.parse('http://127.0.0.1:${server.port}/'),
    konten.meldeAn(k.id, 'Telefon', 'x').token,
  );

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_hauptversion_');
    sdb = Serverdatenbank.imSpeicher();
    konten = Kontodienst(
      sdb,
      Tresorschluessel(List.filled(32, 1)),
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
    telefon = verbinde(erika);
  });

  tearDown(() async {
    telefon.schliesse();
    await server.close(force: true);
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<AppDatabase> db() async =>
      (await bibliotheken.fuer(erika.id)).bibliothek.db;

  var n = 0;
  File bild(int rot) {
    final b = img.Image(width: 32, height: 24);
    img.fill(b, color: img.ColorRgb8(rot, 90, 200 - rot));
    return File('${ordner.path}/bild-${n++}.jpg')
      ..writeAsBytesSync(img.encodeJpg(b));
  }

  /// Ein Foto vom Telefon und seine Bearbeitung aus der Fotos-App, wie die
  /// Sicherung sie schickt (#271): Die Aufnahme trägt danach die
  /// Bearbeitung, das Original liegt als Variante dahinter.
  Future<({String aufnahme, String original, String von, String auf})>
  bearbeitetesFoto(int rot) async {
    final tus = TusHochladen(telefon);
    final aufnahme = (await tus.lade(bild(rot), 'api/v1/hochladen', {
      'filename': 'IMG_$rot.JPG',
      'quelle': 'kamerarolle',
    }))['pv-aufnahme']!;
    final d = await db();
    final auf = (await d.assetById(aufnahme))!.checksum;
    final r = await tus.lade(bild(rot + 100), 'api/v1/hochladen', {
      'filename': 'IMG_${rot}_bearbeitet.jpg',
      'quelle': 'kamerarolle',
      'bearbeitungVon': auf,
    });
    expect(r['pv-aufnahme'], aufnahme);
    final oben = (await d.assetById(aufnahme))!;
    expect(oben.stackId, startsWith('variante:'));
    final original = (await d.assetsInStack(
      oben.stackId!,
    )).singleWhere((a) => a.id != aufnahme);
    expect(original.checksum, auf);
    return (
      aufnahme: aufnahme,
      original: original.id,
      von: oben.checksum,
      auf: auf,
    );
  }

  Future<String?> zurueck(Serververbindung v, String von, String auf) async =>
      (await v.schicke('api/v1/hauptversion', {
            'von': von,
            'auf': auf,
          }))['aufnahme']
          as String?;

  Future<String> oben(String id) async {
    final d = await db();
    final stapel = (await d.assetById(id))!.stackId!;
    return (await d.assetsInStack(
      stapel,
    )).singleWhere((a) => a.isStackCover).id;
  }

  test('meldet die Fähigkeit in /api/v1/zustand', () async {
    final z = await telefon.hole('api/v1/zustand');
    expect((z['funktionen'] as Map)['hauptversion'], 1);
  });

  test(
    'das Original wird wieder Hauptversion, mit Favorit und Abgleich',
    () async {
      final f = await bearbeitetesFoto(20);
      final d = await db();
      await d.fuehreAus(FavoritSetzen([f.aufnahme], true));
      final protokoll = (await bibliotheken.fuer(
        erika.id,
      )).bibliothek.protokoll;
      final vorher = await protokoll.stand();

      expect(await zurueck(telefon, f.von, f.auf), f.original);
      expect(await oben(f.aufnahme), f.original);
      // Wie „Hauptversion wählen“ in den Apps: Der Favorit zieht mit.
      expect((await d.assetById(f.original))!.isFavorite, isTrue);
      expect((await d.assetById(f.aufnahme))!.isFavorite, isFalse);
      // Die Geräte erfahren es im Abgleich.
      final seit = await protokoll.seit(vorher);
      expect([
        for (final z in seit.zeilen)
          if (z.tabelle == 'assets') z.schluessel.single,
      ], containsAll([f.aufnahme, f.original]));

      // Noch einmal: Es liegt schon oben – dieselbe Antwort, nichts ändert
      // sich.
      final danach = await protokoll.stand();
      expect(await zurueck(telefon, f.von, f.auf), f.original);
      expect(await protokoll.stand(), danach);
    },
  );

  test('ein fremdes Konto erreicht den Stapel nicht', () async {
    final f = await bearbeitetesFoto(30);
    final max = await konten.legeAn('max', 'noch ein langes passwort');
    final fremd = verbinde(max);
    addTearDown(fremd.schliesse);
    expect(await zurueck(fremd, f.von, f.auf), isNull);
    expect(await oben(f.aufnahme), f.aufnahme);
  });

  test('gesperrt oder im Papierkorb: nichts, und keine Kennung', () async {
    final f = await bearbeitetesFoto(40);
    final d = await db();
    for (final id in [f.aufnahme, f.original]) {
      await d.customStatement('UPDATE assets SET is_locked = 1 WHERE id = ?', [
        id,
      ]);
      expect(await zurueck(telefon, f.von, f.auf), isNull, reason: id);
      expect(await oben(f.aufnahme), f.aufnahme);
      await d.customStatement('UPDATE assets SET is_locked = 0 WHERE id = ?', [
        id,
      ]);
    }
    await d.fuehreAus(InDenPapierkorb([f.aufnahme]));
    expect(await zurueck(telefon, f.von, f.auf), isNull);
    expect(await oben(f.aufnahme), f.aufnahme);
  });

  test(
    'ohne Variantenstapel oder mit einer anderen Fassung oben: nichts',
    () async {
      // Ein Foto ohne Stapel.
      final tus = TusHochladen(telefon);
      final einzeln = (await tus.lade(bild(50), 'api/v1/hochladen', {
        'filename': 'IMG_50.JPG',
      }))['pv-aufnahme']!;
      final d = await db();
      final summe = (await d.assetById(einzeln))!.checksum;
      expect(await zurueck(telefon, summe, summe), isNull);
      expect((await d.assetById(einzeln))!.stackId, isNull);

      // Oben liegt nicht mehr die Bearbeitung vom Telefon, etwa weil am
      // Rechner neu bearbeitet: Das Telefon setzt nichts zurück.
      final f = await bearbeitetesFoto(60);
      expect(await zurueck(telefon, 'a' * 64, f.auf), isNull);
      expect(await oben(f.aufnahme), f.aufnahme);
      // Unbekannte Prüfsummen.
      expect(await zurueck(telefon, f.von, 'b' * 64), isNull);
    },
  );

  test('ohne zwei Prüfsummen: 400', () async {
    for (final k in [
      <String, Object?>{},
      {'von': 'a' * 64},
      {'von': 'kurz', 'auf': 'b' * 64},
      {'von': 'A' * 64, 'auf': 'b' * 64},
    ]) {
      await expectLater(
        telefon.schicke('api/v1/hauptversion', k),
        throwsA(isA<Serverfehler>().having((f) => f.status, 'status', 400)),
        reason: '$k',
      );
    }
  });
}
