import 'dart:io';

import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:test/test.dart';

/// Zwei Fassungen derselben Zeitlupe zur selben Zeit (#769): Bearbeitungen
/// einer Aufnahme laufen nacheinander, und die zweite erkennt die erste.
void main() {
  late Directory ordner;
  late Bibliothek b;
  late Hochladen h;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_fassungspaar_');
    b = await Bibliothek.oeffne(Directory('${ordner.path}/bibliothek'));
    h = Hochladen(Directory('${ordner.path}/eingang'), b);
  });
  tearDown(() async {
    await b.schliesse();
    await ordner.delete(recursive: true);
  });

  var n = 0;
  Future<Map<String, Object?>> lade(
    String name,
    List<int> rest, [
    Map<String, Object?> angaben = const {},
  ]) {
    final datei = File('${ordner.path}/upload/${n++}/$name')
      ..createSync(recursive: true)
      ..writeAsBytesSync([0, 0, 0, 20, ...'ftypqt  '.codeUnits, ...rest]);
    return h.importiereDatei(datei, {'name': name, ...angaben});
  }

  test('gleichzeitig: eine legt sich über den Clip, die andere ist eine '
      'Dublette', () async {
    final clip = await lade('IMG_0769.MOV', [1]);
    final id = clip['aufnahme']! as String;
    final summe = (await b.db.assetById(id))!.checksum;
    final angaben = {'bearbeitungVon': summe, 'videofassung': 'zeitlupe:ab'};

    final beide = await Future.wait([
      lade('IMG_0769_bearbeitet.mov', [2, 2], angaben),
      lade('IMG_0769_bearbeitet.mov', [3, 3, 3], angaben),
    ]);
    expect(beide.map((r) => r['ausgang']).toSet(), {
      'imported',
      'duplicateSkipped',
    });
    expect(beide.map((r) => r['aufnahme']).toSet(), {id});
    final alle = await b.db.select(b.db.assets).get();
    expect(alle, hasLength(2), reason: 'Fassung und Clip, keine dritte');
    expect(alle.map((a) => a.stackId).toSet(), hasLength(1));
  });

  test('ohne Kennzeichen (bis 1.6.1) nacheinander über die jeweils neue '
      'Datei', () async {
    final clip = await lade('IMG_0770.MOV', [4]);
    final id = clip['aufnahme']! as String;
    final summe = (await b.db.assetById(id))!.checksum;
    final beide = await Future.wait([
      lade('IMG_0770_bearbeitet.mov', [5], {'bearbeitungVon': summe}),
      lade('IMG_0770_bearbeitet.mov', [6, 6], {'bearbeitungVon': summe}),
    ]);
    expect(beide.map((r) => r['ausgang']).toSet(), {'imported'});
    final alle = await b.db.select(b.db.assets).get();
    // Jede Datei liegt da – keine ging verloren, keine kam als eigene
    // Aufnahme neben den Stapel.
    expect(alle, hasLength(3));
    expect(alle.map((a) => a.stackId).toSet(), hasLength(1));
    for (final a in alle) {
      expect(
        File(
          '${ordner.path}/bibliothek/library/${a.relativePath}',
        ).existsSync(),
        isTrue,
        reason: a.relativePath,
      );
    }
  });
}
