import 'dart:io';

import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:photo_vault_server/src/videofassung.dart';
import 'package:test/test.dart';

/// Die Reihe der Videofassungen gehört allen Konten (#643): Jede Umwandlung
/// hat eine Frist, eine Bibliothek höchstens drei angefragte in der Reihe,
/// und was niemand mehr abfragt, verfällt.
void main() {
  late Directory ordner;
  late File protokoll;
  late File ffmpeg;
  late File ffprobe;
  late File original;
  late Directory speicher;
  late DateTime jetzt;
  final s = Videofassungen.stand;
  final auskunftsgrenze = DesktopImageTools.auskunftsgrenze;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_videoreihe_');
    protokoll = File('${ordner.path}/aufrufe.txt');
    // Ein ffmpeg, das festhält, was es schreibt, und es anlegt. Bei einer
    // Fassung „haengt…“ schläft es wie ein ffmpeg, das an einem kaputten
    // Video hängt; bei „langsam…“ braucht es etwas, damit die Tests
    // dahinter eine Reihe aufbauen können.
    ffmpeg = File('${ordner.path}/ffmpeg')
      ..writeAsStringSync(
        '#!/bin/sh\n'
        'for a; do letztes="\$a"; done\n'
        'name="\$(basename "\$letztes" .mp4.teil)"\n'
        'case "\$name" in haengt*) exec sleep 30;; esac\n'
        'case "\$name" in langsam*) sleep 0.3;; esac\n'
        'echo "\$name" >> "${protokoll.path}"\n'
        'printf x > "\$letztes"\n',
      );
    // Ein ffprobe für ein kurzes Video ohne HDR – ausser für ein Original
    // namens „haengt-probe…“: Dort schläft es.
    ffprobe = File('${ordner.path}/ffprobe')
      ..writeAsStringSync(
        '#!/bin/sh\n'
        'for a; do letztes="\$a"; done\n'
        'case "\$(basename "\$letztes")" in haengt-probe*) exec sleep 30;; esac\n'
        'printf \'{"streams":[{}],"format":{"duration":"0.04"}}\'\n',
      );
    await Process.run('chmod', ['+x', ffmpeg.path, ffprobe.path]);
    original = File('${ordner.path}/clip.mov')..writeAsBytesSync([1, 2, 3]);
    await original.setLastModified(DateTime(2026));
    speicher = Directory('${ordner.path}/abspielbar');
    jetzt = DateTime(2026, 12, 22, 12);
  });
  tearDown(() async {
    DesktopImageTools.auskunftsgrenze = auskunftsgrenze;
    await ordner.delete(recursive: true);
  });

  Videofassungen fassungen() => Videofassungen(
    ffmpeg: ffmpeg.path,
    ffprobe: ffprobe.path,
    mindestfrist: const Duration(seconds: 2),
    uhr: () => jetzt,
  );

  List<String> aufrufe() =>
      protokoll.existsSync() ? protokoll.readAsLinesSync() : const [];

  test('die Frist richtet sich nach der Länge des Videos', () {
    final f = Videofassungen();
    expect(f.fristFuer(10), const Duration(minutes: 10));
    expect(f.fristFuer(600), const Duration(minutes: 30));
    expect(f.fristFuer(null), const Duration(minutes: 30));
  });

  test(
    'ein hängendes ffmpeg hält die Reihe nicht an',
    () async {
      // Bis 3.87 lief ffmpeg ohne Frist: Die Fassung dahinter – auch die
      // eines anderen Kontos – kam bis zum Neustart nicht dran.
      final f = fassungen();
      final dauer = Stopwatch()..start();
      final haengt = f.erzeuge(speicher, 'haengt', original);
      final danach = f.erzeuge(speicher, 'danach', original);
      expect(await haengt, isNull);
      expect(await danach, isNotNull);
      expect(dauer.elapsed, lessThan(const Duration(seconds: 15)));
      final ziel = Videofassungen.ziel(speicher, 'haengt');
      expect(f.gescheitert, contains(ziel.path));
      expect(File('${ziel.path}.teil').existsSync(), isFalse);
      expect(aufrufe(), ['danach.s$s']);
    },
    timeout: const Timeout(Duration(seconds: 25)),
    skip: Platform.isWindows ? 'ohne sh' : false,
  );

  test(
    'ein hängendes ffprobe hält die Umwandlung nicht an',
    () async {
      DesktopImageTools.auskunftsgrenze = const Duration(milliseconds: 300);
      final f = fassungen();
      final quelle = File('${ordner.path}/haengt-probe.mov')
        ..writeAsBytesSync([1, 2, 3]);
      await quelle.setLastModified(DateTime(2026));
      final dauer = Stopwatch()..start();
      expect(await f.erzeuge(speicher, 'probe', quelle), isNotNull);
      expect(dauer.elapsed, lessThan(const Duration(seconds: 15)));
    },
    timeout: const Timeout(Duration(seconds: 25)),
    skip: Platform.isWindows ? 'ohne sh' : false,
  );

  test(
    'was niemand mehr abfragt, verfällt, statt an die Reihe zu kommen',
    () async {
      // Ein Browser, der wartet, fragt jede Sekunde nach. Eine Kachel, die
      // jemand nur überfahren hat, fragt nicht mehr.
      final f = fassungen();
      final bremse = f.erzeuge(speicher, 'langsam', original);
      expect(await f.bereit(speicher, 'gestreift', original), isNull);
      expect(await f.bereit(speicher, 'gewollt', original), isNull);
      jetzt = jetzt.add(const Duration(seconds: 50));
      expect(await f.bereit(speicher, 'gewollt', original), isNull);
      jetzt = jetzt.add(const Duration(seconds: 20));
      await bremse;
      expect(await f.erzeuge(speicher, 'gewollt', original), isNotNull);
      expect(aufrufe(), ['langsam.s$s', 'gewollt.s$s']);
      expect(f.offen, 0);
      // Verfallen heisst nicht gescheitert: Fragt doch noch jemand, kommt
      // sie wieder in die Reihe.
      final weg = Videofassungen.ziel(speicher, 'gestreift');
      expect(f.gescheitert, isNot(contains(weg.path)));
      expect(await f.bereit(speicher, 'gestreift', original), isNull);
      expect(await f.erzeuge(speicher, 'gestreift', original), isNotNull);
    },
    skip: Platform.isWindows ? 'ohne sh' : false,
  );

  test(
    'eine Bibliothek hat höchstens drei angefragte Umwandlungen in der Reihe',
    () async {
      // Wer durch Videos blättert, will das sehen, bei dem er stehen
      // bleibt: Es geht die, nach der am längsten niemand gefragt hat.
      final f = fassungen();
      final andere = Directory('${ordner.path}/andere/abspielbar');
      final bremse = f.erzeuge(speicher, 'langsam', original);
      for (final id in ['v1', 'v2', 'v3', 'v1', 'v4']) {
        jetzt = jetzt.add(const Duration(seconds: 1));
        expect(await f.bereit(speicher, id, original), isNull);
      }
      // Eine andere Bibliothek hat ihre eigenen Plätze.
      expect(await f.bereit(andere, 'w1', original), isNull);
      await bremse;
      expect(await f.erzeuge(andere, 'w1', original), isNotNull);
      expect(aufrufe(), [
        'langsam.s$s',
        'v1.s$s',
        'v3.s$s',
        'v4.s$s',
        'w1.s$s',
      ]);
    },
    skip: Platform.isWindows ? 'ohne sh' : false,
  );
}
