import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:kern/services/bildzuschnitt.dart';
import 'package:kern/services/cube_lut.dart';
import 'package:kern/services/develop_color.dart';
import 'package:photo_vault/services/develop_render.dart';
import 'package:photo_vault/services/native_image_converter.dart';

import 'hilfen/entwickeln_tafel.dart';

/// Der Shader war bisher nur für die Live-Vorschau da; das gespeicherte
/// Ergebnis kam vom nativen Renderpfad. Wo es den nicht gibt – Linux,
/// Windows – wirkten die Entwickeln-Regler auf gar nichts (siehe
/// docs/plan_linux.md, Phase 3).
///
/// Diese Tests laufen auf JEDER Plattform: Sie rufen den Shader-Weg direkt
/// auf, nicht über die Plattform-Weiche. So fällt eine Änderung am Shader
/// auch auf dem Entwicklungsrechner auf und nicht erst auf der Zielmaschine.
void main() {
  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync('pv_develop_'));
  tearDown(() => temp.deleteSync(recursive: true));

  /// Eine gleichmässig mittelgraue Fläche – daran lässt sich jede
  /// Helligkeitsänderung als eine Zahl ablesen.
  File legeGrau(String name, {int wert = 128, int kante = 256}) {
    final bild = img.Image(width: kante, height: kante);
    img.fill(bild, color: img.ColorRgb8(wert, wert, wert));
    return File(p.join(temp.path, name))..writeAsBytesSync(img.encodePng(bild));
  }

  double mittlereHelligkeit(Uint8List jpeg) {
    final bild = img.decodeImage(jpeg)!;
    var summe = 0.0;
    var n = 0;
    for (var x = 0; x < bild.width; x += 4) {
      for (var y = 0; y < bild.height; y += 4) {
        summe += bild.getPixel(x, y).luminance;
        n++;
      }
    }
    return summe / n;
  }

  test('neutrale Einstellungen lassen das Bild, wie es ist', () async {
    final quelle = legeGrau('grau.png');

    final bytes = await DevelopRender.rendere(
      quelle,
      adjustments: const DevelopAdjustments(),
    );

    expect(bytes, isNotNull, reason: 'der Shader-Weg lieferte gar nichts');
    // JPEG rundet, deshalb eine kleine Toleranz – aber es muss dasselbe
    // Grau sein und nicht etwa Schwarz.
    expect(mittlereHelligkeit(bytes!), closeTo(128, 3));
  });

  test(
    'Belichtung hellt auf, und zwar in der richtigen Grössenordnung',
    () async {
      final quelle = legeGrau('grau.png');

      final neutral = await DevelopRender.rendere(
        quelle,
        adjustments: const DevelopAdjustments(),
      );
      final heller = await DevelopRender.rendere(
        quelle,
        adjustments: const DevelopAdjustments(exposure: 1),
      );
      final dunkler = await DevelopRender.rendere(
        quelle,
        adjustments: const DevelopAdjustments(exposure: -1),
      );

      final n = mittlereHelligkeit(neutral!);
      final h = mittlereHelligkeit(heller!);
      final d = mittlereHelligkeit(dunkler!);

      expect(h, greaterThan(n + 20), reason: '+1 EV muss sichtbar aufhellen');
      expect(d, lessThan(n - 20), reason: '-1 EV muss sichtbar abdunkeln');
      // +1 EV verdoppelt die Lichtmenge; nach der sRGB-Kennlinie landet
      // mittleres Grau (128) dabei etwa bei 180. Die Grenzen sind weit
      // genug, um Rundung zu erlauben, und eng genug, um eine Rechnung in
      // der falschen Farbraum-Domäne auffallen zu lassen.
      expect(h, inInclusiveRange(165, 195));
    },
  );

  test('das Ergebnis behält die Maße des Ausgangsbildes', () async {
    final quelle = legeGrau('gross.png', kante: 640);

    final bytes = await DevelopRender.rendere(
      quelle,
      adjustments: const DevelopAdjustments(contrast: 0.3),
      maxDimension: 320,
    );

    final bild = img.decodeImage(bytes!)!;
    expect(bild.width, 320);
    expect(bild.height, 320);
  });

  // Flutter tastet Bildabtaster ohne Angabe beim nächsten Pixel ab. Der
  // Farbwürfel ist aber auf Interpolation gebaut; ohne sie zerlegte ein
  // Farbmischer bis 3.29 diesen Verlauf in 56 Stufen mit Sprüngen bis 14.
  test('ein Farbmischer lässt einen Verlauf stetig', () async {
    final verlauf = img.Image(width: 512, height: 8);
    for (var x = 0; x < 512; x++) {
      for (var y = 0; y < 8; y++) {
        verlauf.setPixelRgb(
          x,
          y,
          40 + x * 180 ~/ 512,
          40 + x * 140 ~/ 512,
          40 + x * 100 ~/ 512,
        );
      }
    }
    final quelle = File(p.join(temp.path, 'verlauf.png'))
      ..writeAsBytesSync(img.encodePng(verlauf));
    final bild = img.decodeJpg(
      (await DevelopRender.rendere(
        quelle,
        adjustments: const DevelopAdjustments(
          colorMixer: ColorMixer({
            ColorBand.orange: BandAnpassung(saettigung: 0.5),
          }),
        ),
        quality: 100,
      ))!,
    )!;
    var groessterSprung = 0;
    for (var x = 1; x < 512; x++) {
      final sprung = (bild.getPixel(x, 4).r - bild.getPixel(x - 1, 4).r)
          .abs()
          .toInt();
      if (sprung > groessterSprung) groessterSprung = sprung;
    }
    expect(groessterSprung, lessThanOrEqualTo(4));
  });

  group('Schärfe, Rauschminderung, Klarheit, Vignette', () {
    late File tafel;
    setUp(() {
      tafel = File(p.join(temp.path, 'tafel.png'))
        ..writeAsBytesSync(img.encodePng(entwickelnTafel()));
    });

    Future<img.Image> rendere(
      DevelopAdjustments a, {
      List<MaskAdjustmentLayer> masks = const [],
    }) async => img.decodeJpg(
      (await DevelopRender.rendere(
        tafel,
        adjustments: a,
        masks: masks,
        quality: 100,
      ))!,
    )!;

    // Die Sollwerte hat Core Image gerechnet (test/fixtures/README.md). Dass
    // der GPU-Weg sie trifft, ist der eigentliche Nachweis: Die Formeln
    // sind an Core Image gemessen, nicht von Apple beschrieben. Hier
    // rechnet der Software-Renderer des Testprozesses; den echten
    // GPU-Renderer prüft integration_test/nachbarregler_test.dart.
    test('liegen nahe an Core Image', () async {
      final neutral = await rendere(const DevelopAdjustments());
      final faelle = <String, (DevelopAdjustments, List<MaskAdjustmentLayer>)>{
        for (final e in entwickelnFaelle.entries) e.key: (e.value, const []),
      };
      final maske = File(p.join(temp.path, 'maske.png'))
        ..writeAsBytesSync(img.encodePng(entwickelnTafelMaske()));
      faelle['maske'] = (
        maskenfallGlobal,
        [
          MaskAdjustmentLayer(
            maskFilePath: maske.path,
            adjustments: maskenfallMaske,
          ),
        ],
      );
      for (final MapEntry(key: name, value: (werte, masks)) in faelle.entries) {
        final soll = img.decodeJpg(
          File('test/fixtures/entwickeln_referenz/$name.jpg').readAsBytesSync(),
        )!;
        final d = abweichung(await rendere(werte, masks: masks), soll);
        final ohne = abweichung(neutral, soll);
        expect(
          d.mittel,
          lessThan(math.min(2.0, ohne.mittel * 0.35)),
          reason:
              '$name: mittlere Abweichung ${d.mittel.toStringAsFixed(2)} '
              '(ohne Filter ${ohne.mittel.toStringAsFixed(2)})',
        );
      }
    });

    test(
      'Vignette: positiv dunkelt die Ecken ab, negativ hellt sie auf',
      () async {
        final grau = legeGrau('grau.png');
        Future<img.Image> mit(double v) async => img.decodeJpg(
          (await DevelopRender.rendere(
            grau,
            adjustments: DevelopAdjustments(vignette: v),
            quality: 100,
          ))!,
        )!;
        final dunkel = await mit(0.6);
        final hell = await mit(-0.6);
        expect(dunkel.getPixel(2, 2).luminance, lessThan(110));
        expect(hell.getPixel(2, 2).luminance, greaterThan(150));
        // Die Mitte bleibt, wie sie war.
        expect(dunkel.getPixel(128, 128).luminance, closeTo(128, 2));
        expect(hell.getPixel(128, 128).luminance, closeTo(128, 2));
      },
    );

    // Bis 3.29 schärfte negative Klarheit unter macOS ebenfalls (CIMix
    // in vertauschter Richtung). Gemessen wird der Kontrast im
    // grossflächigen Muster der unteren Tafelhälfte.
    test(
      'Klarheit: positiv hebt, negativ senkt den Kontrast über Flächen',
      () async {
        // Schwingungsweite des Musters entlang zweier Spalten, an denen es
        // voll ausschlägt. Die Streuung über die ganze Fläche taugte nicht:
        // Sie hängt am Verlauf, und den lässt die Klarheit fast in Ruhe.
        // Der Radius wächst mit dem Bild; bei 400 Punkten Kante sind es 5,
        // und auf das Muster (120 × 90) wirkt die Klarheit mit gut 10 %.
        double kontrast(img.Image b) {
          var summe = 0.0;
          for (final x in [30, 330]) {
            final spalte = [
              for (var y = 140; y < 240; y++)
                b.getPixel(x, y).luminance.toDouble(),
            ];
            summe += spalte.reduce(math.max) - spalte.reduce(math.min);
          }
          return summe / 2;
        }

        final neutral = kontrast(await rendere(const DevelopAdjustments()));
        expect(
          kontrast(await rendere(const DevelopAdjustments(clarity: 0.8))),
          greaterThan(neutral * 1.08),
        );
        expect(
          kontrast(await rendere(const DevelopAdjustments(clarity: -0.8))),
          lessThan(neutral * 0.98),
        );
      },
    );

    // So speichert die App Masken: deckend, Graustufen, weiß = ausgewählt.
    // Bis 3.29 las der Linux- und Windows-Weg den Alphakanal – der ist hier
    // überall voll, und die Maske wirkte auf das ganze Bild.
    test('eine deckende Graustufenmaske wirkt nur, wo sie weiß ist', () async {
      final quelle = legeGrau('grau.png', kante: 200);
      final maske = img.Image(width: 200, height: 200);
      img.fill(maske, color: img.ColorRgb8(0, 0, 0));
      img.fillRect(
        maske,
        x1: 0,
        y1: 0,
        x2: 99,
        y2: 199,
        color: img.ColorRgb8(255, 255, 255),
      );
      final maskeDatei = File(p.join(temp.path, 'maske_grau.png'))
        ..writeAsBytesSync(img.encodePng(maske));
      final bild = img.decodeJpg(
        (await DevelopRender.rendere(
          quelle,
          adjustments: const DevelopAdjustments(),
          masks: [
            MaskAdjustmentLayer(
              maskFilePath: maskeDatei.path,
              adjustments: const DevelopAdjustments(exposure: 1.5),
            ),
          ],
        ))!,
      )!;
      expect(bild.getPixel(40, 100).luminance, greaterThan(158));
      expect(bild.getPixel(160, 100).luminance, closeTo(128, 6));
    });

    // Bis 3.29 rechnete jede Maske auf dem Original: Innerhalb der Maske
    // fehlten die globalen Regler. Eine Maske, die nur schärft, nahm dort
    // die Belichtung des ganzen Bildes zurück.
    test('eine Maske wirkt auf das schon entwickelte Bild', () async {
      final quelle = legeGrau('grau.png', kante: 200);
      final maske = img.Image(width: 200, height: 200);
      img.fill(maske, color: img.ColorRgb8(255, 255, 255));
      final maskeDatei = File(p.join(temp.path, 'maske_voll.png'))
        ..writeAsBytesSync(img.encodePng(maske));
      final bild = img.decodeJpg(
        (await DevelopRender.rendere(
          quelle,
          adjustments: const DevelopAdjustments(exposure: 1),
          masks: [
            MaskAdjustmentLayer(
              maskFilePath: maskeDatei.path,
              adjustments: const DevelopAdjustments(sharpness: 0.5),
            ),
          ],
        ))!,
      )!;
      // Grau 128 eine Blende heller: linear 0,216 → 0,431, sRGB rund 175.
      expect(bild.getPixel(100, 100).luminance, closeTo(175, 4));
    });
  });

  test('eine Maske wirkt nur dort, wo sie deckt', () async {
    final quelle = legeGrau('grau.png', kante: 200);

    // Maske: linke Hälfte deckend, rechte Hälfte durchsichtig.
    final maske = img.Image(width: 200, height: 200, numChannels: 4);
    img.fill(maske, color: img.ColorRgba8(0, 0, 0, 0));
    img.fillRect(
      maske,
      x1: 0,
      y1: 0,
      x2: 99,
      y2: 199,
      color: img.ColorRgba8(255, 255, 255, 255),
    );
    final maskeDatei = File(p.join(temp.path, 'maske.png'))
      ..writeAsBytesSync(img.encodePng(maske));

    final bytes = await DevelopRender.rendere(
      quelle,
      adjustments: const DevelopAdjustments(),
      masks: [
        MaskAdjustmentLayer(
          maskFilePath: maskeDatei.path,
          adjustments: const DevelopAdjustments(exposure: 1.5),
        ),
      ],
    );

    final bild = img.decodeImage(bytes!)!;
    final links = bild.getPixel(40, 100).luminance;
    final rechts = bild.getPixel(160, 100).luminance;

    expect(
      links,
      greaterThan(rechts + 30),
      reason: 'die Maskenwirkung ist über das ganze Bild gelaufen',
    );
    expect(rechts, closeTo(128, 6), reason: 'ausserhalb der Maske unverändert');
  });

  test('negative Schärfe zeichnet unter der Maske weich (#511)', () async {
    // Ein Schachbrett: scharfe Kanten überall. Links deckt die Maske, und
    // dort soll nach dem Weichzeichnen kaum Kontrast übrig sein.
    final brett = img.Image(width: 400, height: 400);
    for (var y = 0; y < 400; y++) {
      for (var x = 0; x < 400; x++) {
        final weiss = ((x ~/ 8) + (y ~/ 8)).isEven;
        brett.setPixelRgb(
          x,
          y,
          weiss ? 230 : 25,
          weiss ? 230 : 25,
          weiss ? 230 : 25,
        );
      }
    }
    final quelle = File(p.join(temp.path, 'brett.png'))
      ..writeAsBytesSync(img.encodePng(brett));
    final maske = img.Image(width: 400, height: 400);
    img.fill(maske, color: img.ColorRgb8(0, 0, 0));
    img.fillRect(
      maske,
      x1: 0,
      y1: 0,
      x2: 199,
      y2: 399,
      color: img.ColorRgb8(255, 255, 255),
    );
    final maskeDatei = File(p.join(temp.path, 'maske_weich.png'))
      ..writeAsBytesSync(img.encodePng(maske));

    final bytes = await DevelopRender.rendere(
      quelle,
      adjustments: const DevelopAdjustments(),
      masks: [
        MaskAdjustmentLayer(
          maskFilePath: maskeDatei.path,
          adjustments: const DevelopAdjustments(sharpness: -1),
        ),
      ],
    );
    final bild = img.decodeImage(bytes!)!;
    double streuung(int x0, int x1) {
      final werte = [
        for (var y = 100; y < 300; y += 3)
          for (var x = x0; x < x1; x += 3)
            bild.getPixel(x, y).luminance.toDouble(),
      ];
      final mittel = werte.reduce((a, b) => a + b) / werte.length;
      return math.sqrt(
        werte.map((w) => (w - mittel) * (w - mittel)).reduce((a, b) => a + b) /
            werte.length,
      );
    }

    final links = streuung(40, 160), rechts = streuung(240, 360);
    expect(rechts, greaterThan(80), reason: 'ausserhalb bleibt es scharf');
    expect(links, lessThan(rechts / 4), reason: 'unter der Maske weich');
  });

  test('Lichter senken helle Flaechen, Schatten lassen sie in Ruhe', () async {
    // Der Regler, der bis 1.9.5 fehlte. Geprueft an einer hellen Flaeche:
    // Dort greift die Lichter-Gewichtung voll, die Schatten-Gewichtung gar
    // nicht - eine Verwechslung der beiden faellt damit auf.
    final hell = legeGrau('hell.png', wert: 230);

    final neutral = await DevelopRender.rendere(
      hell,
      adjustments: const DevelopAdjustments(),
    );
    final zurueck = await DevelopRender.rendere(
      hell,
      adjustments: const DevelopAdjustments(highlights: -1),
    );
    final mitSchatten = await DevelopRender.rendere(
      hell,
      adjustments: const DevelopAdjustments(shadows: -1),
    );

    final n = mittlereHelligkeit(neutral!);
    expect(
      mittlereHelligkeit(zurueck!),
      lessThan(n - 10),
      reason: 'Lichter -1 muss eine helle Flaeche deutlich absenken',
    );
    expect(
      mittlereHelligkeit(mitSchatten!),
      closeTo(n, 6),
      reason: 'der Schatten-Regler darf hier fast nichts tun',
    );
  });

  test('Lichter heben helle Flaechen auch an', () async {
    // Die Gegenrichtung. Sie ist der Grund, warum unter macOS ein eigener
    // Kern statt CIHighlightShadowAdjust benutzt wird - das kann nur
    // zuruecknehmen (siehe ImageConverter.swift, lichterKern).
    //
    // Gemessen an dieser Stelle: 220 neutral -> 244 bei Lichter +1.
    final hell = legeGrau('hell2.png', wert: 220);

    final neutral = await DevelopRender.rendere(
      hell,
      adjustments: const DevelopAdjustments(),
    );
    final heller = await DevelopRender.rendere(
      hell,
      adjustments: const DevelopAdjustments(highlights: 1),
    );

    expect(
      mittlereHelligkeit(heller!),
      greaterThan(mittlereHelligkeit(neutral!) + 10),
    );
  });

  test('Mitteltoene bleiben unberuehrt', () {
    // Die Eigenschaft, die einen Lichter-Regler von der Belichtung
    // unterscheidet: Bei mittlerem Grau ist die Gewichtung null, in beide
    // Richtungen. Gemessen: 128 bleibt 128 bei -1 wie bei +1.
    return () async {
      final grau = legeGrau('mitte.png', wert: 128);
      for (final wert in [-1.0, 1.0]) {
        final raus = await DevelopRender.rendere(
          grau,
          adjustments: DevelopAdjustments(highlights: wert),
        );
        expect(
          mittlereHelligkeit(raus!),
          closeTo(128, 2),
          reason: 'Lichter $wert darf Mitteltoene nicht anfassen',
        );
      }
    }();
  });

  test('das Endergebnis traegt KEINE Beschneidungsmarken', () async {
    // Der wichtigste Test dieser Datei. Derselbe Shader zeichnet die
    // Vorschau und rendert unter Linux und Windows die Endergebnisse.
    // Stuende die Warnung im Renderpfad an, traege jede exportierte Datei
    // rote und blaue Flaechen - und zwar genau dort, wo das Bild am
    // ehesten hinschaut.
    //
    // Geprueft an einem Bild, das garantiert beschneidet: reines Weiss
    // neben reinem Schwarz. Waere die Warnung an, muesste hier alles rot
    // bzw. blau sein.
    final bild = img.Image(width: 128, height: 128);
    img.fill(bild, color: img.ColorRgb8(255, 255, 255));
    img.fillRect(
      bild,
      x1: 0,
      y1: 0,
      x2: 63,
      y2: 127,
      color: img.ColorRgb8(0, 0, 0),
    );
    final quelle = File(p.join(temp.path, 'extrem.png'))
      ..writeAsBytesSync(img.encodePng(bild));

    final bytes = await DevelopRender.rendere(
      quelle,
      adjustments: const DevelopAdjustments(),
    );
    final raus = img.decodeImage(bytes!)!;

    // In der Mitte je Haelfte nachsehen - die Kante selbst ist durch die
    // JPEG-Kompression weich.
    final schwarz = raus.getPixel(20, 64);
    final weiss = raus.getPixel(108, 64);
    expect(schwarz.r, lessThan(40), reason: 'Schwarz muss schwarz bleiben');
    expect(
      schwarz.b,
      lessThan(80),
      reason: 'blau eingefaerbt heisst: die Warnung ist im Renderpfad an',
    );
    expect(weiss.r, greaterThan(215), reason: 'Weiss muss weiss bleiben');
    expect(
      weiss.g,
      greaterThan(215),
      reason: 'nur rot heisst: die Warnung ist im Renderpfad an',
    );
  });

  test('ein grosses Bild kommt in Zielgroesse heraus', () async {
    // Der Zweig, den die 256er Bilder oben nie betreten: Ist das Foto
    // groesser als die Zielkante, muss verkleinert werden.
    //
    // Und genau dort steckte ein Fehler, den keiner dieser Tests sehen
    // konnte: Um die Groesse zu erfahren, wurde das Bild ZUERST ganz
    // dekodiert und nachgemessen - an einem 24-Megapixel-Foto 348 ms und
    // 96 MB, fuer zwei Zahlen, die im Dateikopf stehen. Die kleinen
    // Testbilder gingen an dem Zweig vorbei.
    final datei = legeGrau('gross.png', kante: 2000);
    final raus = await DevelopRender.rendere(
      datei,
      adjustments: const DevelopAdjustments(),
      maxDimension: 800,
    );
    expect(raus, isNotNull);
    final gerendert = img.decodeJpg(raus!)!;
    expect(
      gerendert.width,
      800,
      reason: 'sonst wurde in Originalgroesse gerechnet',
    );
    expect(gerendert.height, 800, reason: 'quadratisch bleibt quadratisch');
  });

  test('ein kleines Bild wird NICHT hochgerechnet', () async {
    // Die Gegenrichtung. Hochrechnen braechte keine Bildinformation,
    // kostete aber Speicher - und aus einem 256er Bild wuerde ein 800er,
    // das nur weicher aussieht.
    final datei = legeGrau('klein.png', kante: 256);
    final raus = await DevelopRender.rendere(
      datei,
      adjustments: const DevelopAdjustments(),
      maxDimension: 800,
    );
    expect(raus, isNotNull);
    expect(img.decodeJpg(raus!)!.width, 256);
  });

  group('Das Ausgangsbild von RAW und HEIC (#658)', () {
    /// **Jede Regleränderung wandelte das RAW komplett neu.** Unter Linux
    /// und Windows ging ein RAW oder HEIC vor jedem Render durch die
    /// Formatumwandlung (Kopie, `dcraw_emu` in voller Grösse, TIFF), obwohl
    /// das neutrale Ausgangsbild jedes Mal dasselbe ist. Zwei schnelle
    /// Änderungen starteten zwei Umwandlungen nebeneinander.
    ///
    /// Die Werkzeuge selbst laufen hier nicht; an ihrer Stelle zählt eine
    /// Attrappe die Umwandlungen und liefert ein graues Bild.
    late List<({String datei, int kante, bool objektiv})> umwandlungen;
    late List<bool> verlustfreiGefragt;
    late Uint8List? Function() liefert;
    late Basisbilder vorher;

    setUp(() {
      umwandlungen = [];
      verlustfreiGefragt = [];
      final grau = img.Image(width: 64, height: 48);
      img.fill(grau, color: img.ColorRgb8(128, 128, 128));
      final jpeg = Uint8List.fromList(img.encodeJpg(grau));
      liefert = () => jpeg;
      vorher = DevelopRender.basisbilder;
      DevelopRender.basisbilder = Basisbilder(
        wandle:
            (
              datei, {
              required maxDimension,
              required objektivkorrektur,
              required verlustfrei,
            }) async {
              verlustfreiGefragt.add(verlustfrei);
              umwandlungen.add((
                datei: p.basename(datei.path),
                kante: maxDimension,
                objektiv: objektivkorrektur,
              ));
              // Lange genug, dass zwei Aufrufe einander begegnen.
              await Future<void>.delayed(const Duration(milliseconds: 30));
              return liefert();
            },
      );
    });
    tearDown(() => DevelopRender.basisbilder = vorher);

    File legeRaw(String name) =>
        File(p.join(temp.path, name))..writeAsBytesSync([1, 2, 3, 4]);

    Future<Uint8List?> rendere(
      File datei, {
      double belichtung = 0,
      bool objektiv = true,
      int kante = 1600,
    }) => DevelopRender.rendere(
      datei,
      adjustments: DevelopAdjustments(
        exposure: belichtung,
        lensCorrectionEnabled: objektiv,
      ),
      maxDimension: kante,
    );

    test('drei Regleränderungen, eine Umwandlung', () async {
      final raw = legeRaw('aufnahme.arw');
      for (final b in [0.3, 0.6, 0.9]) {
        expect(await rendere(raw, belichtung: b), isNotNull);
      }
      expect(umwandlungen, hasLength(1));
    });

    test('zwei Änderungen zugleich teilen sich die Umwandlung', () async {
      final raw = legeRaw('aufnahme.heic');
      final beide = await Future.wait([
        rendere(raw, belichtung: 0.3),
        rendere(raw, belichtung: 0.6),
      ]);
      expect(beide, everyElement(isNotNull));
      expect(umwandlungen, hasLength(1));
    });

    test('der Objektivschalter und die Kante sind eigene Bilder', () async {
      // Das Ausgangsbild hängt an beiden: Die Korrektur entzerrt schon
      // bei der Umwandlung, und gespeichert wird grösser als gezeigt.
      final raw = legeRaw('aufnahme.arw');
      await rendere(raw);
      await rendere(raw, objektiv: false);
      await rendere(raw, kante: 4096);
      expect(umwandlungen, [
        (datei: 'aufnahme.arw', kante: 1600, objektiv: true),
        (datei: 'aufnahme.arw', kante: 1600, objektiv: false),
        (datei: 'aufnahme.arw', kante: 4096, objektiv: true),
      ]);
      // Zurück am Schalter: Beide Vorschaubilder sind noch da.
      await rendere(raw, belichtung: 0.5);
      await rendere(raw, belichtung: 0.5, objektiv: false);
      expect(umwandlungen, hasLength(3));
    });

    test(
      'eine andere Datei wird gewandelt, die alte bleibt nicht ewig',
      () async {
        // Für die Sitzung, nicht für die ganze Bibliothek: Beim
        // Neuberechnen aller Entwicklungen kämen sonst alle Bilder
        // zusammen.
        for (var i = 0; i < 6; i++) {
          await rendere(legeRaw('aufnahme$i.dng'));
        }
        expect(umwandlungen, hasLength(6));
        expect(DevelopRender.basisbilder.anzahl, lessThanOrEqualTo(3));
      },
    );

    test(
      'gespeichert wird aus einem verlustfreien Ausgangsbild (#681)',
      () async {
        // Die Vorschau bleibt beim schnellen JPEG; ab der Kante des
        // Speicherns (4096) fragt der Render nach einem PNG.
        final raw = legeRaw('aufnahme.arw');
        await rendere(raw);
        await rendere(raw, kante: 4096);
        expect(verlustfreiGefragt, [false, true]);
      },
    );

    test('eine geänderte Datei wird neu gewandelt', () async {
      final raw = legeRaw('aufnahme.arw');
      await rendere(raw);
      raw.writeAsBytesSync([5, 6, 7, 8, 9]);
      await rendere(raw);
      expect(umwandlungen, hasLength(2));
    });

    test(
      'was nicht gewandelt werden konnte, wird nicht festgehalten',
      () async {
        // Ein fehlendes Werkzeug lässt sich nachinstallieren; ein
        // festgehaltenes `null` bliebe bis zum Neustart.
        final raw = legeRaw('aufnahme.arw');
        liefert = () => null;
        expect(await rendere(raw), isNull);
        final grau = img.Image(width: 8, height: 8);
        final jpeg = Uint8List.fromList(img.encodeJpg(grau));
        liefert = () => jpeg;
        expect(await rendere(raw), isNotNull);
        expect(umwandlungen, hasLength(2));
      },
    );

    test('beim Verlassen der Sitzung wird freigegeben', () async {
      final raw = legeRaw('aufnahme.arw');
      await rendere(raw);
      DevelopRender.vergissBasisbilder();
      expect(DevelopRender.basisbilder.anzahl, 0);
      await rendere(raw);
      expect(umwandlungen, hasLength(2));
    });

    test('ein JPEG braucht keine Umwandlung', () async {
      final quelle = legeGrau('grau.png');
      expect(await rendere(quelle), isNotNull);
      expect(umwandlungen, isEmpty);
    });
  });

  // #654: Der Shader-Weg baute den Farbwürfel nur bei gesetztem Mischer
  // und ohne die importierte Tabelle. Unter Linux, Windows und am Handy
  // wirkte ein Look dadurch weder in der Vorschau noch im gespeicherten
  // Bild.
  group('Farbtabelle (.cube) ohne Mischer (#654)', () {
    /// Ein paar Farbfelder, jedes 16 Punkte breit – genug Fläche, dass das
    /// JPEG in der Mitte nichts verwischt.
    const felder = [
      (200, 60, 30),
      (30, 140, 220),
      (128, 128, 128),
      (240, 230, 40),
      (15, 25, 35),
    ];
    File legeFelder() {
      final bild = img.Image(width: 16 * felder.length, height: 16);
      for (var i = 0; i < felder.length; i++) {
        final (r, g, b) = felder[i];
        img.fillRect(
          bild,
          x1: i * 16,
          y1: 0,
          x2: i * 16 + 15,
          y2: 15,
          color: img.ColorRgb8(r, g, b),
        );
      }
      return File(p.join(temp.path, 'felder.png'))
        ..writeAsBytesSync(img.encodePng(bild));
    }

    /// Die Farbe in der Mitte von Feld [i].
    (int, int, int) mitte(img.Image bild, int i) {
      final px = bild.getPixel(i * 16 + 8, 8);
      return (px.r.toInt(), px.g.toInt(), px.b.toInt());
    }

    /// Eine Tabelle der Kantenlänge 5, die jede Farbe durch [f] schickt –
    /// Rot läuft am schnellsten, wie `.cube` es vorschreibt.
    String tabelle(List<double> Function(double, double, double) f) {
      final zeilen = ['LUT_3D_SIZE 5'];
      for (var b = 0; b < 5; b++) {
        for (var g = 0; g < 5; g++) {
          for (var r = 0; r < 5; r++) {
            final aus = f(r / 4, g / 4, b / 4);
            zeilen.add(aus.map((w) => w.toStringAsFixed(6)).join(' '));
          }
        }
      }
      return zeilen.join('\n');
    }

    test('eine Umkehr-Tabelle kehrt die Farben um', () async {
      final lut = parseCubeLut(tabelle((r, g, b) => [1 - r, 1 - g, 1 - b]));
      final raus = await DevelopRender.rendere(
        legeFelder(),
        adjustments: DevelopAdjustments(lut: lut),
        quality: 100,
      );
      final bild = img.decodeJpg(raus!)!;
      for (var i = 0; i < felder.length; i++) {
        final (r, g, b) = felder[i];
        final (ir, ig, ib) = mitte(bild, i);
        expect(ir, closeTo(255 - r, 3), reason: 'Feld $i rot');
        expect(ig, closeTo(255 - g, 3), reason: 'Feld $i grün');
        expect(ib, closeTo(255 - b, 3), reason: 'Feld $i blau');
      }
    });

    test('trifft eine krumme Tabelle wie ihre Rechnung auf der CPU', () async {
      // Nicht linear und mit vertauschten Kanälen: Ein Look, bei dem eine
      // falsche Achse oder eine fehlende Interpolation auffiele.
      final lut = parseCubeLut(
        tabelle((r, g, b) => [g * g, math.sqrt(b), 0.2 + 0.6 * r]),
      );
      final raus = await DevelopRender.rendere(
        legeFelder(),
        adjustments: DevelopAdjustments(lut: lut, lutStrength: 0.75),
        quality: 100,
      );
      final bild = img.decodeJpg(raus!)!;
      for (var i = 0; i < felder.length; i++) {
        final (r, g, b) = felder[i];
        final look = lut.abtasten(r / 255, g / 255, b / 255);
        final soll = [
          for (final (vorher, nachher) in [
            (r / 255, look[0]),
            (g / 255, look[1]),
            (b / 255, look[2]),
          ])
            ((vorher + 0.75 * (nachher - vorher)) * 255).round(),
        ];
        final (ir, ig, ib) = mitte(bild, i);
        expect(ir, closeTo(soll[0], 4), reason: 'Feld $i rot');
        expect(ig, closeTo(soll[1], 4), reason: 'Feld $i grün');
        expect(ib, closeTo(soll[2], 4), reason: 'Feld $i blau');
      }
    });
  });

  // #656: Bis 3.87 rechnete der Shader-Weg das ganze Bild in der
  // Zielgrösse, und erst das fertige JPEG wurde zugeschnitten. Ein halber
  // Ausschnitt kam so mit der halben Zielkante heraus, und über 40 MP
  // scheiterte der Schritt ganz.
  group('Zuschnitt im Render (#656)', () {
    /// Ein Verlauf, in dem jeder Punkt seine Lage in der Farbe trägt: Ein
    /// um einen Punkt verschobener oder falsch gedrehter Ausschnitt wiche
    /// sichtbar ab.
    File legeVerlauf(String name, int breite, int hoehe) {
      final bild = img.Image(width: breite, height: hoehe);
      for (var y = 0; y < hoehe; y++) {
        for (var x = 0; x < breite; x++) {
          bild.setPixelRgb(
            x,
            y,
            20 + x * 200 ~/ breite,
            20 + y * 200 ~/ hoehe,
            (x * 7 + y * 13) % 200 + 20,
          );
        }
      }
      return File(p.join(temp.path, name))
        ..writeAsBytesSync(img.encodePng(bild));
    }

    final halb = Bildzuschnitt(links: .25, oben: .25, breite: .5, hoehe: .5);

    test('die Zielkante gilt dem Ausschnitt, nicht dem ganzen Bild', () async {
      final raus = await DevelopRender.rendere(
        legeVerlauf('quer.png', 400, 300),
        adjustments: DevelopAdjustments(zuschnitt: halb),
        maxDimension: 200,
      );
      final bild = img.decodeJpg(raus!)!;
      expect(
        (bild.width, bild.height),
        (200, 150),
        reason: 'bis 3.87 kam der halbe Ausschnitt mit 100 × 75 heraus',
      );
    });

    test(
      'ein Ausschnitt wird nicht über das Original hinaus gerechnet',
      () async {
        final raus = await DevelopRender.rendere(
          legeVerlauf('quer.png', 400, 300),
          adjustments: DevelopAdjustments(zuschnitt: halb),
          maxDimension: 1000,
        );
        final bild = img.decodeJpg(raus!)!;
        expect((bild.width, bild.height), (200, 150));
      },
    );

    for (final d in [0, 1, 2, 3]) {
      test(
        'schneidet und dreht um ${d * 90}° Punkt für Punkt wie schneideBild',
        () async {
          // Weder mittig noch quadratisch: Vertauschte Achsen oder eine
          // Drehung in die falsche Richtung fielen sonst nicht auf.
          final z = Bildzuschnitt(
            links: .1,
            oben: .2,
            breite: .6,
            hoehe: .7,
            drehungen: d,
          );
          final quelle = legeVerlauf('verlauf.png', 90, 60);
          final ganz = await DevelopRender.rendere(
            quelle,
            adjustments: const DevelopAdjustments(),
            quality: 100,
          );
          final soll = schneideBild(img.decodeJpg(ganz!)!, z);
          final raus = await DevelopRender.rendere(
            quelle,
            adjustments: DevelopAdjustments(zuschnitt: z),
            quality: 100,
          );
          final ist = img.decodeJpg(raus!)!;
          expect((ist.width, ist.height), (soll.width, soll.height));
          var summe = 0.0;
          var groesste = 0.0;
          for (var y = 0; y < ist.height; y++) {
            for (var x = 0; x < ist.width; x++) {
              final a = ist.getPixel(x, y), b = soll.getPixel(x, y);
              for (final dif in [a.r - b.r, a.g - b.g, a.b - b.b]) {
                summe += dif.abs();
                groesste = math.max(groesste, dif.abs().toDouble());
              }
            }
          }
          final mittel = summe / (ist.width * ist.height * 3);
          // Nur das JPEG darf abweichen; ein Punkt Versatz brächte im
          // Mittel um 3.
          expect(mittel, lessThan(1.0), reason: 'mittlere Abweichung');
          expect(groesste, lessThan(8), reason: 'grösste Abweichung');
        },
      );
    }
  });

  test('setzt jeden angebotenen Desktop-Regler um', () {
    expect(DevelopRender.ohneWirkung, isEmpty);
    expect(
      DevelopRender.gesetztOhneWirkung(
        const DevelopAdjustments(sharpness: 0.5, vignette: -0.3),
      ),
      isEmpty,
    );
  });
}
