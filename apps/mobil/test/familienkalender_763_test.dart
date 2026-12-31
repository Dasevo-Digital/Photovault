// #763: Termine aus dem Familienkalender am Telefon – vom Server geholt,
// im Tageskopf der Zeitleiste und in der Suche der Kopie.
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/raster.dart';
import 'package:photo_vault_mobil/sitzung.dart';

Rasterzeile _zeile(String id, DateTime wann) => Rasterzeile(
  id: id,
  type: 'IMAGE',
  originalFileName: '$id.jpg',
  relativePath: 'originals/$id.jpg',
  thumbnailRelativePath: null,
  fileCreatedAt: wann,
  durationSeconds: null,
  isFavorite: false,
  isStackCover: false,
  stackId: null,
  stackSize: null,
  linkedAssetId: null,
  rating: 0,
  colorLabel: null,
  widthPx: 4032,
  heightPx: 3024,
  latitude: null,
  longitude: null,
  cameraMake: null,
  isLocked: false,
);

void main() {
  late AppDatabase db;
  late Sitzung sitzung;
  late List<Map<String, Object?>> termine;
  late int status;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    termine = [
      {'titel': 'Sommerfest', 'von': '2025-06-14', 'bis': '2025-06-15'},
    ];
    status = 200;
    final client = MockClient((r) async {
      if (r.url.path != '/api/v1/familienkalender/termine') {
        return http.Response('', 404);
      }
      return http.Response(
        jsonEncode({'termine': termine}),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    sitzung = Sitzung()
      ..db = db
      ..abgleich = Abgleich(
        db,
        Serververbindung(
          Uri.parse('https://fotos.example/'),
          't',
          client: client,
        ),
      );
  });

  tearDown(() => db.close());

  test('holt die Termine; die Suche der Kopie findet sie', () async {
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'fest',
            originalFileName: 'fest.jpg',
            relativePath: 'originals/fest.jpg',
            checksum: 'pruef-fest',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2025, 6, 14, 15, 12),
            importedAt: DateTime(2026),
            isTrashed: const Value(false),
          ),
        );
    await sitzung.ladeTermine();
    expect(sitzung.tagestitel.value.fuer(DateTime(2025, 6, 14)), 'Sommerfest');
    expect(sitzung.tagestitel.value.fuer(DateTime(2025, 6, 15)), isNull);
    expect(db.kalendertermine.single.titel, 'Sommerfest');
    expect(await db.textfundstellen('sommerfest'), contains('fest'));

    // Ohne Netz bleibt, was da ist.
    status = 500;
    await sitzung.ladeTermine();
    expect(sitzung.tagestitel.value.istLeer, isFalse);

    // Kalender am Server entfernt: Die Titel gehen.
    status = 200;
    termine = [];
    await sitzung.ladeTermine();
    expect(sitzung.tagestitel.value.istLeer, isTrue);
    expect(db.kalendertermine, isEmpty);
  });

  testWidgets('der Tageskopf der Zeitleiste trägt den Termin', (tester) async {
    final ordner = Directory.systemTemp.createTempSync('pv_kalender_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    sitzung.paths = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    await tester.runAsync(sitzung.ladeTermine);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: AufnahmenRaster(
            sitzung: sitzung,
            nachTagen: true,
            tagestitel: sitzung.tagestitel,
            zeilen: [
              _zeile('a', DateTime(2025, 6, 15, 9, 3)),
              _zeile('b', DateTime(2025, 6, 14, 15, 12)),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('· Sommerfest'), findsOneWidget);
  });
}
