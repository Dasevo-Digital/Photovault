// #726: Datensparmodus für Videos über Mobilfunk. „Sparsam“ holt unterwegs
// die kleine Fassung des Servers (`abspielbar?stufe=klein`), „Original“
// immer das Original; im WLAN gilt „normal“.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:abgleich_ui/l10n/sync_texte.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/einstellungen.dart';
import 'package:photo_vault_mobil/seiten/videospieler.dart';
import 'package:photo_vault_mobil/sitzung.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final server = Uri.parse('https://fotos.example/');

  late Directory ordner;
  late AppDatabase db;
  late _Spielerattrappe spieler;
  late Sitzung sitzung;
  // Was der Server gefragt wurde, und wie er die kleine Stufe beantwortet.
  late List<String> anfragen;
  late int kleinStatus;
  // Ob der Server die kleine Stufe kennt und bestätigt; ein älterer
  // übergeht sie.
  late bool kenntKlein;
  late int wlanFragen;
  late bool imWlan;

  setUp(() async {
    ordner = Directory.systemTemp.createTempSync('pv_726_');
    db = AppDatabase(NativeDatabase.memory());
    spieler = _Spielerattrappe();
    VideoPlayerPlatform.instance = spieler;
    anfragen = [];
    kleinStatus = 200;
    kenntKlein = true;
    wlanFragen = 0;
    imWlan = false;
    final client = MockClient((r) async {
      anfragen.add(
        '${r.url.path.split('/').last}'
        '${r.url.hasQuery ? '?${r.url.query}' : ''}',
      );
      final klein = r.url.queryParameters['stufe'] == 'klein';
      final status = klein ? kleinStatus : 200;
      return http.Response(
        jsonEncode({
          'bereit': status == 200,
          if (klein && kenntKlein) 'stufe': 'klein',
        }),
        status,
      );
    });
    sitzung = Sitzung(ordner: () async => ordner)
      ..db = db
      ..paths = await StoragePaths.forTesting(ordner)
      ..verbindung = Verbindungsdatei(
        server: server,
        konto: 'konto',
        geraet: 'Telefon',
        token: 't',
      )
      ..abgleich = Abgleich(db, Serververbindung(server, 't', client: client))
      ..imWlan = () async {
        wlanFragen++;
        return imWlan;
      };
  });
  tearDown(() async {
    await db.close();
    ordner.deleteSync(recursive: true);
  });

  Future<AssetData> video(String id, {required int bytes, double? sek}) async {
    await db.insertAsset(
      AssetsCompanion.insert(
        id: id,
        originalFileName: '$id.mov',
        relativePath: 'originals/$id.mov',
        checksum: 'pruef-$id',
        type: 'VIDEO',
        fileCreatedAt: DateTime(2026, 12, 1),
        importedAt: DateTime(2026, 12, 1),
        fileSizeBytes: Value(bytes),
        durationSeconds: Value(sek),
      ),
    );
    return (await db.assetById(id))!;
  }

  // Ein gewöhnliches 1080p-Video: eine Minute mit 12 Mbit/s.
  Future<AssetData> minute() => video('v', bytes: 90000000, sek: 60);

  /// Was der Spieler spielt: der letzte Teil des Pfads samt Anfrage.
  String spielt(VideoPlayerController c) {
    final u = Uri.parse(c.dataSource);
    return '${u.path.split('/').last}${u.hasQuery ? '?${u.query}' : ''}';
  }

  test('sparsam über Mobilfunk: die kleine Fassung, ohne Hinweis aufs '
      'Umwandeln, wenn sie schon bereitliegt', () async {
    await sitzung.setzeVideosMobil(VideosMobil.sparsam);
    var wandelt = 0;
    final c = await videospieler(
      sitzung,
      await minute(),
      wandelt: () {
        wandelt++;
      },
    );
    addTearDown(c.dispose);
    expect(spielt(c), 'abspielbar?stufe=klein');
    expect(anfragen, ['abspielbar?stufe=klein&pruefen=1']);
    expect(wandelt, 0);
    expect(spieltLeichteFassung(c), isTrue);
  });

  test('sparsam im WLAN: das Original wie gewohnt', () async {
    await sitzung.setzeVideosMobil(VideosMobil.sparsam);
    imWlan = true;
    final c = await videospieler(sitzung, await minute());
    addTearDown(c.dispose);
    expect(spielt(c), 'v.mov');
    expect(anfragen, isEmpty);
  });

  test('sparsam, aber die kleine Stufe entsteht nicht: weiter wie ohne '
      'Sparen', () async {
    await sitzung.setzeVideosMobil(VideosMobil.sparsam);
    kleinStatus = 422;
    final c = await videospieler(sitzung, await minute());
    addTearDown(c.dispose);
    expect(spielt(c), 'v.mov');
    expect(anfragen, ['abspielbar?stufe=klein&pruefen=1']);
  });

  test('sparsam bei einem älteren Server: ohne Warten wie „Normal“', () async {
    // Er übergeht die Stufe und wandelt die gewohnte Fassung um. Bisher
    // wartete die App darauf bis zu 15 Minuten, für eine grosse Datei.
    await sitzung.setzeVideosMobil(VideosMobil.sparsam);
    kenntKlein = false;
    for (final status in [202, 200]) {
      anfragen.clear();
      kleinStatus = status;
      var wandelt = 0;
      final c = await videospieler(
        sitzung,
        await video('v$status', bytes: 90000000, sek: 60),
        wandelt: () {
          wandelt++;
        },
      ).timeout(const Duration(seconds: 5));
      addTearDown(c.dispose);
      expect(spielt(c), 'v$status.mov', reason: 'Status $status');
      expect(anfragen, ['abspielbar?stufe=klein&pruefen=1']);
      expect(wandelt, 0);
    }
  });

  test('sparsam: entsteht die kleine Fassung noch, wird gewartet', () async {
    await sitzung.setzeVideosMobil(VideosMobil.sparsam);
    kleinStatus = 202;
    var wandelt = 0;
    final weiter = Future<void>.delayed(
      const Duration(milliseconds: 1500),
      () => kleinStatus = 200,
    );
    final c = await videospieler(
      sitzung,
      await minute(),
      wandelt: () {
        wandelt++;
      },
    );
    addTearDown(c.dispose);
    await weiter;
    expect(spielt(c), 'abspielbar?stufe=klein');
    expect(wandelt, 1);
  });

  test('bestaetigtKlein', () {
    expect(bestaetigtKlein('{"bereit":false,"stufe":"klein"}'), isTrue);
    expect(bestaetigtKlein('{"bereit":true}'), isFalse);
    expect(bestaetigtKlein('<html>'), isFalse);
    expect(bestaetigtKlein('[]'), isFalse);
  });

  test('sparsam: ein kleines Original (Live Photo) kommt direkt', () async {
    await sitzung.setzeVideosMobil(VideosMobil.sparsam);
    final c = await videospieler(
      sitzung,
      await video('live', bytes: 3000000, sek: 3),
    );
    addTearDown(c.dispose);
    expect(spielt(c), 'live.mov');
    expect(anfragen, isEmpty);
  });

  test('normal fragt nicht nach dem Netz; ein schweres Original kommt in '
      'der leichten Fassung', () async {
    final schwer = await video('schwer', bytes: 400000000, sek: 60);
    final c = await videospieler(sitzung, schwer);
    addTearDown(c.dispose);
    expect(spielt(c), 'abspielbar');
    expect(wlanFragen, 0);
  });

  test('Original über Mobilfunk: auch ein schweres Original direkt', () async {
    await sitzung.setzeVideosMobil(VideosMobil.original);
    final schwer = await video('schwer', bytes: 400000000, sek: 60);
    final c = await videospieler(sitzung, schwer);
    addTearDown(c.dispose);
    expect(spielt(c), 'schwer.mov');
    expect(anfragen, isEmpty);
  });

  test('die Wahl steht in der Verbindungsdatei, „normal“ als Lücke', () async {
    expect(sitzung.videosMobil, VideosMobil.normal);
    await sitzung.setzeVideosMobil(VideosMobil.sparsam);
    expect((await Verbindungsdatei.lies(ordner))!.videosMobil, 'sparsam');
    await sitzung.setzeVideosMobil(VideosMobil.original);
    expect((await Verbindungsdatei.lies(ordner))!.videosMobil, 'original');
    await sitzung.setzeVideosMobil(VideosMobil.normal);
    expect((await Verbindungsdatei.lies(ordner))!.videosMobil, isNull);
    final json = jsonDecode(
      File('${ordner.path}/verbindung.json').readAsStringSync(),
    );
    expect((json as Map).containsKey('videosMobil'), isFalse);
  });

  testWidgets('die Einstellung lässt sich wählen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: const [
          ...AppTexte.localizationsDelegates,
          SyncTexte.delegate,
        ],
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(body: Einstellungen(sitzung: sitzung)),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    final t = AppTexte.of(tester.element(find.byType(Einstellungen)));
    expect(find.text(t.einstVideosMobil), findsOneWidget);
    // Ausserhalb der Testuhr: Das Schreiben der Verbindungsdatei braucht
    // echte Zeit, gemeldet wird danach.
    final datei = File('${ordner.path}/verbindung.json');
    await tester.runAsync(() async {
      await tester.tap(find.text(t.einstVideosSparsam));
      for (var i = 0; i < 100; i++) {
        if (datei.existsSync() &&
            datei.readAsStringSync().contains('sparsam')) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pump();
    Set<VideosMobil> gewaehlt() => tester
        .widget<SegmentedButton<VideosMobil>>(
          find.byType(SegmentedButton<VideosMobil>),
        )
        .selected;
    expect(sitzung.videosMobil, VideosMobil.sparsam);
    expect(gewaehlt(), {VideosMobil.sparsam});
  });
}

/// Ein Spieler ohne Gerät: jedes Video läuft an, und er merkt sich, woher.
class _Spielerattrappe extends VideoPlayerPlatform {
  final _ereignisse = <int, StreamController<VideoEvent>>{};
  var _naechste = 0;

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    final id = _naechste++;
    _ereignisse[id] = StreamController<VideoEvent>()
      ..add(
        VideoEvent(
          eventType: VideoEventType.initialized,
          duration: const Duration(seconds: 60),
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
    await _ereignisse.remove(playerId)?.close();
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> pause(int playerId) async {}

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Widget buildView(int playerId) => const SizedBox();
}
