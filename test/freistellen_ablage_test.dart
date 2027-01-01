import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/freistellen.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations_de.dart';
import 'package:photo_vault/services/freistellen_dienst.dart';
import 'package:photo_vault/services/hochskalieren_ablegen.dart';
import 'package:photo_vault/widgets/freistellen_start.dart';

/// Motiv freistellen (#616): Das PNG wird eine eigene Aufnahme im
/// Variantenstapel des Fotos, mit Durchsicht; das Foto bleibt Hauptbild
/// und unverändert.
void main() {
  late Directory temp;
  late AppDatabase db;
  late StoragePaths paths;
  late ImportService importe;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_freistellen_');
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(
      Directory(p.join(temp.path, 'library')),
    );
    importe = ImportService(
      db,
      paths,
      bildwerkzeuge: const KeineBildwerkzeuge(),
    );
    DesktopImageTools.vergissWerkzeuge();
  });

  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  /// Ein rotes Motiv auf grünem Grund.
  Uint8List foto() {
    final b = img.Image(width: 96, height: 64);
    img.fill(b, color: img.ColorRgb8(40, 160, 60));
    img.fillRect(
      b,
      x1: 32,
      y1: 16,
      x2: 63,
      y2: 47,
      color: img.ColorRgb8(200, 30, 30),
    );
    return Uint8List.fromList(img.encodeJpg(b, quality: 95));
  }

  test(
    'das freigestellte PNG liegt durchsichtig im Stapel des Fotos',
    () async {
      final quelle = File(p.join(temp.path, 'quelle', 'IMG_0007.jpg'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(foto());
      final r = await importe.importFile(quelle.path);
      final original = (await db.assetById(r.assetId!))!;
      final vorher = paths.absolute(original.relativePath).readAsBytesSync();

      final maske = img.Image(width: 48, height: 32);
      img.fillRect(
        maske,
        x1: 16,
        y1: 8,
        x2: 31,
        y2: 23,
        color: img.ColorRgb8(255, 255, 255),
      );
      final png = stelleFreiAlsPng(
        vorher,
        maske,
        Freistellhintergrund.durchsichtig,
      )!;
      final datei = File(p.join(temp.path, 'freigestellt.png'))
        ..writeAsBytesSync(png);
      final name = freistellName(original.originalFileName, 'freigestellt');
      final id = await legeHochskaliertAb(
        db: db,
        paths: paths,
        importe: importe,
        ablage: Hochskalierablage.datei(
          originalId: original.id,
          datei: datei,
          name: name,
        ),
      );
      expect(id, isNotNull);

      final neu = (await db.assetById(id!))!;
      final jetzt = (await db.assetById(original.id))!;
      expect(neu.originalFileName, 'IMG_0007-freigestellt.png');
      expect(neu.type, 'IMAGE');
      expect(neu.fileCreatedAt, original.fileCreatedAt);
      expect(neu.stackId, jetzt.stackId);
      expect(jetzt.isStackCover, isTrue, reason: 'das Foto bleibt vorn');
      expect(
        paths.absolute(original.relativePath).readAsBytesSync(),
        vorher,
        reason: 'das Foto bleibt unverändert',
      );
      final bild = img.decodePng(
        paths.absolute(neu.relativePath).readAsBytesSync(),
      )!;
      expect(bild.numChannels, 4);
      expect(bild.getPixel(48, 32).a, 255);
      expect(bild.getPixel(4, 4).a, 0);
    },
  );

  test('Fehlergründe als Satz', () {
    final t = AppTexteDe();
    expect(
      freistellFehlertext(
        t,
        const Freistellfehler(Freistellgrund.nichtsGefunden),
      ),
      t.freistellenNichtsGefunden,
    );
    expect(
      freistellFehlertext(t, const Freistellfehler(Freistellgrund.keinModell)),
      contains('SAM'),
    );
  });
}
