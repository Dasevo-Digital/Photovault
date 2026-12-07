import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/album_detail_screen.dart';
import 'package:photo_vault/screens/asset_viewer_screen.dart';
import 'package:photo_vault/screens/karte/kartenfilter.dart';
import 'package:photo_vault/screens/map_screen.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';
import 'package:photo_vault/widgets/mini_location_map.dart';

class _LeereKacheln extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_pixel);
}

final _pixel = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0B, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x60, 0x00, 0x02, 0x00,
  0x00, 0x05, 0x00, 0x01, 0x7A, 0x5E, 0xAB, 0x3F, 0x00, 0x00, 0x00, 0x00,
  0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

/// Schreibt jede Abfrage mit.
class _Mitschnitt extends QueryInterceptor {
  final abfragen = <String>[];

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    abfragen.add(statement);
    return executor.runSelect(statement, args);
  }
}

/// **Die Karte zeigte immer die ganze Bibliothek (#542), und sie lud dafür
/// volle Zeilen – nach jeder Rückkehr aus der Vollansicht erneut (#536).**
///
/// Wer wissen wollte, wo die Fotos eines Albums, einer Person oder eines
/// Suchergebnisses entstanden sind, fand sie zwischen allen anderen.
void main() {
  late Directory wurzel;
  late _Mitschnitt mitschnitt;
  late AppDatabase db;
  late LibraryState library;

  Future<void> lege(
    String id, {
    double? breite,
    double? laenge,
    required DateTime zeit,
    bool gesperrt = false,
    String? stadt,
    String? land,
    String? stapel,
    bool titelbild = false,
    String? vorschau,
  }) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'o/$id.jpg',
          checksum: 'c-$id',
          type: 'IMAGE',
          fileCreatedAt: zeit,
          importedAt: DateTime(2025),
          latitude: Value(breite),
          longitude: Value(laenge),
          isLocked: Value(gesperrt),
          locationCity: Value(stadt),
          locationCountry: Value(land),
          stackId: Value(stapel),
          isStackCover: Value(titelbild),
          thumbnailRelativePath: Value(vorschau),
        ),
      );

  setUp(() async {
    kachelAnbieterFuerTest = _LeereKacheln();
    wurzel = Directory.systemTemp.createTempSync('pv_karte_filter_');
    mitschnitt = _Mitschnitt();
    db = AppDatabase(NativeDatabase.memory().interceptWith(mitschnitt));
    final pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'l')),
    );
    library = LibraryState()
      ..db = db
      ..paths = pfade
      ..backupService = BackupService(db, pfade);
    await db.setzeKartenansicht('dunkel');
    await lege(
      'urlaub1',
      breite: 47.0,
      laenge: 11.0,
      zeit: DateTime(2024, 5, 3, 10),
    );
    await lege(
      'urlaub2',
      breite: 47.5,
      laenge: 11.5,
      zeit: DateTime(2024, 5, 5, 22),
    );
    await lege(
      'zuhause',
      breite: 52.5,
      laenge: 13.4,
      zeit: DateTime(2023, 1, 1),
    );
    await lege('ohneOrt', zeit: DateTime(2024, 5, 4));
    await lege(
      'gesperrt',
      breite: 48.0,
      laenge: 11.0,
      zeit: DateTime(2024, 5, 4),
      gesperrt: true,
    );
  });

  tearDown(() async {
    kachelAnbieterFuerTest = null;
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  group('Abfragen', () {
    test(
      'orteKurz: jüngste zuerst, mit Zeitpunkt, wahlweise nur einige',
      () async {
        final alle = await db.orteKurz();
        expect(alle.map((o) => o.id), ['urlaub2', 'urlaub1', 'zuhause']);
        expect(alle.first.zeit, DateTime(2024, 5, 5, 22));

        final einige = await db.orteKurz(
          nur: ['zuhause', 'urlaub1', 'ohneOrt', 'gesperrt'],
        );
        expect(einige.map((o) => o.id), [
          'urlaub1',
          'zuhause',
        ], reason: 'ohne Ort und gesperrt gehören nicht auf die Karte');
      },
    );

    test('ortsgruppen: je Ort Anzahl und jüngstes Foto, in der Datenbank '
        'gruppiert', () async {
      await lege(
        'm1',
        zeit: DateTime(2022, 1, 1),
        stadt: 'München',
        land: 'Germany',
        vorschau: 't/m1.jpg',
      );
      await lege(
        'm2',
        zeit: DateTime(2022, 6, 1),
        stadt: 'München',
        land: 'Germany',
        vorschau: 't/m2.jpg',
      );
      // Ohne Land und mit leerem Land sind derselbe Ort – wie bisher.
      await lege('w1', zeit: DateTime(2021, 1, 1), stadt: 'Wien');
      await lege('w2', zeit: DateTime(2020, 1, 1), stadt: 'Wien', land: '');
      // Ein Stapelmitglied hinter seinem Titelbild zählt nicht mit.
      await lege(
        's1',
        zeit: DateTime(2023, 1, 1),
        stadt: 'Wien',
        stapel: 'st',
        titelbild: true,
      );
      await lege('s2', zeit: DateTime(2023, 1, 2), stadt: 'Wien', stapel: 'st');
      await lege(
        'g',
        zeit: DateTime(2025, 1, 1),
        stadt: 'Geheim',
        gesperrt: true,
      );

      final gruppen = await db.ortsgruppen();
      expect(gruppen.map((g) => g.stadt), ['Wien', 'München']);
      final wien = gruppen.first, muenchen = gruppen.last;
      expect(wien.anzahl, 3);
      expect(wien.titelbildId, 's1');
      expect(muenchen.anzahl, 2);
      expect(muenchen.land, 'Germany');
      expect(muenchen.titelbildId, 'm2');
      expect(muenchen.titelbildVorschau, 't/m2.jpg');

      expect((await db.ortsgruppen(grenze: 1)).single.stadt, 'Wien');
    });
  });

  group('Filter', () {
    Kartenort ort(String id, DateTime zeit) =>
        (id: id, breite: 1, laenge: 2, zeit: zeit);

    test('Zeitraum in ganzen Tagen, beide Enden eingeschlossen', () {
      final f = Kartenfilter(
        zeitraum: DateTimeRange(
          start: DateTime(2024, 5, 3),
          end: DateTime(2024, 5, 5),
        ),
      );
      expect(f.passt(ort('a', DateTime(2024, 5, 2, 23, 59))), isFalse);
      expect(f.passt(ort('a', DateTime(2024, 5, 3))), isTrue);
      expect(
        f.passt(ort('a', DateTime(2024, 5, 5, 22))),
        isTrue,
        reason: 'der letzte Tag zählt ganz',
      );
      expect(f.passt(ort('a', DateTime(2024, 5, 6))), isFalse);
    });

    test('Auswahl und Zeitraum zusammen, einzeln wegzunehmen', () {
      final f = Kartenfilter(
        auswahl: Kartenauswahl.album,
        name: 'Urlaub',
        ids: const {'a', 'b'},
        zeitraum: DateTimeRange(
          start: DateTime(2024, 5, 3),
          end: DateTime(2024, 5, 3),
        ),
      );
      final orte = [
        ort('a', DateTime(2024, 5, 3, 12)),
        ort('b', DateTime(2024, 6, 1)),
        ort('c', DateTime(2024, 5, 3, 12)),
      ];
      expect(f.anwenden(orte).map((o) => o.id), ['a']);
      expect(f.ohneAuswahl.anwenden(orte).map((o) => o.id), ['a', 'c']);
      expect(f.mitZeitraum(null).anwenden(orte).map((o) => o.id), ['a', 'b']);
      expect(f.mitZeitraum(null).auswahl, Kartenauswahl.album);
      expect(Kartenfilter.keiner.aktiv, isFalse);
      expect(
        identical(Kartenfilter.keiner.anwenden(orte), orte),
        isTrue,
        reason: 'ohne Filter keine Kopie',
      );
    });

    test('nach der Vollansicht: unverändert heisst nichts tun', () {
      final a = ort('a', DateTime(2024, 1, 3));
      final b = ort('b', DateTime(2024, 1, 2));
      final c = ort('c', DateTime(2024, 1, 1));
      final alle = [a, b, c];
      expect(kartenorteErsetzt(alle, ['b'], [b]), isNull);

      final verschoben = (id: 'b', breite: 9.0, laenge: 9.0, zeit: b.zeit);
      expect(kartenorteErsetzt(alle, ['b'], [verschoben]), [a, verschoben, c]);
      expect(kartenorteErsetzt(alle, ['b'], const []), [
        a,
        c,
      ], reason: 'Ort entfernt, gelöscht oder gesperrt');
      final spaeter = (id: 'c', breite: 1.0, laenge: 2.0, zeit: DateTime(2025));
      expect(
        kartenorteErsetzt(alle, ['c'], [spaeter])!.first,
        spaeter,
        reason: 'ein geändertes Datum sortiert neu',
      );
    });
  });

  group('Karte', () {
    Future<void> warte(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> zeige(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          theme: buildDarkTheme(),
          home: home,
        ),
      );
      await warte(tester);
    }

    Future<void> raeumeAb(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    }

    List<Marker> fotomarker(WidgetTester tester) =>
        tester.widgetList<MarkerLayer>(find.byType(MarkerLayer)).last.markers;

    testWidgets('ein Album auf der Karte: deutlich markiert, aufhebbar', (
      tester,
    ) async {
      await zeige(
        tester,
        MapScreen(
          library: library,
          filter: const Kartenfilter(
            auswahl: Kartenauswahl.album,
            name: 'Urlaub',
            ids: {'urlaub1', 'urlaub2', 'ohneOrt'},
          ),
        ),
      );

      expect(find.byType(Kartenfilterleiste), findsOneWidget);
      expect(find.text('Gefiltert: 2 Fotos'), findsOneWidget);
      expect(find.text('Album „Urlaub“'), findsOneWidget);
      expect(fotomarker(tester), hasLength(2));
      // Auf der Auswahl geöffnet, nicht auf dem Schwerpunkt bei Stufe 6.
      final kamera = tester
          .widget<FlutterMap>(find.byType(FlutterMap))
          .mapController!
          .camera;
      expect(kamera.zoom, greaterThan(7));
      expect(kamera.center.latitude, closeTo(47.25, 0.2));

      // Der Zeitraum kommt über die Titelleiste dazu.
      await tester.tap(find.byTooltip('Zeitraum wählen'));
      await warte(tester);
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      Navigator.of(tester.element(find.byType(DateRangePickerDialog))).pop();
      await warte(tester);
      expect(find.text('Album „Urlaub“'), findsOneWidget);

      await tester.tap(find.text('Alle Fotos zeigen'));
      await warte(tester);
      expect(find.byType(Kartenfilterleiste), findsNothing);
      expect(fotomarker(tester), hasLength(3));

      await raeumeAb(tester);
    });

    testWidgets('Zeitraum: nur die Tage, und einzeln wieder weg', (
      tester,
    ) async {
      await zeige(
        tester,
        MapScreen(
          library: library,
          filter: Kartenfilter(
            zeitraum: DateTimeRange(
              start: DateTime(2024, 5, 3),
              end: DateTime(2024, 5, 5),
            ),
          ),
        ),
      );
      expect(find.text('Gefiltert: 2 Fotos'), findsOneWidget);
      expect(find.textContaining('3. Mai 2024'), findsOneWidget);
      final knopf = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.date_range),
      );
      expect(knopf.isSelected, isTrue);

      final chip = find.widgetWithIcon(InputChip, Icons.date_range);
      await tester.tap(
        find.descendant(of: chip, matching: find.byIcon(Icons.clear)),
      );
      await warte(tester);
      expect(find.byType(Kartenfilterleiste), findsNothing);

      await raeumeAb(tester);
    });

    testWidgets('leere Auswahl: Hinweis statt leerer Karte, Filter bleibt '
        'aufhebbar', (tester) async {
      await zeige(
        tester,
        MapScreen(
          library: library,
          filter: const Kartenfilter(
            auswahl: Kartenauswahl.person,
            name: 'Anna',
            ids: {'ohneOrt'},
          ),
        ),
      );
      expect(
        find.text('In dieser Auswahl hat kein Foto einen Ort.'),
        findsOneWidget,
      );
      expect(find.text('Fotos von Anna'), findsOneWidget);
      await tester.tap(find.text('Alle Fotos zeigen'));
      await warte(tester);
      expect(find.byType(FlutterMap), findsOneWidget);

      await raeumeAb(tester);
    });

    testWidgets('aus dem Album heraus', (tester) async {
      await db.fuehreAus(AlbumAnlegen('alb', 'Urlaub', DateTime(2024)));
      await db.fuehreAus(const AlbumFuellen('alb', ['urlaub1', 'ohneOrt']));
      await zeige(
        tester,
        AlbumDetailScreen(
          library: library,
          albumId: 'alb',
          albumName: 'Urlaub',
        ),
      );
      await tester.tap(find.byTooltip('Auf der Karte zeigen'));
      await warte(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await warte(tester);

      expect(find.byType(MapScreen), findsOneWidget);
      expect(find.text('Album „Urlaub“'), findsOneWidget);
      expect(find.text('Gefiltert: 1 Foto'), findsOneWidget);

      await raeumeAb(tester);
    });

    testWidgets('nach der Vollansicht wird nicht die ganze Bibliothek neu '
        'geladen', (tester) async {
      await zeige(tester, MapScreen(library: library));
      // Ganz nah, damit jedes Foto seinen eigenen Marker hat.
      tester
          .widget<FlutterMap>(find.byType(FlutterMap))
          .mapController!
          .move(const LatLng(47.0, 11.0), 15);
      await warte(tester);
      expect(fotomarker(tester), isNotEmpty);

      mitschnitt.abfragen.clear();
      final marker = find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_MapThumbMarker',
      );
      await tester.tap(marker.first, warnIfMissed: false);
      await warte(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await warte(tester);
      expect(find.byType(AssetViewerScreen), findsOneWidget);
      Navigator.of(
        tester.element(find.byType(AssetViewerScreen)),
        rootNavigator: true,
      ).pop();
      await warte(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await warte(tester);

      // Die Abfrage aller verorteten Fotos, ob schmal oder mit vollen
      // Zeilen: Sie hat keine Liste von Kennungen.
      bool ganzeKarte(String sql) =>
          RegExp('"?latitude"? IS NOT NULL').hasMatch(sql) &&
          !sql.contains(' IN (');
      expect(
        mitschnitt.abfragen.where(ganzeKarte),
        isEmpty,
        reason: 'nur die Fotos, die offen waren, werden nachgesehen',
      );
      expect(
        mitschnitt.abfragen.where((s) => s.contains('lebensereignisse')),
        isEmpty,
      );
      expect(
        mitschnitt.abfragen.where(
          (s) => s.contains('latitude IS NOT NULL') && s.contains('id IN ('),
        ),
        isNotEmpty,
        reason: 'die geöffneten Fotos werden nachgesehen',
      );

      await raeumeAb(tester);
    });
  });
}
