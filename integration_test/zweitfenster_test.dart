@TestOn('mac-os')
library;

// Das zweite Fenster der Sichtung (#511) in der echten App: Der native
// Kanal startet eine zweite Engine mit dem Einstieg zweitfensterEinstieg,
// öffnet ihr Fenster, reicht Inhalte weiter und schliesst wieder.
//
// Das lässt sich nur hier prüfen; im Unittest gibt es weder den Kanal noch
// eine zweite Engine (dort: test/zweitfenster_test.dart).
//
// **Was hier nicht geht:** den Inhalt der zweiten Engine prüfen. Sie sucht
// ihren Einstieg in der Wurzelbibliothek, und die ist unter `flutter test`
// eine erzeugte Hülle um diese Datei – der Einstieg unten wird dort nicht
// gefunden, das Fenster bleibt schwarz. In der App (Wurzel lib/main.dart)
// meldet sich die Engine und zeichnet; geprüft am 30.11.2026 mit einem
// Probebau, der das Fenster nach dem Start öffnete.
//
//     flutter test integration_test/zweitfenster_test.dart -d macos
//
// Nur unter macOS: Unter Windows fände die zweite Engine ihren Einstieg in
// der Hülle ebenso wenig, und unter Linux riefe sie `main` der Hülle auf
// und ließe die Tests ein zweites Mal laufen (#512). Für Linux und Windows
// gibt es deshalb das eigene Probeprogramm zweitfenster_probe.dart.
//
// Läuft als Testfassung (de.dasevo.photovault.mac.test) mit einer
// Datenbank im Speicher; die Bibliothek wird nicht angefasst.
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/zweitfenster.dart';

class _Quelle implements Zweitquelle {
  final tasten = <KeyEvent>[];
  @override
  KeyEventResult zweitTaste(KeyEvent event) {
    tasten.add(event);
    return KeyEventResult.handled;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('der Kanal öffnet ein Fenster mit eigener Engine, nimmt '
      'Inhalte an und schliesst es wieder, auch zweimal', (tester) async {
    final wurzel = Directory.systemTemp.createTempSync('pv_zweit_it');
    final db = AppDatabase(NativeDatabase.memory());
    final pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    // Ein Testbild im Container der Testfassung: ein Verlauf.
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

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('Haupt'))),
      ),
    );
    final z = Zweitfenster.instanz;
    z.zeige('a', db: db, pfade: pfade, quelle: _Quelle());

    expect(await z.oeffnen(titel: 'Photo Vault – Probe'), isTrue);
    expect(z.offen, isTrue);
    // Zum Anschauen offen lassen; nach drei Sekunden vier Sterne.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await db.fuehreAus(const BewertungSetzen(['a'], 4));
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    await z.schliessen();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(z.offen, isFalse);

    // Ein zweites Öffnen geht wieder, mit einer frischen Engine.
    expect(await z.oeffnen(titel: 'Photo Vault – Probe'), isTrue);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await z.schliessen();
    await tester.pump(const Duration(milliseconds: 300));
    expect(z.offen, isFalse);

    await tester.pumpWidget(const SizedBox());
    await db.close();
    wurzel.deleteSync(recursive: true);
  });
}
