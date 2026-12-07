// #539: Ohne Netz blieb die Zeitleiste grau – der Vorrat an Miniaturen lief
// am Telefon nie. Jetzt füllt er sich im WLAN, lässt sich ausschalten,
// zeigt, was er belegt, und räumt auf.
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/dateibeschaffung.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/groessentext.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/offline_alben.dart';
import 'package:photo_vault_mobil/seiten/konto.dart';
import 'package:photo_vault_mobil/sitzung.dart';

/// Eine Sitzung mit [anzahl] Aufnahmen samt Miniatur auf dem Server.
/// [geholt] sammelt, was der Server ausliefern musste.
Future<Sitzung> _sitzung(
  Directory ordner,
  int anzahl,
  List<String> geholt,
) async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  for (var i = 0; i < anzahl; i++) {
    await db.insertAsset(
      AssetsCompanion.insert(
        id: 'a$i',
        originalFileName: 'a$i.jpg',
        relativePath: 'originals/a$i.jpg',
        checksum: 'pruef-a$i',
        type: 'IMAGE',
        fileCreatedAt: DateTime(2025, 1, 1 + i % 28),
        importedAt: DateTime(2026),
        thumbnailRelativePath: Value('thumbnails/a$i.jpg'),
      ),
    );
  }
  final pfade = await StoragePaths.forTesting(
    Directory(p.join(ordner.path, 'library')),
  );
  final verbindung = Serververbindung(
    Uri.parse('https://fotos.example/'),
    't',
    client: MockClient((r) async {
      if (r.url.path.startsWith('/api/v1/dateien/')) {
        geholt.add(r.url.path.substring('/api/v1/dateien/'.length));
        return http.Response.bytes(List.filled(100, 7), 200);
      }
      return http.Response('{}', 404);
    }),
  );
  final sitzung = Sitzung()
    ..db = db
    ..paths = pfade
    ..offlineAlben = await OfflineAlben.oeffne(
      File(p.join(ordner.path, 'offline_alben.json')),
    )
    ..abgleich = Abgleich(db, verbindung)
    ..imWlan = () async => true;
  sitzung.richteMiniaturenvorratEin(Dateibeschaffung(pfade, verbindung));
  return sitzung;
}

void main() {
  late Directory ordner;
  setUp(() => ordner = Directory.systemTemp.createTempSync('pv_vorrat539_'));
  tearDown(() => ordner.deleteSync(recursive: true));

  test('im WLAN holt das Telefon alle Miniaturen', () async {
    final geholt = <String>[];
    final sitzung = await _sitzung(ordner, 5, geholt);
    expect(sitzung.miniaturenOffline, isTrue, reason: 'von Haus aus an');

    await sitzung.fuelleMiniaturen();
    expect(geholt.toSet(), {for (var i = 0; i < 5; i++) 'thumbnails/a$i.jpg'});
    expect(sitzung.miniaturenvorrat!.gesamt, 5);
    expect(sitzung.miniaturenvorrat!.vorhanden, 5);
    expect(await sitzung.miniaturengroesse(), 500);
  });

  test('ohne WLAN und ausgeschaltet holt es nichts', () async {
    final geholt = <String>[];
    final sitzung = await _sitzung(ordner, 5, geholt);
    sitzung.imWlan = () async => false;
    await sitzung.fuelleMiniaturen();
    expect(geholt, isEmpty);

    sitzung.imWlan = () async => true;
    await sitzung.setzeMiniaturenOffline(false);
    await sitzung.fuelleMiniaturen();
    expect(geholt, isEmpty);
    // Die Wahl gilt für dieses Gerät und bleibt.
    final datei = File(p.join(ordner.path, 'offline_alben.json'));
    expect(jsonDecode(datei.readAsStringSync())['miniaturen'], isFalse);
    expect((await OfflineAlben.oeffne(datei)).miniaturen, isFalse);
  });

  test('verlässt das Telefon das WLAN, hört der Lauf auf', () async {
    final geholt = <String>[];
    final sitzung = await _sitzung(ordner, 200, geholt);
    var gefragt = 0;
    // Vor dem Lauf zweimal (Sitzung und Vorrat), danach je Bündel.
    sitzung.imWlan = () async => ++gefragt <= 3;
    await sitzung.fuelleMiniaturen();
    expect(geholt.length, greaterThan(0));
    expect(geholt.length, lessThan(60), reason: 'nicht alle 200');
  });

  test('aufräumen: was nichts mehr braucht und älter ist, fliegt', () async {
    final geholt = <String>[];
    final sitzung = await _sitzung(ordner, 2, geholt);
    await sitzung.fuelleMiniaturen();
    final alt = sitzung.paths.absolute('thumbnails/geloescht.jpg')
      ..writeAsBytesSync(List.filled(50, 1))
      ..setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
    final frisch = sitzung.paths.absolute('thumbnails/gerade.jpg')
      ..writeAsBytesSync(List.filled(50, 1));
    final gesicht = sitzung.paths.absolute('faces/weg.jpg')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(List.filled(50, 1))
      ..setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
    for (var i = 0; i < 2; i++) {
      sitzung.paths
          .absolute('thumbnails/a$i.jpg')
          .setLastModifiedSync(DateTime(2020));
    }

    expect(await sitzung.raeumeMiniaturenAuf(), 100);
    expect(alt.existsSync(), isFalse);
    expect(gesicht.existsSync(), isFalse);
    expect(frisch.existsSync(), isTrue, reason: 'vielleicht gerade geholt');
    expect(sitzung.paths.absolute('thumbnails/a0.jpg').existsSync(), isTrue);

    // „Entfernen“ nimmt alles.
    await sitzung.entferneMiniaturen();
    expect(await sitzung.miniaturengroesse(), 0);
  });

  testWidgets('die Zeile in den Einstellungen', (tester) async {
    final geholt = <String>[];
    final sitzung = (await tester.runAsync(() async {
      final s = await _sitzung(ordner, 3, geholt);
      await s.fuelleMiniaturen();
      return s;
    }))!;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: ListenableBuilder(
            listenable: sitzung,
            builder: (_, _) => ListView(children: [Miniaturenzeile(sitzung)]),
          ),
        ),
      ),
    );
    // Das Messen geht Datei für Datei: Jeder Schritt wartet auf die
    // Platte und dann auf ein Bild.
    Future<void> ruhe() async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump();
      }
    }

    await ruhe();
    final t = AppTexte.of(tester.element(find.byType(Miniaturenzeile)));
    expect(
      find.text(t.kontoMiniaturenStand(groessentext(300), 3, 3)),
      findsOneWidget,
    );
    expect(find.text(t.kontoMiniaturenEntfernen), findsNothing);

    await tester.tap(find.byType(Switch));
    await ruhe();
    expect(sitzung.miniaturenOffline, isFalse);
    expect(find.text(t.kontoMiniaturenAus(groessentext(300))), findsOneWidget);

    await tester.tap(find.text(t.kontoMiniaturenEntfernen));
    await ruhe();
    await ruhe();
    expect(find.text(t.kontoMiniaturenAus(groessentext(0))), findsOneWidget);
    expect(find.text(t.kontoMiniaturenEntfernen), findsNothing);
  });
}
