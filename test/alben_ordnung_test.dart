import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/album_detail_screen.dart';
import 'package:photo_vault/screens/albums_screen.dart';
import 'package:photo_vault/services/meldungsdienst.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/widgets/albenordnung.dart';
import 'package:photo_vault/widgets/asset_thumbnail_tile.dart';
import 'package:photo_vault/widgets/eigene_orte.dart';

/// Albenordner, Beschreibung, eigene Reihenfolge und eigene Orte am
/// Rechner (#542). Geschrieben wird nur über Befehle – deshalb prüfen die
/// Tests die Datenbank und das „Rückgängig“ der Meldung.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState library;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_albenordnung_');
    db = AppDatabase(NativeDatabase.memory());
    library = LibraryState()
      ..db = db
      ..paths = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'lib')),
      );
    melde.verlaufLeeren();
  });

  tearDown(() async {
    melde.verlaufLeeren();
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<void> takte(WidgetTester tester, {int runden = 8}) async {
    for (var i = 0; i < runden; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Future<void> zeige(WidgetTester tester, Widget seite) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: seite,
      ),
    );
    await takte(tester);
  }

  Future<void> abbauen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<void> album(String id, String name, DateTime angelegt) =>
      db.fuehreAus(AlbumAnlegen(id, name, angelegt));

  Future<AlbumData> lies(String id) async =>
      (await db.alleAlben()).firstWhere((a) => a.id == id);

  /// Zieht mit der Maus von [von] nach [nach] – wie am Rechner.
  Future<void> ziehe(WidgetTester tester, Finder von, Finder nach) async {
    final g = await tester.startGesture(
      tester.getCenter(von),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await g.moveBy(const Offset(12, 12));
    await tester.pump();
    final ziel = tester.getCenter(nach);
    for (var i = 1; i <= 5; i++) {
      final start = tester.getCenter(von);
      await g.moveTo(Offset.lerp(start, ziel, i / 5)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await takte(tester);
  }

  group('Albenseite', () {
    Finder kachel(String name) => find.ancestor(
      of: find.text(name),
      matching: find.byType(ZiehbaresAlbum),
    );

    testWidgets('Ordner als Abschnitte; das Kachelmenü legt ein Album hinein, '
        '„Rückgängig“ wieder heraus', (tester) async {
      await tester.runAsync(() async {
        await album('a-sommer', 'Sommer', DateTime(2026, 3));
        await album('a-winter', 'Winter', DateTime(2026, 2));
        await db.fuehreAus(
          AlbumOrdnerAnlegen('o-reisen', 'Reisen', DateTime(2026)),
        );
        await db.fuehreAus(
          const AlbenEinordnen({
            'a-winter': (ordnerId: 'o-reisen', position: null),
          }),
        );
        await zeige(tester, AlbumsScreen(library: library));

        // Oben „Alben“ mit Sommer, darunter der Ordner mit Winter.
        final oben = tester.getTopLeft(find.text('Alben')).dy;
        final ordner = tester.getTopLeft(find.text('Reisen')).dy;
        expect(
          tester.getTopLeft(find.text('Sommer')).dy,
          inExclusiveRange(oben, ordner),
        );
        expect(tester.getTopLeft(find.text('Winter')).dy, greaterThan(ordner));

        await tester.tap(
          find.descendant(
            of: kachel('Sommer'),
            matching: find.byTooltip('In Ordner verschieben'),
          ),
        );
        await takte(tester);
        // Im Menü: Reisen (nicht „Ohne Ordner“ – Sommer liegt schon oben).
        expect(find.text('Ohne Ordner'), findsNothing);
        await tester.tap(find.text('Reisen').last);
        await takte(tester);

        expect((await lies('a-sommer')).ordnerId, 'o-reisen');
        expect(melde.verlauf.first.text, '„Sommer“ verschoben');
        expect(
          tester.getTopLeft(find.text('Sommer')).dy,
          greaterThan(tester.getTopLeft(find.text('Reisen')).dy),
        );

        melde.verlauf.first.aktion!.beiDruck();
        await takte(tester);
        expect((await lies('a-sommer')).ordnerId, isNull);
        await abbauen(tester);
      });
    });

    testWidgets('ein Album auf ein anderes ziehen stellt es davor', (
      tester,
    ) async {
      await tester.runAsync(() async {
        // Ohne Stelle: das neueste zuerst – Sommer, Herbst, Winter.
        await album('a-sommer', 'Sommer', DateTime(2026, 3));
        await album('a-herbst', 'Herbst', DateTime(2026, 2));
        await album('a-winter', 'Winter', DateTime(2026, 1));
        await zeige(tester, AlbumsScreen(library: library));
        expect(
          tester.getTopLeft(find.text('Sommer')).dx,
          lessThan(tester.getTopLeft(find.text('Winter')).dx),
        );

        await ziehe(tester, kachel('Winter'), kachel('Sommer'));

        expect((await db.alleAlben()).map((a) => a.name), [
          'Winter',
          'Sommer',
          'Herbst',
        ]);
        expect(
          tester.getTopLeft(find.text('Winter')).dx,
          lessThan(tester.getTopLeft(find.text('Sommer')).dx),
        );
        melde.verlauf.first.aktion!.beiDruck();
        await takte(tester);
        expect((await db.alleAlben()).map((a) => a.name), [
          'Sommer',
          'Herbst',
          'Winter',
        ]);
        await abbauen(tester);
      });
    });
  });

  group('Albumseite', () {
    Future<void> fuelle() async {
      await album('a1', 'Ostsee', DateTime(2026));
      for (final (id, tag) in [('f1', 3), ('f2', 2), ('f3', 1)]) {
        await db
            .into(db.assets)
            .insert(
              AssetsCompanion.insert(
                id: id,
                originalFileName: '$id.jpg',
                relativePath: 'originals/$id.jpg',
                checksum: 'c_$id',
                type: 'IMAGE',
                fileCreatedAt: DateTime(2026, 1, tag),
                importedAt: DateTime(2026, 1, 5),
              ),
            );
      }
      await db.fuehreAus(const AlbumFuellen('a1', ['f1', 'f2', 'f3']));
    }

    Future<List<String>> reihe() async => [
      for (final a in await db.watchAlbumAssets('a1').first) a.id,
    ];

    testWidgets('„Eigene Reihenfolge“ wählen, dann ein Foto nach vorn ziehen; '
        '„Rückgängig“ stellt es zurück', (tester) async {
      await tester.runAsync(() async {
        await fuelle();
        await zeige(
          tester,
          AlbumDetailScreen(
            library: library,
            albumId: 'a1',
            albumName: 'Ostsee',
          ),
        );
        expect(await reihe(), ['f1', 'f2', 'f3']);

        await tester.tap(find.byTooltip('Reihenfolge'));
        await takte(tester);
        await tester.tap(find.text('Eigene Reihenfolge'));
        await takte(tester);
        expect((await lies('a1')).sortierung, 'eigene');

        final kacheln = find.byType(AssetThumbnailTile);
        await ziehe(tester, kacheln.at(2), kacheln.at(0));
        expect(await reihe(), ['f3', 'f1', 'f2']);
        expect(melde.verlauf.first.text, 'Reihenfolge geändert');

        melde.verlauf.first.aktion!.beiDruck();
        await takte(tester);
        expect(await reihe(), ['f1', 'f2', 'f3']);

        // Nach Datum sortiert lässt sich nichts ziehen.
        await tester.tap(find.byTooltip('Reihenfolge'));
        await takte(tester);
        await tester.tap(find.text('Aufnahmedatum, älteste zuerst'));
        await takte(tester);
        expect(await reihe(), ['f3', 'f2', 'f1']);
        await ziehe(tester, kacheln.at(0), kacheln.at(2));
        expect(await reihe(), ['f3', 'f2', 'f1']);
        expect(
          (await db.albumStellen('a1')).values.whereType<double>(),
          isEmpty,
        );
        await abbauen(tester);
      });
    });

    testWidgets('die Beschreibung steht über den Fotos und lässt sich '
        'zurücknehmen', (tester) async {
      await tester.runAsync(() async {
        await fuelle();
        await zeige(
          tester,
          AlbumDetailScreen(
            library: library,
            albumId: 'a1',
            albumName: 'Ostsee',
          ),
        );
        await tester.tap(find.byTooltip('Beschreibung bearbeiten'));
        await takte(tester);
        await tester.enterText(find.byType(TextField), 'Eine Woche am Meer');
        await tester.tap(find.text('Übernehmen'));
        await takte(tester);

        expect((await lies('a1')).beschreibung, 'Eine Woche am Meer');
        expect(find.text('Eine Woche am Meer'), findsOneWidget);

        melde.verlauf.first.aktion!.beiDruck();
        await takte(tester);
        expect((await lies('a1')).beschreibung, isNull);
        expect(find.text('Eine Woche am Meer'), findsNothing);
        await abbauen(tester);
      });
    });
  });

  group('eigene Orte', () {
    testWidgets('anlegen mit Privatzone; das Infoblatt nennt den Ort', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await zeige(
          tester,
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => eigenenOrtAnlegen(
                  context,
                  db,
                  const ll.LatLng(54.3201, 10.1287),
                ),
                child: const Text('Hier'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Hier'));
        await takte(tester);
        expect(find.text('Eigenen Ort hier anlegen'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'Zuhause');
        await tester.tap(find.text('Privatzone'));
        await takte(tester);
        await tester.tap(find.text('Erstellen'));
        await takte(tester);

        final ort = (await db.alleEigenenOrte()).single;
        expect(ort.name, 'Zuhause');
        expect(ort.privatzone, isTrue);
        expect(ort.zuhause, isFalse);
        expect(ort.breite, 54.3201);

        Future<AssetData> foto(String id, double breite) async {
          await db
              .into(db.assets)
              .insert(
                AssetsCompanion.insert(
                  id: id,
                  originalFileName: '$id.jpg',
                  relativePath: 'originals/$id.jpg',
                  checksum: 'c_$id',
                  type: 'IMAGE',
                  fileCreatedAt: DateTime(2026),
                  importedAt: DateTime(2026),
                  latitude: Value(breite),
                  longitude: const Value(10.1287),
                ),
              );
          return (await db.assetById(id))!;
        }

        final drinnen = await foto('f-heim', 54.3202);
        final draussen = await foto('f-weit', 54.40);
        await zeige(
          tester,
          Scaffold(
            body: Column(
              children: [
                EigeneOrteZeile(db: db, asset: drinnen),
                EigeneOrteZeile(db: db, asset: draussen),
              ],
            ),
          ),
        );
        expect(find.text('Zuhause'), findsOneWidget);
        expect(find.text('Eigener Ort · Privatzone'), findsOneWidget);
        await abbauen(tester);
      });
    });
  });

  test('Abschnitte: ein Album mit unbekanntem Ordner steht oben', () {
    AlbumData a(String id, String? ordner) => AlbumData(
      id: id,
      name: id,
      createdAt: DateTime(2026),
      ordnerId: ordner,
    );
    final abschnitte = albenAbschnitte(
      [a('x', null), a('y', 'o1'), a('z', 'weg')],
      [AlbumOrdnerData(id: 'o1', name: 'Reisen', angelegtAm: DateTime(2026))],
    );
    expect(abschnitte.map((s) => s.ordner?.id), [null, 'o1']);
    expect(abschnitte.first.alben.map((x) => x.id), ['x', 'z']);
    expect(abschnitte.last.alben.map((x) => x.id), ['y']);
  });
}
