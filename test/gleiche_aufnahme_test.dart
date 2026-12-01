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
}
