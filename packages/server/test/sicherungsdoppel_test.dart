import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Variable;
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/import_service.dart' show ImportOutcome;
import 'package:path/path.dart' as p;
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/sicherungsdoppel.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Dieselbe Aufnahme mit anderen Bytes aus der Kamerarolle (#516) am
/// Server: Der Weg ohne App (`PUT /api/v1/sofort`) nimmt sie nicht ein
/// zweites Mal auf, und `konto sicherungsdoppel` räumt auf, was vorher so
/// hereinkam. Die Regeln selbst prüft test/gleiche_aufnahme_test.dart.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Konto konto;
  late Handler api;
  late String token;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_sicherungsdoppel_');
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
    token = konten.meldeAn(konto.id, 'Telefon', 'x').token;
    api = baueApi(konten: konten, bibliotheken: bibliotheken);
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  /// Ein Foto mit Verlauf; [zusatz] fügt einen Kommentarblock ein – andere
  /// Metadaten, dieselben Bilddaten.
  Uint8List foto({String? zusatz}) {
    final bild = img.Image(width: 64, height: 48);
    for (var y = 0; y < 48; y++) {
      for (var x = 0; x < 64; x++) {
        bild.setPixelRgb(x, y, x * 4, y * 5, 120);
      }
    }
    final jpeg = img.encodeJpg(bild, quality: 95);
    if (zusatz == null) return jpeg;
    final inhalt = zusatz.codeUnits, laenge = inhalt.length + 2;
    return Uint8List.fromList([
      ...jpeg.sublist(0, 2),
      0xFF, 0xFE, laenge >> 8, laenge & 0xFF, ...inhalt, //
      ...jpeg.sublist(2),
    ]);
  }

  final zeit = DateTime(2026, 8, 1, 10);

  Future<Map<String, Object?>> sofort(Uint8List bytes, String name) async {
    final r = await api(
      Request(
        'PUT',
        Uri.parse(
          'http://server/api/v1/sofort?name=$name'
          '&geaendert=${zeit.millisecondsSinceEpoch}',
        ),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/octet-stream',
        },
        body: bytes,
      ),
    );
    expect(r.statusCode, 201);
    return (jsonDecode(await r.readAsString()) as Map).cast<String, Object?>();
  }

  Future<Bibliothek> bibliothek() async =>
      (await bibliotheken.fuer(konto.id)).bibliothek;

  test('im Hintergrund: dieselbe Aufnahme mit anderen Metadaten kommt '
      'nicht ein zweites Mal herein', () async {
    final erste = await sofort(foto(), 'IMG_5905.JPG');
    expect(erste['ausgang'], 'imported');
    final zweite = await sofort(foto(zusatz: 'iOS'), 'IMG_5905.JPG');
    expect(zweite['ausgang'], 'duplicateSkipped');
    expect(zweite['aufnahme'], erste['aufnahme']);
    final b = await bibliothek();
    expect(await b.db.select(b.db.assets).get(), hasLength(1));
  });

  test('konto sicherungsdoppel zeigt erst und räumt dann auf', () async {
    // Wie vor 3.73: zweimal dieselbe Aufnahme, als eigene Aufnahmen.
    final b = await bibliothek();
    final ids = <String>[];
    for (final (n, zusatz) in [(1, null), (2, 'iOS')]) {
      final datei = File(p.join(ordner.path, 'quelle$n', 'IMG_6000.JPG'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(foto(zusatz: zusatz));
      await datei.setLastModified(zeit);
      final r = await b.importe.importFile(datei.path);
      expect(r.outcome, ImportOutcome.imported);
      ids.add(r.assetId!);
    }
    await b.db.fuehreAus(FavoritSetzen([ids[1]], true));
    await bibliotheken.schliesseAlle();

    final bibliotheksordner = Directory(
      p.join(ordner.path, 'bibliotheken', konto.id),
    );
    final ansicht = StringBuffer();
    expect(await raeumeSicherungsdoppelAuf(bibliotheksordner, aus: ansicht), 0);
    expect('$ansicht', contains('IMG_6000.JPG'));
    expect('$ansicht', contains('1 Doppel gefunden'));

    final ausgefuehrt = StringBuffer();
    expect(
      await raeumeSicherungsdoppelAuf(
        bibliotheksordner,
        ausfuehren: true,
        aus: ausgefuehrt,
      ),
      0,
    );
    expect('$ausgefuehrt', contains('1 Doppel in den Papierkorb gelegt'));

    final nachher = await bibliothek();
    final alt = await nachher.db.assetById(ids[0]);
    final neu = await nachher.db.assetById(ids[1]);
    expect(neu!.isTrashed, isTrue);
    expect(alt!.isTrashed, isFalse);
    expect(alt.isFavorite, isTrue, reason: 'der Favorit ging mit');
    // Die verbundenen Geräte erfahren es über das Protokoll.
    final protokolliert = await nachher.db
        .customSelect(
          "SELECT 1 FROM pv_aenderungen WHERE tabelle = 'assets' "
          'AND schluessel = ?',
          variables: [
            Variable<String>(jsonEncode([ids[1]])),
          ],
        )
        .get();
    expect(protokolliert, isNotEmpty);

    // Ein zweiter Lauf findet nichts mehr.
    await bibliotheken.schliesseAlle();
    final nochmal = StringBuffer();
    await raeumeSicherungsdoppelAuf(bibliotheksordner, aus: nochmal);
    expect('$nochmal', contains('0 Doppel gefunden'));
  });

  test('nach dem Aufräumen mit 3.73: Eine Bearbeitung, deren Original als '
      'Doppel im Papierkorb liegt, bleibt; die Aufnahme kommt dahinter '
      '(#517)', () async {
    final b = await bibliothek();
    final ids = <String>[];
    for (final (n, zusatz) in [(1, null), (2, 'e'), (3, 'o')]) {
      final datei = File(p.join(ordner.path, 'quelle$n', 'IMG_6100.JPG'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(foto(zusatz: zusatz));
      await datei.setLastModified(zeit);
      final r = await b.importe.importFile(datei.path);
      expect(r.outcome, ImportOutcome.imported);
      ids.add(r.assetId!);
    }
    final [alt, bearbeitung, original] = ids;
    await b.db.fuehreAus(
      VariantenBilden('e6100', [bearbeitung, original], bearbeitung),
    );
    await b.db.fuehreAus(
      DuplikateZusammenfuehren(behaltenId: alt, duplikatIds: [original]),
    );
    await bibliotheken.schliesseAlle();

    final bibliotheksordner = Directory(
      p.join(ordner.path, 'bibliotheken', konto.id),
    );
    final ansicht = StringBuffer();
    await raeumeSicherungsdoppelAuf(bibliotheksordner, aus: ansicht);
    expect('$ansicht', contains('${alt.substring(0, 8)} kommt hinter'));
    expect(
      '$ansicht',
      contains('0 Doppel gefunden. 1 Aufnahme kommt hinter ihr Doppel.'),
    );
    final ausgefuehrt = StringBuffer();
    await raeumeSicherungsdoppelAuf(
      bibliotheksordner,
      ausfuehren: true,
      aus: ausgefuehrt,
    );
    expect(
      '$ausgefuehrt',
      contains(
        '0 Doppel in den Papierkorb gelegt. 1 Aufnahme hinter ihr Doppel '
        'gelegt.',
      ),
    );
    final nachher = (await bibliothek()).db;
    final a = (await nachher.assetById(alt))!;
    final e = (await nachher.assetById(bearbeitung))!;
    expect(e.isTrashed, isFalse);
    expect(e.isStackCover, isTrue);
    expect(a.stackId, e.stackId);
  });
}
