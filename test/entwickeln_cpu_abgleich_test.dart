import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/services/bildzuschnitt.dart';
import 'package:kern/services/cube_lut.dart';
import 'package:kern/services/develop_color.dart';
import 'package:kern/services/entwickeln_cpu/entwicklung.dart';
import 'package:kern/services/entwicklungswerte.dart';
import 'package:kern/services/objektivprofil.dart';
import 'package:path/path.dart' as p;
import 'package:zierbild/entwickeln_rechnung.dart';
import 'package:zierbild/entwickeln_shader.dart' show texturVonBytes;

/// Die Entwicklung auf dem Prozessor (#793, Paket kern) gegen den echten
/// Shader-Weg (Paket zierbild) – Stufe für Stufe an synthetischen
/// Bildern, dieselben Eingangspunkte auf beiden Wegen.
///
/// **Die Messgrössen.** Je Fall: der grösste Unterschied eines Kanals in
/// Stufen von 255, der Anteil der Werte, die um mehr als eine Stufe
/// abweichen, und der mittlere Unterschied. Die Zahlen stehen am Ende in
/// der Ausgabe.
///
/// **Warum eine Stufe die Grenze ist.** Beide Wege runden nach jeder
/// Stufe auf acht Bit – der Shader-Weg, weil jedes Zwischenbild RGBA8 ist.
/// Skia rechnet `pow` genähert und in einfacher Genauigkeit, hier wird
/// genau gerechnet; wo ein Wert nahe an einer halben Stufe liegt, kippt
/// er um eins. Das trifft gut ein Prozent der Werte und ist die Streuung,
/// die auch zwei Grafikkarten untereinander haben. Jede Stufe, die nur
/// Punkt für Punkt rechnet oder mittelt, bleibt deshalb bei höchstens
/// einer Stufe.
///
/// **Wo mehr erlaubt ist.** Schärfe und Klarheit heben den Unterschied
/// zwischen Bild und weichgezeichneter Fassung an, also auch ein solches
/// Kippen: Eine Stufe Unterschied im Weichbild, in einem hellen Kanal,
/// sind 0,009 lineares Licht; mal der Stärke landet das als Helligkeit in
/// allen drei Kanälen. In einem fast schwarzen Kanal (satte Farben an
/// harten Kanten) ist 0,009 Licht aber gut 25 Stufen in sRGB, weil die
/// Kurve dort steil ist. Für diese Fälle gelten Grenzen für den Anteil und
/// das Mittel; der grösste Unterschied steht dort nur als Obergrenze gegen
/// grobe Fehler.
///
/// **Ganze Ketten** verstärken jedes Kippen weiter, Stufe um Stufe. Dort
/// misst der Test zuerst, wie stark der Shader-Weg selbst auf ein
/// unsichtbares Kippen am Eingang reagiert (der Rauschboden, siehe
/// [vergleicheMitBoden]), und erlaubt dem Prozessor das Doppelte davon.
/// Gemessen liegt er beim Boden: Der Unterschied kommt aus dem Runden,
/// nicht aus der Rechnung. Ein falsches Vorzeichen oder ein vergessener
/// Regler zeigt sich um Grössenordnungen darüber.
void main() {
  late Rechenkreis kreis;
  late Directory temp;

  setUpAll(() async {
    kreis = await Rechenkreis.oeffne(helfer: 4);
    temp = Directory.systemTemp.createTempSync('pv_cpu_abgleich_');
  });
  tearDownAll(() async {
    await kreis.schliesse();
    temp.deleteSync(recursive: true);
  });

  final messungen = <String>[];
  tearDownAll(() {
    // ignore: avoid_print
    print('Abgleich Prozessor gegen Shader:\n${messungen.join('\n')}');
  });

  /// Das harte Prüfbild: Verläufe in allen drei Kanälen, Karos aus fast
  /// Schwarz und fast Weiss mit violettem und grünem Saum, Rauschen.
  Uint8List karos(int b, int h) {
    final z = math.Random(7);
    final rgb = Uint8List(b * h * 3);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < b; x++) {
        final i = (y * b + x) * 3;
        var r = 255 * x / (b - 1), g = 255 * y / (h - 1);
        var bl = 255 * (1 - (x + y) / (b + h));
        if (x > b / 3 && x < 2 * b / 3 && y > h / 4 && y < 3 * h / 4) {
          final feld = ((x ~/ 12) + (y ~/ 12)).isEven;
          r = feld ? 240 : 20;
          g = feld ? 235 : 15;
          bl = feld ? 230 : 25;
          if (x % 12 == 0) (r, g, bl) = (150, 40, 170);
          if (y % 12 == 0) (r, g, bl) = (40, 160, 50);
        }
        if (y > 2 * h / 3) {
          final n = z.nextDouble() * 30 - 15;
          r += n;
          g += n;
          bl += n;
        }
        rgb[i] = r.round().clamp(0, 255);
        rgb[i + 1] = g.round().clamp(0, 255);
        rgb[i + 2] = bl.round().clamp(0, 255);
      }
    }
    return rgb;
  }

  /// Ein Bild wie ein Foto: weiche Verläufe und Flecken, feines Rauschen.
  Uint8List weich(int b, int h) {
    final z = math.Random(11);
    final rgb = Uint8List(b * h * 3);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < b; x++) {
        final u = x / b, v = y / h;
        final i = (y * b + x) * 3;
        final n = z.nextDouble() * 6 - 3;
        final r = 120 + 80 * math.sin(6 * u + 2 * v) + 30 * math.cos(17 * v);
        final g = 110 + 70 * math.sin(4 * v + 1) * math.cos(5 * u);
        final bl = 140 + 90 * math.cos(3 * u - 4 * v) - 20 * math.sin(23 * u);
        rgb[i] = (r + n).round().clamp(0, 255);
        rgb[i + 1] = (g + n).round().clamp(0, 255);
        rgb[i + 2] = (bl + n).round().clamp(0, 255);
      }
    }
    return rgb;
  }

  Future<Uint8List> shader(
    Uint8List rgb,
    int b,
    int h,
    DevelopAdjustments a,
    List<MaskAdjustmentLayer> masken,
  ) async {
    final rgba = Uint8List(b * h * 4);
    for (var i = 0, j = 0; i < rgb.length; i += 3, j += 4) {
      rgba[j] = rgb[i];
      rgba[j + 1] = rgb[i + 1];
      rgba[j + 2] = rgb[i + 2];
      rgba[j + 3] = 255;
    }
    final basis = await texturVonBytes(rgba, b, h);
    final bild = (await Entwicklungsrechnung.rechneBild(
      basis,
      adjustments: a,
      masks: masken,
    ))!;
    final roh = (await bild.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final aus = Uint8List(bild.width * bild.height * 3);
    final q = roh.buffer.asUint8List();
    for (var i = 0, j = 0; j < q.length; i += 3, j += 4) {
      aus[i] = q[j];
      aus[i + 1] = q[j + 1];
      aus[i + 2] = q[j + 2];
    }
    basis.dispose();
    bild.dispose();
    return aus;
  }

  Future<Uint8List> prozessor(
    Uint8List rgb,
    int b,
    int h,
    DevelopAdjustments a,
    List<MaskAdjustmentLayer> masken,
  ) async {
    final e = Prozessorentwicklung(kreis);
    try {
      // Wie entwickleZuJpeg: das Objektiv vor allen Reglern (#792).
      final objektiv = a.objektiv.istNeutral
          ? null
          : Profilabbildung(a.objektiv, b, h);
      var x = await e.entwickleMitMasken(Bildpuffer.aus(rgb, b, h), a, [
        for (final m in masken) Prozessormaske(m.maskFilePath, m.adjustments),
      ], objektiv: objektiv);
      x = await e.schneide(x, a.zuschnitt);
      return Uint8List.fromList(x.bytes);
    } finally {
      e.raeumeAuf();
    }
  }

  ({int max, double anteil, double mittel}) unterschied(
    Uint8List s,
    Uint8List c,
  ) {
    var groesster = 0, ueber = 0, summe = 0;
    for (var i = 0; i < s.length; i++) {
      final d = (s[i] - c[i]).abs();
      if (d > groesster) groesster = d;
      if (d > 1) ueber++;
      summe += d;
    }
    return (max: groesster, anteil: ueber / s.length, mittel: summe / s.length);
  }

  String beschreibe(({int max, double anteil, double mittel}) m) =>
      'grösster Unterschied ${m.max}, über einer Stufe '
      '${(100 * m.anteil).toStringAsFixed(3)} %, '
      'im Mittel ${m.mittel.toStringAsFixed(4)}';

  /// Rechnet [a] auf beiden Wegen, hält die Messung fest und prüft sie
  /// gegen die Grenzen: [max] für den grössten Unterschied, [anteil] für
  /// den Anteil der Werte über einer Stufe, [mittel] für den mittleren
  /// Unterschied.
  Future<void> vergleiche(
    String name,
    DevelopAdjustments a, {
    required int max,
    double anteil = 0,
    double mittel = 0.05,
    int b = 240,
    int h = 180,
    bool fotoartig = false,
    List<MaskAdjustmentLayer> masken = const [],
  }) async {
    final rgb = fotoartig ? weich(b, h) : karos(b, h);
    final s = await shader(rgb, b, h, a, masken);
    final c = await prozessor(rgb, b, h, a, masken);
    expect(c.length, s.length, reason: name);
    final m = unterschied(s, c);
    messungen.add('  $name: ${beschreibe(m)}');
    expect(m.max, lessThanOrEqualTo(max), reason: name);
    expect(m.anteil, lessThanOrEqualTo(anteil), reason: name);
    expect(m.mittel, lessThanOrEqualTo(mittel), reason: name);
  }

  /// Für ganze Ketten: Wie weit weicht der Shader-Weg von **sich selbst**
  /// ab, wenn 5 % der Eingangswerte um eine Stufe kippen – so viel, wie
  /// das Runden auf acht Bit über die Stufen einer Kette kippen lässt?
  /// Das ist der Rauschboden der Kette; der Prozessor darf höchstens
  /// doppelt so weit abweichen. Gemessen liegt er meist knapp darüber
  /// oder darunter: Er kippt an jeder Stufe ein wenig, der Boden nur am
  /// Eingang, dafür mehr.
  Future<void> vergleicheMitBoden(
    String name,
    DevelopAdjustments a, {
    int b = 240,
    int h = 180,
    bool fotoartig = false,
    List<MaskAdjustmentLayer> masken = const [],
  }) async {
    final rgb = fotoartig ? weich(b, h) : karos(b, h);
    final z = math.Random(3);
    final gekippt = Uint8List.fromList([
      for (final v in rgb)
        z.nextDouble() < 0.05 ? (v + (z.nextBool() ? 1 : -1)).clamp(0, 255) : v,
    ]);
    final s = await shader(rgb, b, h, a, masken);
    final boden = unterschied(s, await shader(gekippt, b, h, a, masken));
    final m = unterschied(s, await prozessor(rgb, b, h, a, masken));
    messungen.add(
      '  $name: ${beschreibe(m)}\n'
      '    Rauschboden des Shader-Wegs: ${beschreibe(boden)}',
    );
    expect(m.max, lessThanOrEqualTo(2 * boden.max), reason: name);
    expect(m.anteil, lessThanOrEqualTo(2 * boden.anteil), reason: name);
    expect(m.mittel, lessThanOrEqualTo(2 * boden.mittel), reason: name);
  }

  const kurve = ToneCurve(
    zusammen: [
      CurvePoint(0, 0.05),
      CurvePoint(0.3, 0.22),
      CurvePoint(0.7, 0.8),
      CurvePoint(1, 0.97),
    ],
    rot: [CurvePoint(0, 0), CurvePoint(0.5, 0.56), CurvePoint(1, 1)],
  );
  const mischer = ColorMixer(
    {
      ColorBand.rot: BandAnpassung(farbton: 0.4, saettigung: 0.5),
      ColorBand.blau: BandAnpassung(saettigung: -0.6, helligkeit: 0.3),
    },
    saettigung: 0.2,
    dynamik: 0.3,
    schatten: Toenung(farbton: 220, staerke: 0.2),
  );

  /// Eine kleine Farbtabelle: ein warmer Look mit etwas Kontrast.
  CubeLut farbtabelle() {
    const n = 9;
    final w = Float32List(n * n * n * 3);
    var i = 0;
    double s(double v) => (v * v * (3 - 2 * v)) * 0.6 + v * 0.4;
    for (var bb = 0; bb < n; bb++) {
      for (var g = 0; g < n; g++) {
        for (var r = 0; r < n; r++) {
          w[i++] = math.min(1, s(r / (n - 1)) * 1.08);
          w[i++] = s(g / (n - 1));
          w[i++] = s(bb / (n - 1)) * 0.9;
        }
      }
    }
    return CubeLut(size: n, werte: w);
  }

  /// Eine Maske wie die der App: Graustufen, weiß = ausgewählt – ein
  /// weicher Kreis links und ein harter Balken rechts.
  File maske(String name, int b, int h) {
    final m = img.Image(width: b, height: h, numChannels: 1);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < b; x++) {
        final d = math.sqrt(
          math.pow(x - b * 0.3, 2) + math.pow(y - h * 0.4, 2),
        );
        var v = (1 - (d - b * 0.15) / (b * 0.1)).clamp(0.0, 1.0);
        if (x > b * 0.75) v = 1;
        m.setPixelR(x, y, (v * 255).round());
      }
    }
    return File(p.join(temp.path, name))..writeAsBytesSync(img.encodePng(m));
  }

  final alles = DevelopAdjustments(
    exposure: 0.4,
    temperature: 5600,
    tint: -8,
    contrast: 0.2,
    shadows: 0.3,
    highlights: -0.3,
    sharpness: 0.5,
    noiseReduction: 0.4,
    clarity: 0.4,
    vignette: 0.3,
    dehaze: 0.3,
    structure: 0.4,
    grain: 0.3,
    defringePurple: 0.6,
    toneCurve: kurve,
    colorMixer: mischer,
    zuschnitt: Bildzuschnitt(
      links: 0.05,
      oben: 0.05,
      breite: 0.9,
      hoehe: 0.85,
      drehungen: 1,
    ),
  );

  group('Entwickeln-Shader', () {
    test('neutral rechnet nichts um', () async {
      await vergleiche('neutral', DevelopAdjustments.neutral, max: 0);
    });
    test('Belichtung, Weissabgleich, Kontrast, Schatten, Lichter', () async {
      await vergleiche(
        'Grundregler',
        const DevelopAdjustments(
          exposure: 0.7,
          temperature: 4800,
          tint: 12,
          contrast: 0.25,
          shadows: 0.4,
          highlights: -0.5,
        ),
        max: 1,
      );
    });
    test('Tonwertkurve', () async {
      await vergleiche(
        'Kurve',
        const DevelopAdjustments(toneCurve: kurve),
        max: 1,
      );
    });
    test('Farbmischer und Farbtabelle', () async {
      await vergleiche(
        'Mischer und Farbtabelle',
        DevelopAdjustments(
          colorMixer: mischer,
          lut: farbtabelle(),
          lutStrength: 0.8,
        ),
        max: 1,
      );
    });
  });

  group('Objektiv (#792)', () {
    const profil = Objektivprofil(
      verzeichnung: [1.02, 0, -0.03, 0, 0.01],
      rot: [1.001, 0.0005, 0],
      blau: [0.999, -0.0004, 0],
      randabdunklung: [-0.35, 0.05, 0],
    );
    test('Profil und Handregler', () async {
      await vergleiche(
        'Objektiv',
        const DevelopAdjustments(
          lensDistortion: 0.4,
          lensVignetting: -0.3,
          lensTcaRed: 0.2,
          lensTcaBlue: -0.1,
        ).mitObjektivprofil(profil),
        max: 1,
        fotoartig: true,
      );
    });
    // Im selben Durchgang wie die Regler, wie im Shader: Legte der
    // Prozessor das entzerrte Bild erst in Bytes ab, verstärkten
    // Belichtung und Kontrast dieses Runden (bis zu 5 Stufen, im Mittel
    // 0,31).
    test('mit den Grundreglern im selben Durchgang', () async {
      await vergleiche(
        'Objektiv und Grundregler',
        const DevelopAdjustments(
          exposure: 0.5,
          contrast: 0.2,
          lensVignetting: 0.5,
        ).mitObjektivprofil(profil),
        max: 1,
        fotoartig: true,
      );
    });
  });

  group('Nachbarpixel', () {
    test('Weichzeichnen auf den Punkten und zwischen ihnen', () async {
      await vergleiche(
        'Weichzeichnen σ 2,7',
        const DevelopAdjustments(sharpness: -0.75),
        max: 1,
      );
      // Ab σ ≈ 10,7 liegen die Stützstellen zwischen den Punkten.
      await vergleiche(
        'Weichzeichnen σ 14,4',
        const DevelopAdjustments(sharpness: -1),
        max: 1,
        b: 960,
        h: 640,
      );
    });
    test('Schärfe', () async {
      await vergleiche(
        'Schärfe 0,8',
        const DevelopAdjustments(sharpness: 0.8),
        max: 30,
        anteil: 0.01,
      );
    });
    test('Rauschminderung', () async {
      await vergleiche(
        'Rauschminderung',
        const DevelopAdjustments(noiseReduction: 0.7),
        max: 3,
        anteil: 0.001,
      );
    });
    test('Farbsaum', () async {
      await vergleiche(
        'Farbsaum',
        const DevelopAdjustments(defringePurple: 1, defringeGreen: 0.8),
        max: 1,
      );
    });
    test('Dunst entfernen und Nebel', () async {
      await vergleiche(
        'Dunst entfernen',
        const DevelopAdjustments(dehaze: 0.7),
        max: 1,
      );
      await vergleiche('Nebel', const DevelopAdjustments(dehaze: -0.6), max: 1);
    });
    test('Struktur', () async {
      await vergleiche(
        'Struktur',
        const DevelopAdjustments(structure: 0.9),
        max: 3,
        anteil: 0.001,
      );
    });
    test('Klarheit auf den Punkten und zwischen ihnen', () async {
      await vergleiche(
        'Klarheit σ 3,75',
        const DevelopAdjustments(clarity: 0.8),
        max: 15,
        anteil: 0.005,
      );
      await vergleiche(
        'Klarheit σ 12',
        const DevelopAdjustments(clarity: -0.7),
        max: 15,
        anteil: 0.005,
        b: 960,
        h: 640,
      );
    });
    test('Vignette und Körnung', () async {
      await vergleiche(
        'Vignette',
        const DevelopAdjustments(vignette: 0.6),
        max: 1,
      );
      await vergleiche(
        'Körnung',
        const DevelopAdjustments(grain: 0.7),
        max: 5,
        anteil: 0.002,
      );
    });
  });

  group('Masken und Zuschnitt', () {
    test('eine Maske, grösser und kleiner als das Bild', () async {
      // Die Maske wird bilinear auf die Grösse des Bildes gebracht – beim
      // Verkleinern wie beim Vergrössern.
      for (final (name, b, h) in [('grösser', 480, 360), ('kleiner', 97, 73)]) {
        await vergleiche(
          'Maske $name als das Bild',
          const DevelopAdjustments(exposure: 0.3),
          // Der Dunst in der Maske verstärkt ein Kippen aus der Belichtung
          // davor (1 / t), deshalb zwei Stufen.
          max: 2,
          anteil: 0.005,
          masken: [
            MaskAdjustmentLayer(
              maskFilePath: maske('m_$name.png', b, h).path,
              adjustments: const DevelopAdjustments(
                exposure: -0.8,
                temperature: 7500,
                dehaze: 0.4,
              ),
            ),
          ],
        );
      }
    });

    test('zwei Masken nacheinander', () async {
      // Die zweite rechnet auf dem Stand nach der ersten; ein Kippen
      // dort wirkt weiter wie in jeder Kette, deshalb mit Rauschboden.
      await vergleicheMitBoden(
        'zwei Masken',
        const DevelopAdjustments(exposure: 0.3, contrast: 0.1),
        masken: [
          MaskAdjustmentLayer(
            maskFilePath: maske('m1.png', 480, 360).path,
            adjustments: const DevelopAdjustments(
              exposure: -0.8,
              temperature: 7500,
              dehaze: 0.4,
            ),
          ),
          MaskAdjustmentLayer(
            maskFilePath: maske('m2.png', 97, 73).path,
            adjustments: const DevelopAdjustments(
              contrast: 0.15,
              colorMixer: ColorMixer({}, saettigung: 0.3),
            ),
          ),
        ],
      );
    });

    test('Zuschnitt und jede Drehung', () async {
      for (var d = 0; d < 4; d++) {
        await vergleiche(
          'Zuschnitt, $d × 90°',
          DevelopAdjustments(
            exposure: 0.2,
            zuschnitt: Bildzuschnitt(
              links: 0.1,
              oben: 0.15,
              breite: 0.63,
              hoehe: 0.7,
              drehungen: d,
            ),
          ),
          max: 1,
          mittel: 0.06,
        );
      }
    });
  });

  /// Der Server dekodiert mit `package:image`, der Shader-Weg mit dem
  /// Dekoder der Oberfläche (Skia, libjpeg-turbo). PNG kommt gleich
  /// heraus; JPEG nicht ganz, weil beide die Blöcke und die halbierten
  /// Farbebenen etwas anders zurückrechnen. Das ist ein Unterschied im
  /// Ausgangsbild, nicht in der Entwicklung – und kleiner als der, den die
  /// Kodierung als JPEG (Qualität 90) am Ende ohnehin macht.
  group('Dekodieren', () {
    Future<(int, int, Uint8List)> oberflaeche(Uint8List datei) async {
      final codec = await ui.instantiateImageCodec(datei);
      final bild = (await codec.getNextFrame()).image;
      final roh = (await bild.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final q = roh.buffer.asUint8List();
      final aus = Uint8List(bild.width * bild.height * 3);
      for (var i = 0, j = 0; j < q.length; i += 3, j += 4) {
        aus[i] = q[j];
        aus[i + 1] = q[j + 1];
        aus[i + 2] = q[j + 2];
      }
      final masse = (bild.width, bild.height, aus);
      bild.dispose();
      codec.dispose();
      return masse;
    }

    Future<(int, int, Uint8List)> server(Uint8List datei) async {
      final e = Prozessorentwicklung(kreis);
      try {
        final x = await e.dekodiere(bytes: datei);
        return (x.breite, x.hoehe, Uint8List.fromList(x.bytes));
      } finally {
        e.raeumeAuf();
      }
    }

    final bild = img.Image.fromBytes(
      width: 480,
      height: 320,
      bytes: weich(480, 320).buffer,
      numChannels: 3,
    );

    for (final (name, datei, max, mittel) in [
      ('PNG', img.encodePng(bild), 0, 0.0),
      ('JPEG', img.encodeJpg(bild, quality: 90), 4, 0.8),
      (
        'JPEG mit halber Farbauflösung',
        img.encodeJpg(bild, quality: 90, chroma: img.JpegChroma.yuv420),
        5,
        0.8,
      ),
      (
        'JPEG, um 90° gedreht (EXIF)',
        img.encodeJpg(
          img.Image.from(bild)..exif.imageIfd.orientation = 6,
          quality: 95,
        ),
        4,
        0.8,
      ),
    ]) {
      test(name, () async {
        final (ob, oh, o) = await oberflaeche(datei);
        final (sb, sh, s) = await server(datei);
        expect((sb, sh), (ob, oh), reason: 'Masse und Ausrichtung');
        final m = unterschied(o, s);
        messungen.add('  Dekodieren, $name: ${beschreibe(m)}');
        expect(m.max, lessThanOrEqualTo(max));
        expect(m.mittel, lessThanOrEqualTo(mittel));
      });
    }
  });

  group('alle Regler zusammen', () {
    test('am Bild wie ein Foto', () async {
      await vergleicheMitBoden(
        'alles, weiche Verläufe',
        alles,
        fotoartig: true,
        b: 480,
        h: 320,
      );
    });
    test('an den Karos', () async {
      await vergleicheMitBoden('alles, Karos', alles);
    });
    test('mit Masken', () async {
      await vergleicheMitBoden(
        'alles mit zwei Masken',
        alles,
        fotoartig: true,
        masken: [
          MaskAdjustmentLayer(
            maskFilePath: maske('alles1.png', 480, 360).path,
            adjustments: const DevelopAdjustments(
              exposure: -0.5,
              clarity: 0.3,
              dehaze: 0.2,
            ),
          ),
          MaskAdjustmentLayer(
            maskFilePath: maske('alles2.png', 97, 73).path,
            adjustments: const DevelopAdjustments(
              contrast: 0.2,
              sharpness: 0.3,
              colorMixer: mischer,
            ),
          ),
        ],
      );
    });
  });
}
