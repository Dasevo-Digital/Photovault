import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/automasken.dart';

/// Automatische Masken (#542): der Himmel aus Farbe, Glätte und Lage, die
/// Punkte für das Modell, und das Übertragen, bei dem jede Art auf dem
/// Zielfoto neu gesucht wird – mit einem Ersatz für das Modell.

/// Ein Bild mit blauem Himmel oben (sanfter Verlauf) über unruhigem Grund
/// ab [horizont], dazu ein dunkler Baum, der in den Himmel ragt.
img.Image landschaft({int b = 200, int h = 150, int horizont = 70}) {
  final zufall = math.Random(3);
  final bild = img.Image(width: b, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < b; x++) {
      if (y < horizont) {
        bild.setPixelRgb(x, y, 80 + y ~/ 3, 140 + y ~/ 4, 235);
      } else {
        final g = 60 + zufall.nextInt(90);
        bild.setPixelRgb(x, y, g ~/ 2, g, g ~/ 3);
      }
    }
  }
  // Der Baum: ein dunkler Stamm mit Krone.
  img.fillRect(
    bild,
    x1: 30,
    y1: 35,
    x2: 34,
    y2: 70,
    color: img.ColorRgb8(40, 30, 20),
  );
  img.fillCircle(
    bild,
    x: 32,
    y: 32,
    radius: 12,
    color: img.ColorRgb8(30, 70, 25),
  );
  return bild;
}

int grau(img.Image m, int x, int y) => m.getPixel(x, y).r.toInt();

/// Ein Ersatz für das Modell: Zu jedem Punkt „vorne“ wählt es ein Quadrat
/// darum; es merkt sich, wonach gefragt wurde.
class ErsatzSegmentierer implements Segmentierer {
  final fragen = <Maskenpunkte>[];
  var vorbereitet = 0;

  @override
  Future<Maskenfrage> bereite(img.Image bild) async {
    vorbereitet++;
    return (punkte) async {
      fragen.add(punkte);
      final m = img.Image(width: bild.width, height: bild.height);
      for (final (px, py) in punkte.vorne) {
        img.fillRect(
          m,
          x1: (px * bild.width).round() - 10,
          y1: (py * bild.height).round() - 10,
          x2: (px * bild.width).round() + 10,
          y2: (py * bild.height).round() + 10,
          color: img.ColorRgb8(255, 255, 255),
        );
      }
      return m;
    };
  }
}

void main() {
  group('Himmel', () {
    test('oben blau und glatt ist Himmel, der Grund und der Baum nicht', () {
      final m = himmelsmaske(landschaft())!;
      expect((m.width, m.height), (200, 150));
      expect(grau(m, 100, 10), greaterThan(230));
      expect(grau(m, 150, 50), greaterThan(230));
      expect(grau(m, 100, 120), lessThan(25), reason: 'der Grund');
      expect(grau(m, 32, 32), lessThan(60), reason: 'die Krone');
      expect(grau(m, 32, 55), lessThan(80), reason: 'der Stamm');
      expect(maskenanteil(m), closeTo(70 / 150, 0.08));
    });

    test('ohne Himmel keine Maske', () {
      final zufall = math.Random(9);
      final wald = img.Image(width: 120, height: 90);
      for (final p in wald) {
        final g = 40 + zufall.nextInt(120);
        p.setRgb(g ~/ 3, g, g ~/ 2);
      }
      expect(himmelsmaske(wald), isNull);
    });

    test('Blau, das nicht oben hängt (ein See), ist kein Himmel', () {
      final bild = landschaft(horizont: 40);
      // Ein glatter blauer See unten, durch den Grund vom Himmel getrennt.
      img.fillRect(
        bild,
        x1: 0,
        y1: 110,
        x2: 199,
        y2: 149,
        color: img.ColorRgb8(70, 120, 220),
      );
      final m = himmelsmaske(bild)!;
      expect(grau(m, 100, 10), greaterThan(230));
      expect(grau(m, 100, 130), lessThan(25));
    });
  });

  group('Punkte für das Modell', () {
    test('Motiv: das Auffällige, nicht die Mitte; Ecken als Gegenpunkte', () {
      final zufall = math.Random(5);
      final bild = img.Image(width: 160, height: 120);
      for (final p in bild) {
        final g = 120 + zufall.nextInt(10);
        p.setRgb(g, g, g + 5);
      }
      // Ein rotes Ding rechts der Mitte.
      img.fillCircle(
        bild,
        x: 104,
        y: 50,
        radius: 16,
        color: img.ColorRgb8(220, 30, 30),
      );
      final punkte = motivpunkte(bild);
      final (x, y) = punkte.vorne.first;
      expect(x * 160, closeTo(104, 14));
      expect(y * 120, closeTo(50, 14));
      expect(punkte.hinten, hasLength(4));
    });

    test('Motiv: eine gleichmässige Fläche fragt in der Mitte', () {
      final bild = img.Image(width: 80, height: 60);
      img.fill(bild, color: img.ColorRgb8(90, 90, 90));
      expect(motivpunkte(bild).vorne, [(0.5, 0.5)]);
    });

    test('Motiv: Ein grosses Gesicht macht den Menschen zum Motiv', () {
      final bild = img.Image(width: 80, height: 60);
      final punkte = motivpunkte(
        bild,
        gesichter: [
          (x: 0.4, y: 0.1, b: 0.2, h: 0.2),
          (x: 0.05, y: 0.05, b: 0.05, h: 0.05),
        ],
      );
      expect(punkte.vorne, hasLength(2));
      expect(punkte.vorne.first.$1, closeTo(0.5, 1e-9));
      expect(punkte.vorne.first.$2, closeTo(0.2, 1e-9));
      expect(punkte.vorne.last.$2, closeTo(0.5, 1e-9), reason: 'Oberkörper');
    });

    test('Personen: je Gesicht eine Frage, die grössten zuerst, ohne '
        'winzige; der Oberkörper nur, wo noch Bild ist', () {
      final fragen = personenpunkte([
        (x: 0.1, y: 0.1, b: 0.1, h: 0.1),
        (x: 0.6, y: 0.7, b: 0.2, h: 0.2),
        (x: 0.9, y: 0.9, b: 0.01, h: 0.01),
      ]);
      expect(fragen, hasLength(2));
      expect(fragen.first.vorne.first.$1, closeTo(0.7, 1e-9));
      expect(fragen.first.vorne.first.$2, closeTo(0.8, 1e-9));
      expect(fragen.first.vorne, hasLength(1), reason: 'unten am Rand');
      expect(fragen.last.vorne, hasLength(2));
      expect(personenpunkte(const []), isEmpty);
    });
  });

  test('Umkehren, Vereinigen, Anteil', () {
    final a = img.Image(width: 10, height: 10);
    img.fillRect(
      a,
      x1: 0,
      y1: 0,
      x2: 4,
      y2: 9,
      color: img.ColorRgb8(255, 255, 255),
    );
    final b = img.Image(width: 10, height: 10);
    img.fillRect(
      b,
      x1: 0,
      y1: 0,
      x2: 9,
      y2: 1,
      color: img.ColorRgb8(255, 255, 255),
    );
    expect(maskenanteil(a), closeTo(0.5, 1e-9));
    expect(maskenanteil(umgekehrt(a)), closeTo(0.5, 1e-9));
    expect(grau(umgekehrt(a), 7, 7), 255);
    expect(maskenanteil(vereinigt([a, b])), closeTo(0.6, 1e-9));
  });

  test('Vorgaben als JSON, tolerant gegen Unbekanntes', () {
    const liste = [
      Automaskenvorgabe(
        art: Automaske.himmel,
        name: 'Himmel',
        regler: {'exposure': -0.5, 'temperature': 5200},
      ),
      Automaskenvorgabe(art: Automaske.personen, name: 'Personen'),
    ];
    final json = Automaskenvorgabe.listeAlsJson(liste);
    expect(Automaskenvorgabe.listeAus(json), liste);
    expect(Automaskenvorgabe.listeAlsJson(const []), isNull);
    expect(
      Automaskenvorgabe.listeAus(
        '[{"art":"wolken","name":"x"},{"art":"motiv","name":"Motiv"}]',
      ),
      [const Automaskenvorgabe(art: Automaske.motiv, name: 'Motiv')],
    );
    expect(Automaskenvorgabe.listeAus('kaputt'), isEmpty);
    expect(Automaske.aus(null), isNull);
    expect(Automaske.himmel.brauchtModell, isFalse);
  });

  group('erkenneAutomaske', () {
    final bild = img.Image(width: 100, height: 80);

    test(
      'Motiv und Hintergrund fragen das Modell, Hintergrund umgekehrt',
      () async {
        final s = ErsatzSegmentierer();
        final frage = await s.bereite(bild);
        final motiv = await erkenneAutomaske(
          Automaske.motiv,
          bild,
          frage: () async => frage,
        );
        expect(motiv.ausgang, Automaskenausgang.gefunden);
        expect(grau(motiv.maske!, 50, 40), 255, reason: 'die Mitte');
        final hinten = await erkenneAutomaske(
          Automaske.hintergrund,
          bild,
          frage: () async => frage,
        );
        expect(grau(hinten.maske!, 50, 40), 0);
        expect(grau(hinten.maske!, 2, 2), 255);
      },
    );

    test('ohne Modell, ohne Gesichter', () async {
      expect(
        (await erkenneAutomaske(Automaske.motiv, bild)).ausgang,
        Automaskenausgang.keinModell,
      );
      final s = ErsatzSegmentierer();
      final personen = await erkenneAutomaske(
        Automaske.personen,
        bild,
        frage: () async => s.bereite(bild),
      );
      expect(personen.ausgang, Automaskenausgang.keineGesichter);
      expect(s.vorbereitet, 0, reason: 'ohne Gesicht nicht vorbereitet');
    });

    test('Personen: je Gesicht gefragt, vereinigt', () async {
      final s = ErsatzSegmentierer();
      final e = await erkenneAutomaske(
        Automaske.personen,
        bild,
        gesichter: [
          (x: 0.1, y: 0.1, b: 0.1, h: 0.1),
          (x: 0.7, y: 0.1, b: 0.1, h: 0.1),
        ],
        frage: () => s.bereite(bild),
      );
      expect(e.ausgang, Automaskenausgang.gefunden);
      expect(s.fragen, hasLength(2));
      expect(grau(e.maske!, 15, 12), 255);
      expect(grau(e.maske!, 75, 12), 255);
      expect(grau(e.maske!, 45, 70), 0);
    });
  });

  group('Übertragen: jede Art wird auf dem Zielfoto neu gesucht', () {
    late Directory temp;
    late AppDatabase db;
    late StoragePaths paths;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('pv_automasken_');
      db = AppDatabase(NativeDatabase.memory());
      paths = await StoragePaths.forTesting(
        Directory(p.join(temp.path, 'library')),
      );
    });

    tearDown(() async {
      await db.close();
      await temp.delete(recursive: true);
    });

    Future<AssetData> zielfoto() async {
      final quelle = File(p.join(temp.path, 'ziel.png'))
        ..writeAsBytesSync(img.encodePng(landschaft()));
      final r = await ImportService(
        db,
        paths,
        bildwerkzeuge: const KeineBildwerkzeuge(),
      ).importFile(quelle.path);
      return (await db.assetById(r.assetId!))!;
    }

    Future<int> maske(
      String assetId,
      String name, {
      Automaske? art,
      double belichtung = 0,
    }) async {
      final pfad = paths.maskRelativePath('$name-alt');
      final datei = paths.absolute(pfad);
      await datei.parent.create(recursive: true);
      await datei.writeAsBytes(img.encodePng(img.Image(width: 4, height: 4)));
      final anlegen = MaskeAnlegen(assetId, pfad, name);
      await db.fuehreAus(anlegen);
      await db.fuehreAus(
        MaskeneinstellungAendern(
          anlegen.id,
          DevelopMasksCompanion(
            exposure: Value(belichtung),
            automatik: Value(art?.name),
          ),
        ),
      );
      return anlegen.id;
    }

    test('Himmel und Personen: ersetzt, mit den Reglern der Quelle; '
        'gezeichnete Masken bleiben', () async {
      final ziel = await zielfoto();
      final alterHimmel = await maske(
        ziel.id,
        'Himmel',
        art: Automaske.himmel,
        belichtung: 1,
      );
      final gezeichnet = await maske(ziel.id, 'Pinsel', belichtung: 0.3);
      await db
          .into(db.faces)
          .insert(
            FacesCompanion.insert(
              id: 'g1',
              assetId: ziel.id,
              boxX: 0.6,
              boxY: 0.5,
              boxW: 0.1,
              boxH: 0.12,
            ),
          );

      // Kopiert von einem anderen Foto: eine Himmelsmaske mit -0,7 EV und
      // eine Personenmaske mit mehr Licht.
      const vorgaben = [
        Automaskenvorgabe(
          art: Automaske.himmel,
          name: 'Himmel',
          regler: {'exposure': -0.7},
        ),
        Automaskenvorgabe(
          art: Automaske.personen,
          name: 'Personen',
          regler: {'exposure': 0.4, 'shadows': 0.2},
        ),
      ];
      final s = ErsatzSegmentierer();
      final funde = await findeAutomasken(
        db: db,
        paths: paths,
        asset: ziel,
        vorgaben: vorgaben,
        segmentierer: s,
      );
      expect(funde.map((f) => f.vorgabe.art), [
        Automaske.himmel,
        Automaske.personen,
      ]);
      expect(s.vorbereitet, 1, reason: 'einmal für beide');
      // Gefragt am Gesicht des Zielfotos, nicht des Quellfotos.
      expect(s.fragen.single.vorne.first.$1, closeTo(0.65, 1e-9));

      // Gerendert wird mit der gezeichneten Maske und den Funden, nicht
      // mit dem alten Himmel.
      final ebenen = await maskenebenenMit(db, paths, ziel, funde);
      expect(ebenen, hasLength(3));
      expect(ebenen.map((e) => e.adjustments.exposure), [0.3, -0.7, 0.4]);

      await uebernimmAutomasken(
        db: db,
        paths: paths,
        asset: ziel,
        funde: funde,
      );
      final masken = await db.masksForAsset(ziel.id);
      expect(masken.map((m) => m.id), isNot(contains(alterHimmel)));
      expect(masken.map((m) => m.id), contains(gezeichnet));
      final himmel = masken.singleWhere((m) => m.automatik == 'himmel');
      expect(himmel.exposure, -0.7);
      expect(himmel.label, 'Himmel');
      final personen = masken.singleWhere((m) => m.automatik == 'personen');
      expect(personen.exposure, 0.4);
      expect(personen.shadows, 0.2);
      expect(
        paths.absolute(paths.maskRelativePath('Himmel-alt')).existsSync(),
        isFalse,
        reason: 'die Datei des alten Himmels ist weg',
      );

      // Die neue Himmelsmaske ist die des Zielfotos: oben hell, unten dunkel.
      final png = img.decodePng(
        paths.absolute(himmel.maskRelativePath).readAsBytesSync(),
      )!;
      expect(grau(png, 100, 10), greaterThan(230));
      expect(grau(png, 100, 130), lessThan(25));

      // Die gespeicherte Art macht sie wieder zur Vorgabe.
      final zurueck = await automaskenvorgabenVon(db, ziel.id);
      expect(zurueck.map((v) => v.art), [Automaske.himmel, Automaske.personen]);
      expect(zurueck.first.regler, {'exposure': -0.7});
    });

    test('was sich nicht finden lässt, fällt weg', () async {
      final ziel = await zielfoto();
      final funde = await findeAutomasken(
        db: db,
        paths: paths,
        asset: ziel,
        vorgaben: const [
          Automaskenvorgabe(art: Automaske.personen, name: 'Personen'),
          Automaskenvorgabe(art: Automaske.motiv, name: 'Motiv'),
        ],
      );
      // Keine Gesichter; kein Modell.
      expect(funde, isEmpty);
    });
  });

  test('Regler einer Maske als Vorgabe und zurück', () {
    final regler = maskenreglerVon(
      DevelopMaskData(
        id: 1,
        assetId: 'a',
        maskRelativePath: 'masks/m.png',
        label: 'Himmel',
        exposure: -0.5,
        temperature: 5000,
        contrast: 0,
        shadows: 0.1,
        highlights: 0,
        sharpness: 0,
        noiseReduction: 0,
        lensCorrectionEnabled: true,
        dehaze: 0,
        structure: 0,
        saturation: 0,
        createdAt: DateTime(2026),
      ),
    );
    expect(regler, {'exposure': -0.5, 'temperature': 5000.0, 'shadows': 0.1});
    final a = maskenregler(regler);
    expect(
      (a.exposure, a.temperature, a.tint, a.shadows),
      (-0.5, 5000.0, null, 0.1),
    );
    final werte = maskenwerte(regler, Automaske.himmel);
    expect(werte.automatik.value, 'himmel');
    expect(werte.contrast.value, 0);
  });

  test('ladeMaskenbild verkleinert grosse Fotos', () async {
    final temp = await Directory.systemTemp.createTemp('pv_maskenbild_');
    addTearDown(() => temp.delete(recursive: true));
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final paths = await StoragePaths.forTesting(
      Directory(p.join(temp.path, 'library')),
    );
    final quelle = File(p.join(temp.path, 'gross.png'))
      ..writeAsBytesSync(img.encodePng(img.Image(width: 300, height: 200)));
    final r = await ImportService(
      db,
      paths,
      bildwerkzeuge: const KeineBildwerkzeuge(),
    ).importFile(quelle.path);
    final bild = await ladeMaskenbild(
      paths,
      (await db.assetById(r.assetId!))!,
      kante: 150,
    );
    expect((bild!.width, bild.height), (150, 100));
  });
}
