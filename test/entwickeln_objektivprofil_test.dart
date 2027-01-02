import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/services/exif_camera.dart';
import 'package:kern/services/lensfun_datenbank.dart';
import 'package:kern/services/objektivprofil.dart';
import 'package:kern/services/raw_identify_parser.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/develop_render.dart';
import 'package:photo_vault/services/native_image_converter.dart';
import 'package:photo_vault/services/objektivprofile.dart';
import 'package:zierbild/entwickeln_shader.dart';

/// Objektivkorrektur (#792) auf dem Shader-Weg von Linux, Windows und
/// Handy: derselbe Punkt wie die Rechnung auf der CPU in
/// objektivprofil.dart, das Profil hängt sich beim Rendern an, und die
/// Uniforms stehen in der Reihenfolge des Shaders.
void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('pv_objektiv_'));
  tearDown(() {
    temp.deleteSync(recursive: true);
    Objektivprofile.setzeFuerTests(null);
    Objektivprofile.aufnahmedatenFuerTests = null;
    DevelopRender.istMassgeblichFuerTests = null;
  });

  /// Ein Verlauf mit etwas Muster: Jede Verschiebung zeigt sich im Wert.
  img.Image verlauf() {
    const b = 480, h = 320;
    final bild = img.Image(width: b, height: h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < b; x++) {
        bild.setPixelRgb(
          x,
          y,
          (x * 255 / (b - 1)).round(),
          (y * 255 / (h - 1)).round(),
          (128 + 90 * math.sin(x / 23) * math.cos(y / 19)).round(),
        );
      }
    }
    return bild;
  }

  File alsDatei(img.Image bild, String name) =>
      File(p.join(temp.path, name))..writeAsBytesSync(img.encodePng(bild));

  Future<img.Image> rendere(File f, DevelopAdjustments a) async =>
      img.decodeJpg(
        (await DevelopRender.rendere(f, adjustments: a, quality: 100))!,
      )!;

  double abweichung(img.Image a, img.Image b) {
    var summe = 0.0;
    for (var y = 0; y < a.height; y++) {
      for (var x = 0; x < a.width; x++) {
        final pa = a.getPixel(x, y), pb = b.getPixel(x, y);
        summe +=
            (pa.r - pb.r).abs() + (pa.g - pb.g).abs() + (pa.b - pb.b).abs();
      }
    }
    return summe / (3 * a.width * a.height);
  }

  const profil = Objektivprofil(
    verzeichnung: [1.02, 0, -0.03, 0.01, 0],
    rot: [1.002, 0, 0.0005],
    blau: [0.998, 0, 0],
    randabdunklung: [-0.35, 0.05, -0.02],
    verzeichnungsmass: 1.8,
    farbquerfehlermass: 1.8,
  );

  test('der Shader rechnet, was die CPU rechnet', () async {
    final bild = verlauf();
    final f = alsDatei(bild, 'verlauf.png');
    final a = const DevelopAdjustments(
      lensDistortion: 0.4,
      lensVignetting: 0.3,
      lensTcaRed: 0.5,
      lensTcaBlue: -0.5,
    ).mitObjektivprofil(profil);
    final gpu = await rendere(f, a);
    final cpu = wendeObjektivprofilAn(bild, a.objektiv);
    final ohne = await rendere(f, const DevelopAdjustments());
    expect(abweichung(cpu, bild), greaterThan(5));
    // JPEG in Qualität 100 und 8 Bit je Zwischenschritt: ein, zwei Stufen.
    expect(abweichung(gpu, cpu), lessThan(1.5));
    expect(abweichung(ohne, bild), lessThan(1));
  });

  test(
    'ausgeschaltet bleibt vom Profil nichts, die Handregler wirken',
    () async {
      final grau = img.Image(width: 300, height: 200)
        ..clear(img.ColorRgb8(128, 128, 128));
      final f = alsDatei(grau, 'grau.png');
      final aus = await rendere(
        f,
        const DevelopAdjustments(
          lensCorrectionEnabled: false,
        ).mitObjektivprofil(profil),
      );
      expect(aus.getPixel(0, 0).r.toInt(), closeTo(128, 1));
      // Randabdunklung +1 von Hand: in der Ecke die doppelte Lichtmenge.
      final hand = await rendere(
        f,
        const DevelopAdjustments(lensVignetting: 1),
      );
      final erwartet = linearNachSrgb(2 * srgbNachLinear(128 / 255)) * 255;
      expect(hand.getPixel(0, 0).r.toDouble(), closeTo(erwartet, 3));
      expect(hand.getPixel(150, 100).r.toInt(), closeTo(128, 1));
    },
  );

  test('die Uniforms stehen in der Reihenfolge des Shaders', () {
    final neutral = objektivUniforms(Objektivprofil.neutral, 300, 200);
    expect(neutral, hasLength(24));
    expect(neutral[0], 0, reason: 'aus');
    final u = objektivUniforms(
      profil.mitHandreglern(
        verzeichnung: 0.5,
        randabdunklung: -0.5,
        rot: 1,
        blau: -1,
      ),
      300,
      200,
    );
    expect(u[0], 1, reason: 'an');
    expect(
      u[1],
      closeTo(
        profil
            .mitHandreglern(
              verzeichnung: 0.5,
              randabdunklung: -0.5,
              rot: 1,
              blau: -1,
            )
            .massstab(300, 200),
        1e-12,
      ),
    );
    expect(u.sublist(2, 7), profil.verzeichnung);
    expect(u.sublist(7, 10), profil.rot);
    expect(u.sublist(10, 13), profil.blau);
    expect(u.sublist(13, 16), profil.randabdunklung);
    expect(u.sublist(16, 19), [1.8, 1.8, 1]);
    expect(u[19], closeTo(0.06, 1e-12), reason: 'Verzeichnung 0,12 · 0,5');
    expect(u[20], closeTo(-0.25, 1e-12), reason: 'Randabdunklung 0,5 · −0,5');
    expect(u[21], closeTo(1.001, 1e-12));
    expect(u[22], closeTo(0.999, 1e-12));
    expect(u[23], Objektivprofil.hoechsteAufhellung);
    // Dieselbe Reihenfolge wie die Deklarationen im Shader.
    final shader = File('shaders/develop_adjustments.frag').readAsStringSync();
    final namen = RegExp(
      r'^uniform (float|vec\d) (uLens\w+|uDistortion\w*|uTca\w+|uVignetting);',
      multiLine: true,
    ).allMatches(shader).map((m) => (m.group(1)!, m.group(2)!)).toList();
    expect(namen, [
      ('float', 'uLensActive'),
      ('float', 'uLensScale'),
      ('vec4', 'uDistortion'),
      ('float', 'uDistortion4'),
      ('vec3', 'uTcaRed'),
      ('vec3', 'uTcaBlue'),
      ('vec3', 'uVignetting'),
      ('vec3', 'uLensUnits'),
      ('vec4', 'uLensManual'),
      ('float', 'uLensMaxGain'),
    ]);
  });

  group('das Profil hängt sich an', () {
    const xml = '''<lensdatabase version="2">
  <mount><name>Canon EF</name></mount>
  <camera><maker>Canon</maker><model>Canon EOS 5D Mark III</model>
    <mount>Canon EF</mount><cropfactor>1</cropfactor></camera>
  <lens><maker>Canon</maker><model>Canon EF 24-105mm f/4L IS USM</model>
    <mount>Canon EF</mount><cropfactor>1</cropfactor>
    <calibration>
      <distortion model="ptlens" focal="24" a="0.02" b="-0.05" c="0"/>
      <vignetting model="pa" focal="24" aperture="4" distance="1000" k1="-0.5" k2="0" k3="0"/>
    </calibration></lens>
</lensdatabase>''';

    setUp(() {
      Objektivprofile.setzeFuerTests(LensfunDatenbank.ausXml([xml]));
      Objektivprofile.aufnahmedatenFuerTests = (_) async => const Aufnahmedaten(
        CameraInfo(
          make: 'Canon',
          model: 'Canon EOS 5D Mark III',
          lensModel: 'EF24-105mm f/4L IS USM',
          focalLengthMm: 24,
          fNumber: 4,
        ),
        null,
      );
    });

    File datei(String name) =>
        File(p.join(temp.path, name))..writeAsBytesSync([0, 1, 2, 3]);

    test('bei RAW mit eingeschalteter Korrektur', () async {
      final a = await Objektivprofile.haengeAn(
        datei('IMG_0001.CR2'),
        const DevelopAdjustments(lensDistortion: 0.2),
      );
      expect(a.objektivprofil?.verzeichnung, [1.03, 0, -0.05, 0.02, 0]);
      expect(a.objektivprofil?.randabdunklung, [-0.5, 0, 0]);
      expect(a.lensDistortion, 0.2);
      expect(a.objektiv.handVerzeichnung, 0.2);
      final suche = await Objektivprofile.suche(datei('IMG_0001.CR2'));
      expect(suche.gefunden, isTrue);
    });

    test('nicht bei JPEG und nicht ausgeschaltet', () async {
      expect(
        (await Objektivprofile.haengeAn(
          datei('bild.jpg'),
          const DevelopAdjustments(),
        )).objektivprofil,
        isNull,
      );
      expect(
        (await Objektivprofile.haengeAn(
          datei('IMG_0002.CR2'),
          const DevelopAdjustments(lensCorrectionEnabled: false),
        )).objektivprofil,
        isNull,
      );
    });

    test('ohne Datenbank kein Profil, aber ein Grund', () async {
      Objektivprofile.setzeFuerTests(null);
      final f = datei('IMG_0003.CR2');
      expect(
        (await Objektivprofile.haengeAn(
          f,
          const DevelopAdjustments(),
        )).objektivprofil,
        isNull,
      );
      expect(
        (await Objektivprofile.suche(f)).grund,
        Profilgrund.keineDatenbank,
      );
    });

    test(
      'eine Sony-Datei ohne eigene Korrekturdaten behält die Verzeichnung',
      () async {
        DevelopRender.istMassgeblichFuerTests = true;
        Objektivprofile.aufnahmedatenFuerTests = (_) async =>
            const Aufnahmedaten(
              CameraInfo(
                make: 'Canon',
                model: 'Canon EOS 5D Mark III',
                lensModel: 'EF24-105mm f/4L IS USM',
                focalLengthMm: 24,
                fNumber: 4,
              ),
              null,
            );
        final a = await Objektivprofile.haengeAn(
          datei('DSC0001.ARW'),
          const DevelopAdjustments(),
        );
        expect(a.objektivprofil?.hatVerzeichnung, isTrue);
      },
    );
  });

  test('Browser und Mac rechnen mit denselben Zahlen', () {
    // Der Browser kennt kein Profil, nur die Handregler – mit denselben
    // Beiwerten und derselben Grenze der Aufhellung wie objektivprofil.dart.
    final js = File('packages/server/web/entwickeln.js').readAsStringSync();
    expect(
      js,
      contains(
        'const hv = ${Objektivprofil.handVerzeichnungsbeiwert} * '
        '(werte.lens_distortion || 0);',
      ),
    );
    expect(
      js,
      contains(
        'const hr = ${Objektivprofil.handRandbeiwert} * '
        '(werte.lens_vignetting || 0);',
      ),
    );
    expect(
      js,
      contains(
        'const fr = 1 + ${Objektivprofil.handFarbbeiwert} * '
        '(werte.lens_tca_red || 0);',
      ),
    );
    expect(
      js,
      contains(
        '1.0 / ${Objektivprofil.hoechsteAufhellung.toStringAsFixed(1)})',
      ),
    );
    for (final spalte in [
      'lens_distortion',
      'lens_vignetting',
      'lens_tca_red',
      'lens_tca_blue',
    ]) {
      expect(js, contains("spalte: '$spalte'"), reason: spalte);
      expect(js, contains('$spalte: e.$spalte ?? 0'), reason: spalte);
    }
    // Core Image liest die Karte unter denselben Namen, die Dart schreibt.
    final swift = File(
      'macos/Runner/Entwicklungseffekte.swift',
    ).readAsStringSync();
    for (final k in Objektivprofil.neutral.alsKanalwerte().keys) {
      expect(swift, contains('"$k"'), reason: k);
    }
    final konverter = File(
      'macos/Runner/ImageConverter.swift',
    ).readAsStringSync();
    expect(konverter, contains('args["objektiv"]'));
    expect(konverter, contains('args["objektivOhneProfil"]'));
  });

  test('die Kanalwerte für Core Image tragen beide Fassungen', () {
    final a = const DevelopAdjustments(
      lensVignetting: 0.5,
    ).mitObjektivprofil(profil);
    final m = a.toChannelMap();
    expect((m['objektiv'] as Map)['verzeichnung'], profil.verzeichnung);
    expect(
      (m['objektivOhneProfil'] as Map)['verzeichnung'],
      Objektivprofil.neutraleVerzeichnung,
    );
    expect((m['objektivOhneProfil'] as Map)['handRandabdunklung'], 0.25);
    // Neutral geht nichts über den Kanal.
    final n = const DevelopAdjustments().toChannelMap();
    expect(n.containsKey('objektiv'), isFalse);
    expect(n.containsKey('objektivOhneProfil'), isFalse);
    // Der Zuschnitt behält das Profil, und das Profil den Zuschnitt.
    expect(a.mitZuschnitt(a.zuschnitt).objektivprofil, profil);
  });
}
