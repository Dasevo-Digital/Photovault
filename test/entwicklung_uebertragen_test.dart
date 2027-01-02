import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:kern/db/database.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault/services/automasken.dart';
import 'package:photo_vault/state/library_state.dart';

/// Ein Ersatz für das Segmentierungsmodell: Es wählt um jeden Punkt
/// „vorne“ ein Quadrat und zählt, wie oft es vorbereitet wurde.
class _ErsatzSegmentierer implements Segmentierer {
  var vorbereitet = 0;

  @override
  Future<Maskenfrage> bereite(img.Image bild) async {
    vorbereitet++;
    return (punkte) async {
      final m = img.Image(width: bild.width, height: bild.height);
      for (final (x, y) in punkte.vorne) {
        img.fillRect(
          m,
          x1: (x * bild.width).round() - 8,
          y1: (y * bild.height).round() - 8,
          x2: (x * bild.width).round() + 8,
          y2: (y * bild.height).round() + 8,
          color: img.ColorRgb8(255, 255, 255),
        );
      }
      return m;
    };
  }
}

/// Das Übertragen von Entwicklungseinstellungen auf andere Fotos – die
/// Zwischenablage nach Lightroom-Vorbild. Geprüft wird vor allem, was NICHT
/// mitwandert: gesperrte Fotos, Videos und Masken.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempRoot;
  late AppDatabase db;
  late StoragePaths paths;
  late ImportService imp;
  late LibraryState lib;
  late List<List<Map<Object?, Object?>>> gerendert;
  const kanal = MethodChannel('photo_vault/image_convert');

  setUp(() async {
    // Der native Wandler antwortet im Prüfstand nicht von selbst. Wie der
    // echte rendert dieser nur, was es gibt; dazu merkt er sich die Masken
    // jedes Aufrufs. Für alle Tests der Datei: Ob der Kanal da ist, merkt
    // sich der Wandler beim ersten Aufruf bis zum Ende der Datei.
    gerendert = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, (aufruf) async {
          if (aufruf.method != 'developImage') return null;
          final argumente = aufruf.arguments as Map;
          if (!File(argumente['path'] as String).existsSync()) return null;
          gerendert.add([
            for (final m in argumente['masks'] as List)
              m as Map<Object?, Object?>,
          ]);
          return Uint8List.fromList(
            img.encodeJpg(img.Image(width: 8, height: 6)),
          );
        });
    tempRoot = Directory.systemTemp.createTempSync('pv_uebertrag_');
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(
      Directory(p.join(tempRoot.path, 'lib')),
    );
    imp = ImportService(db, paths);
    lib = LibraryState()
      ..db = db
      ..paths = paths;
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, null);
    await db.close();
    tempRoot.deleteSync(recursive: true);
  });

  Future<String> importiere(String name, int fuellung) async {
    final inc = Directory(p.join(tempRoot.path, 'in'))
      ..createSync(recursive: true);
    final f = File(p.join(inc.path, name))
      ..writeAsBytesSync(List.filled(64, fuellung));
    return (await imp.importFile(f.path)).assetId!;
  }

  Future<void> entwickle(String id, {double belichtung = 1.5}) async {
    await db.saveDevelopResult(
      id,
      settings: DevelopSettingsCompanion.insert(
        assetId: id,
        exposure: Value(belichtung),
        contrast: const Value(0.3),
        updatedAt: DateTime.now(),
      ),
      developedRelativePath: 'developed/$id.jpg',
    );
  }

  test('ohne entwickeltes Quellfoto lässt sich nichts kopieren', () async {
    final id = await importiere('roh.jpg', 1);
    expect(await lib.kopiereEntwicklungVon(id), isFalse);
    expect(lib.hatKopierteEntwicklung, isFalse);
  });

  test('kopieren legt die Werte in die Zwischenablage', () async {
    final id = await importiere('quelle.jpg', 2);
    await entwickle(id, belichtung: 1.5);

    expect(await lib.kopiereEntwicklungVon(id), isTrue);
    expect(lib.kopierteEntwicklung!.exposure, 1.5);
    expect(lib.kopierteEntwicklung!.contrast, 0.3);

    lib.leereEntwicklungsZwischenablage();
    expect(lib.hatKopierteEntwicklung, isFalse);
  });

  test('der aktuelle Reglerstand lässt sich ohne Speichern kopieren', () async {
    // Das Speichern schliesst den Entwickeln-Bildschirm; müsste man erst
    // speichern, käme man nie zum Kopieren (Fehlerbericht). Deshalb nimmt
    // setzeKopierteEntwicklung beliebige Werte entgegen – auch für ein
    // Foto, das noch gar keine gespeicherte Entwicklung hat.
    final id = await importiere('ungespeichert.jpg', 9);
    expect(await db.developSettingsForAsset(id), isNull);

    lib.setzeKopierteEntwicklung(
      DevelopSettingsData(
        assetId: id,
        exposure: 0.75,
        contrast: -0.2,
        shadows: 0,
        highlights: 0,
        sharpness: 0,
        noiseReduction: 0,
        clarity: 0,
        vignette: 0,
        lutStrength: 1,
        lensCorrectionEnabled: true,
        dehaze: 0,
        structure: 0,
        grain: 0,
        defringePurple: 0,
        defringeGreen: 0,
        lensDistortion: 0,
        lensVignetting: 0,
        lensTcaRed: 0,
        lensTcaBlue: 0,
        updatedAt: DateTime.now(),
      ),
    );

    expect(lib.hatKopierteEntwicklung, isTrue);
    expect(lib.kopierteEntwicklung!.exposure, 0.75);
    expect(lib.kopierteEntwicklung!.contrast, -0.2);
  });

  test('ohne Zwischenablage passiert nichts', () async {
    final ziel = await importiere('ziel.jpg', 3);
    final schritte = await lib.uebertrageEntwicklung([ziel]).toList();
    expect(schritte.single.total, 0);
    expect(await db.developSettingsForAsset(ziel), isNull);
  });

  test('gesperrte Fotos und Videos bleiben aussen vor', () async {
    final quelle = await importiere('quelle2.jpg', 4);
    await entwickle(quelle);
    await lib.kopiereEntwicklungVon(quelle);

    final gesperrt = await importiere('geheim.jpg', 5);
    await db.setAssetsLocked([gesperrt], true);

    // Der Zähler im Fortschritt gibt die tatsächlich bearbeiteten Fotos an.
    final schritte = await lib.uebertrageEntwicklung([gesperrt]).toList();
    expect(
      schritte.first.total,
      0,
      reason:
          'ein gesperrtes Foto liegt verschlüsselt vor und darf nicht '
          'entwickelt werden',
    );
    expect(await db.developSettingsForAsset(gesperrt), isNull);
  });

  test('das Quellfoto selbst wird übersprungen', () async {
    final quelle = await importiere('quelle3.jpg', 6);
    await entwickle(quelle);
    await lib.kopiereEntwicklungVon(quelle);

    final schritte = await lib.uebertrageEntwicklung([quelle]).toList();
    expect(
      schritte.first.total,
      0,
      reason:
          'sich selbst zu überschreiben hätte nur einen Verlaufseintrag '
          'ohne Änderung zur Folge',
    );
  });

  test('Masken des Quellfotos wandern nicht mit', () async {
    final quelle = await importiere('mitmaske.jpg', 7);
    await entwickle(quelle);
    await db.createDevelopMask(
      DevelopMasksCompanion.insert(
        assetId: quelle,
        maskRelativePath: 'masks/$quelle-1.png',
        label: 'Himmel',
        createdAt: DateTime.now(),
        exposure: const Value(2.0),
      ),
    );
    expect(await db.masksForAsset(quelle), hasLength(1));

    await lib.kopiereEntwicklungVon(quelle);
    final ziel = await importiere('ohnemaske.jpg', 8);
    await lib.uebertrageEntwicklung([ziel]).drain<void>();

    expect(
      await db.masksForAsset(ziel),
      isEmpty,
      reason:
          'eine Maske umschliesst einen Ort im Quellbild und hätte im '
          'Zielbild keine Entsprechung',
    );
  });

  test('ein Foto ohne Original zählt nicht als erledigt (BEA-058)', () async {
    // Der Wandler aus setUp rendert nur, was es gibt.
    final quelle = await importiere('quelle4.jpg', 10);
    await entwickle(quelle);
    await lib.kopiereEntwicklungVon(quelle);
    final weg = await importiere('weg.jpg', 12);
    final ohne = (await db.assetById(weg))!;
    paths.absolute(ohne.relativePath).deleteSync();

    final schritte = await lib.uebertrageEntwicklung([weg]).toList();
    final gescheitert = [
      for (final s in schritte)
        if (s.gescheitert) s.currentFile,
    ];
    expect(gescheitert, ['weg.jpg'], reason: 'das Scheitern wird gemeldet');
    expect(schritte.last.getan, 0, reason: 'erledigt ist nichts');
    expect(await db.developSettingsForAsset(weg), isNull);
  });

  test(
    'automatische Masken werden auf jedem Zielfoto neu gesucht (#542)',
    () async {
      // Die Reihenfolge der Masken ergibt sich aus dem Anlegen, sekundengenau.
      var sekunde = 0;
      Future<void> maske(
        String assetId,
        String name, {
        String? automatik,
        double belichtung = 0,
      }) async {
        final pfad = paths.maskRelativePath('$name-$assetId');
        final datei = paths.absolute(pfad);
        await datei.parent.create(recursive: true);
        await datei.writeAsBytes(img.encodePng(img.Image(width: 4, height: 4)));
        final anlegen = MaskeAnlegen(
          assetId,
          pfad,
          name,
          angelegt: DateTime(2026, 5, 1, 12, 0, sekunde++),
        );
        await db.fuehreAus(anlegen);
        await db.fuehreAus(
          MaskeneinstellungAendern(
            anlegen.id,
            DevelopMasksCompanion(
              exposure: Value(belichtung),
              automatik: Value(automatik),
            ),
          ),
        );
      }

      // Die Quelle: ein dunklerer Himmel, ein helleres Motiv und ein
      // Pinselstrich.
      final quelle = await importiere('quelle5.jpg', 13);
      await entwickle(quelle);
      await maske(quelle, 'Himmel', automatik: 'himmel', belichtung: -0.7);
      await maske(quelle, 'Motiv', automatik: 'motiv', belichtung: 0.5);
      await maske(quelle, 'Pinsel', belichtung: 2);
      expect(await lib.kopiereEntwicklungVon(quelle), isTrue);
      expect(lib.kopierteAutomasken.map((v) => v.art), [
        Automaske.himmel,
        Automaske.motiv,
      ]);

      // Das Ziel: Himmel oben, unruhiger Grund unten.
      final bild = img.Image(width: 160, height: 120);
      for (var y = 0; y < 120; y++) {
        for (var x = 0; x < 160; x++) {
          if (y < 50) {
            bild.setPixelRgb(x, y, 90 + y ~/ 3, 150 + y ~/ 4, 235);
          } else {
            final g = 60 + (x * 37 + y * 91) % 90;
            bild.setPixelRgb(x, y, g ~/ 2, g, g ~/ 3);
          }
        }
      }
      final eingang = Directory(p.join(tempRoot.path, 'in'))
        ..createSync(recursive: true);
      final datei = File(p.join(eingang.path, 'landschaft.png'))
        ..writeAsBytesSync(img.encodePng(bild));
      final ziel = (await imp.importFile(datei.path)).assetId!;

      final modell = _ErsatzSegmentierer();
      lib.automaskenErsatz = modell;
      final schritte = await lib.uebertrageEntwicklung([ziel]).toList();
      expect(schritte.last.getan, 1, reason: '${schritte.last.grund}');
      expect(modell.vorbereitet, 1, reason: 'das Modell fragt nur das Motiv');

      // Die neu gesuchten Masken mit den Reglern der Quelle – der
      // Pinselstrich wandert nicht mit.
      final masken = await db.masksForAsset(ziel);
      expect([for (final m in masken) m.automatik], ['himmel', 'motiv']);
      expect([for (final m in masken) m.exposure], [-0.7, 0.5]);
      // Gerendert wird mit genau diesen Masken. Mithören lässt sich das nur
      // unter macOS: Dort rendert Core Image über den Kanal oben. Unter
      // Linux und Windows rechnet der Shader (DevelopRender.istMassgeblich),
      // ohne den Kanal.
      if (Platform.isMacOS) {
        final ebenen = gerendert.single;
        expect([for (final m in ebenen) m['exposure']], [-0.7, 0.5]);
        expect(
          [for (final m in ebenen) m['path']],
          [for (final m in masken) paths.absolute(m.maskRelativePath).path],
        );
      }

      // Die Himmelsmaske ist die des Zielfotos: oben hell, unten dunkel.
      final himmel = img.decodePng(
        paths.absolute(masken.first.maskRelativePath).readAsBytesSync(),
      )!;
      expect(himmel.getPixel(80, 10).r, greaterThan(230));
      expect(himmel.getPixel(80, 110).r, lessThan(25));
    },
  );
}
