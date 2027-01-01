import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:farbverwaltung/farbverwaltung.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/bildzuschnitt.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/wasserzeichen.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/develop_render.dart';
import 'package:photo_vault/services/export_service.dart';
import 'package:photo_vault/services/exportlauf.dart';
import 'package:photo_vault/services/farbverwaltung.dart';
import 'package:photo_vault/services/library_location.dart';
import 'package:photo_vault/services/native_image_converter.dart';
import 'package:photo_vault/services/raw_praezision.dart';
import 'package:photo_vault/services/tiff16_export.dart';
import 'package:photo_vault/state/library_state.dart';

/// Der Export als 16-Bit-TIFF mit Entwicklung (#788): Die Entwicklung kommt
/// aus dem Original wie beim JPEG in voller Auflösung, nur mit 16 Bit je
/// Kanal, und das TIFF trägt Profil, Aufnahmeangaben und Wasserzeichen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths paths;
  late LibraryState library;
  late Directory ziel;

  /// Was der Kanal mit `sechzehnBit` zu rendern bekam.
  late List<Map<Object?, Object?>> entwickelt;

  /// Wie viele Renderaufträge gleichzeitig liefen, höchstens.
  late int hoechstensGleichzeitig;
  var laufen = 0;

  /// Ein Pfad, für den der Kanal nichts liefert (wie ein Original, das
  /// sich nicht lesen lässt).
  String? nichtRenderbar;

  // Klein, damit die Tests schnell bleiben; die Masse rechnet der Kanal
  // wie Core Image aus diesen.
  var breite = 80, hoehe = 60;
  final zuschnitt = Bildzuschnitt(
    links: 0.1,
    oben: 0.1,
    breite: 0.8,
    hoehe: 0.8,
  );
  final icc = Farbengine.standard(Standardfarbraum.displayP3);

  Uint8List jpeg(int w, int h, int r, int g, int b) {
    final bild = img.Image(width: w, height: h);
    img.fill(bild, color: img.ColorRgb8(r, g, b));
    return Uint8List.fromList(img.encodeJpg(bild, quality: 50));
  }

  /// Die Antwort von `Ausgabe16` in ImageConverter.swift: einfarbig
  /// mittelgrau mit 16 Bit (0x8080 wäre 8 Bit hochgerechnet; 0x8123 nicht).
  Uint8List antwort16(int w, int h, Uint8List profil) {
    final start = (16 + profil.length + 7) ~/ 8 * 8;
    final b = Uint8List(start + w * h * 6);
    b.setAll(0, 'PV16'.codeUnits);
    final d = ByteData.sublistView(b)
      ..setUint32(4, w, Endian.little)
      ..setUint32(8, h, Endian.little)
      ..setUint32(12, profil.length, Endian.little);
    b.setAll(16, profil);
    for (var i = start; i < b.length; i += 2) {
      d.setUint16(i, 0x8123, Endian.little);
    }
    return b;
  }

  setUp(() async {
    nichtRenderbar = null;
    breite = 80;
    hoehe = 60;
    hoechstensGleichzeitig = 0;
    laufen = 0;
    wurzel = Directory.systemTemp.createTempSync('pv_export_tiff16_');
    LibraryLocation.nutzeFuerTests(anker: wurzel);
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    library = LibraryState()
      ..db = db
      ..paths = paths;
    ziel = Directory(p.join(wurzel.path, 'ziel'))..createSync();
    entwickelt = [];
    DevelopRender.istMassgeblichFuerTests = false;
    NativeImageConverter.kanalFuerTests = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('photo_vault/image_convert'),
          (aufruf) async {
            final a = aufruf.arguments as Map<Object?, Object?>?;
            switch (aufruf.method) {
              case 'ping':
                return true;
              case 'developImage':
                expect(a!['sechzehnBit'], isTrue, reason: 'nur 16 Bit hier');
                entwickelt.add(a);
                laufen++;
                if (laufen > hoechstensGleichzeitig) {
                  hoechstensGleichzeitig = laufen;
                }
                await Future<void>.delayed(const Duration(milliseconds: 5));
                laufen--;
                final pfad = a['path']! as String;
                if (pfad == nichtRenderbar) return null;
                final z = a['zuschnittBreite'] == null
                    ? Bildzuschnitt.ganz
                    : Bildzuschnitt(
                        links: a['zuschnittLinks']! as double,
                        oben: a['zuschnittOben']! as double,
                        breite: a['zuschnittBreite']! as double,
                        hoehe: a['zuschnittHoehe']! as double,
                        drehungen: a['zuschnittDrehungen']! as int,
                      );
                final m = masseNachZuschnitt(z, breite, hoehe);
                final kante = a['maxDimension']! as int;
                final lang = m.breite > m.hoehe ? m.breite : m.hoehe;
                final f = kante < lang ? kante / lang : 1.0;
                final profil = switch (a) {
                  {'ausgabeprofil': final Uint8List p} => p,
                  {'ausgabeSrgb': true} => Farbengine.standard(
                    Standardfarbraum.srgb,
                  ),
                  _ => icc,
                };
                // Ein riesiges Bild schickt der Test nicht wirklich hin und
                // her; die Kante hat er dann schon gesehen.
                if (m.breite * f * m.hoehe * f > 1e6) {
                  return antwort16(8, 6, profil);
                }
                return antwort16(
                  (m.breite * f).round(),
                  (m.hoehe * f).round(),
                  profil,
                );
            }
            return null;
          },
        );
  });

  tearDown(() async {
    DevelopRender.istMassgeblichFuerTests = null;
    NativeImageConverter.kanalFuerTests = null;
    LibraryLocation.zuruecksetzenFuerTests();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('photo_vault/image_convert'),
          null,
        );
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<AssetData> foto({
    String name = 'berg.jpg',
    int rot = 200,
    bool entwickelt = true,
    bool mitMaske = true,
  }) async {
    // Verschiedene Farben: Gleiche Dateien nähme der Import nur einmal.
    final rein = File(p.join(wurzel.path, name))
      ..writeAsBytesSync(jpeg(8, 6, rot, 0, 0));
    final id = (await ImportService(db, paths).importFile(rein.path)).assetId!;
    await db.updateThumbnailInfo(id, widthPx: breite, heightPx: hoehe);
    if (entwickelt) {
      final gespeichert = paths.developedRelativePath(id);
      paths.absolute(gespeichert)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(jpeg(8, 6, 0, 0, 200));
      await db.saveDevelopResult(
        id,
        settings: DevelopSettingsCompanion.insert(
          assetId: id,
          exposure: const Value(0.7),
          cropJson: Value(zuschnitt.json),
          updatedAt: DateTime(2027, 1, 1),
        ),
        developedRelativePath: gespeichert,
      );
    }
    if (mitMaske && entwickelt) {
      final maske = 'masken/$name.png';
      paths.absolute(maske)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(img.encodePng(img.Image(width: 4, height: 3)));
      await db.createDevelopMask(
        DevelopMasksCompanion.insert(
          assetId: id,
          maskRelativePath: maske,
          label: 'Himmel',
          exposure: const Value(-0.5),
          createdAt: DateTime(2027, 1, 1),
        ),
      );
    }
    return (await db.assetById(id))!;
  }

  ExportService dienst() => ExportService(paths, library: library);

  img.Image lies(String name) {
    final bytes = File(p.join(ziel.path, name)).readAsBytesSync();
    expect(RawPraezision.istTiff16(bytes), isTrue);
    return img.decodeTiff(bytes)!;
  }

  /// Das eingebettete Farbprofil (Eintrag 0x8773 im ersten Verzeichnis) –
  /// der TIFF-Leser des Bildpakets reicht es nicht weiter.
  Uint8List? profilIn(String name) {
    final b = File(p.join(ziel.path, name)).readAsBytesSync();
    final d = ByteData.sublistView(b);
    final start = d.getUint32(4);
    for (var i = 0; i < d.getUint16(start); i++) {
      final e = start + 2 + i * 12;
      if (d.getUint16(e) == 0x8773) {
        final laenge = d.getUint32(e + 4), ab = d.getUint32(e + 8);
        return Uint8List.sublistView(b, ab, ab + laenge);
      }
    }
    return null;
  }

  test('aus dem Original mit Reglern, Maske und Zuschnitt, 16 Bit, mit '
      'Profil und Aufnahmeangaben', () async {
    final a = await foto();
    final name = await dienst().exportAsset(
      a,
      ziel.path,
      groesse: Exportgroesse.tiff16,
    );
    expect(p.extension(name), '.tiff');
    final aufruf = entwickelt.single;
    expect(aufruf['path'], paths.absolute(a.relativePath).path);
    expect(aufruf['exposure'], 0.7);
    expect(aufruf['zuschnittBreite'], 0.8);
    expect(((aufruf['masks']! as List).single! as Map)['exposure'], -0.5);
    expect(aufruf['maxDimension'], 80, reason: 'volle Auflösung');
    // „original“: Core Image behält Display P3, wie beim JPEG.
    expect(aufruf.containsKey('ausgabeprofil'), isFalse);
    expect(aufruf.containsKey('ausgabeSrgb'), isFalse);

    final bild = lies(name);
    expect((bild.width, bild.height), (64, 48), reason: '80 % von 80 × 60');
    expect(bild.getPixel(3, 3).r, 0x8123, reason: 'nicht auf 8 Bit gerundet');
    expect(profilIn(name), icc);
    expect(bild.exif.exifIfd['DateTimeOriginal'], isNotNull);
    expect(bild.exif.gpsIfd.isEmpty, isTrue, reason: 'ohne „Ort mitgeben“');
  });

  test('ein Foto ohne Entwicklung: das Original, neutral', () async {
    final a = await foto(entwickelt: false);
    await dienst().exportAsset(a, ziel.path, groesse: Exportgroesse.tiff16);
    final aufruf = entwickelt.single;
    expect(aufruf['path'], paths.absolute(a.relativePath).path);
    expect(aufruf['exposure'], 0.0);
    expect(aufruf['masks'], isEmpty);
  });

  test('das Ausgabeprofil der Farbverwaltung geht an Core Image', () async {
    final farbe = await Farbverwaltung.fuer(paths);
    await farbe.speichern(const Farbeinstellungen(ausgabe: 'srgb'));
    final a = await foto(mitMaske: false);
    final name = await dienst().exportAsset(
      a,
      ziel.path,
      groesse: Exportgroesse.tiff16,
    );
    expect(
      entwickelt.single['ausgabeprofil'],
      Farbengine.standard(Standardfarbraum.srgb),
    );
    expect(profilIn(name), Farbengine.standard(Standardfarbraum.srgb));
  });

  test('fehlt eine Maske: die gespeicherte Fassung mit 16 Bit, und der '
      'Lauf zählt es', () async {
    final a = await foto();
    paths.absolute('masken/berg.jpg.png').deleteSync();
    final bilanz = await Exportlauf(
      dienst(),
      ziel.path,
      vorgabe: Exportvorgabe.ausGroesse(Exportgroesse.tiff16),
    ).laufe([a]);
    expect(bilanz.exportiert, 1);
    expect(bilanz.nurGespeicherteFassung, 1);
    final aufruf = entwickelt.single;
    expect(aufruf['path'], paths.absolute(a.developedRelativePath!).path);
    expect(aufruf['exposure'], 0.0, reason: 'die Fassung ist schon entwickelt');
    expect(aufruf['zuschnittBreite'], isNull);
  });

  test('lässt sich das Original nicht rendern: ebenso', () async {
    final a = await foto(mitMaske: false);
    nichtRenderbar = paths.absolute(a.relativePath).path;
    var begrenzt = 0;
    final name = await dienst().exportAsset(
      a,
      ziel.path,
      groesse: Exportgroesse.tiff16,
      nurGespeicherteFassung: () => begrenzt++,
    );
    expect(begrenzt, 1);
    expect(entwickelt.map((e) => e['path']), [
      paths.absolute(a.relativePath).path,
      paths.absolute(a.developedRelativePath!).path,
    ]);
    expect(p.extension(name), '.tiff');
  });

  test('eine Restaurierung geht vor', () async {
    final a = await foto();
    const restauriert = 'restauriert/berg.jpg';
    paths.absolute(restauriert)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(jpeg(8, 6, 90, 90, 90));
    await (db.update(db.assets)..where((t) => t.id.equals(a.id))).write(
      const AssetsCompanion(restoredRelativePath: Value(restauriert)),
    );
    await dienst().exportAsset(
      (await db.assetById(a.id))!,
      ziel.path,
      groesse: Exportgroesse.tiff16,
    );
    final aufruf = entwickelt.single;
    expect(aufruf['path'], paths.absolute(restauriert).path);
    expect(aufruf['exposure'], 0.0);
    expect(aufruf['masks'], isEmpty);
  });

  test('Wasserzeichen und Ort wie beim JPEG', () async {
    final a = await foto(mitMaske: false);
    await (db.update(db.assets)..where((t) => t.id.equals(a.id))).write(
      const AssetsCompanion(latitude: Value(47.5), longitude: Value(8.5)),
    );
    final logo = Uint8List.fromList(
      img.encodePng(
        img.fill(
          img.Image(width: 4, height: 2),
          color: img.ColorRgb8(255, 0, 0),
        ),
      ),
    );
    final name = await dienst().exportAsset(
      (await db.assetById(a.id))!,
      ziel.path,
      vorgabe: Exportvorgabe(
        nachJpeg: true,
        tiff16: true,
        ortMitgeben: true,
        wasserzeichen: Wasserzeichen(
          art: Wasserzeichenart.bild,
          bild: logo,
          deckkraft: 1,
          rand: 0,
        ),
      ),
    );
    final bild = lies(name);
    final ecke = bild.getPixel(bild.width - 2, bild.height - 2);
    expect(ecke.r, greaterThan(60000), reason: 'das Logo unten rechts');
    expect(ecke.g, lessThan(20000));
    expect(bild.getPixel(3, 3).r, 0x8123, reason: 'sonst unverändert');
    expect(bild.exif.gpsIfd['GPSLatitudeRef']?.toString(), 'N');
  });

  test('ein Foto nach dem anderen, auch wenn der Lauf mehrere '
      'nebeneinander rechnet', () async {
    final fotos = [
      for (final (i, n) in ['a.jpg', 'b.jpg', 'c.jpg'].indexed)
        await foto(name: n, rot: 100 + 40 * i, mitMaske: false),
    ];
    final bilanz = await Exportlauf(
      dienst(),
      ziel.path,
      vorgabe: Exportvorgabe.ausGroesse(Exportgroesse.tiff16),
      nebeneinander: 3,
    ).laufe(fotos);
    expect(bilanz.exportiert, 3);
    expect(entwickelt, hasLength(3));
    expect(hoechstensGleichzeitig, 1);
  });

  test('ein Riesenpanorama kommt mit höchstens 100 MP', () async {
    breite = 30000;
    hoehe = 10000;
    final a = await foto(entwickelt: false);
    await dienst().exportAsset(a, ziel.path, groesse: Exportgroesse.tiff16);
    final kante = entwickelt.single['maxDimension']! as int;
    expect(kante * kante / 3, lessThanOrEqualTo(tiff16HoechstensPixel));
    expect(kante, greaterThan(17000));
  });

  test(
    'unter Linux und Windows nicht – ausgelassen statt still als JPEG',
    () async {
      DevelopRender.istMassgeblichFuerTests = true;
      expect(tiff16MitEntwicklungMoeglich, isFalse);
      final a = await foto(mitMaske: false);
      final bilanz = await Exportlauf(
        dienst(),
        ziel.path,
        vorgabe: Exportvorgabe.ausGroesse(Exportgroesse.tiff16),
      ).laufe([a]);
      expect(bilanz.exportiert, 0);
      expect(bilanz.gescheitert, 1);
      expect(ziel.listSync(), isEmpty);
    },
  );

  group('die Vorgabe', () {
    test('nur gerendert und nie beim Datenschutzexport', () {
      expect(const Exportvorgabe(tiff16: true).tiff16, isFalse);
      expect(const Exportvorgabe(nachJpeg: true, tiff16: true).tiff16, isTrue);
      expect(
        const Exportvorgabe(
          nachJpeg: true,
          tiff16: true,
          metadatenEntfernen: true,
        ).tiff16,
        isFalse,
      );
      final g = Exportvorgabe.ausGroesse(Exportgroesse.tiff16);
      expect(
        (g.nachJpeg, g.tiff16, g.maxKante, g.raw16),
        (true, true, null, false),
      );
      expect(Exportvorgabe.ausGroesse(Exportgroesse.web).tiff16, isFalse);
    });

    test('eine gespeicherte Vorgabe sagt es mit ihrem Format', () {
      ExportPresetData vorgabe({String? format, bool nachJpeg = true}) =>
          ExportPresetData(
            id: 1,
            name: 'Druck',
            nachJpeg: nachJpeg,
            maxKante: 6000,
            qualitaet: 0.9,
            namensmuster: '{name}',
            xmpDaneben: true,
            erstelltAm: DateTime(2026, 12, 30),
            ortMitgeben: false,
            format: format,
          );
      expect(Exportvorgabe.ausPreset(vorgabe()).tiff16, isFalse);
      final t = Exportvorgabe.ausPreset(vorgabe(format: exportformatTiff16));
      expect((t.tiff16, t.maxKante), (true, 6000));
      expect(
        Exportvorgabe.ausPreset(
          vorgabe(format: exportformatTiff16, nachJpeg: false),
        ).tiff16,
        isFalse,
      );
    });
  });
}
