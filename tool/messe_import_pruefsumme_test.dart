// **Was die Prüfsummen beim Import kosten (#536).**
//
// Liest PV_ANZAHL erfundene Dateien zu je PV_MB Megabyte ein (Vorgabe 20 zu
// je 20 MB) und danach dieselben noch einmal, dann als Dubletten. Gemessen
// wird die Dauer und wie viel davon das aufrufende Isolat selbst rechnete –
// am Rechner ist das die Oberfläche. Die Dateien tragen keine Bilddaten;
// Miniaturen und Angaben fallen deshalb kurz aus, und was bleibt, ist im
// Wesentlichen Lesen, Hashen und Kopieren. Keine echte Bibliothek: Alles
// entsteht in einem Ordner unter /tmp und wird danach gelöscht.
//
// Der Zähler, der die Belegung misst, nimmt dem Aufrufer selbst Zeit;
// hashte der dort, wird der Import mit ihm langsamer. Die blanke Dauer
// misst PV_BELEGUNG=0.
//
//   flutter test tool/messe_import_pruefsumme_test.dart
//   PV_ANZAHL=50 PV_MB=30 flutter test tool/messe_import_pruefsumme_test.dart
//   PV_BELEGUNG=0 flutter test tool/messe_import_pruefsumme_test.dart
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

Uint8List _bytes(int laenge, int saat) {
  final woerter = Uint32List((laenge + 3) ~/ 4);
  var x = saat * 2654435761 + 1;
  for (var i = 0; i < woerter.length; i++) {
    x = (x * 1664525 + 1013904223) & 0xffffffff;
    woerter[i] = x;
  }
  return Uint8List.sublistView(woerter.buffer.asUint8List(), 0, laenge);
}

/// Dauer von [arbeit] und wie viel davon dieses Isolat rechnete: Ein
/// Zähler füllt daneben jede freie Lücke in Scheiben von einer
/// Millisekunde, was an der Wanduhr fehlt, war Arbeit hier. Ohne
/// [zaehlen] nur die Dauer.
Future<(Duration, Duration?)> _belegung(
  Future<void> Function() arbeit, {
  required bool zaehlen,
}) async {
  if (!zaehlen) {
    final wand = Stopwatch()..start();
    await arbeit();
    return (wand.elapsed, null);
  }
  var fertig = false;
  var frei = Duration.zero;
  final wand = Stopwatch()..start();
  final lauf = arbeit().whenComplete(() => fertig = true);
  while (!fertig) {
    final scheibe = Stopwatch()..start();
    while (scheibe.elapsedMicroseconds < 1000) {}
    frei += scheibe.elapsed;
    await Future<void>.delayed(Duration.zero);
  }
  await lauf;
  wand.stop();
  return (wand.elapsed, wand.elapsed - frei);
}

void main() {
  final anzahl = int.parse(Platform.environment['PV_ANZAHL'] ?? '20');
  final mb = int.parse(Platform.environment['PV_MB'] ?? '20');
  final zaehlen = Platform.environment['PV_BELEGUNG'] != '0';

  test('Import: Dauer und Belegung des Aufrufers', () async {
    final ordner = Directory.systemTemp.createTempSync('pv_messe_import_');
    final db = AppDatabase(NativeDatabase.memory());
    try {
      final quelle = Directory(p.join(ordner.path, 'karte'))..createSync();
      final dateien = [
        for (var i = 0; i < anzahl; i++)
          File(p.join(quelle.path, 'IMG_$i.jpg'))
            // Jede ein paar Bytes anders gross, wie echte Fotos: Mit
            // gleicher Grösse hashte der Import vor dem Kopieren.
            ..writeAsBytesSync(_bytes((mb << 20) + i * 4099, i)),
      ];
      // ignore: invalid_use_of_visible_for_testing_member
      final pfade = await StoragePaths.forTesting(
        Directory(p.join(ordner.path, 'bibliothek')),
      );
      final importe = ImportService(db, pfade);
      for (final (name, erwartet) in [
        ('neu', ImportOutcome.imported),
        ('Dubletten', ImportOutcome.duplicateSkipped),
      ]) {
        final (dauer, belegt) = await _belegung(() async {
          for (final d in dateien) {
            final r = await importe.importFile(d.path);
            expect(r.outcome, erwartet, reason: '${d.path}: ${r.error}');
          }
        }, zaehlen: zaehlen);
        print(
          '$anzahl × $mb MB $name: ${dauer.inMilliseconds} ms'
          '${belegt == null ? '' : ', davon ${belegt.inMilliseconds} ms auf '
                    'dem Aufrufer'} '
          '(${(anzahl * mb / dauer.inMilliseconds * 1000).toStringAsFixed(0)}'
          ' MB/s)',
        );
      }
    } finally {
      await db.close();
      ordner.deleteSync(recursive: true);
    }
  }, timeout: const Timeout(Duration(minutes: 20)));
}
