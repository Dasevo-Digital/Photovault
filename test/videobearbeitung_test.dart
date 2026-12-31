import 'dart:convert';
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

  group('Zeitlupe (#759)', () {
    test('Abschnitt und Quelle gehen ins JSON und kommen zurück', () {
      const b = Videobearbeitung(
        tempo: 2,
        zeitlupe: Zeitlupe(1.25, 2.5, faktor: 0.125),
        quelle: 'clip',
      );
      final json = b.json!;
      expect(jsonDecode(json), {
        'tempo': 2.0,
        'zeitlupe': [1.25, 2.5, 0.125],
        'quelle': 'clip',
      });
      expect(Videobearbeitung.aus(json), b);
      expect(b.istNeutral, isFalse);
    });

    test('Nur aus dem Clip geschnitten: kein Rechnen, aber ein JSON', () {
      // Sonst wüsste niemand, dass Start und Ende in den Sekunden des
      // Clips zählen.
      const b = Videobearbeitung(quelle: 'clip');
      expect(b.istNeutral, isTrue);
      expect(jsonDecode(b.json!), {'quelle': 'clip'});
      expect(Videobearbeitung.aus(b.json).quelle, 'clip');
    });

    test('Ein leerer Abschnitt verlangsamt nichts', () {
      const leer = Videobearbeitung(zeitlupe: Zeitlupe(2, 2));
      expect(leer.hatZeitlupe, isFalse);
      expect(leer.istNeutral, isTrue);
      expect(leer.json, isNull);
      expect(Zeitlupe.aus([1, 2, 1]), isNull, reason: 'Faktor 1');
      expect(Zeitlupe.aus([1, 2]), isNull);
      expect(Zeitlupe.aus(['1', 2, 0.5]), isNull);
      expect(Zeitlupe.aus([-1, 2, 0.5]), const Zeitlupe(0, 2, faktor: 0.5));
      expect(
        Videobearbeitung.aus('{"zeitlupe":"kaputt","tempo":2}').tempo,
        2,
        reason: 'Der Rest bleibt lesbar',
      );
    });

    test('Ein Leser, der die Zeitlupe nicht kennt, liest den Rest', () {
      // So liest eine ältere Fassung das JSON: Unbekanntes überspringt sie.
      final json = const Videobearbeitung(
        drehung: 1,
        zeitlupe: Zeitlupe(1, 2),
        quelle: 'clip',
      ).json!;
      final w = jsonDecode(json) as Map<String, Object?>;
      expect(w['drehung'], 1);
      expect(w.keys, containsAll(['zeitlupe', 'quelle']));
    });

    test('Der Faktor folgt der Bildrate, darunter ruckelt es', () {
      expect(Zeitlupe.faktorFuer(240), 0.125);
      expect(Zeitlupe.faktorFuer(239.76), 0.125);
      expect(Zeitlupe.faktorFuer(120), 0.25);
      expect(Zeitlupe.faktorFuer(60), 0.5);
      expect(Zeitlupe.faktorFuer(960), 0.0625);
      expect(Zeitlupe.faktorFuer(30), 0.5);
      expect(Zeitlupe.faktorFuer(null), 0.25);

      expect(const Zeitlupe(0, 1, faktor: 0.125).ruckelt(240), isFalse);
      expect(const Zeitlupe(0, 1, faktor: 0.125).ruckelt(120), isTrue);
      expect(const Zeitlupe(0, 1, faktor: 0.5).ruckelt(30), isTrue);
      expect(const Zeitlupe(0, 1, faktor: 0.5).ruckelt(null), isFalse);
    });

    test('Vorschlag: aus der Länge der Fassung vom Telefon, sonst die '
        'mittlere Hälfte', () {
      // Clip 4 s mit 240 Bildern, Fassung 11 s: 1 s war verlangsamt
      // (1 × (8 − 1) = 7 s länger), mittig gelegt.
      final z = Zeitlupe.vorschlag(
        start: 0,
        ende: 4,
        bilderJeSekunde: 240,
        fassung: 11,
      );
      expect(z.faktor, 0.125);
      expect(z.von, closeTo(1.5, 1e-9));
      expect(z.bis, closeTo(2.5, 1e-9));

      final mitte = Zeitlupe.vorschlag(start: 2, ende: 6, bilderJeSekunde: 120);
      expect((mitte.von, mitte.bis, mitte.faktor), (3.0, 5.0, 0.25));
      // Eine Fassung, die nicht passt (länger als der Clip es hergibt).
      final unpassend = Zeitlupe.vorschlag(
        start: 0,
        ende: 4,
        bilderJeSekunde: 240,
        fassung: 400,
      );
      expect((unpassend.von, unpassend.bis), (1.0, 3.0));
    });

    test('Dauer, Stelle im Original und Tempo der Vorschau', () {
      const b = Videobearbeitung(zeitlupe: Zeitlupe(1, 2, faktor: 0.125));
      expect(b.dauer(0, 4), closeTo(11, 1e-9));
      // Geschnitten in den Abschnitt hinein: nur sein Rest zählt.
      expect(b.dauer(1.5, 4), closeTo(0.5 * 8 + 2, 1e-9));
      expect(b.dauer(2.5, 4), closeTo(1.5, 1e-9));
      expect(b.kopie(tempo: 2).dauer(0, 4), closeTo(5.5, 1e-9));

      Duration s(double w) => Duration(microseconds: (w * 1e6).round());
      expect(b.stelleImOriginal(s(0.5), start: 0), s(0.5));
      expect(b.stelleImOriginal(s(5), start: 0), s(1.5));
      expect(b.stelleImOriginal(s(10), start: 0), s(3));
      // Ab 1,5 s geschnitten: 4 s Zeitlupe, dann Echtzeit.
      expect(b.stelleImOriginal(s(2), start: 1.5), s(1.75));
      expect(b.stelleImOriginal(s(5), start: 1.5), s(3));

      expect(b.tempoBei(0.5), 1);
      expect(b.tempoBei(1.5), 0.125);
      expect(b.tempoBei(2), 1);
      expect(b.kopie(tempo: 2).tempoBei(1.5), 0.25);
    });

    test('Bild: eine Zeitachse in drei Stücken, dann 30 Bilder je Sekunde', () {
      const b = Videobearbeitung(zeitlupe: Zeitlupe(1, 2, faktor: 0.125));
      final f = videofilter(b, start: 0.5, ende: 4);
      expect(f, [
        "setpts='if(lt(T,0.500),T,if(lt(T,1.500),0.500+(T-0.500)*8.0,"
            "T+(1.500-0.500)*(8.0-1)))/TB'",
        'fps=30',
        'format=yuv420p',
      ]);
      expect(
        videofilter(b.kopie(tempo: 2, drehung: 1)),
        containsAllInOrder([
          'transpose=clock',
          allOf(startsWith("setpts='if("), endsWith("/TB/2.0'")),
          'fps=30',
        ]),
      );
      // Liegt der Abschnitt ausserhalb des Schnitts, bleibt es beim Tempo.
      expect(videofilter(b.kopie(tempo: 2), start: 3, ende: 4), [
        'setpts=PTS/2.0',
        'format=yuv420p',
      ]);
    });

    test('Ton: geteilt, gestreckt, wieder aneinander; leere Stücke '
        'entfallen', () {
      const b = Videobearbeitung(zeitlupe: Zeitlupe(1, 2, faktor: 0.125));
      expect(
        tonfilterkette(b, start: 0, ende: 4),
        'asplit=3[s0][s1][s2];'
        '[s0]atrim=end=1.000,asetpts=PTS-STARTPTS[t0];'
        '[s1]atrim=start=1.000:end=2.100,asetpts=PTS-STARTPTS,'
        'atempo=0.5,atempo=0.5,atempo=0.5,atrim=end=8.000[t1];'
        '[s2]atrim=start=2.000,asetpts=PTS-STARTPTS[t2];'
        '[t0][t1][t2]concat=n=3:v=0:a=1',
      );
      // Ab dem Anfang des Abschnitts geschnitten und doppelt so schnell.
      expect(
        tonfilterkette(b.kopie(tempo: 2), start: 1, ende: 4),
        'asplit=2[s0][s1];'
        '[s0]atrim=start=0.000:end=1.100,asetpts=PTS-STARTPTS,'
        'atempo=0.5,atempo=0.5,atempo=0.5,atrim=end=8.000[t0];'
        '[s1]atrim=start=1.000,asetpts=PTS-STARTPTS[t1];'
        '[t0][t1]concat=n=2:v=0:a=1,atempo=2.0',
      );
      // Nur Zeitlupe: kein Teilen.
      expect(
        tonfilterkette(
          const Videobearbeitung(zeitlupe: Zeitlupe(0, 9, faktor: 0.5)),
          start: 1,
          ende: 2,
        ),
        'atrim=start=0.000:end=1.100,asetpts=PTS-STARTPTS,atempo=0.5,'
        'atrim=end=2.000',
      );
      expect(tonfilterkette(b.kopie(stumm: true)), isNull);
      expect(tonfilterkette(Videobearbeitung.neutral), isNull);
      expect(tonfilterkette(const Videobearbeitung(tempo: 2)), 'atempo=2.0');
    });

    test('Ohne die Filter für den Ton entfällt er, die Zeitlupe bleibt', () {
      List<String> lauf({required bool tonMitZeitlupe}) => ffmpegBearbeitung(
        quelle: 'ein.mov',
        ziel: 'aus.mp4',
        start: 0,
        ende: 4,
        b: const Videobearbeitung(zeitlupe: Zeitlupe(1, 2)),
        videokodierer: const ['-c:v', 'libx264'],
        tonMitZeitlupe: tonMitZeitlupe,
      );
      final mit = lauf(tonMitZeitlupe: true);
      expect(mit, containsAllInOrder(['-map', '0:a:0?', '-af']));
      final ohne = lauf(tonMitZeitlupe: false);
      expect(ohne, contains('-an'));
      expect(ohne[ohne.indexOf('-vf') + 1], contains('fps=30'));

      final m = Videomoeglichkeiten.ausFiltern(const {'setpts', 'fps'});
      expect(m.zeitlupe, isTrue);
      expect(m.zeitlupeMitTon, isFalse);
      expect(m.kann(const Videobearbeitung(zeitlupe: Zeitlupe(1, 2))), isTrue);
      expect(
        Videomoeglichkeiten.ausFiltern(const {
          'setpts',
        }).kann(const Videobearbeitung(zeitlupe: Zeitlupe(1, 2))),
        isFalse,
      );
      expect(Videomoeglichkeiten.avFoundation.zeitlupeMitTon, isTrue);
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
        expect(m.zeitlupe && m.zeitlupeMitTon, isTrue, reason: 'concat (#759)');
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

    test('Zeitlupe (#759): 240 Bilder je Sekunde, ein Abschnitt achtmal '
        'langsamer, 30 Bilder je Sekunde, Ton mitgezogen', () async {
      final w = await werkzeuge();
      if (w == null) return;
      final (ffmpeg, ffprobe) = w;
      final quelle = p.join(temp.path, 'clip.mp4');
      final erzeugt = await Process.run(ffmpeg, [
        '-v', 'error', '-f', 'lavfi', //
        '-i', 'testsrc=size=320x180:rate=240:duration=4',
        '-f', 'lavfi', '-i', 'sine=frequency=440:duration=4',
        '-pix_fmt', 'yuv420p', '-shortest', quelle,
      ]);
      expect(erzeugt.exitCode, 0, reason: '${erzeugt.stderr}');
      final filter = await ffmpegFilter(ffmpeg);
      if (!Videomoeglichkeiten.ausFiltern(filter).zeitlupeMitTon) {
        markTestSkipped('Diesem ffmpeg fehlen Filter für den Ton');
        return;
      }

      Future<void> pruefe(
        double start,
        double ende,
        Videobearbeitung b, {
        required double dauer,
        bool ton = true,
      }) async {
        final ziel = p.join(temp.path, 'z${start}_$ende.mp4');
        expect(
          await bearbeiteVideoMitFfmpeg(
            File(quelle),
            start: start,
            ende: ende,
            b: b,
            zielPfad: ziel,
          ),
          isTrue,
        );
        expect(b.dauer(start, ende), closeTo(dauer, 1e-6));
        final bild = (await probe(
          ffprobe,
          ziel,
          '-select_streams v:0 -show_entries stream=r_frame_rate,duration',
        )).split(',');
        expect(bild[0], '30/1');
        expect(double.parse(bild[1]), closeTo(dauer, 0.15));
        final klang = await probe(
          ffprobe,
          ziel,
          '-select_streams a:0 -show_entries stream=duration',
        );
        if (ton) {
          expect(
            double.parse(klang),
            closeTo(dauer, 0.15),
            reason: 'Der Ton läuft mit dem Bild',
          );
        } else {
          expect(klang, isEmpty);
        }
      }

      // 1..2 s achtmal langsamer: 1 + 8 + 2 Sekunden.
      await pruefe(
        0,
        4,
        const Videobearbeitung(zeitlupe: Zeitlupe(1, 2, faktor: 0.125)),
        dauer: 11,
      );
      // Geschnitten auf 0,5..3,5 s und dazu doppelt so schnell.
      await pruefe(
        0.5,
        3.5,
        const Videobearbeitung(
          tempo: 2,
          zeitlupe: Zeitlupe(1, 2, faktor: 0.125),
        ),
        dauer: (0.5 + 8 + 1.5) / 2,
      );
      // Der Abschnitt ragt über den Schnitt hinaus: nur ein Stück Ton.
      await pruefe(
        1,
        2,
        const Videobearbeitung(zeitlupe: Zeitlupe(0, 3, faktor: 0.25)),
        dauer: 4,
      );
      // Stumm bleibt stumm.
      await pruefe(
        0,
        4,
        const Videobearbeitung(
          stumm: true,
          zeitlupe: Zeitlupe(3, 4, faktor: 0.5),
        ),
        dauer: 5,
        ton: false,
      );
    });
  });
}
