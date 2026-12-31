import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/bearbeitung_speichern.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

/// Zeitlupe selbst einstellen (#759): Der Video-Editor rechnet aus dem
/// Clip mit hoher Bildrate, der seit #750 hinter einer Zeitlupe vom iPhone
/// liegt.
void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  const stapel = 'variante:z';

  Future<AssetData> video(
    String id, {
    String name = 'IMG_0100.MOV',
    double? dauer,
    String? stack = stapel,
    bool titel = false,
    bool papierkorb = false,
    bool gesperrt = false,
    String typ = 'VIDEO',
  }) async {
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: name,
            relativePath: 'originals/$id.mov',
            checksum: 'pruef-$id',
            type: typ,
            fileCreatedAt: DateTime.utc(2026, 12, 24, 15),
            importedAt: DateTime(2026),
            durationSeconds: Value(dauer),
            stackId: Value(stack),
            isStackCover: Value(titel),
            isTrashed: Value(papierkorb),
            isLocked: Value(gesperrt),
          ),
        );
    return (await db.assetById(id))!;
  }

  test('Der Clip: im Stapel, gleicher Name, kürzer als die Fassung', () async {
    final fassung = await video('f', dauer: 11, titel: true);
    final clip = await video('c', dauer: 4);
    expect((await db.zeitlupenclip(fassung))?.id, clip.id);
    // Vom Clip aus gibt es keinen kürzeren: Er ist selbst die Quelle.
    expect(await db.zeitlupenclip(clip), isNull);
  });

  test('Kein Clip: anderer Name, länger, gelöscht, gesperrt, kein Video, '
      'ohne Stapel', () async {
    final fassung = await video('f', dauer: 11, titel: true);
    // „Als neues Video sichern“ legt ein Video mit eigenem Namen dazu.
    await video('neu', name: 'IMG_0100 (bearbeitet).mp4', dauer: 3);
    // Ein in Fotos gekürztes Video: Das Original ist länger.
    await video('lang', dauer: 20);
    await video('weg', dauer: 4, papierkorb: true);
    await video('zu', dauer: 4, gesperrt: true);
    await video('bild', dauer: 4, typ: 'IMAGE');
    expect(await db.zeitlupenclip(fassung), isNull);
    expect(await db.zeitlupenclip(await video('allein', stack: null)), isNull);
  });

  test('Mehrere Fassungen derselben Zeitlupe: der kürzeste ist der Clip, '
      'Gross- und Kleinschreibung zählen nicht', () async {
    final neueste = await video('f2', dauer: 11.2, titel: true);
    await video('f1', dauer: 11);
    final clip = await video('c', name: 'img_0100.mov', dauer: 4);
    expect((await db.zeitlupenclip(neueste))?.id, clip.id);
  });

  test('Ohne bekannte Länge der Fassung zählt jeder gleichnamige', () async {
    final fassung = await video('f', titel: true);
    await video('c', dauer: 4);
    expect((await db.zeitlupenclip(fassung))?.id, 'c');
  });

  test('Quelle des Editors: gemerkt, sonst ein Schnitt in den eigenen '
      'Sekunden, sonst der Clip', () async {
    final fassung = await video('f', dauer: 11, titel: true);
    final clip = await video('c', dauer: 4);
    Future<String> quelle({String? gemerkt, bool geschnitten = false}) async =>
        (await db.videobearbeitungsquelle(
          fassung,
          gemerkt: gemerkt,
          geschnitten: geschnitten,
        )).id;

    expect(await quelle(), clip.id);
    // Ein Schnitt von vor #759 zählt in den Sekunden der Fassung.
    expect(await quelle(geschnitten: true), fassung.id);
    expect(await quelle(gemerkt: clip.id, geschnitten: true), clip.id);
    // Die gemerkte Quelle gibt es nicht mehr oder sie ist gesperrt.
    expect(await quelle(gemerkt: 'fort', geschnitten: true), fassung.id);
    await (db.update(db.assets)..where((t) => t.id.equals(clip.id))).write(
      const AssetsCompanion(isLocked: Value(true)),
    );
    expect(await quelle(gemerkt: clip.id, geschnitten: true), fassung.id);
  });

  test('Nach speichereBearbeitung (#750) findet sich der Clip', () async {
    final temp = await Directory.systemTemp.createTemp('pv_zeitlupe_759_');
    addTearDown(() => temp.delete(recursive: true));
    final pfade = await StoragePaths.forTesting(
      Directory(p.join(temp.path, 'library')),
    );
    final importe = ImportService(db, pfade);
    final eingang = File(p.join(temp.path, 'eingang', 'IMG_0200.MOV'))
      ..createSync(recursive: true)
      ..writeAsBytesSync([0, 0, 0, 20, ...'ftypqt  '.codeUnits, 1]);
    final r = await importe.importFile(eingang.path);
    expect(r.outcome, ImportOutcome.imported);
    final fassung =
        File(p.join(temp.path, 'eingang', 'IMG_0200_bearbeitet.mov'))
          ..writeAsBytesSync(
            Uint8List.fromList([0, 0, 0, 20, ...'ftypqt  '.codeUnits, 2, 3]),
          );

    final e = await speichereBearbeitung(
      db: db,
      paths: pfade,
      asset: (await db.assetById(r.assetId!))!,
      video: fassung,
    );

    final nachher = (await db.assetById(r.assetId!))!;
    expect((await db.zeitlupenclip(nachher))?.id, e.original);
  });
}
