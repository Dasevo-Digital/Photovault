import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/dv_band.dart';
import 'package:photo_vault/services/videoband.dart';

import 'hilfen/dv_bilder.dart';

/// DV-Bänder lesen und schneiden (#762): die Gestalt eines DV-Bildes, die
/// Aufnahmezeit in seinen Paketen, die Sprünge der Zeit als Szenengrenzen
/// und der bitgleiche Schnitt – an selbst gebauten Bildern und, wo ffmpeg
/// da ist, an echtem DV in .dv, AVI und QuickTime.
void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('pv_dv_'));
  tearDown(() => temp.deleteSync(recursive: true));

  group('ein DV-Bild', () {
    test('wird an seinen sechs ersten Blöcken erkannt, PAL und NTSC', () {
      final pal = dvBild();
      final ntsc = dvBild(pal: false);
      expect(pal.length, 144000);
      expect(ntsc.length, 120000);
      expect(istDvBildanfang(pal, 0), isTrue);
      expect(istDvBildanfang(ntsc, 0), isTrue);
      // Die zweite Folge ist kein Bildanfang, ein verschobener auch nicht.
      expect(istDvBildanfang(pal, dvFolge), isFalse);
      expect(istDvBildanfang(pal, 80), isFalse);
      // Ein einzelnes 1F 07 00 in fremden Daten reicht nicht.
      final fremd = Uint8List(1000)..setAll(100, [0x1F, 0x07, 0x00, 0xBF]);
      expect(istDvBildanfang(fremd, 100), isFalse);
    });

    test('trägt Datum und Uhrzeit der Aufnahme', () {
      final t = DateTime(1994, 7, 15, 14, 30, 5);
      expect(dvAufnahmezeit(dvBild(zeit: t), 0), dvSekunden(t));
      // Auch nur im Subcode.
      expect(
        dvAufnahmezeit(dvBild(zeit: t, nurSubcode: true), 0),
        dvSekunden(t),
      );
      // Zweistellige Jahre: unter 70 ab 2000.
      final neu = DateTime(2003, 12, 24, 23, 59, 59);
      expect(dvAufnahmezeit(dvBild(zeit: neu), 0), dvSekunden(neu));
      // Ohne Pakete (0xFF) – digitalisiertes VHS über einen Wandler.
      expect(dvAufnahmezeit(dvBild(), 0), isNull);
    });

    test('ein unmögliches Datum zählt nicht', () {
      final b = dvBild(zeit: DateTime(1995, 2, 28, 10));
      // Den 28. zum 31. machen: 31.02. gibt es nicht.
      final p = 3 * dvBlock + 3 + 7 * 5;
      expect(b[p], 0x62);
      b[p + 2] = 0xC0 | bcd(31);
      expect(dvAufnahmezeit(b, 0), isNull);
    });
  });

  group('Zeitsprünge', () {
    Int64List zeiten(List<(int, int)> aufnahmen, {double rate = 25}) {
      final z = <int>[];
      for (final (beginn, bilder) in aufnahmen) {
        for (var i = 0; i < bilder; i++) {
          z.add(beginn + (i / rate).floor());
        }
      }
      return Int64List.fromList(z);
    }

    test('wo die Zeit springt, beginnt eine Aufnahme', () {
      final z = zeiten([(1000, 100), (5000, 80), (2000, 60)]);
      // Vor, zurück: beides eine neue Aufnahme.
      expect(dvZeitsprunge(z, 25), [100, 180]);
    });

    test('NTSC läuft lange ohne falsche Grenze', () {
      final z = zeiten([(0, 30000)], rate: 30000 / 1001);
      expect(dvZeitsprunge(z, 30000 / 1001), isEmpty);
    });

    test('ein einzelnes verrauschtes Bild ist keine Szene', () {
      final z = zeiten([(1000, 200)]);
      z[90] = 999999;
      z[150] = 3;
      expect(dvZeitsprunge(z, 25), isEmpty);
    });

    test('Bilder ohne Zeit zählen nicht', () {
      final z = zeiten([(1000, 100), (9000, 100)]);
      for (var i = 40; i < 140; i++) {
        z[i] = -1;
      }
      // Die neue Zeit taucht erst bei Bild 140 auf.
      expect(dvZeitsprunge(z, 25), [140]);
    });

    test('Schnipsel unter sechs Bildern verschwinden', () {
      final z = zeiten([(1000, 100), (7000, 4), (9000, 100)]);
      expect(dvZeitsprunge(z, 25), [100]);
      // Auch am Ende.
      expect(dvZeitsprunge(zeiten([(1000, 100), (7000, 3)]), 25), isEmpty);
    });
  });

  group('ein Band', () {
    final t1 = DateTime(1994, 7, 15, 14, 30);
    final t2 = DateTime(1994, 7, 15, 16, 5, 10);
    final t3 = DateTime(1994, 7, 16, 10);

    test('Bilder, Zeiten und Grenzen aus einer rohen DV-Datei', () async {
      final pfad = p.join(temp.path, 'band.dv');
      File(pfad).writeAsBytesSync(dvBand([(t1, 40), (t2, 30), (t3, 20)]));
      expect(kannDvSein(pfad), isTrue);
      final band = (await leseDvBand(pfad))!;
      expect(band.pal, isTrue);
      expect(band.bilder, 90);
      expect(band.versaetze[1], 144000);
      expect(band.szenengrenzen(), [40, 70]);
      expect(band.zeitAb(0), t1);
      expect(band.zeitAb(40), t2);
      expect(band.zeitAb(70), t3);
      expect(band.dauer, closeTo(3.6, 1e-9));
    });

    test('in Stücken gelesen wie am Stück', () {
      final pfad = p.join(temp.path, 'band.dv');
      File(pfad).writeAsBytesSync(dvBand([(t1, 25)]));
      final erst = leseDvStueck((pfad: pfad, ab: 0, hoechstens: 10, pal: null));
      expect(erst.versaetze.length, 10);
      expect(erst.fertig, isFalse);
      final rest = leseDvStueck((
        pfad: pfad,
        ab: erst.weiter,
        hoechstens: 100,
        pal: erst.pal,
      ));
      expect(rest.versaetze.length, 15);
      expect(rest.versaetze.first, 10 * 144000);
      expect(rest.fertig, isTrue);
    });

    test('die Zeit nur in der zweiten Folge wird auch gefunden', () {
      final pfad = p.join(temp.path, 'band.dv');
      File(pfad).writeAsBytesSync(dvBild(zeit: t1, nurZweiteFolge: true));
      final s = leseDvStueck((pfad: pfad, ab: 0, hoechstens: 5, pal: null));
      expect(s.zeiten.single, dvSekunden(t1));
    });

    test('in einem Container: Bilder zwischen fremden Bytes', () async {
      // Wie AVI: ein Kopf, vor jedem Bild ein Blockkopf, dazwischen Ton.
      final bilder = [
        for (var i = 0; i < 12; i++)
          dvBild(zeit: (i < 6 ? t1 : t2).add(Duration(milliseconds: i * 40))),
      ];
      final b = BytesBuilder()
        ..add('RIFF'.codeUnits)
        ..add([0, 0, 0, 0])
        ..add('AVI LIST'.codeUnits)
        ..add(Uint8List(3000));
      for (final bild in bilder) {
        b
          ..add('00dc'.codeUnits)
          ..add([0x80, 0x32, 0x02, 0x00])
          ..add(bild)
          ..add('01wb'.codeUnits)
          ..add(Uint8List(7680));
      }
      final pfad = p.join(temp.path, 'band.avi');
      File(pfad).writeAsBytesSync(b.takeBytes());
      expect(kannDvSein(pfad), isTrue);
      final band = (await leseDvBand(pfad))!;
      expect(band.bilder, 12);
      expect(band.zeitAb(6), t2);

      // Die Szene ab Bild 6: genau diese Bilder, hintereinander.
      final ziel = p.join(temp.path, 'szene.dv');
      final n = schreibeDvSzene((
        quelle: pfad,
        ziel: ziel,
        versaetze: Int64List.fromList(band.versaetze.sublist(6)),
        bildgroesse: band.bildgroesse,
      ));
      expect(n, 6 * 144000);
      final szene = File(ziel).readAsBytesSync();
      for (var i = 0; i < 6; i++) {
        expect(
          szene.sublist(i * 144000, (i + 1) * 144000),
          bilder[6 + i],
          reason: 'Bild $i',
        );
      }
    });

    test('ein Schnitt ist bitgleich zu den Bildern des Bandes', () async {
      final bytes = dvBand([(t1, 70), (t2, 70)]);
      final pfad = p.join(temp.path, 'band.dv');
      File(pfad).writeAsBytesSync(bytes);
      final band = (await leseDvBand(pfad))!;
      final ziel = p.join(temp.path, 'szene.dv');
      schreibeDvSzene((
        quelle: pfad,
        ziel: ziel,
        versaetze: Int64List.fromList(band.versaetze.sublist(70)),
        bildgroesse: band.bildgroesse,
      ));
      expect(File(ziel).readAsBytesSync(), bytes.sublist(70 * 144000));
      // Das Band selbst ist unverändert.
      expect(File(pfad).readAsBytesSync(), bytes);
    });

    test('DVCPRO50 und anderes ohne DV-Gestalt wird nicht gelesen', () async {
      // Zwei Kanäle: hinter dem ersten Bild ein Kopf mit gesetztem FSC.
      final zwei = dvBild(zeit: t1);
      final zweiter = dvBild(zeit: t1);
      zweiter[1] |= 0x08;
      final pfad = p.join(temp.path, 'dv50.dv');
      File(pfad).writeAsBytesSync([...zwei, ...zweiter]);
      expect(await leseDvBand(pfad), isNull);

      final mp4 = p.join(temp.path, 'film.mp4');
      File(mp4).writeAsBytesSync([
        0, 0, 0, 0x18, ...'ftypisom'.codeUnits, ...Uint8List(600), //
      ]);
      expect(kannDvSein(mp4), isFalse);
      expect(await leseDvBand(mp4), isNull);
    });
  });

  group('mit echtem ffmpeg', () {
    late String ffmpeg;
    late String ffprobe;
    var da = false;

    setUpAll(() async {
      DesktopImageTools.vergissWerkzeuge();
      final f = await DesktopImageTools.aufruf('ffmpeg');
      final q = await DesktopImageTools.aufruf('ffprobe');
      if (f == null || q == null) return;
      ffmpeg = f;
      ffprobe = q;
      da = true;
    });

    bool fehlt() {
      if (!da) {
        markTestSkipped('ffmpeg/ffprobe ist auf dieser Maschine nicht da');
      }
      return !da;
    }

    /// Drei Aufnahmen wie aus einer Kamera: 3 s, 2 s, 2 s mit eigener Zeit.
    Future<String> echtesBand() async {
      final stuecke = [
        ('testsrc', 3, '1994-07-15T14:30:00Z'),
        ('smptebars', 2, '1994-07-15T16:05:10Z'),
        ('mandelbrot', 2, '1994-07-16T10:00:00Z'),
      ];
      final band = BytesBuilder();
      for (final (quelle, sekunden, zeit) in stuecke) {
        final ziel = p.join(temp.path, '$quelle.dv');
        final r = await Process.run(ffmpeg, [
          '-v', 'error', '-y', //
          '-f', 'lavfi', '-i', '$quelle=size=720x576:rate=25',
          '-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000',
          '-t', '$sekunden', '-metadata', 'creation_time=$zeit',
          '-target', 'pal-dv', '-f', 'dv', ziel,
        ]);
        expect(r.exitCode, 0, reason: '${r.stderr}');
        band.add(File(ziel).readAsBytesSync());
      }
      final pfad = p.join(temp.path, 'band.dv');
      File(pfad).writeAsBytesSync(band.takeBytes());
      return pfad;
    }

    test('ein Band zerfällt an der Aufnahmezeit in seine Szenen', () async {
      if (fehlt()) return;
      final pfad = await echtesBand();
      final vorher = File(pfad).readAsBytesSync();
      final a = await analysiereBand(pfad);
      expect(a.quelle, Szenenquelle.bandzeit);
      expect(a.verlustfrei, isTrue);
      expect(a.szenenendung, '.dv');
      expect(a.dauer, closeTo(7, 1e-9));
      expect(a.grenzen, [3.0, 5.0]);
      final plan = Szenenplan(a);
      expect(
        [for (final s in plan.szenen) s.bandzeit],
        [
          DateTime(1994, 7, 15, 14, 30),
          DateTime(1994, 7, 15, 16, 5, 10),
          DateTime(1994, 7, 16, 10),
        ],
      );

      // Die mittlere Szene: 50 Bilder, bitgleich, und für ffprobe ein
      // ordentliches DV von 2 s.
      final s = plan.szenen[1];
      final ziel = await schneideSzene(
        a,
        s.start,
        s.ende,
        p.join(temp.path, 'szene'),
      );
      expect(ziel, endsWith('szene.dv'));
      final bytes = File(ziel!).readAsBytesSync();
      expect(bytes, vorher.sublist(75 * 144000, 125 * 144000));
      final r = await Process.run(ffprobe, [
        '-v', 'error', '-show_entries', 'format=duration', //
        '-show_entries', 'stream=codec_name', '-of', 'csv=p=0', ziel,
      ]);
      expect('${r.stdout}', contains('dvvideo'));
      expect('${r.stdout}', contains('2.0'));
      // Die letzte Szene reicht bis ans Ende des Bandes.
      final letzte = await schneideSzene(
        a,
        plan.szenen[2].start,
        plan.szenen[2].ende,
        p.join(temp.path, 'letzte'),
      );
      expect(File(letzte!).lengthSync(), 50 * 144000);
      expect(File(pfad).readAsBytesSync(), vorher, reason: 'Band unverändert');
    });

    test('dasselbe Band in AVI und QuickTime', () async {
      if (fehlt()) return;
      final roh = await echtesBand();
      final avi = p.join(temp.path, 'band.avi');
      final mov = p.join(temp.path, 'band.mov');
      var r = await Process.run(ffmpeg, [
        '-v', 'error', '-y', '-i', roh, '-c', 'copy', avi, //
      ]);
      expect(r.exitCode, 0, reason: '${r.stderr}');
      r = await Process.run(ffmpeg, [
        '-v', 'error', '-y', '-i', roh, '-map', '0:v', '-map', '0:a', //
        '-c', 'copy', '-write_tmcd', '0', mov,
      ]);
      expect(r.exitCode, 0, reason: '${r.stderr}');
      final rohBytes = File(roh).readAsBytesSync();
      for (final pfad in [avi, mov]) {
        final a = await analysiereBand(pfad);
        expect(a.quelle, Szenenquelle.bandzeit, reason: pfad);
        expect(a.grenzen, [3.0, 5.0], reason: pfad);
        final ziel = await schneideSzene(
          a,
          a.grenzen[0],
          a.grenzen[1],
          p.join(temp.path, 'aus_${p.extension(pfad).substring(1)}'),
        );
        expect(
          File(ziel!).readAsBytesSync(),
          rohBytes.sublist(75 * 144000, 125 * 144000),
          reason: 'dieselben Bilder wie im rohen DV ($pfad)',
        );
      }
    });
  });
}
