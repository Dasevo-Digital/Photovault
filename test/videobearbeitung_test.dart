import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:kern/services/videobearbeitung.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/videobearbeiter.dart';

/// Videos drehen, stumm schalten, Ausschnitt, Tempo, beruhigen (#542).
void main() {
  group('Videobearbeitung', () {
    test('neutral hat kein JSON, alles andere kommt unverändert zurück', () {
      expect(Videobearbeitung.neutral.json, isNull);
      expect(Videobearbeitung.aus(null).istNeutral, isTrue);
      // Ein ganzer Ausschnitt und eine volle Umdrehung sind nichts.
      expect(
        const Videobearbeitung(
          drehung: 4,
          ausschnitt: Videoausschnitt.ganz,
        ).istNeutral,
        isTrue,
      );

      final b = Videobearbeitung(
        drehung: 3,
        stumm: true,
        ausschnitt: Videoausschnitt(0.1, 0.2, 0.5, 0.6),
        tempo: 2,
        ruhig: true,
      );
      final zurueck = Videobearbeitung.aus(b.json);
      expect(zurueck, b);
      expect(zurueck.ausschnitt!.links, closeTo(0.1, 1e-6));
      expect(zurueck.quer, isTrue);
    });

    test('Unlesbares bleibt neutral, statt den Editor zu sperren', () {
      expect(Videobearbeitung.aus('kein json').istNeutral, isTrue);
      expect(Videobearbeitung.aus('[1,2]').istNeutral, isTrue);
      expect(Videobearbeitung.aus('{"tempo":-1}').tempo, 1);
    });

    test('Dauer und Stelle im Original folgen dem Tempo', () {
      const doppelt = Videobearbeitung(tempo: 2);
      expect(doppelt.dauer(10, 30), 10);
      // Sekunde 5 im doppelt so schnellen Video ab Sekunde 10 ist
      // Sekunde 20 im Original.
      expect(
        doppelt.stelleImOriginal(const Duration(seconds: 5), start: 10),
        const Duration(seconds: 20),
      );
      expect(const Videobearbeitung(tempo: 0.5).dauer(0, 3), 6);
    });

    test('Der Ausschnitt bleibt im Bild und verschwindet nicht', () {
      final a = Videoausschnitt(0.9, -0.5, 0.5, 0.01);
      expect(a.breite, 0.5);
      expect(a.links, 0.5, reason: 'rechts ragte er sonst hinaus');
      expect(a.oben, 0);
      expect(a.hoehe, Videoausschnitt.kleinste);
    });

    test('Mittiger Ausschnitt nach Seitenverhältnis, auch gedreht', () {
      // 16:9-Video, quadratisch: mittig, volle Höhe.
      final q = Videoausschnitt.mittig(1, bildBreite: 16, bildHoehe: 9);
      expect(q.hoehe, 1);
      expect(q.breite, closeTo(9 / 16, 1e-9));
      expect(q.links, closeTo((1 - 9 / 16) / 2, 1e-9));

      // Hochkant 9:16 aus einem gedrehten 16:9-Video: Nach der Drehung
      // ist es 9:16 hoch – im ungedrehten Bild also das ganze.
      final h = Videoausschnitt.mittig(
        9 / 16,
        bildBreite: 16,
        bildHoehe: 9,
        quer: true,
      );
      expect(h.istGanz, isTrue);
    });
  });

  group('ffmpeg', () {
    List<String> vf(Videobearbeitung b, {Beruhigung r = Beruhigung.keine}) =>
        videofilter(b, beruhigung: r);

    test('Drehung in Vierteln, im Uhrzeigersinn', () {
      expect(vf(const Videobearbeitung(drehung: 1)), [
        'transpose=clock',
        'format=yuv420p',
      ]);
      expect(vf(const Videobearbeitung(drehung: 2)).take(2), [
        'transpose=clock',
        'transpose=clock',
      ]);
      expect(vf(const Videobearbeitung(drehung: 3)).first, 'transpose=cclock');
    });

    test('Erst beruhigen, dann Ausschnitt, dann Drehung, dann Tempo', () {
      final f = vf(
        Videobearbeitung(
          drehung: 1,
          ausschnitt: Videoausschnitt(0.25, 0, 0.5, 1),
          tempo: 2,
          ruhig: true,
        ),
        r: Beruhigung.deshake,
      );
      expect(f[0], 'deshake');
      expect(f[1], startsWith('crop='));
      // Gerade Kanten für H.264.
      expect(f[1], contains("w='trunc(iw*0.5000/2)*2'"));
      expect(f[1], contains("x='trunc(iw*0.2500)'"));
      expect(f[2], 'transpose=clock');
      expect(f[3], 'setpts=PTS/2.0');
      // Ohne Kommas in den Ausdrücken: Das Komma trennt Filter.
      expect(f[1].contains(','), isFalse);
    });

    test('Ton im Tempo: atempo verkettet, stumm ohne Ton', () {
      expect(tonfilter(const Videobearbeitung(tempo: 1.5)), ['atempo=1.5']);
      expect(tonfilter(const Videobearbeitung(tempo: 4)), [
        'atempo=2.0',
        'atempo=2.0',
      ]);
      expect(tonfilter(const Videobearbeitung(tempo: 0.25)), [
        'atempo=0.5',
        'atempo=0.5',
      ]);
      expect(tonfilter(const Videobearbeitung(tempo: 2, stumm: true)), isEmpty);

      List<String> lauf(Videobearbeitung b, {bool tonMitTempo = true}) =>
          ffmpegBearbeitung(
            quelle: 'ein.mov',
            ziel: 'aus.mp4',
            start: 1,
            ende: 5,
            b: b,
            videokodierer: const ['-c:v', 'libx264'],
            tonMitTempo: tonMitTempo,
          );
      final stumm = lauf(const Videobearbeitung(stumm: true));
      expect(stumm, contains('-an'));
      expect(stumm, isNot(contains('0:a:0?')));
      final schnell = lauf(const Videobearbeitung(tempo: 2));
      expect(schnell, containsAllInOrder(['-af', 'atempo=2.0']));
      expect(schnell, containsAllInOrder(['-ss', '1.000', '-to', '5.000']));
      expect(schnell.last, 'aus.mp4');
      // Ein ffmpeg ohne atempo: Der Ton entfällt, statt gegen das Bild zu
      // laufen.
      expect(
        lauf(const Videobearbeitung(tempo: 2), tonMitTempo: false),
        contains('-an'),
      );
    });

    test('vidstab in zwei Durchgängen über eine Datei ohne Pfad', () {
      const b = Videobearbeitung(ruhig: true);
      final erkennen = ffmpegBearbeitung(
        quelle: 'ein.mov',
        ziel: 'aus.mp4',
        start: 0,
        ende: 3,
        b: b,
        videokodierer: const ['-c:v', 'libx264'],
        beruhigung: Beruhigung.vidstab,
        vidstabErkennen: true,
      );
      expect(erkennen.join(' '), contains('vidstabdetect'));
      expect(erkennen.join(' '), contains('result=$vidstabDatei'));
      expect(erkennen.sublist(erkennen.length - 3), ['-f', 'null', '-']);
      final ausgleichen = videofilter(b, beruhigung: Beruhigung.vidstab);
      expect(ausgleichen.first, startsWith('vidstabtransform=input='));
    });

    test('Was das ffmpeg kann, steht in seiner Filterliste', () {
      const ausgabe = '''
Filters:
  T.. = Timeline support
  .S. = Slice threading
 ... aformat           A->A       Convert the input audio to one of the specified formats.
 .. atempo            A->A       Adjust audio tempo.
 TSC crop              V->V       Crop the input video.
 .S transpose         V->V       Transpose input video.
 .. setpts            V->V       Set PTS for the output video frame.
 .. deshake           V->V       Stabilize shaky video.
''';
      final filter = filterAusListe(ausgabe);
      expect(filter, containsAll(['atempo', 'crop', 'transpose', 'setpts']));
      final m = Videomoeglichkeiten.ausFiltern(filter);
      expect(m.drehen && m.ausschnitt && m.tempo && m.tempoMitTon, isTrue);
      expect(m.beruhigen, isTrue);
      expect(beruhigungAus(filter), Beruhigung.deshake);
    });

    test(
      'Das schlanke Windows-ffmpeg: deshake statt vidstab, Ton im Tempo',
      () {
        // Die Filterliste aus tool/windows_ffmpeg.sh.
        final skript = File('tool/windows_ffmpeg.sh').readAsStringSync();
        final zeile = RegExp(
          r'FILTER="([^"]+)"',
          multiLine: true,
        ).firstMatch(skript)!.group(1)!;
        final filter = zeile
            .replaceAll('\\\n', '')
            .split(',')
            .map((f) => f.trim())
            .toSet();
        final m = Videomoeglichkeiten.ausFiltern(filter);
        expect(m.drehen && m.ausschnitt && m.tempo, isTrue);
        expect(m.tempoMitTon, isTrue, reason: 'atempo steht in der Liste');
        // vidstab steht unter GPL und fehlt dem LGPL-Bau; deshake ist dabei.
        expect(beruhigungAus(filter), Beruhigung.deshake);
        expect(
          m.kann(const Videobearbeitung(drehung: 1, tempo: 2, stumm: true)),
          isTrue,
        );
      },
    );

    test('macOS kann alles ausser Beruhigen', () {
      const m = Videomoeglichkeiten.avFoundation;
      expect(m.kann(const Videobearbeitung(drehung: 1, tempo: 4)), isTrue);
      expect(m.kann(const Videobearbeitung(ruhig: true)), isFalse);
    });
  });

  group('mit echtem ffmpeg', () {
    late Directory temp;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('pv_videobearbeitung_');
      DesktopImageTools.vergissWerkzeuge();
    });
    tearDown(() => temp.deleteSync(recursive: true));

    Future<(String, String)?> werkzeuge() async {
      final ffmpeg = await DesktopImageTools.aufruf('ffmpeg');
      final ffprobe = await DesktopImageTools.aufruf('ffprobe');
      if (ffmpeg == null || ffprobe == null) {
        markTestSkipped('ffmpeg/ffprobe ist auf dieser Maschine nicht da');
        return null;
      }
      return (ffmpeg, ffprobe);
    }

    Future<String> probe(String ffprobe, String datei, String was) async {
      final r = await Process.run(ffprobe, [
        '-v',
        'error',
        ...was.split(' '),
        '-of',
        'csv=p=0',
        datei,
      ]);
      return '${r.stdout}'.trim();
    }

    test('gedreht, ausgeschnitten, doppelt so schnell, stumm', () async {
      final w = await werkzeuge();
      if (w == null) return;
      final (ffmpeg, ffprobe) = w;
      final quelle = p.join(temp.path, 'quelle.mp4');
      final erzeugt = await Process.run(ffmpeg, [
        '-v', 'error', '-f', 'lavfi', //
        '-i', 'testsrc=size=640x360:rate=30:duration=6',
        '-f', 'lavfi', '-i', 'sine=frequency=440:duration=6',
        '-pix_fmt', 'yuv420p', '-shortest', quelle,
      ]);
      expect(erzeugt.exitCode, 0, reason: '${erzeugt.stderr}');

      // Linke Hälfte, eine Vierteldrehung, 1..5 s doppelt so schnell.
      final ziel = p.join(temp.path, 'a.mp4');
      final ok = await bearbeiteVideoMitFfmpeg(
        File(quelle),
        start: 1,
        ende: 5,
        b: Videobearbeitung(
          drehung: 1,
          ausschnitt: Videoausschnitt(0, 0, 0.5, 1),
          tempo: 2,
        ),
        zielPfad: ziel,
      );
      expect(ok, isTrue);
      expect(
        await probe(
          ffprobe,
          ziel,
          '-select_streams v:0 -show_entries '
          'stream=width,height',
        ),
        '360,320',
      );
      final dauer = double.parse(
        await probe(ffprobe, ziel, '-show_entries format=duration'),
      );
      expect(dauer, closeTo(2, 0.2), reason: '4 s doppelt so schnell');
      expect(
        await probe(
          ffprobe,
          ziel,
          '-select_streams a -show_entries '
          'stream=codec_type',
        ),
        'audio',
        reason: 'Der Ton bleibt, im Tempo mitgezogen',
      );

      final stumm = p.join(temp.path, 'b.mp4');
      expect(
        await bearbeiteVideoMitFfmpeg(
          File(quelle),
          start: 0,
          ende: 6,
          b: const Videobearbeitung(stumm: true, drehung: 2),
          zielPfad: stumm,
        ),
        isTrue,
      );
      expect(
        await probe(
          ffprobe,
          stumm,
          '-select_streams a -show_entries '
          'stream=codec_type',
        ),
        isEmpty,
      );
    });
  });
}
