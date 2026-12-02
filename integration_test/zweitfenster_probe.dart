// Probe für das zweite Fenster der Sichtung unter Linux und Windows (#512):
// ein eigenes kleines Programm statt eines Integrationstests.
//
// **Warum kein Integrationstest.** Unter `flutter test` ist die
// Wurzelbibliothek eine erzeugte Hülle um die Testdatei. Unter Windows
// fände die zweite Engine dort ihren Einstieg nicht, unter Linux riefe sie
// `main` der Hülle auf und ließe die Tests ein zweites Mal laufen. Diese
// Datei ist dagegen selbst die Wurzel, wie lib/main.dart in der App, und
// kennt beide Wege in die zweite Engine.
//
// Sie öffnet keine Bibliothek: eine Datenbank im Speicher, ein Testbild im
// Temp-Ordner. Was geschieht, steht mit „PROBE“ im Protokoll
// (`PV_PROBE_LOG`, sonst zweitfenster_probe.log im Temp-Ordner):
//
// 1. Öffnen, warten, bis die zweite Engine „bereit“ meldet, dann eine
//    Bewertung ändern („BILD“: Zeit für ein Bildschirmfoto).
// 2. „SCHLIESSEN-VON-AUSSEN“: Jetzt das Fenster „Zweitfenster-Probe“ wie über
//    die Titelleiste schliessen. Das Programm muss weiterlaufen.
// 3. Wieder öffnen und aus dem Programm heraus schliessen.
// 4. „HAUPTFENSTER-SCHLIESSEN“: Wieder geöffnet; jetzt das Hauptfenster
//    schliessen. Das Programm muss ohne Absturz enden.
//
//     flutter build linux --profile -t integration_test/zweitfenster_probe.dart
//     flutter build windows --profile -t integration_test/zweitfenster_probe.dart
import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/zweitfenster.dart';

@pragma('vm:entry-point')
void zweitfensterEinstieg() => zweitfensterStarten();

final _protokoll = File(
  Platform.environment['PV_PROBE_LOG'] ??
      p.join(Directory.systemTemp.path, 'zweitfenster_probe.log'),
);

void _melde(String zeile) {
  final text = 'PROBE $zeile';
  // ignore: avoid_print
  print(text);
  _protokoll.writeAsStringSync('$text\n', mode: FileMode.append, flush: true);
}

class _Quelle implements Zweitquelle {
  @override
  KeyEventResult zweitTaste(KeyEvent event) {
    _melde('TASTE ${event.logicalKey.keyLabel}');
    return KeyEventResult.handled;
  }
}

Future<bool> _warte(bool Function() bedingung, Duration hoechstens) async {
  final ende = DateTime.now().add(hoechstens);
  while (!bedingung()) {
    if (DateTime.now().isAfter(ende)) return false;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  return true;
}

Future<void> main([List<String> argumente = const []]) async {
  if (argumente.contains(zweitfensterArgument)) {
    zweitfensterStarten();
    return;
  }
  WidgetsFlutterBinding.ensureInitialized();
  if (_protokoll.existsSync()) _protokoll.deleteSync();
  runApp(
    const MaterialApp(
      home: Scaffold(body: Center(child: Text('Zweitfenster-Probe: Haupt'))),
    ),
  );

  final wurzel = Directory.systemTemp.createTempSync('pv_zweit_probe');
  final db = AppDatabase(NativeDatabase.memory());
  final pfade = await StoragePaths.forTesting(
    Directory(p.join(wurzel.path, 'lib')),
  );
  final bild = img.Image(width: 800, height: 600);
  for (var y = 0; y < 600; y++) {
    for (var x = 0; x < 800; x++) {
      bild.setPixelRgb(x, y, x * 255 ~/ 800, y * 255 ~/ 600, 160);
    }
  }
  final datei = pfade.absolute('originals/a.jpg');
  await datei.parent.create(recursive: true);
  await datei.writeAsBytes(img.encodeJpg(bild));
  await db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: 'a',
          originalFileName: 'Zweitfenster-Probe.jpg',
          relativePath: 'originals/a.jpg',
          checksum: 'c',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2024),
          importedAt: DateTime(2026),
          rating: const Value(2),
        ),
      );

  final z = Zweitfenster.instanz;
  _melde('VERFUEGBAR ${Zweitfenster.verfuegbar}');
  z.zeige('a', db: db, pfade: pfade, quelle: _Quelle());

  Future<bool> oeffne(String schritt) async {
    final offen = await z.oeffnen(titel: 'Zweitfenster-Probe');
    _melde('$schritt OEFFNEN $offen');
    final bereit = await _warte(() => z.bereit, const Duration(seconds: 20));
    _melde('$schritt BEREIT $bereit');
    return offen && bereit;
  }

  // 1.
  if (!await oeffne('1')) exit(2);
  await Future<void>.delayed(const Duration(seconds: 2));
  await db.fuehreAus(const BewertungSetzen(['a'], 4));
  _melde('BILD');
  await Future<void>.delayed(const Duration(seconds: 8));

  // 2.
  _melde('SCHLIESSEN-VON-AUSSEN');
  final vonAussen = await _warte(
    () => !z.offen,
    const Duration(seconds: 40),
  );
  _melde('2 ZU $vonAussen');

  // 3.
  if (!await oeffne('3')) exit(3);
  await z.schliessen();
  final zu = await _warte(() => !z.offen, const Duration(seconds: 5));
  await Future<void>.delayed(const Duration(seconds: 1));
  _melde('3 ZU $zu');

  // 4.
  if (!await oeffne('4')) exit(4);
  _melde('HAUPTFENSTER-SCHLIESSEN');
  await Future<void>.delayed(const Duration(seconds: 40));
  _melde('HAUPTFENSTER-BLIEB');
  exit(5);
}
