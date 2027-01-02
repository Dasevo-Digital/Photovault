import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:kern/services/bildzuschnitt.dart';
import 'package:kern/services/entwickeln_cpu/entwicklung.dart';
import 'package:kern/services/entwickeln_cpu/farbwerte.dart';
import 'package:kern/services/entwickeln_cpu/rechenkreis.dart';
import 'package:kern/services/entwickeln_cpu/stufen.dart';
import 'package:kern/services/entwicklungswerte.dart';
import 'package:kern/services/objektivprofil.dart';
import 'package:test/test.dart';

/// Die Bausteine der Entwicklung auf dem Prozessor (#793). Der Abgleich
/// mit dem Shader-Weg steht in test/entwickeln_cpu_abgleich_test.dart im
/// Hauptpaket – er braucht Flutter.
void main() {
  late Rechenkreis kreis;
  late Directory temp;

  setUpAll(() async {
    kreis = await Rechenkreis.oeffne(helfer: 3);
    temp = Directory.systemTemp.createTempSync('pv_cpu_');
  });
  tearDownAll(() async {
    await kreis.schliesse();
    temp.deleteSync(recursive: true);
  });

  group('Farbwerte', () {
    test('das Byte aus linearem Licht ist genau gerundet', () {
      final z = math.Random(1);
      for (var i = 0; i < 200000; i++) {
        final c = i < 1000 ? i / 999 : z.nextDouble() * 1.2 - 0.1;
        final erwartet = (linearZuSrgb(c.clamp(0.0, 1.0)) * 255).round();
        expect(byteAusLinear(c), erwartet, reason: '$c');
      }
    });

    test('jedes Byte kommt über das lineare Licht unverändert zurück', () {
      for (var k = 0; k < 256; k++) {
        expect(byteAusLinear(linearAusByte[k]), k);
        expect(byteAusSrgb(srgbAus(linearAusByte[k])), k);
      }
    });

    test('die feinen Tabellen weichen kaum ab', () {
      for (var i = 0; i <= 10000; i++) {
        final c = i / 10000;
        expect(srgbAus(c), closeTo(linearZuSrgb(c), 2e-5));
        expect(linearAus(c), closeTo(srgbZuLinear(c), 2e-5));
      }
    });
  });

  group('Rechenkreis', () {
    test('jeder Teil wird genau einmal gerechnet', () async {
      final p = Bildpuffer.neu(7, 1001, kanaele: 1)
        ..bytes.fillRange(0, 7007, 0);
      try {
        await kreis.verteile(_Zaehle(p), 1001, mindestens: 3);
        expect(p.bytes.every((v) => v == 1), isTrue);
      } finally {
        p.freigeben();
      }
    });

    test('ein Fehler im Helfer kommt beim Aufrufer an', () async {
      await expectLater(
        kreis.verteile(const _Scheitere(), 100),
        throwsA(isA<HelferFehler>()),
      );
      // Danach rechnet der Kreis weiter.
      expect(await kreis.einzeln(const _Antwort(41)), 42);
    });

    test('ein Abbruch hält die Verteilung an', () async {
      final p = Bildpuffer.neu(1, 1000, kanaele: 1);
      try {
        var gefragt = 0;
        await expectLater(
          kreis.verteile(_Zaehle(p), 1000, abgebrochen: () => ++gefragt > 2),
          throwsA(isA<EntwicklungAbgebrochen>()),
        );
      } finally {
        p.freigeben();
      }
    });
  });

  group('Weichzeichner', () {
    test('die Gewichte ergeben eins', () {
      for (final s in [0.5, 1.69, 5.0, 10.6, 14.4, 60.0, 250.0]) {
        final k = Weichkern(s);
        final summe = k.gewichtJeStelle.reduce((a, b) => a + b);
        expect(summe, closeTo(1, 1e-9), reason: 'σ $s');
        expect(k.gewicht.reduce((a, b) => a + b), closeTo(1, 1e-5));
      }
    });

    test('bis σ ≈ 10,7 liegen alle Stützstellen auf Punkten', () {
      expect(Weichkern(1.69).ganz, isTrue);
      expect(Weichkern(10.6).ganz, isTrue);
      expect(Weichkern(14.4).ganz, isFalse);
      // Höchstens 32 Stützstellen je Seite, wie im Shader.
      expect(Weichkern(250).stelle.length, 1 + 2 * 32);
    });

    test('eine Fläche bleibt, wie sie ist – auch am Rand', () async {
      for (final s in [2.0, 30.0]) {
        final p = Bildpuffer.neu(50, 40)..bytes.fillRange(0, 6000, 137);
        final e = Prozessorentwicklung(kreis);
        try {
          final w = await e.weichzeichnen(e.uebernimm(p), s);
          expect(w.bytes.every((v) => v == 137), isTrue, reason: 'σ $s');
        } finally {
          e.raeumeAuf();
        }
      }
    });
  });

  group('Zuschnitt', () {
    test('Punkt für Punkt wie schneideBild, in jeder Drehung', () async {
      const b = 37, h = 23;
      final rgb = Uint8List.fromList([
        for (var i = 0; i < b * h * 3; i++) (i * 7) % 256,
      ]);
      final bild = img.Image.fromBytes(
        width: b,
        height: h,
        bytes: rgb.buffer,
        numChannels: 3,
      );
      for (var d = 0; d < 4; d++) {
        final z = Bildzuschnitt(
          links: 0.1,
          oben: 0.2,
          breite: 0.7,
          hoehe: 0.6,
          drehungen: d,
        );
        final erwartet = schneideBild(bild, z);
        final e = Prozessorentwicklung(kreis);
        try {
          final x = await e.schneide(e.uebernimm(Bildpuffer.aus(rgb, b, h)), z);
          expect((x.breite, x.hoehe), (erwartet.width, erwartet.height));
          expect(x.bytes, erwartet.toUint8List(), reason: '$d × 90°');
        } finally {
          e.raeumeAuf();
        }
      }
    });
  });

  group('die ganze Kette', () {
    File png(String name, int b, int h, int Function(int x, int y, int k) f) {
      final bild = img.Image(width: b, height: h);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < b; x++) {
          bild.setPixelRgb(x, y, f(x, y, 0), f(x, y, 1), f(x, y, 2));
        }
      }
      return File('${temp.path}/$name')..writeAsBytesSync(img.encodePng(bild));
    }

    img.Image jpeg(Uint8List b) => img.decodeJpg(b)!;

    test('neutral, mit Zuschnitt und Drehung', () async {
      final f = png('q.png', 64, 48, (x, y, k) => (x * 4 + k * 30) % 256);
      final e = Prozessorentwicklung(kreis);
      final aus = jpeg(
        await e.entwickleZuJpeg(
          quelle: f.path,
          regler: DevelopAdjustments(
            zuschnitt: Bildzuschnitt(breite: 0.5, hoehe: 1, drehungen: 1),
          ),
          qualitaet: 100,
        ),
      );
      expect((aus.width, aus.height), (48, 32));
    });

    test('Belichtung hellt auf, der Fortschritt läuft bis eins', () async {
      final f = png('grau.png', 40, 30, (x, y, k) => 100);
      final anteile = <double>[];
      final e = Prozessorentwicklung(kreis, fortschritt: anteile.add);
      final aus = jpeg(
        await e.entwickleZuJpeg(
          quelle: f.path,
          regler: const DevelopAdjustments(exposure: 1, clarity: 0.3),
          qualitaet: 100,
        ),
      );
      // 100 ist linear 0,127; doppelt so viel Licht ist 0,254 → 137.
      expect(aus.getPixel(20, 15).r, closeTo(137, 1));
      expect(anteile, isNotEmpty);
      expect(anteile.last, 1);
      for (var i = 1; i < anteile.length; i++) {
        expect(anteile[i], greaterThanOrEqualTo(anteile[i - 1]));
      }
    });

    test('eine Maske wirkt nur, wo sie weiss ist', () async {
      final f = png('q2.png', 40, 30, (x, y, k) => 100);
      final m = png('m.png', 20, 15, (x, y, k) => x < 10 ? 0 : 255);
      final e = Prozessorentwicklung(kreis);
      final aus = jpeg(
        await e.entwickleZuJpeg(
          quelle: f.path,
          regler: DevelopAdjustments.neutral,
          masken: [
            Prozessormaske(m.path, const DevelopAdjustments(exposure: 1)),
          ],
          qualitaet: 100,
        ),
      );
      expect(aus.getPixel(5, 15).r, closeTo(100, 1));
      expect(aus.getPixel(35, 15).r, closeTo(137, 1));
    });

    test('eine fehlende Maske und ein kaputtes Bild scheitern', () async {
      final f = png('q3.png', 20, 20, (x, y, k) => 50);
      await expectLater(
        Prozessorentwicklung(kreis).entwickleZuJpeg(
          quelle: f.path,
          regler: DevelopAdjustments.neutral,
          masken: [
            Prozessormaske(
              '${temp.path}/fehlt.png',
              const DevelopAdjustments(exposure: 1),
            ),
          ],
        ),
        throwsA(isA<MaskeNichtLesbar>()),
      );
      await expectLater(
        Prozessorentwicklung(kreis).entwickleZuJpeg(
          bytes: Uint8List.fromList(List.filled(300, 7)),
          regler: DevelopAdjustments.neutral,
        ),
        throwsA(isA<BildNichtLesbar>()),
      );
    });

    test('ein zu grosses Bild scheitert schon am Kopf', () async {
      final f = png('gross.png', 60, 40, (x, y, k) => 80);
      await expectLater(
        Prozessorentwicklung(kreis).entwickleZuJpeg(
          quelle: f.path,
          regler: DevelopAdjustments.neutral,
          hoechstensPunkte: 60 * 40 - 1,
        ),
        throwsA(
          isA<BildZuGross>()
              .having((e) => e.breite, 'breite', 60)
              .having((e) => e.hoehe, 'hoehe', 40),
        ),
      );
      // Genau an der Grenze geht es.
      final jpeg = await Prozessorentwicklung(kreis).entwickleZuJpeg(
        quelle: f.path,
        regler: DevelopAdjustments.neutral,
        hoechstensPunkte: 60 * 40,
      );
      expect(img.decodeJpg(jpeg)!.width, 60);
    });

    test('ein Abbruch beendet die Kette', () async {
      final f = png('q4.png', 60, 60, (x, y, k) => 80);
      var n = 0;
      await expectLater(
        Prozessorentwicklung(kreis, abgebrochen: () => ++n > 3).entwickleZuJpeg(
          quelle: f.path,
          regler: const DevelopAdjustments(exposure: 0.5, clarity: 0.5),
        ),
        throwsA(isA<EntwicklungAbgebrochen>()),
      );
    });

    test('das Objektivprofil (#792) läuft vor den Reglern, wenn die '
        'Korrektur an ist', () async {
      // Links schwarz, rechts weiss; die Abbildung verschiebt um zehn
      // Punkte nach rechts.
      final f = png('q5.png', 40, 10, (x, y, k) => x < 20 ? 0 : 255);
      final gefragt = <(int, int)>[];
      Future<Objektivabbildung?> profil(int b, int h) async {
        gefragt.add((b, h));
        return const _Verschiebung(10);
      }

      for (final an in [true, false]) {
        final aus = jpeg(
          await Prozessorentwicklung(kreis).entwickleZuJpeg(
            quelle: f.path,
            regler: DevelopAdjustments(lensCorrectionEnabled: an),
            objektivprofil: profil,
            qualitaet: 100,
          ),
        );
        // Mit Korrektur steht bei x = 15 der Punkt von x = 25: weiss.
        expect(aus.getPixel(15, 5).r, an ? greaterThan(240) : lessThan(15));
      }
      expect(gefragt, [(40, 10)]);
    });

    // Ein Profil mit allen drei Teilen, dazu die Handregler.
    const profil = Objektivprofil(
      verzeichnung: [1.02, 0, -0.03, 0, 0.01],
      rot: [1.001, 0.0005, 0],
      blau: [0.999, -0.0004, 0],
      randabdunklung: [-0.35, 0.05, 0],
    );

    test(
      'das Objektivprofil rechnet wie wendeObjektivprofilAn (#792)',
      () async {
        const b = 90, h = 60;
        final z = math.Random(4);
        final rgb = Uint8List.fromList([
          for (var i = 0; i < b * h * 3; i++) z.nextInt(256),
        ]);
        final p = profil.mitHandreglern(
          verzeichnung: 0.4,
          randabdunklung: -0.3,
          rot: 0.2,
          blau: -0.1,
        );
        final e = Prozessorentwicklung(kreis);
        try {
          final aus = await e.verzerre(
            e.uebernimm(Bildpuffer.aus(rgb, b, h)),
            Profilabbildung(p, b, h),
          );
          final soll = wendeObjektivprofilAn(
            img.Image.fromBytes(
              width: b,
              height: h,
              bytes: rgb.buffer,
              numChannels: 3,
              order: img.ChannelOrder.rgb,
            ),
            p,
          ).getBytes(order: img.ChannelOrder.rgb);
          var groesster = 0;
          for (var i = 0; i < soll.length; i++) {
            groesster = math.max(groesster, (soll[i] - aus.bytes[i]).abs());
          }
          // wendeObjektivprofilAn rechnet mit pow, der Prozessor mit
          // Tabellen: höchstens eine Stufe.
          expect(groesster, lessThanOrEqualTo(1));
        } finally {
          e.raeumeAuf();
        }
      },
    );

    test('ohne eigene Abbildung gelten Profil und Handregler der Regler; '
        'die Handregler auch bei ausgeschalteter Korrektur', () async {
      // Ein weisses Bild: Die Randabdunklung hellt nicht weiter auf, eine
      // negative Randabdunklung von Hand dunkelt die Ecken ab.
      final f = png('q6.png', 60, 40, (x, y, k) => 128);
      Future<img.Image> rechne(DevelopAdjustments a) async => jpeg(
        await Prozessorentwicklung(
          kreis,
        ).entwickleZuJpeg(quelle: f.path, regler: a, qualitaet: 100),
      );
      int ecke(img.Image i) => i.getPixel(1, 1).r.toInt();
      int mitte(img.Image i) => i.getPixel(30, 20).r.toInt();

      final neutral = await rechne(const DevelopAdjustments());
      expect(ecke(neutral), inInclusiveRange(126, 130));
      // Das Profil hellt die Ecken auf (es gleicht die Randabdunklung
      // des Objektivs aus) – nur mit eingeschalteter Korrektur.
      final mitProfil = await rechne(
        const DevelopAdjustments().mitObjektivprofil(profil),
      );
      expect(ecke(mitProfil), greaterThan(ecke(neutral) + 10));
      expect(mitte(mitProfil), inInclusiveRange(126, 130));
      final aus = await rechne(
        const DevelopAdjustments(
          lensCorrectionEnabled: false,
        ).mitObjektivprofil(profil),
      );
      expect(ecke(aus), inInclusiveRange(126, 130));
      // Die Handregler wirken auch ohne Korrektur.
      final vonHand = await rechne(
        const DevelopAdjustments(
          lensCorrectionEnabled: false,
          lensVignetting: -1,
        ),
      );
      expect(ecke(vonHand), lessThan(ecke(neutral) - 10));
    });
  });
}

class _Zaehle extends Teilaufgabe {
  const _Zaehle(this.p);

  final Bildpuffer p;

  @override
  void rechne(int von, int bis) {
    final d = p.bytes;
    for (var y = von; y < bis; y++) {
      for (var x = 0; x < p.breite; x++) {
        d[y * p.breite + x]++;
      }
    }
  }
}

class _Scheitere extends Teilaufgabe {
  const _Scheitere();

  @override
  void rechne(int von, int bis) => throw StateError('absichtlich');
}

class _Antwort extends Einzelaufgabe<int> {
  const _Antwort(this.wert);

  final int wert;

  @override
  int rechne() => wert + 1;
}

class _Verschiebung extends Objektivabbildung {
  const _Verschiebung(this.dx);

  final double dx;

  @override
  void quelle(double x, double y, Float64List aus) {
    for (var k = 0; k < 3; k++) {
      aus[2 * k] = x + dx;
      aus[2 * k + 1] = y;
    }
  }
}
