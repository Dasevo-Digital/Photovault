import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show Rect;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/gesicht_von_hand.dart';
import 'package:photo_vault/state/library_state.dart';

/// Ein Foto mit 12 Megapixeln, wie es eine Telefonkamera liefert.
Future<void> _schreibeFoto(String pfad) => Isolate.run(() {
  final bild = img.Image(width: 4000, height: 3000);
  for (final px in bild) {
    px
      ..r = px.x * 255 ~/ 4000
      ..g = px.y * 255 ~/ 3000
      ..b = (px.x ^ px.y) & 0xff;
  }
  File(pfad).writeAsBytesSync(img.encodeJpg(bild, quality: 90));
});

/// #536: „Gesicht von Hand“ dekodierte das ganze Foto auf dem Faden der
/// Oberfläche – an einem Foto mit 12 MP stand sie eine halbe Sekunde still,
/// mit 48 MP fast zwei. Gemessen wird hier, wie lange der Faden zwischen
/// zwei Schlägen einer Uhr höchstens ausbleibt, während das Gesicht
/// entsteht.
void main() {
  late Directory ordner;
  late File foto;

  setUpAll(() async {
    ordner = Directory.systemTemp.createTempSync('pv_gesicht_isolat_');
    foto = File(p.join(ordner.path, 'gross.jpg'));
    await _schreibeFoto(foto.path);
  });
  tearDownAll(() => ordner.deleteSync(recursive: true));

  test('das Dekodieren hält die Oberfläche nicht an', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final library = LibraryState()
      ..db = db
      ..paths = await StoragePaths.forTesting(
        Directory(p.join(ordner.path, 'library')),
      );
    await db.insertAsset(
      AssetsCompanion.insert(
        id: 'a1',
        relativePath: 'originals/a1.jpg',
        originalFileName: 'a1.jpg',
        type: 'IMAGE',
        checksum: 'c1',
        fileCreatedAt: DateTime(2026),
        importedAt: DateTime(2026),
      ),
    );
    await db.createPerson(PeopleCompanion.insert(id: 'p1', name: 'Anna'));

    // Wie lange das Dekodieren hier überhaupt dauert – sonst bewiese eine
    // kurze Pause nichts.
    final dekodieren = Stopwatch()..start();
    img.decodeImage(foto.readAsBytesSync());
    dekodieren.stop();

    var laengstePause = Duration.zero;
    final uhr = Stopwatch()..start();
    var zuletzt = uhr.elapsed;
    final schlag = Timer.periodic(const Duration(milliseconds: 5), (_) {
      final jetzt = uhr.elapsed;
      if (jetzt - zuletzt > laengstePause) laengstePause = jetzt - zuletzt;
      zuletzt = jetzt;
    });
    final id = await gesichtVonHandAnlegen(
      library: library,
      assetId: 'a1',
      bilddatei: foto,
      kasten: const Rect.fromLTWH(0.45, 0.45, 0.04, 0.04),
      personId: 'p1',
    );
    schlag.cancel();

    expect(id, isNotNull);
    expect(await db.facesForAsset('a1'), hasLength(1));
    // Mit Abstand unter der Dauer des Dekodierens: Eine Pause in dieser
    // Länge hiesse, dass es wieder auf diesem Faden läuft.
    expect(
      laengstePause,
      lessThan(dekodieren.elapsed * 0.4),
      reason:
          'Dekodieren ${dekodieren.elapsedMilliseconds} ms, längste Pause '
          '${laengstePause.inMilliseconds} ms',
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}
