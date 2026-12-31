import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/szenenerkennung.dart';
import 'package:photo_vault/services/videoband.dart';

/// Szenen in analogen Bändern finden (#762): Schwarzbilder und harte
/// Schnitte in kleinen Proben, das Datum aus der Einblendung des
/// Camcorders – und, wo ffmpeg da ist, an einem gebauten Video auf beiden
/// Wegen (ffmpeg am Stück und über einzelne Standbilder wie unter macOS).

/// Eine Probe: [farbe] als Grundton, ein Muster je [muster], dazu Rauschen
/// wie bei einem Band.
Uint8List probe(
  int muster, {
  List<int> farbe = const [128, 128, 128],
  int rauschen = 8,
  int saat = 0,
  double verschiebung = 0,
}) {
  final r = math.Random(saat);
  final b = Uint8List(probeBytes);
  for (var y = 0; y < probeHoehe; y++) {
    for (var x = 0; x < probeBreite; x++) {
      final i = (y * probeBreite + x) * 3;
      final welle = math.sin((x + verschiebung) * (muster + 1) / 5) * 60;
      for (var c = 0; c < 3; c++) {
        final w = farbe[c] + welle * (c == muster % 3 ? 1 : -0.5);
        b[i + c] = (w + r.nextInt(rauschen * 2 + 1) - rauschen).round().clamp(
          0,
          255,
        );
      }
    }
  }
  return b;
}

/// Schwarz, wie es ein Band zeigt: dunkel und verrauscht.
Uint8List schwarz({int saat = 0}) =>
    probe(0, farbe: const [8, 8, 8], rauschen: 4, saat: saat);

/// Ein Verlauf aus Abschnitten (Probe je Zeit, Dauer) bei [rate] Proben
/// je Sekunde.
Bildverlauf verlauf(
  List<(Uint8List Function(int i), double)> abschnitte, {
  double rate = 2,
}) {
  final v = Bildverlauf();
  var t = 0.0;
  var n = 0;
  for (final (bild, dauer) in abschnitte) {
    final ende = t + dauer;
    while (t < ende - 1e-9) {
      v.fuegeHinzu(t, bild(n++));
      t = n / rate;
    }
  }
  return v;
}

List<double> grenzen(
  Bildverlauf v, {
  Empfindlichkeit e = Empfindlichkeit.mittel,
}) => [for (final g in szenengrenzenIm(v, empfindlichkeit: e)) g.zeit];

void main() {
  group('Proben', () {
    test('gleich, ähnlich, verschieden', () {
      final a = probe(1, saat: 1);
      expect(bildunterschied(a, a), 0);
      expect(bildunterschied(a, probe(1, saat: 2)), lessThan(0.1));
      expect(
        bildunterschied(a, probe(4, farbe: const [200, 60, 40], saat: 3)),
        greaterThan(0.4),
      );
    });

    test('schwarz ist auch mit Rauschen und Zeitstempel schwarz', () {
      expect(istSchwarzbild(schwarz()), isTrue);
      final mitText = schwarz()..fillRange(0, 3 * 20, 255);
      expect(istSchwarzbild(mitText), isTrue, reason: '20 von 768 Punkten');
      expect(istSchwarzbild(probe(0, farbe: const [60, 60, 60])), isFalse);
      expect(istSchwarzbild(probe(1)), isFalse);
    });

    test('aus einem Standbild', () {
      final bild = img.Image(width: 320, height: 240)
        ..clear(img.ColorRgb8(200, 40, 40));
      final pr = probeAusBild(img.encodeJpg(bild))!;
      expect(pr, hasLength(probeBytes));
      expect(pr[0], closeTo(200, 8));
      expect(pr[1], closeTo(40, 8));
      expect(probeAusBild(Uint8List.fromList([1, 2, 3])), isNull);
    });
  });

  group('Grenzen', () {
    test('nach Schwarz und an harten Schnitten', () {
      final v = verlauf([
        ((i) => probe(1, saat: i), 4),
        ((i) => schwarz(saat: i), 1),
        ((i) => probe(4, farbe: const [200, 80, 40], saat: i), 3),
        ((i) => probe(2, farbe: const [40, 90, 200], saat: i), 4),
      ]);
      final g = szenengrenzenIm(v);
      expect([for (final x in g) x.zeit], [5.0, 8.0]);
      expect(g.first.nachSchwarz, isTrue);
      expect(g.last.nachSchwarz, isFalse);
    });

    test('Schwarz am Anfang und am Ende trennt nichts', () {
      final v = verlauf([
        ((i) => schwarz(saat: i), 2),
        ((i) => probe(1, saat: i), 5),
        ((i) => schwarz(saat: i), 2),
      ]);
      expect(grenzen(v), isEmpty);
    });

    test('ein Schwenk ist keine Szene', () {
      final v = verlauf([
        ((i) => probe(3, saat: i, verschiebung: i * 0.6), 20),
      ], rate: 5);
      expect(grenzen(v), isEmpty);
    });

    test('zu kurze Szenen verschwinden', () {
      final v = verlauf([
        ((i) => probe(1, saat: i), 4),
        ((i) => probe(5, farbe: const [220, 220, 40], saat: i), 0.5),
        ((i) => probe(2, farbe: const [40, 90, 200], saat: i), 4),
      ]);
      // Eine der beiden Grenzen, 0,5 s danach keine zweite.
      expect(grenzen(v), [inInclusiveRange(4.0, 4.5)]);
    });

    test('die Empfindlichkeit entscheidet bei weichen Schnitten', () {
      // Dasselbe Motiv, nur etwas heller: ein Schnitt zwischen zwei
      // ähnlichen Einstellungen.
      final v = verlauf([
        ((i) => probe(1, saat: i), 6),
        ((i) => probe(1, farbe: const [140, 140, 140], saat: i), 6),
      ]);
      final unterschied = bildunterschied(
        probe(1, saat: 1),
        probe(1, farbe: const [140, 140, 140], saat: 2),
      );
      expect(unterschied, inInclusiveRange(0.10, 0.30));
      expect(grenzen(v, e: Empfindlichkeit.hoch), [6.0]);
      expect(grenzen(v, e: Empfindlichkeit.gering), isEmpty);
    });
  });

  group('Datum aus der Einblendung', () {
    final heute = DateTime(2026, 12, 31);
    DateTime? lies(String s) => datumAusEinblendung(s, heute: heute);

    test('die üblichen Schreibweisen von Camcordern', () {
      final d = DateTime(1994, 7, 15);
      expect(lies('JUL 15 1994'), d);
      expect(lies('JUL.15 1994  14:30'), d);
      expect(lies('15 JUL 1994'), d);
      expect(lies('15.7.1994'), d);
      expect(lies('15. 7.1994'), d);
      expect(lies('15.07.94'), d);
      expect(lies('1994. 7.15'), d);
      expect(lies('1994-07-15'), d);
      expect(lies('7/15/94'), d);
      expect(lies('15/7/94'), d, reason: 'anders geht es nicht');
      expect(lies('DEZ 24 1999'), DateTime(1999, 12, 24));
      expect(lies('24. MÄRZ 2001'), DateTime(2001, 3, 24));
      expect(lies('Mai 3 98'), DateTime(1998, 5, 3));
    });

    test('Unsinn, Uhrzeiten und Unmögliches ergeben nichts', () {
      expect(lies(''), isNull);
      expect(lies('REC  PAUSE  14:30:05'), isNull);
      expect(lies('31.2.1994'), isNull);
      expect(lies('15.7.1925'), isNull, reason: 'vor den Camcordern');
      expect(lies('15.7.2031'), isNull, reason: 'in der Zukunft');
      expect(lies('SP 0:12:44'), isNull);
    });
  });

  group('mit echtem ffmpeg', () {
    late String ffmpeg;
    late Directory temp;
    var da = false;

    setUpAll(() async {
      DesktopImageTools.vergissWerkzeuge();
      final f = await DesktopImageTools.aufruf('ffmpeg');
      final q = await DesktopImageTools.aufruf('ffprobe');
      if (f == null || q == null) return;
      ffmpeg = f;
      da = true;
    });
    setUp(() => temp = Directory.systemTemp.createTempSync('pv_szenen_'));
    tearDown(() => temp.deleteSync(recursive: true));

    bool fehlt() {
      if (!da) {
        markTestSkipped('ffmpeg/ffprobe ist auf dieser Maschine nicht da');
      }
      return !da;
    }

    /// 10 s wie von einem Band: Testbild bis 3 s, Schwarz bis 4 s, Balken
    /// bis 7 s, dann ein Fraktal – mit Rauschen, als MPEG-4 mit
    /// Schlüsselbildern alle zwei Sekunden.
    Future<String> band() async {
      final ziel = p.join(temp.path, 'band.mp4');
      final r = await Process.run(ffmpeg, [
        '-v', 'error', '-y', //
        '-f', 'lavfi', '-i', 'testsrc=size=320x240:rate=25:duration=3',
        '-f', 'lavfi', '-i', 'color=c=black:size=320x240:rate=25:duration=1',
        '-f', 'lavfi', '-i', 'smptebars=size=320x240:rate=25:duration=3',
        '-f', 'lavfi', '-i', 'mandelbrot=size=320x240:rate=25',
        '-filter_complex',
        '[3]trim=duration=3,setpts=PTS-STARTPTS[m];'
            '[0][1][2][m]concat=n=4:v=1:a=0,format=yuv420p,'
            'noise=alls=12:allf=t[v]',
        '-map', '[v]', '-c:v', 'mpeg4', '-q:v', '4', '-g', '50', ziel,
      ]);
      expect(r.exitCode, 0, reason: '${r.stderr}');
      return ziel;
    }

    test('am Stück über ffmpeg, auf ein Bild genau', () async {
      if (fehlt()) return;
      final pfad = await band();
      final angaben = await bandangaben(pfad);
      expect(angaben.dauer, closeTo(10, 0.05));
      expect(angaben.bildrate, 25);
      expect(angaben.codec, 'mpeg4');
      final v = await verlaufMitFfmpeg(pfad, bildrate: 25, dauer: 10);
      expect(v, isNotNull);
      expect(v!.laenge, closeTo(250, 2));
      final g = szenengrenzenIm(v, dauer: 10);
      expect(g.map((x) => x.zeit), [closeTo(4.0, 0.05), closeTo(7.0, 0.05)]);
    });

    test('über einzelne Standbilder, wie unter macOS', () async {
      if (fehlt()) return;
      final pfad = await band();
      var aufrufe = 0;
      Future<Uint8List?> standbild(double t) async {
        aufrufe++;
        final r = await Process.run(ffmpeg, [
          '-v', 'error', '-ss', t.toStringAsFixed(3), '-i', pfad, //
          '-frames:v', '1', '-vf', 'scale=64:-2', '-f', 'image2pipe',
          '-c:v', 'mjpeg', '-',
        ], stdoutEncoding: null);
        if (r.exitCode != 0) return null;
        final b = r.stdout as List<int>;
        return b.isEmpty ? null : Uint8List.fromList(b);
      }

      final a = await analysiereBand(pfad, standbild: standbild);
      expect(a.quelle, Szenenquelle.bildinhalt);
      expect(a.dv, isNull);
      expect(a.dauer, closeTo(10, 0.05));
      expect(a.grenzen, [closeTo(4.0, 0.05), closeTo(7.0, 0.05)]);
      // 20 grobe Proben und je Grenze eine Handvoll zum Eingabeln.
      expect(aufrufe, lessThan(40));
      // MPEG-4 hat Bezüge zwischen den Bildern: neu kodiert.
      if (!Platform.isMacOS) expect(a.verlustfrei, isFalse);
      expect(a.szenenendung, '.mp4');
    });
  });
}
