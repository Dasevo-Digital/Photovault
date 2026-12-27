import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gelaende/diashow.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:kern/db/database.dart';
import 'package:kern/services/collage.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/jahresrueckblick_screen.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:kern/services/rueckblickseite.dart';
import 'package:photo_vault/widgets/diashow_export.dart';
import 'package:photo_vault/widgets/month_grouped_asset_grid.dart';
import 'package:teilen_ui/collage.dart';

/// Der Jahresrückblick am Bildschirm: Zahlen, Personen, Jahreswechsel,
/// Höhepunkte (#686), Jahresfilm (#685) und Jahrescollage (#687). Die
/// Auswahlregeln stehen in jahresrueckblick_test.dart.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState library;

  setUpAll(() async => initializeDateFormatting());

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_jahr_');
    db = AppDatabase(NativeDatabase.memory());
    library = LibraryState()
      ..db = db
      ..paths = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'lib')),
      );
  });

  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<void> aufnahme(
    String id,
    DateTime wann, {
    String? land,
    String? ort,
  }) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: 'IMAGE',
          fileCreatedAt: wann,
          importedAt: DateTime(2026),
          locationCountry: Value(land),
          locationCity: Value(ort),
        ),
      );

  /// Die Suche hängt an einem Strom der Datenbank; dessen Ende braucht
  /// nach dem Abbau noch eine Runde.
  Future<void> abbauen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<void> oeffne(
    WidgetTester tester,
    int jahr, {
    Future<void> Function(Jahresfilmauftrag)? jahresfilm,
  }) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: JahresrueckblickScreen(
          library: library,
          jahr: jahr,
          jahresfilm: jahresfilm,
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  testWidgets('Zahlen des Jahres, Personen, und der Wechsel ins Vorjahr', (
    tester,
  ) async {
    await aufnahme('a', DateTime(2025, 3, 1), land: 'DE');
    await aufnahme('b', DateTime(2025, 3, 2), land: 'IT');
    await aufnahme('c', DateTime(2025, 9, 9), land: 'DE');
    await aufnahme('alt', DateTime(2024, 5, 5));
    await db.createPerson(PeopleCompanion.insert(id: 'anna', name: 'Anna'));
    for (final (id, asset) in [('f1', 'a'), ('f2', 'b'), ('f3', 'alt')]) {
      await db
          .into(db.faces)
          .insert(
            FacesCompanion.insert(
              id: id,
              assetId: asset,
              personId: const Value('anna'),
              boxX: 0,
              boxY: 0,
              boxW: 1,
              boxH: 1,
            ),
          );
    }

    for (final (id, name, von, bis) in [
      ('kurz', 'Rom', DateTime(2025, 3, 1), DateTime(2025, 3, 2)),
      ('lang', 'Sizilien', DateTime(2025, 9, 1), DateTime(2025, 9, 10)),
    ]) {
      await db
          .into(db.reisen)
          .insert(
            ReisenCompanion.insert(
              id: id,
              name: name,
              von: von,
              bis: bis,
              angelegtAm: DateTime(2026),
            ),
          );
    }

    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: JahresrueckblickScreen(library: library, jahr: 2025),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(find.text('Dein Jahr 2025'), findsOneWidget);
    // Oben bei den Zahlen und im Vergleich zum Vorjahr.
    expect(find.text('Tage mit Fotos'), findsNWidgets(2));
    // Drei Fotos, drei Tage, zwei Länder – die 3 steht zweimal da.
    expect(find.text('3'), findsNWidgets(2));
    expect(find.text('2'), findsOneWidget);
    expect(find.text('März'), findsOneWidget);
    // Unter den Personen und unter den Höhepunkten („Am häufigsten im
    // Bild“).
    expect(find.text('Anna'), findsNWidgets(2));
    expect(find.text('2 Aufnahmen'), findsNWidgets(2));
    final person = find.byKey(const ValueKey(('hoehepunkt', 'person')));
    expect(
      find.descendant(of: person, matching: find.text('Anna')),
      findsOneWidget,
    );
    // Die längere der beiden Reisen, nach Kalendertagen.
    final reise = find.byKey(const ValueKey(('hoehepunkt', 'reise')));
    expect(
      find.descendant(of: reise, matching: find.text('Sizilien')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey(('hoehepunkt', 'tag'))), findsNothing);

    await tester.tap(find.byTooltip('Vorjahr'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.text('Dein Jahr 2024'), findsOneWidget);
    expect(find.text('1 Aufnahme'), findsNWidgets(2));
  });

  testWidgets('Höhepunkte: nur die belegten Karten, der Tag führt weiter', (
    tester,
  ) async {
    await aufnahme(
      'frueher',
      DateTime(2024, 5, 5, 9, 41),
      land: 'Germany',
      ort: 'Berlin',
    );
    await aufnahme(
      'a',
      DateTime(2025, 3, 1, 10, 5),
      land: 'Germany',
      ort: 'Berlin',
    );
    await aufnahme('b', DateTime(2025, 3, 1, 14, 7), land: 'Italy', ort: 'Rom');
    await aufnahme(
      'c',
      DateTime(2025, 9, 9, 11, 3),
      land: 'Germany',
      ort: 'Hamburg',
    );
    // Nur auf März 2025 datiert: überlappt den 1. März, zählt aber nicht
    // als Aufnahme dieses Tages (#692).
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'maerz',
            originalFileName: 'maerz.jpg',
            relativePath: 'originals/maerz.jpg',
            checksum: 'pruef-maerz',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2025, 3, 1, 8),
            importedAt: DateTime(2026),
            datumVon: Value(DateTime.utc(2025, 3)),
            datumBis: Value(DateTime.utc(2025, 4)),
            datumGenauigkeit: const Value('monat'),
          ),
        );
    await oeffne(tester, 2025);

    expect(find.text('Höhepunkte'), findsOneWidget);
    final tag = find.byKey(const ValueKey(('hoehepunkt', 'tag')));
    expect(tag, findsOneWidget);
    expect(
      find.descendant(of: tag, matching: find.text('Samstag, 1. März 2025')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tag, matching: find.text('2 Aufnahmen')),
      findsOneWidget,
    );
    // Italien ist neu, Rom liegt darin und steht nicht noch einmal da;
    // Hamburg ist ein neuer Ort in einem bekannten Land.
    final erstmals = find.byKey(const ValueKey(('hoehepunkt', 'erstmals')));
    expect(
      find.descendant(of: erstmals, matching: find.text('Italien')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: erstmals, matching: find.text('Neue Orte: Hamburg')),
      findsOneWidget,
    );
    final vorjahr = find.byKey(const ValueKey(('hoehepunkt', 'vorjahr')));
    expect(
      find.descendant(of: vorjahr, matching: find.text('Im Vergleich zu 2024')),
      findsOneWidget,
    );
    // Vier Fotos statt einem, an zwei Tagen statt an einem.
    expect(
      find.descendant(of: vorjahr, matching: find.text('+3')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: vorjahr, matching: find.text('+1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: vorjahr, matching: find.text('2024: 1 Foto · 1 Tag')),
      findsOneWidget,
    );
    // Ohne Gesichter und ohne Reisen keine Karte dafür.
    expect(find.byKey(const ValueKey(('hoehepunkt', 'person'))), findsNothing);
    expect(find.byKey(const ValueKey(('hoehepunkt', 'reise'))), findsNothing);

    // Der Tag zeigt genau die beiden Aufnahmen, die er zählt.
    await tester.tap(tag);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    final seite = tester.widget<JahresrueckblickTagScreen>(
      find.byType(JahresrueckblickTagScreen),
    );
    expect(seite.tag, DateTime(2025, 3, 1));
    expect(find.text('1. März 2025'), findsOneWidget);
    final raster = tester.widget<MonthGroupedAssetGrid>(
      find.byType(MonthGroupedAssetGrid),
    );
    expect([for (final z in raster.assets) z.id], ['a', 'b']);
    await abbauen(tester);
  });

  testWidgets('ohne Belege keine Höhepunkte', (tester) async {
    await aufnahme('einzeln', DateTime(2025, 6, 6, 10, 5));
    await oeffne(tester, 2025);
    expect(find.text('Dein Jahr 2025'), findsOneWidget);
    expect(find.text('Höhepunkte'), findsNothing);
    expect(find.byKey(const ValueKey(('hoehepunkt', 'tag'))), findsNothing);
  });

  testWidgets('der Jahresfilm bekommt je Monat ein Kapitel und die Zahlen', (
    tester,
  ) async {
    await aufnahme('a', DateTime(2025, 3, 1, 10, 5), land: 'Germany');
    await aufnahme('b', DateTime(2025, 3, 2, 14, 7), land: 'Italy');
    await aufnahme('c', DateTime(2025, 9, 9, 11, 3), land: 'Germany');
    final auftraege = <Jahresfilmauftrag>[];
    await oeffne(tester, 2025, jahresfilm: (a) async => auftraege.add(a));

    // Der alte Knopf für die flache Diashow ist weg.
    expect(find.byTooltip('Als Video speichern'), findsNothing);
    await tester.tap(find.text('Jahresfilm'));
    await tester.pump();
    final auftrag = auftraege.single;
    expect(auftrag.titel, '2025');
    expect(auftrag.untertitel, 'Ein Jahr in Bildern');
    expect([for (final k in auftrag.kapitel) k.titel], ['März', 'September']);
    expect(
      [
        for (final k in auftrag.kapitel) [for (final a in k.fotos) a.id],
      ],
      [
        ['a', 'b'],
        ['c'],
      ],
    );
    expect(auftrag.schluss.titel, '2025');
    // Dieselben Zahlen wie oben auf der Seite.
    expect(auftrag.schluss.untertitel, '3 Fotos · 3 Tage · 2 Länder');
    expect(auftrag.dateiname, 'jahresfilm-2025.mp4');

    // Daraus wird der Ablauf mit Kapitelkarten und Schlusskarte.
    final bilder = jahresfilmbilder(auftrag, [
      [File('a.jpg'), File('b.jpg')],
      [File('c.jpg')],
    ]);
    expect(
      [for (final a in bilder.ablauf) a.teil],
      [
        Diashowteil.titel,
        Diashowteil.kapitel,
        Diashowteil.foto,
        Diashowteil.foto,
        Diashowteil.kapitel,
        Diashowteil.foto,
        Diashowteil.schluss,
      ],
    );
    expect(
      bilder.dauer,
      diashowTitel + diashowKapitel * 2 + diashowJeBild * 3 + diashowSchluss,
    );
    bilder.freigeben();
  });

  testWidgets('„12 Monate“ öffnet die Collage mit der Monatsvorlage', (
    tester,
  ) async {
    await aufnahme('a', DateTime(2025, 3, 1, 10, 5));
    await aufnahme('c', DateTime(2025, 9, 9, 11, 3));
    await aufnahme('d', DateTime(2025, 12, 24, 18, 3));
    await oeffne(tester, 2025);

    await tester.tap(find.text('12 Monate'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final seite = tester.widget<Collageseite>(find.byType(Collageseite));
    expect(seite.anfang?.vorlage, jahrescollageVorlageId);
    expect(seite.anfang?.format, jahrescollageFormat);
    expect(seite.anfang?.jahr, 2025);
    expect(seite.anfang?.ids, ['a', 'c', 'd']);
    expect(seite.ids, ['a', 'c', 'd']);
    await abbauen(tester);
  });

  test('bis Februar das vergangene Jahr, danach das laufende', () {
    expect(jahresrueckblickJahr(DateTime(2026, 2, 28)), 2025);
    expect(jahresrueckblickJahr(DateTime(2026, 3, 1)), 2026);
  });
}
