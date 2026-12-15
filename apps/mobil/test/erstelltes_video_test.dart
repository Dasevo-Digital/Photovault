import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/erstelltes_video.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// #623: Ein Video, das das Telefon eben erstellt hat (Flug über eine
/// Reise, Diashow), lässt sich in der App ansehen und von dort teilen.
/// Bis 1.3.1 ging gleich das Teilen-Blatt auf.
void main() {
  late _Spielerattrappe spieler;
  late Directory ordner;
  late File datei;
  final geteilt = <String>[];

  setUp(() {
    spieler = _Spielerattrappe();
    VideoPlayerPlatform.instance = spieler;
    ordner = Directory.systemTemp.createTempSync('erstelltes_video');
    datei = File('${ordner.path}/Gardasee.mp4')..writeAsBytesSync([0]);
    geteilt.clear();
    teileErstelltesVideo = (d, _) async => geteilt.add(d.path);
  });

  tearDown(() => ordner.deleteSync(recursive: true));

  Future<void> oeffne(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => zeigeErstelltesVideo(
              Navigator.of(context),
              datei: datei,
              titel: 'Gardasee',
            ),
            child: const Text('los'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('los'));
    await tester.pumpAndSettle();
  }

  testWidgets('spielt das Video gleich ab, Tippen hält an und spielt weiter', (
    tester,
  ) async {
    await oeffne(tester);
    expect(find.text('Gardasee'), findsOneWidget);
    // Getippt wird auf das Video, nicht auf die Leiste darüber.
    final bild = find
        .ancestor(
          of: find.byType(AspectRatio),
          matching: find.byType(GestureDetector),
        )
        .first;
    expect(spieler.quellen.single, Uri.file(datei.absolute.path).toString());
    expect(spieler.aufrufe.last, 'play');
    expect(find.byIcon(Icons.play_arrow), findsNothing);

    await tester.tap(bild);
    await tester.pump();
    expect(spieler.aufrufe.last, 'pause');
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);

    await tester.tap(bild);
    await tester.pump();
    expect(spieler.aufrufe.last, 'play');

    // Zu: Der Spieler wird freigegeben.
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    // Das Freigeben geht ein Stück ausserhalb der Testuhr.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    expect(spieler.aufrufe.last, 'dispose');
  });

  testWidgets('Teilen gibt die erstellte Datei weiter und hält an', (
    tester,
  ) async {
    await oeffne(tester);
    await tester.tap(find.byTooltip('Teilen'));
    await tester.pump();
    expect(geteilt, [datei.path]);
    expect(spieler.aufrufe, contains('pause'));
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
  });

  testWidgets('spielt das Video nicht, bleibt Teilen trotzdem', (tester) async {
    spieler.kaputt = true;
    await oeffne(tester);
    expect(
      find.text(
        'Das Video lässt sich hier nicht abspielen. Teilen geht trotzdem.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Teilen'));
    await tester.pump();
    expect(geteilt, [datei.path]);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
  });
}

/// Ein Spieler ohne AVFoundation: meldet ein zehn Sekunden langes Full-HD-
/// Video und merkt sich, was die Seite von ihm wollte.
class _Spielerattrappe extends VideoPlayerPlatform {
  final quellen = <String?>[];
  final aufrufe = <String>[];
  var kaputt = false;
  final _ereignisse = <int, StreamController<VideoEvent>>{};
  var _naechste = 0;

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    quellen.add(options.dataSource.uri);
    if (kaputt) throw PlatformException(code: 'kaputt');
    final id = _naechste++;
    _ereignisse[id] = StreamController<VideoEvent>()
      ..add(
        VideoEvent(
          eventType: VideoEventType.initialized,
          duration: const Duration(seconds: 10),
          size: const Size(1920, 1080),
        ),
      );
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) =>
      _ereignisse[playerId]!.stream;

  @override
  Future<void> dispose(int playerId) async {
    aufrufe.add('dispose');
    await _ereignisse.remove(playerId)?.close();
  }

  @override
  Future<void> play(int playerId) async => aufrufe.add('play');

  @override
  Future<void> pause(int playerId) async => aufrufe.add('pause');

  @override
  Future<void> seekTo(int playerId, Duration position) async =>
      aufrufe.add('seekTo');

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool preventsDisplaySleepDuringVideoPlayback,
  ) async {}

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const ColoredBox(color: Colors.black);
}
