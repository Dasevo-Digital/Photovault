import 'dart:io';

import 'package:photo_vault_server/src/videofassung.dart';
import 'package:test/test.dart';

/// Die kleine Stufe der Videofassung (#726): für die Handy-App im
/// Datensparmodus über Mobilfunk, rund 720p mit 2 Mbit/s. Sie liegt neben
/// der gewohnten und ersetzt sie nicht.
void main() {
  late Directory ordner;
  late File protokoll;
  late File ffmpeg;
  late File ffprobe;
  late File original;
  late Directory speicher;
  final s = Videofassungen.stand;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_videoklein_');
    protokoll = File('${ordner.path}/aufrufe.txt');
    // Ein ffmpeg, das seine Argumente festhält und die Ausgabe anlegt.
    ffmpeg = File('${ordner.path}/ffmpeg')
      ..writeAsStringSync(
        '#!/bin/sh\n'
        'for a; do letztes="\$a"; done\n'
        'echo "\$*" >> "${protokoll.path}"\n'
        'printf x > "\$letztes"\n',
      );
    ffprobe = File('${ordner.path}/ffprobe')
      ..writeAsStringSync(
        '#!/bin/sh\n'
        'printf \'{"streams":[{}],"format":{"duration":"0.04"}}\'\n',
      );
    await Process.run('chmod', ['+x', ffmpeg.path, ffprobe.path]);
    original = File('${ordner.path}/clip.mov')..writeAsBytesSync([1, 2, 3]);
    await original.setLastModified(DateTime(2026));
    speicher = Directory('${ordner.path}/abspielbar');
  });
  tearDown(() => ordner.delete(recursive: true));

  Videofassungen fassungen() => Videofassungen(
    ffmpeg: ffmpeg.path,
    ffprobe: ffprobe.path,
    mindestfrist: const Duration(seconds: 2),
  );

  test('eigener Name neben der gewohnten Fassung', () {
    String name(String id, {bool klein = false}) =>
        Videofassungen.ziel(speicher, id, klein: klein).uri.pathSegments.last;
    expect(name('v'), 'v.s$s.mp4');
    expect(name('v', klein: true), 'v-klein.s$s.mp4');
    expect(name('v-gekuerzt', klein: true), 'v-gekuerzt-klein.s$s.mp4');
  });

  test(
    'klein: 1280 Punkte und 2 Mbit/s, die gewohnte bleibt bei 1920 und 8',
    () async {
      final f = fassungen();
      final klein = await f.erzeuge(speicher, 'v', original, klein: true);
      expect(klein?.path, Videofassungen.ziel(speicher, 'v', klein: true).path);
      expect(await f.vorhanden(speicher, 'v', original), isNull);
      expect(
        (await f.vorhanden(speicher, 'v', original, klein: true))?.path,
        klein!.path,
      );
      final gross = await f.erzeuge(speicher, 'v', original);
      expect(gross?.path, Videofassungen.ziel(speicher, 'v').path);

      final [kleinArgs, grossArgs] = protokoll.readAsLinesSync();
      expect(kleinArgs, contains('min(1280,iw)'));
      expect(kleinArgs, contains('-maxrate 2M -bufsize 4M'));
      expect(kleinArgs, contains('-b:a 96k'));
      expect(grossArgs, contains('min(1920,iw)'));
      expect(grossArgs, contains('-maxrate 8M -bufsize 16M'));
      expect(grossArgs, contains('-b:a 128k'));
    },
    skip: Platform.isWindows ? 'ohne sh' : false,
  );

  test('bereit stösst die kleine Stufe an und liefert sie dann', () async {
    final f = fassungen();
    expect(await f.bereit(speicher, 'v', original, klein: true), isNull);
    final fertig = await f.erzeuge(speicher, 'v', original, klein: true);
    expect(
      (await f.bereit(speicher, 'v', original, klein: true))?.path,
      fertig!.path,
    );
    expect(protokoll.readAsLinesSync(), hasLength(1));
  }, skip: Platform.isWindows ? 'ohne sh' : false);
}
