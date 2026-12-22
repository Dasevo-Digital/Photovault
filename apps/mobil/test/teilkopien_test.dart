// Kopien zum Teilen (#437) und erstellte Videos (#640) bleiben nicht
// liegen.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault_mobil/seiten/als_jpeg.dart';
import 'package:photo_vault_mobil/seiten/erstelltes_video.dart';
import 'package:photo_vault_mobil/sitzung.dart';
import 'package:photo_vault_mobil/sicherung/dienst.dart';
import 'package:photo_vault_mobil/sicherung/kamerarolle.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';

/// Zählt nur, wie oft aufgeräumt wird.
class _Rolle implements Kamerarolle {
  var aufgeraeumt = 0;

  @override
  Future<List<Rolleneintrag>> eintraege({required bool videos}) async => [];

  @override
  Future<void> aufraeumen() async => aufgeraeumt++;

  @override
  Future<int> loesche(List<String> ids) async => 0;

  @override
  Future<List<String>> vorhanden(List<String> ids) async => ids;
}

void main() {
  test('JPEG-Kopien früherer Teilvorgänge gehen, anderes bleibt', () async {
    final wurzel = Directory.systemTemp.createTempSync('pv_teilkopien_');
    addTearDown(() => wurzel.deleteSync(recursive: true));
    for (final name in ['pv_jpeg_abc', 'pv_jpeg_def']) {
      File(p.join(wurzel.path, name, 'a1.jpg'))
        ..createSync(recursive: true)
        ..writeAsBytesSync([1, 2, 3]);
    }
    final fremd = Directory(p.join(wurzel.path, 'etwas_anderes'))..createSync();
    final datei = File(p.join(wurzel.path, 'pv_jpeg_datei'))..createSync();

    await raeumeJpegKopienAuf(in_: wurzel);

    expect(
      [for (final e in wurzel.listSync()) p.basename(e.path)]..sort(),
      [p.basename(fremd.path), p.basename(datei.path)]..sort(),
    );
  });

  group('Erstellte Videos (#640)', () {
    late Directory wurzel;

    setUp(() {
      wurzel = Directory.systemTemp.createTempSync('pv_teilkopien_');
      teilordnerWurzel = wurzel;
    });

    tearDown(() {
      teilordnerWurzel = null;
      wurzel.deleteSync(recursive: true);
    });

    /// Ein Flug- oder Diashow-Video, wie die App es schreibt.
    Future<File> erstelle(String name, int bytes) async =>
        (await zielFuerErstelltesVideo(name))
          ..writeAsBytesSync(List.filled(bytes, 0));

    List<String> inhalt() =>
        [for (final e in wurzel.listSync()) p.basename(e.path)]..sort();

    test('liegen je in einem eigenen Ordner unter dem für Temporäres, nicht '
        'im Zwischenspeicher des Systems', () async {
      final a = await erstelle('Gardasee.mp4', 3);
      final b = await erstelle('Gardasee.mp4', 5);
      expect(p.basename(a.path), 'Gardasee.mp4');
      expect(a.path, isNot(b.path), reason: 'je Video ein Ordner');
      for (final d in [a, b]) {
        expect(p.dirname(p.dirname(d.path)), wurzel.path);
        expect(p.basename(d.parent.path), startsWith('pv_video_'));
      }
    });

    test('gehen beim Aufräumen, JPEG-Kopien und Fremdes bleiben', () async {
      await erstelle('Gardasee.mp4', 3);
      await erstelle('Diashow.mp4', 4);
      final jpeg = await neuerTeilordner();
      File(p.join(jpeg.path, 'a1.jpg')).writeAsBytesSync([1]);
      Directory(p.join(wurzel.path, 'etwas_anderes')).createSync();

      expect(await raeumeErstellteVideosAuf(), 7, reason: 'Bytes der Videos');
      expect(inhalt(), [p.basename(jpeg.path), 'etwas_anderes']..sort());
      expect(await raeumeErstellteVideosAuf(), 0);
    });

    test('„Zwischenspeicher leeren“ nimmt sie mit und zählt sie', () async {
      final bibliothek = Directory(p.join(wurzel.path, 'bibliothek'));
      final sitzung = Sitzung(ordner: () async => bibliothek)
        ..paths = await StoragePaths.forTesting(bibliothek);
      final video = await erstelle('Gardasee.mp4', 11);

      expect(await sitzung.leereZwischenspeicher(), 11);
      expect(video.existsSync(), isFalse);
      expect(video.parent.existsSync(), isFalse);
    });

    test(
      'Abmelden räumt sie weg – sie zeigen Fotos und Route des Kontos',
      () async {
        final bibliothek = Directory(p.join(wurzel.path, 'bibliothek'))
          ..createSync();
        final video = await erstelle('Gardasee.mp4', 3);

        await Sitzung(ordner: () async => bibliothek).abmelden();

        expect(video.parent.existsSync(), isFalse);
      },
    );
  });

  test('Kopien aus der Fotomediathek: weggeräumt, ausser ein Lauf hält die '
      'Sperre', () async {
    final ordner = Directory.systemTemp.createTempSync('pv_teilkopien_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final rolle = _Rolle();
    final d = Sicherungsdienst(
      ordner: ordner,
      server: Uri.parse('http://localhost:1/'),
      token: 'pv1_test',
      rolle: (_) => rolle,
    );
    addTearDown(d.dispose);

    await d.raeumeFotokopienAuf();
    expect(rolle.aufgeraeumt, 1);

    // Ein Lauf im Hintergrund lädt gerade aus dem Zwischenspeicher hoch.
    final stand = Sicherungsstand.oeffne(ordner);
    addTearDown(stand.schliesse);
    expect(stand.sperre('hintergrund-1'), isTrue);
    await d.raeumeFotokopienAuf();
    expect(rolle.aufgeraeumt, 1, reason: 'nicht unter dem Lauf weg');
    expect(stand.sperre('hintergrund-1'), isTrue, reason: 'Sperre unberührt');

    stand.gibFrei('hintergrund-1');
    await d.raeumeFotokopienAuf();
    expect(rolle.aufgeraeumt, 2);
    expect(stand.sperre('app'), isTrue, reason: 'danach wieder frei');
  });
}
