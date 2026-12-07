import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/flugvideo.dart' show Videoausgang;
import 'package:photo_vault/services/hochskalieren_ablegen.dart';
import 'package:photo_vault/services/live_effekte_dienst.dart';

/// Live-Effekte (#542): Das Ergebnis wird eine eigene Aufnahme im
/// Variantenstapel des Live Photos, mit dessen Namen, Datum und Ort; das
/// Live Photo bleibt Hauptbild und unverändert. Dazu das Holen der Bilder
/// und das Schreiben des Abprallers mit echtem ffmpeg, wo es eines gibt.
void main() {
  late Directory temp;
  late AppDatabase db;
  late StoragePaths paths;
  late ImportService importe;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_live_effekte_');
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

  Uint8List flaeche(int r, int g, int b, {int breite = 48, int hoehe = 36}) {
    final bild = img.Image(width: breite, height: hoehe);
    img.fill(bild, color: img.ColorRgb8(r, g, b));
    return Uint8List.fromList(img.encodeJpg(bild, quality: 95));
  }

  /// Das Foto eines Live Photos samt Video-Zeile, mit Datum, Ort und
  /// Beschreibung.
  Future<AssetData> livePhoto() async {
    final ordner = await Directory(
      p.join(temp.path, 'quelle'),
    ).create(recursive: true);
    final f = File(p.join(ordner.path, 'IMG_0042.jpg'))
      ..writeAsBytesSync(flaeche(30, 90, 160));
    final r = await importe.importFile(f.path);
    final id = r.assetId!;
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'video',
            originalFileName: 'IMG_0042.mov',
            relativePath: 'originals/IMG_0042.mov',
            checksum: 'c-video',
            type: 'VIDEO',
            fileCreatedAt: DateTime(2025, 7, 14, 18, 30),
            importedAt: DateTime(2026, 1, 1),
            linkedAssetId: Value(id),
          ),
        );
    await (db.update(db.assets)..where((t) => t.id.equals(id))).write(
      AssetsCompanion(
        linkedAssetId: const Value('video'),
        fileCreatedAt: Value(DateTime(2025, 7, 14, 18, 30, 5)),
        latitude: const Value(47.2692),
        longitude: const Value(11.4041),
        description: const Value('Am Inn'),
      ),
    );
    return (await db.assetById(id))!;
  }

  test('die Langzeitbelichtung landet im Stapel des Live Photos, mit '
      'Name, Datum und Ort', () async {
    final foto = await livePhoto();
    final vorher = paths.absolute(foto.relativePath).readAsBytesSync();
    final arbeit = await Directory(
      p.join(temp.path, 'arbeit'),
    ).create(recursive: true);
    final datei = await rechneLiveEffekt(
      LiveEffekt.langzeitbelichtung,
      [flaeche(0, 0, 0), flaeche(120, 120, 120), flaeche(255, 255, 255)],
      arbeit,
      foto: foto,
    );
    expect(datei, isNotNull);

    final name = liveEffektName(
      foto.originalFileName,
      LiveEffekt.langzeitbelichtung,
      'Langzeitbelichtung',
    );
    expect(name, 'IMG_0042 (Langzeitbelichtung).jpg');
    final id = await legeHochskaliertAb(
      db: db,
      paths: paths,
      importe: importe,
      ablage: Hochskalierablage.datei(
        originalId: foto.id,
        datei: datei!,
        name: name,
      ),
    );
    expect(id, isNotNull);

    final neu = (await db.assetById(id!))!;
    final jetzt = (await db.assetById(foto.id))!;
    expect(neu.originalFileName, 'IMG_0042 (Langzeitbelichtung).jpg');
    expect(neu.type, 'IMAGE');
    expect(neu.linkedAssetId, isNull, reason: 'kein zweites Live Photo');
    expect(neu.fileCreatedAt, foto.fileCreatedAt);
    expect(neu.latitude, closeTo(47.2692, 1e-6));
    expect(neu.longitude, closeTo(11.4041, 1e-6));
    expect(neu.description, 'Am Inn');
    expect(jetzt.stackId, isNotNull);
    expect(neu.stackId, jetzt.stackId);
    expect(jetzt.isStackCover, isTrue, reason: 'das Live Photo bleibt vorn');
    expect(neu.isStackCover, isFalse);
    expect(jetzt.linkedAssetId, 'video', reason: 'Live Photo bleibt eines');
    expect(
      paths.absolute(foto.relativePath).readAsBytesSync(),
      vorher,
      reason: 'das Original bleibt unverändert',
    );
    // Gemittelt in linearem Licht – heller als das sRGB-Mittel 125.
    final bild = img.decodeJpg(
      paths.absolute(neu.relativePath).readAsBytesSync(),
    )!;
    expect(bild.getPixel(10, 10).r, greaterThan(140));
  });

  group('mit echtem ffmpeg', () {
    Future<(String, String)?> werkzeuge() async {
      final ffmpeg = await DesktopImageTools.aufruf('ffmpeg');
      final ffprobe = await DesktopImageTools.aufruf('ffprobe');
      if (ffmpeg == null || ffprobe == null) {
        markTestSkipped('ffmpeg/ffprobe ist auf dieser Maschine nicht da');
        return null;
      }
      return (ffmpeg, ffprobe);
    }

    test('die Bilder eines Videos, aufrecht und verkleinert', () async {
      final w = await werkzeuge();
      if (w == null) return;
      final (ffmpeg, _) = w;
      final quer = p.join(temp.path, 'quer.mp4');
      final hochkant = p.join(temp.path, 'hochkant.mp4');
      var r = await Process.run(ffmpeg, [
        '-v', 'error', '-f', 'lavfi', //
        '-i', 'testsrc=size=320x180:rate=30:duration=2',
        '-pix_fmt', 'yuv420p', quer,
      ]);
      expect(r.exitCode, 0, reason: '${r.stderr}');
      // Wie vom Telefon: quer gespeichert, hochkant abgespielt.
      r = await Process.run(ffmpeg, [
        '-v', 'error', '-display_rotation', '-90', //
        '-i', quer, '-c', 'copy', hochkant,
      ]);
      expect(r.exitCode, 0, reason: '${r.stderr}');

      final bilder = await DesktopImageTools.videobilder(
        File(quer),
        anzahl: 6,
        maxKante: 160,
      );
      expect(bilder, hasLength(6));
      final erstes = img.decodeJpg(bilder!.first)!;
      expect((erstes.width, erstes.height), (160, 90));
      // Verschieden: testsrc zählt im Bild mit.
      expect(bilder.first, isNot(equals(bilder.last)));

      final aufrecht = await DesktopImageTools.videobilder(
        File(hochkant),
        anzahl: 3,
        maxKante: 160,
      );
      expect(aufrecht, hasLength(3));
      final a = img.decodeJpg(aufrecht!.first)!;
      expect((a.width, a.height), (90, 160));
    });

    testWidgets('der Abpraller: vorwärts, rückwärts', (tester) async {
      await tester.runAsync(() async {
        final w = await werkzeuge();
        if (w == null) return;
        final (ffmpeg, ffprobe) = w;
        // Vier Bilder in vier Farben.
        const farben = [
          (250, 20, 20),
          (20, 250, 20),
          (20, 20, 250),
          (250, 250, 250),
        ];
        final bilder = [
          for (final (r, g, b) in farben)
            flaeche(r, g, b, breite: 64, hoehe: 48),
        ];
        final ziel = File(p.join(temp.path, 'abpraller.mp4'));
        final e = await schreibeAbpraller(
          bilder,
          ziel,
          runden: 1,
          bilderJeSekunde: 10,
          ffmpeg: ffmpeg,
        );
        expect(e.ausgang, Videoausgang.fertig, reason: '${e.meldung}');

        final roh = await Process.run(ffmpeg, [
          '-v', 'error', '-i', ziel.path, //
          '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-',
        ], stdoutEncoding: null);
        expect(roh.exitCode, 0, reason: '${roh.stderr}');
        final daten = roh.stdout as List<int>;
        const groesse = 64 * 48 * 3;
        expect(daten.length ~/ groesse, 6, reason: '0 1 2 3 2 1');
        int farbe(int bild) {
          final o = bild * groesse + (24 * 64 + 32) * 3;
          final (r, g, b) = (daten[o], daten[o + 1], daten[o + 2]);
          if (r > 200 && g > 200) return 3;
          if (r > 200) return 0;
          if (g > 200) return 1;
          return 2;
        }

        expect([for (var i = 0; i < 6; i++) farbe(i)], [0, 1, 2, 3, 2, 1]);
      });
    });
  });
}
