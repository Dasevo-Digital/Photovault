import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/gleiche_aufnahme.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

/// Dieselbe Aufnahme mit anderen Bytes aus der Kamerarolle (#516).
///
/// Eine neu eingerichtete Handy-App lud 53 Fotos ein zweites Mal hoch: iOS
/// lieferte sie mit anders geschriebenen Metadaten, und die Sicherung
/// erkannte Vorhandenes nur an der Prüfsumme. Nachgestellt wird das mit
/// einem JPEG, in das ein Kommentarblock eingefügt ist – die Bilddaten
/// gleich, die Prüfsumme nicht.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths pfade;
  late ImportService importe;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_gleiche_aufnahme_');
    pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    db = AppDatabase(NativeDatabase.memory());
    importe = ImportService(db, pfade);
  });

  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  /// Ein Foto mit Kamera und Aufnahmezeit; [helligkeit] verschiebt alle
  /// Farbwerte, wie eine Belichtungskorrektur.
  Uint8List foto({int helligkeit = 0, int breite = 64}) {
    final bild = img.Image(width: breite, height: 48);
    for (var y = 0; y < 48; y++) {
      for (var x = 0; x < breite; x++) {
        bild.setPixelRgb(
          x,
          y,
          (x * 4 + helligkeit).clamp(0, 255),
          (y * 5 + helligkeit).clamp(0, 255),
          (120 + helligkeit).clamp(0, 255),
        );
      }
    }
    bild.exif.imageIfd['Make'] = 'Apple';
    bild.exif.imageIfd['Model'] = 'iPhone 17 Pro';
    bild.exif.exifIfd['DateTimeOriginal'] = '2026:08:01 10:00:00';
    return img.encodeJpg(bild, quality: 95);
  }

  /// Dieselben Bytes mit einem Kommentarblock hinter dem Dateianfang: So
  /// unterscheiden sich die Metadaten, die Bilddaten nicht.
  Uint8List umgeschrieben(Uint8List jpeg, String text) {
    final inhalt = text.codeUnits;
    final laenge = inhalt.length + 2;
    return Uint8List.fromList([
      ...jpeg.sublist(0, 2),
      0xFF, 0xFE, laenge >> 8, laenge & 0xFF, ...inhalt, //
      ...jpeg.sublist(2),
    ]);
  }

  File ablegen(String ordner, String name, List<int> bytes) =>
      File(p.join(wurzel.path, ordner, name))
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes);

  Future<List<AssetData>> alle() => db.select(db.assets).get();

  test('aus der Kamerarolle: dieselbe Aufnahme mit anderen Metadaten ist '
      'eine Dublette und nennt die vorhandene', () async {
    final roh = foto();
    final erste = await importe.importFile(
      ablegen('a', 'IMG_5905.JPG', roh).path,
    );
    expect(erste.outcome, ImportOutcome.imported);

    final zweite = await importe.importFile(
      ablegen('b', 'IMG_5905.JPG', umgeschrieben(roh, 'iOS')).path,
      ausDerKamerarolle: true,
    );
    expect(zweite.outcome, ImportOutcome.duplicateSkipped);
    expect(zweite.assetId, erste.assetId);
    expect(await alle(), hasLength(1));
    // Nichts von der verworfenen Datei bleibt liegen.
    final reste = [
      for (final e in Directory(
        p.join(wurzel.path, 'lib'),
      ).listSync(recursive: true))
        if (e is File) p.basename(e.path),
    ];
    expect(reste.where((n) => !n.contains(erste.assetId!)), isEmpty);
  });

  test('am Rechner bleibt es eine eigene Datei', () async {
    final roh = foto();
    await importe.importFile(ablegen('a', 'IMG_1.JPG', roh).path);
    final r = await importe.importFile(
      ablegen('b', 'IMG_1.JPG', umgeschrieben(roh, 'Export')).path,
    );
    expect(r.outcome, ImportOutcome.imported);
    expect(await alle(), hasLength(2));
  });

  test('ein anderes Bild mit denselben Angaben kommt herein', () async {
    await importe.importFile(ablegen('a', 'IMG_2.JPG', foto()).path);
    // Gleicher Name, gleiche Zeit, Kamera und Masse, aber heller – wie ein
    // Export mit Belichtungskorrektur.
    final r = await importe.importFile(
      ablegen('b', 'IMG_2.JPG', foto(helligkeit: 25)).path,
      ausDerKamerarolle: true,
    );
    expect(r.outcome, ImportOutcome.imported);
    expect(await alle(), hasLength(2));
  });

  test('anderer Name oder andere Masse: kein Doppel', () async {
    final roh = foto();
    await importe.importFile(ablegen('a', 'IMG_3.JPG', roh).path);
    final andererName = await importe.importFile(
      ablegen('b', 'IMG_3-b52d2c45.JPG', umgeschrieben(roh, 'x')).path,
      ausDerKamerarolle: true,
    );
    expect(andererName.outcome, ImportOutcome.imported);
    final schmaler = await importe.importFile(
      ablegen('c', 'IMG_3.JPG', foto(breite: 60)).path,
      ausDerKamerarolle: true,
    );
    expect(schmaler.outcome, ImportOutcome.imported);
  });

  test('Gross- und Kleinschreibung des Namens zählt nicht', () async {
    final roh = foto();
    final erste = await importe.importFile(ablegen('a', 'IMG_4.JPG', roh).path);
    final r = await importe.importFile(
      ablegen('b', 'img_4.jpg', umgeschrieben(roh, 'y')).path,
      ausDerKamerarolle: true,
    );
    expect(r.outcome, ImportOutcome.duplicateSkipped);
    expect(r.assetId, erste.assetId);
  });

  group('Aufräumen der Doppel von vorher', () {
    test('findet das spätere Doppel und behält das ältere', () async {
      final roh = foto();
      final alt = await importe.importFile(ablegen('a', 'IMG_6.JPG', roh).path);
      // Vor 3.73: ohne Kennzeichen, also als eigene Aufnahme.
      final neu = await importe.importFile(
        ablegen('b', 'IMG_6.JPG', umgeschrieben(roh, 'z')).path,
      );
      // Ein heller bearbeitetes Foto gleichen Namens ist keins.
      await importe.importFile(
        ablegen('c', 'IMG_6.JPG', foto(helligkeit: 30)).path,
      );
      final fund = await findeSicherungsdoppel(db, pfade);
      expect(fund.uebersprungen, isEmpty);
      expect(fund.doppel, hasLength(1));
      expect(fund.doppel.single.behalten.id, alt.assetId);
      expect(fund.doppel.single.doppel.id, neu.assetId);

      // Zusammengeführt: das Doppel im Papierkorb, sein Favorit am Original.
      await db.fuehreAus(FavoritSetzen([neu.assetId!], true));
      final d = fund.doppel.single;
      await db.fuehreAus(
        DuplikateZusammenfuehren(
          behaltenId: d.behalten.id,
          duplikatIds: [d.doppel.id],
        ),
      );
      expect((await db.assetById(neu.assetId!))!.isTrashed, isTrue);
      expect((await db.assetById(alt.assetId!))!.isFavorite, isTrue);
      expect((await findeSicherungsdoppel(db, pfade)).doppel, isEmpty);
    });

    test('im selben Stapel ist es kein Doppel', () async {
      // Etwa das Original hinter einer Bearbeitung, die kaum etwas ändert:
      // In der echten Bibliothek waren das 90 von 212 Paaren mit denselben
      // Angaben.
      final roh = foto();
      final alt = await importe.importFile(ablegen('a', 'IMG_8.JPG', roh).path);
      final neu = await importe.importFile(
        ablegen('b', 'IMG_8.JPG', umgeschrieben(roh, 'v')).path,
      );
      await db.fuehreAus(
        VariantenBilden('s8', [alt.assetId!, neu.assetId!], alt.assetId!),
      );
      expect((await findeSicherungsdoppel(db, pfade)).doppel, isEmpty);
    });

    test('nur was seit einem Tag dazukam', () async {
      final roh = foto();
      await importe.importFile(ablegen('a', 'IMG_7.JPG', roh).path);
      await importe.importFile(
        ablegen('b', 'IMG_7.JPG', umgeschrieben(roh, 'w')).path,
      );
      final morgen = DateTime.now().add(const Duration(days: 1));
      expect(
        (await findeSicherungsdoppel(db, pfade, seit: morgen)).doppel,
        isEmpty,
      );
    });
  });

  group('Doppel in Stapeln (#517)', () {
    Future<String> einlesen(
      String ordner,
      String name,
      List<int> bytes,
    ) async =>
        (await importe.importFile(ablegen(ordner, name, bytes).path)).assetId!;

    Future<Sicherungsdoppelfund> aufraeumen() async {
      final fund = await findeSicherungsdoppel(db, pfade);
      for (final d in fund.doppel) {
        await raeumeDoppelAuf(db, d);
      }
      return fund;
    }

    Future<AssetData> lies(String id) async => (await db.assetById(id))!;

    Future<void> imAlbum(String albumId, String id) async {
      await db.fuehreAus(AlbumAnlegen(albumId, albumId, DateTime(2026)));
      await db.fuehreAus(AlbumFuellen(albumId, [id]));
    }

    Future<List<String>> albumZeigt(String albumId) async => [
      for (final a in await db.assetsInAlbumOnce(albumId)) a.id,
    ];

    test('liegt das Doppel als Original hinter einer Bearbeitung, nimmt die '
        'behaltene Aufnahme seinen Platz ein', () async {
      final roh = foto();
      final alt = await einlesen('a', 'IMG_9.JPG', roh);
      await imAlbum('urlaub', alt);
      await db.fuehreAus(BewertungSetzen([alt], 3));
      // Das Doppel, und darüber eine Bearbeitung vom Telefon.
      final doppel = await einlesen('b', 'IMG_9.JPG', umgeschrieben(roh, 'd'));
      final bearbeitung = await einlesen(
        'c',
        'IMG_9.JPG',
        foto(helligkeit: 30),
      );
      await db.fuehreAus(
        VariantenBilden('e9', [bearbeitung, doppel], bearbeitung),
      );

      final fund = await aufraeumen();
      expect(
        [for (final d in fund.doppel) (d.behalten.id, d.doppel.id, d.weg)],
        [(alt, doppel, Doppelweg.platzImStapel)],
      );

      expect((await lies(doppel)).isTrashed, isTrue);
      final behalten = await lies(alt), titel = await lies(bearbeitung);
      expect(behalten.isTrashed, isFalse);
      expect(behalten.stackId, titel.stackId);
      expect(titel.isStackCover, isTrue);
      expect(behalten.isStackCover, isFalse);
      // Was die Aufnahme trug, steht jetzt am sichtbaren Titelbild.
      expect(titel.rating, 3);
      expect(await albumZeigt('urlaub'), [bearbeitung]);
      final nochmal = await findeSicherungsdoppel(db, pfade);
      expect(nochmal.doppel, isEmpty);
      expect(nochmal.uebersprungen, isEmpty);
    });

    test('eine Bearbeitung, die kaum etwas ändert, bleibt; die behaltene '
        'Aufnahme legt sich als Original dahinter', () async {
      final roh = foto();
      final alt = await einlesen('a', 'IMG_10.JPG', roh);
      // Die Bearbeitung zeigt dasselbe wie das Original; das Original
      // dahinter kam erst mit ihr (als neue Aufnahme).
      final bearbeitung = await einlesen(
        'b',
        'IMG_10.JPG',
        umgeschrieben(roh, 'e'),
      );
      final original = await einlesen(
        'c',
        'IMG_10.JPG',
        umgeschrieben(roh, 'o'),
      );
      await db.fuehreAus(
        VariantenBilden('e10', [bearbeitung, original], bearbeitung),
      );

      final fund = await aufraeumen();
      // Erst das verdeckte Original; danach liegt die Aufnahme mit der
      // Bearbeitung im selben Stapel, und die ist kein Doppel.
      expect(
        [for (final d in fund.doppel) (d.behalten.id, d.doppel.id, d.weg)],
        [(alt, original, Doppelweg.platzImStapel)],
      );
      expect((await lies(original)).isTrashed, isTrue);
      expect((await lies(bearbeitung)).isTrashed, isFalse);
      expect((await lies(bearbeitung)).isStackCover, isTrue);
      expect((await lies(alt)).stackId, (await lies(bearbeitung)).stackId);
      expect((await findeSicherungsdoppel(db, pfade)).doppel, isEmpty);
    });

    test('nach dem Aufräumen mit 3.73: die Bearbeitung, deren Original im '
        'Papierkorb liegt, geht nicht hinterher', () async {
      final roh = foto();
      final alt = await einlesen('a', 'IMG_11.JPG', roh);
      final bearbeitung = await einlesen(
        'b',
        'IMG_11.JPG',
        umgeschrieben(roh, 'e'),
      );
      final original = await einlesen(
        'c',
        'IMG_11.JPG',
        umgeschrieben(roh, 'o'),
      );
      await db.fuehreAus(
        VariantenBilden('e11', [bearbeitung, original], bearbeitung),
      );
      // So räumte 3.73 auf: das Original allein in den Papierkorb.
      await db.fuehreAus(
        DuplikateZusammenfuehren(behaltenId: alt, duplikatIds: [original]),
      );

      final fund = await aufraeumen();
      expect(
        [for (final d in fund.doppel) (d.behalten.id, d.doppel.id, d.weg)],
        [(alt, bearbeitung, Doppelweg.hinterDasDoppel)],
      );
      final b = await lies(bearbeitung), a = await lies(alt);
      expect(b.isTrashed, isFalse);
      expect(a.isTrashed, isFalse);
      expect(b.isStackCover, isTrue);
      expect(a.stackId, b.stackId);
      expect((await findeSicherungsdoppel(db, pfade)).doppel, isEmpty);
    });

    test('führt das Doppel einen Formatstapel an, wird die behaltene '
        'Aufnahme Titelbild, und das andere Format bleibt', () async {
      final roh = foto();
      final alt = await einlesen('a', 'IMG_12.JPG', roh);
      await imAlbum('familie', alt);
      final doppel = await einlesen('b', 'IMG_12.JPG', umgeschrieben(roh, 'f'));
      await db.fuehreAus(FavoritSetzen([doppel], true));
      // Steht für das RAW, mit dem das Doppel gestapelt wurde.
      final anderes = await einlesen('c', 'IMG_12.PNG', foto(breite: 80));
      await db.fuehreAus(
        VariantenBilden('format-12', [doppel, anderes], doppel),
      );
      expect(istSchalterstapel((await lies(doppel)).stackId), isTrue);

      final fund = await aufraeumen();
      expect(
        [for (final d in fund.doppel) (d.behalten.id, d.doppel.id, d.weg)],
        [(alt, doppel, Doppelweg.platzImStapel)],
      );
      final a = await lies(alt), r = await lies(anderes);
      expect((await lies(doppel)).isTrashed, isTrue);
      expect(r.isTrashed, isFalse, reason: 'das andere Format bleibt');
      expect(a.isStackCover, isTrue);
      expect(r.stackId, a.stackId);
      expect(istSchalterstapel(a.stackId), isTrue);
      expect(a.isFavorite, isTrue, reason: 'der Favorit des Doppels ging mit');
      expect(await albumZeigt('familie'), [alt]);
      expect((await findeSicherungsdoppel(db, pfade)).doppel, isEmpty);
    });

    test('liegt die behaltene Aufnahme selbst in einem anderen Stapel, '
        'bleibt es, wie es ist', () async {
      final roh = foto();
      final alt = await einlesen('a', 'IMG_13.JPG', roh);
      final daneben = await einlesen('a', 'IMG_13b.JPG', foto(helligkeit: 60));
      await db.fuehreAus(VariantenBilden('s13a', [alt, daneben], alt));
      final doppel = await einlesen('b', 'IMG_13.JPG', umgeschrieben(roh, 'g'));
      final anderes = await einlesen('c', 'IMG_13.PNG', foto(breite: 80));
      await db.fuehreAus(
        VariantenBilden('format-13', [doppel, anderes], doppel),
      );

      final fund = await aufraeumen();
      expect(fund.doppel, isEmpty);
      expect(fund.uebersprungen, hasLength(1));
      expect((await lies(doppel)).isTrashed, isFalse);
      expect((await lies(anderes)).isTrashed, isFalse);
    });

    test('die Aufnahme, die an Stelle eines Doppels blieb', () async {
      final roh = foto();
      final alt = await einlesen('a', 'IMG_14.JPG', roh);
      final doppel = await einlesen('b', 'IMG_14.JPG', umgeschrieben(roh, 'h'));
      // Ein anderes Bild mit denselben Angaben ist es nicht.
      await einlesen('c', 'IMG_14.JPG', foto(helligkeit: 30));
      await db.fuehreAus(
        DuplikateZusammenfuehren(behaltenId: alt, duplikatIds: [doppel]),
      );
      expect(
        (await behalteneAufnahmeZu(db, pfade, await lies(doppel)))?.id,
        alt,
      );

      // Liegt sie ebenfalls im Papierkorb, gibt es keine.
      await db.fuehreAus(InDenPapierkorb([alt]));
      expect(await behalteneAufnahmeZu(db, pfade, await lies(doppel)), isNull);
    });
  });
}
