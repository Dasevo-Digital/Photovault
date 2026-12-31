import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/videofassung.dart';
import 'package:test/test.dart';

/// Die leichte Fassung schwerer Videos entsteht schon nach dem Import
/// (#394) – nach den angefragten, nie vor ihnen.
void main() {
  late Directory ordner;
  late File protokoll;
  late File ffmpeg;
  late File original;
  late Directory speicher;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_vorrat_');
    protokoll = File('${ordner.path}/aufrufe.txt');
    // Ein ffmpeg, das nur festhält, was es schreibt, und es anlegt.
    ffmpeg = File('${ordner.path}/ffmpeg')
      ..writeAsStringSync(
        '#!/bin/sh\n'
        'for a; do letztes="\$a"; done\n'
        'sleep 0.2\n'
        'echo "\$(basename "\$letztes" .mp4.teil)" >> "${protokoll.path}"\n'
        'printf x > "\$letztes"\n',
      );
    await Process.run('chmod', ['+x', ffmpeg.path]);
    original = File('${ordner.path}/clip.mov')..writeAsBytesSync([1, 2, 3]);
    await original.setLastModified(DateTime(2026));
    speicher = Directory('${ordner.path}/abspielbar');
  });
  tearDown(() => ordner.delete(recursive: true));

  Videofassungen fassungen({int grenze = 1 << 30}) => Videofassungen(
    ffmpeg: ffmpeg.path,
    ffprobe: '${ordner.path}/kein-ffprobe',
    grenze: grenze,
  );

  test('vorgemerkt entsteht die Fassung ohne Abruf', () async {
    final f = fassungen();
    f.vormerken(speicher, 'v1', original);
    await f.vorratAbgearbeitet;
    expect(Videofassungen.ziel(speicher, 'v1').existsSync(), isTrue);
    expect(await f.bereit(speicher, 'v1', original), isNotNull);
  }, skip: Platform.isWindows ? 'ohne sh' : false);

  test('eine angefragte Fassung geht vor', () async {
    final f = fassungen();
    final angefragt = f.erzeuge(speicher, 'angefragt', original);
    f.vormerken(speicher, 'vorrat', original);
    await angefragt;
    await f.vorratAbgearbeitet;
    expect(protokoll.readAsLinesSync(), [
      'angefragt.s${Videofassungen.stand}',
      'vorrat.s${Videofassungen.stand}',
    ]);
  }, skip: Platform.isWindows ? 'ohne sh' : false);

  test(
    'der Vorrat belegt höchstens die Hälfte des Zwischenspeichers',
    () async {
      final f = fassungen(grenze: 100);
      speicher.createSync(recursive: true);
      File('${speicher.path}/alt.s2.mp4').writeAsBytesSync(List.filled(60, 0));
      f.vormerken(speicher, 'v2', original);
      await f.vorratAbgearbeitet;
      expect(Videofassungen.ziel(speicher, 'v2').existsSync(), isFalse);
      expect(protokoll.existsSync(), isFalse);
    },
    skip: Platform.isWindows ? 'ohne sh' : false,
  );

  test(
    'Abrufe über Links stellen höchstens zwei Umwandlungen vor die Besitzer',
    () async {
      // Die Reihe gehört allen Konten. Ein Besucher, der jedes Video eines
      // grossen geteilten Albums abrief, stellte jedes davon vor die
      // Videos, die ein Besitzer gerade ansehen wollte.
      final f = fassungen();
      for (var i = 0; i < 5; i++) {
        expect(
          await f.bereit(speicher, 'gast$i', original, gast: true),
          isNull,
        );
      }
      await f.erzeuge(speicher, 'eigen', original);
      final s = Videofassungen.stand;
      expect(protokoll.readAsLinesSync(), [
        'gast0.s$s',
        'gast1.s$s',
        'eigen.s$s',
      ]);
      // Ist wieder ein Platz frei, kommt der nächste Abruf dran.
      expect(await f.bereit(speicher, 'gast2', original, gast: true), isNull);
      await f.erzeuge(speicher, 'gast2', original);
      expect(
        await f.bereit(speicher, 'gast2', original, gast: true),
        isNotNull,
      );
    },
    skip: Platform.isWindows ? 'ohne sh' : false,
  );

  group('getauscht, während die Fassung entsteht (#767)', () {
    /// Wie speichereBearbeitung: eine neue Datei unter demselben Pfad, mit
    /// der Zeit des Tauschs.
    Future<void> tausche() async {
      final neu = File('${ordner.path}/neu.mov')
        ..writeAsBytesSync([4, 5, 6, 7]);
      await neu.setLastModified(DateTime.now());
      await neu.rename(original.path);
    }

    test('das Ergebnis aus der alten Datei gilt nicht', () async {
      final f = fassungen();
      final fertig = f.erzeuge(speicher, 'z', original);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tausche();
      expect(await fertig, isNull);
      expect(Videofassungen.ziel(speicher, 'z').existsSync(), isFalse);
      expect(f.gescheitert, isEmpty, reason: 'kein Fehlschlag');
      // Die nächste Frage wandelt die neue Datei.
      expect(await f.bereit(speicher, 'z', original), isNull);
      await f.erzeuge(speicher, 'z', original);
      expect(await f.bereit(speicher, 'z', original), isNotNull);
    }, skip: Platform.isWindows ? 'ohne sh' : false);

    test('vorgemerkt, während die alte entsteht: danach die neue', () async {
      final f = fassungen();
      f.vormerken(speicher, 'z', original);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tausche();
      // Wie der Server nach dem Tausch (neueAufnahme).
      f.vormerken(speicher, 'z', original);
      await f.vorratAbgearbeitet;
      final s = Videofassungen.stand;
      expect(protokoll.readAsLinesSync(), ['z.s$s', 'z.s$s']);
      expect(await f.vorhanden(speicher, 'z', original), isNotNull);
    }, skip: Platform.isWindows ? 'ohne sh' : false);
  });

  test('nach einer Zeitlupe über ihrem Clip meldet der Upload die '
      'Aufnahme neu (#767)', () async {
    final b = await Bibliothek.oeffne(Directory('${ordner.path}/bibliothek'));
    addTearDown(b.schliesse);
    final neu = <String>[];
    final h = Hochladen(
      Directory('${ordner.path}/eingang'),
      b,
      neueAufnahme: neu.add,
    );
    Future<Map<String, Object?>> lade(
      String name,
      List<int> rest, [
      Map<String, Object?> angaben = const {},
    ]) async {
      final datei = File('${ordner.path}/upload/${neu.length}/$name')
        ..createSync(recursive: true)
        ..writeAsBytesSync([0, 0, 0, 20, ...'ftypqt  '.codeUnits, ...rest]);
      return h.importiereDatei(datei, {'name': name, ...angaben});
    }

    final clip = await lade('IMG_0767.MOV', [1]);
    expect(neu, [clip['aufnahme']]);
    final summe = (await b.db.assetById(clip['aufnahme']! as String))!.checksum;
    final zeitlupe = await lade(
      'IMG_0767_bearbeitet.mov',
      [2, 3],
      {'bearbeitungVon': summe},
    );
    expect(zeitlupe['ausgang'], 'imported');
    expect(zeitlupe['aufnahme'], clip['aufnahme']);
    expect(neu, [clip['aufnahme'], clip['aufnahme']]);
  });

  group('was einen Vorrat lohnt', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());
    final jetzt = DateTime(2026, 11, 15);

    Future<AssetData> aufnahme(
      String id, {
      String typ = 'VIDEO',
      int bytes = 154338552,
      double? sekunden = 22.7,
      DateTime? am,
      bool gesperrt = false,
    }) async {
      await db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.mov',
          relativePath: 'originals/$id.mov',
          checksum: 'pruef-$id',
          type: typ,
          fileCreatedAt: am ?? DateTime(2026, 11, 14),
          importedAt: DateTime(2026, 11, 14),
          fileSizeBytes: Value(bytes),
          durationSeconds: Value(sekunden),
          isLocked: Value(gesperrt),
        ),
      );
      return (await db.assetById(id))!;
    }

    test('frisch und schwer: ja', () async {
      expect(
        Videofassungen.lohntVorrat(await aufnahme('iphone'), jetzt: jetzt),
        isTrue,
      );
    });

    test('leicht, alt, gesperrt, ohne Dauer oder ein Bild: nein', () async {
      for (final a in [
        await aufnahme('leicht', bytes: 6000000, sekunden: 8),
        await aufnahme('alt', am: DateTime(2020)),
        await aufnahme('gesperrt', gesperrt: true),
        await aufnahme('ohne_dauer', sekunden: null),
        await aufnahme('bild', typ: 'IMAGE'),
      ]) {
        expect(
          Videofassungen.lohntVorrat(a, jetzt: jetzt),
          isFalse,
          reason: a.id,
        );
      }
    });
  });
}
