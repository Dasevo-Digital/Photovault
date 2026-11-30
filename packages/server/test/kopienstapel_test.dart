import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:test/test.dart';

/// Messenger-Kopien (#513) am Server: Er hat die Bilddateien und stapelt
/// sie, nach dem Einschalten der Formatstapel und beim Öffnen. Die Regeln
/// selbst prüft test/messengerkopien_test.dart in der App.
void main() {
  late Directory ordner;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_kopienstapel_');
  });

  tearDown(() => ordner.delete(recursive: true));

  img.Image muster(int breite, int hoehe) {
    final bild = img.Image(width: breite, height: hoehe);
    for (var y = 0; y < hoehe; y++) {
      for (var x = 0; x < breite; x++) {
        final w =
            (0.5 * x / breite +
                    0.3 * y / hoehe +
                    0.2 * math.sin(x / 9) * math.cos(y / 13))
                .clamp(0.0, 1.0);
        bild.setPixelRgb(x, y, (w * 255).round(), 90, ((1 - w) * 200).round());
      }
    }
    return bild;
  }

  Float32List vektor(double s) {
    final v = Float32List(8);
    v[0] = s;
    v[1] = math.sqrt(1 - s * s);
    return v;
  }

  /// Ein Original mit Kamera und seine Messengerfassung ohne, beide mit
  /// Miniatur und Einbettung.
  Future<void> legePaar(Bibliothek b) async {
    final original = muster(300, 400);
    final kopie = img.copyResize(original, width: 150, height: 200);
    for (final (id, bild, kamera, w, h, s) in [
      ('heic', original, 'iPhone 14', 3024, 4032, 1.0),
      ('jpg', kopie, null, 1536, 2048, 0.96),
    ]) {
      final datei = b.pfade.absolute('thumbnails/$id.jpg');
      await datei.parent.create(recursive: true);
      await datei.writeAsBytes(img.encodeJpg(bild, quality: 70));
      await b.db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: id,
          type: 'IMAGE',
          fileCreatedAt: DateTime(2026, 11, 30, 10),
          importedAt: DateTime(2026, 11, 30, 11),
          cameraModel: Value(kamera),
          widthPx: Value(w),
          heightPx: Value(h),
          thumbnailRelativePath: Value('thumbnails/$id.jpg'),
        ),
      );
      await b.db.saveEmbedding(id, vektor(s));
    }
  }

  Future<String?> stapelVon(String id) async {
    final b = await Bibliothek.oeffne(ordner);
    try {
      return (await b.db.assetById(id))!.stackId;
    } finally {
      await b.schliesse();
    }
  }

  test('nach dem Einschalten stapelt der Server die Kopie', () async {
    final b = await Bibliothek.oeffne(ordner);
    await legePaar(b);
    await b.db.fuehreAus(const FormateStapelnSetzen(true));
    // Schliessen wartet auf den Lauf nebenher.
    await b.schliesse();
    expect(istKopienstapel(await stapelVon('jpg')), isTrue);
  });

  test('beim Öffnen stapelt er nach, was noch fehlt', () async {
    final erst = await Bibliothek.oeffne(ordner);
    await legePaar(erst);
    await erst.db.setzeFormateStapeln(true);
    await erst.schliesse();
    expect(await stapelVon('jpg'), isNull, reason: 'Öffnen ohne Kopie davor');
    // Das Öffnen in stapelVon hat gestapelt; das nächste sieht es.
    expect(istKopienstapel(await stapelVon('jpg')), isTrue);
  });

  test('ausgeschaltet bleibt die Kopie einzeln', () async {
    final b = await Bibliothek.oeffne(ordner);
    await legePaar(b);
    await b.db.fuehreAus(const FormateStapelnSetzen(false));
    await b.schliesse();
    expect(await stapelVon('jpg'), isNull);
  });
}
