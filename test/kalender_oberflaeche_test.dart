import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/kalenderquellen.dart';
import 'package:kern/services/kalendertermine.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/einstellungen/kalender.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/widgets/month_grouped_asset_grid.dart';
import 'package:photo_vault/widgets/terminalben.dart';

/// Der Familienkalender am Rechner (#763): die Einstellungen ohne Server,
/// die Namen der Tage in der Zeitleiste und „Termine als Album“.
void main() {
  final de = lookupAppTexte(const Locale('de'));

  setUpAll(() async => initializeDateFormatting());

  const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
X-WR-CALNAME:Familie
BEGIN:VEVENT
UID:1
DTSTART;VALUE=DATE:20250614
SUMMARY:Sommerfest
END:VEVENT
BEGIN:VEVENT
UID:2
DTSTART;VALUE=DATE:20250720
DTEND;VALUE=DATE:20250727
SUMMARY:Urlaub an der See
END:VEVENT
BEGIN:VEVENT
UID:3
DTSTART;VALUE=DATE:20250801
SUMMARY:Ohne Fotos
END:VEVENT
END:VCALENDAR
''';

  Widget app(Widget kind) => MaterialApp(
    locale: const Locale('de'),
    localizationsDelegates: AppTexte.localizationsDelegates,
    supportedLocales: AppTexte.supportedLocales,
    home: Scaffold(body: kind),
  );

  test('Kalenderfehler werden zu Sätzen, nie zur Adresse', () {
    expect(
      kalenderFehlertext(de, const Kalenderfehler('pv_kalender_kein_kalender')),
      de.kalenderFehlerKeinKalender,
    );
    expect(
      kalenderFehlertext(de, const Kalenderfehler('pv_kalender_antwort')),
      de.kalenderFehlerAbruf,
    );
    expect(
      kalenderFehlertext(de, const Kalenderfehler('pv_kalender_schluessel')),
      de.kalenderFehlerAllgemein('pv_kalender_schluessel'),
    );
    // Eine fremde Ausnahme könnte die Adresse tragen: nur ihr Typ.
    expect(
      kalenderFehlertext(de, const FormatException('https://geheim')),
      isNot(contains('geheim')),
    );
  });

  group('ohne Server', () {
    late Directory wurzel;
    late AppDatabase db;
    late LibraryState library;

    setUp(() async {
      wurzel = Directory.systemTemp.createTempSync('pv_kalender_');
      db = AppDatabase(NativeDatabase.memory());
      library = LibraryState()
        ..db = db
        ..paths = await StoragePaths.forTesting(
          Directory(p.join(wurzel.path, 'bibliothek', 'library')),
        );
      Future<void> foto(String id, DateTime zeit) => db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: 'pruef-$id',
              type: 'IMAGE',
              fileCreatedAt: zeit,
              importedAt: DateTime(2026),
              isTrashed: const Value(false),
            ),
          );
      for (var i = 0; i < 4; i++) {
        await foto('fest$i', DateTime(2025, 6, 14, 14, 10 + i));
      }
      await foto('see', DateTime(2025, 7, 22, 10, 5));
      await foto('daneben', DateTime(2025, 8, 2, 10, 5));
    });

    tearDown(() async {
      await db.close();
      wurzel.deleteSync(recursive: true);
    });

    /// Tippt in echter Zeit: Die Dateizugriffe der Kalenderablage kämen
    /// in der künstlichen Zeit des Prüfstands nie an.
    Future<void> tippe(WidgetTester tester, Finder was) async {
      await tester.runAsync(() async {
        await tester.tap(was);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
    }

    Future<void> takte(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
    }

    testWidgets('eine ICS-Datei: Termine mit Fotos, Liste, ausschalten und '
        'entfernen', (tester) async {
      await tester.runAsync(() async {
        await library.kalender.dateiHinzufuegen('', ics);
        await library.ladeTermine();
      });
      // Neben library.sqlite, nicht in der Datenbank.
      expect(
        File(p.join(wurzel.path, 'bibliothek', 'kalender.json')).existsSync(),
        isTrue,
      );
      expect(
        {for (final t in library.termine) t.titel},
        {'Sommerfest', 'Urlaub an der See'},
      );
      expect(library.db.kalendertermine, library.termine);
      expect(
        library.tagestitel.value.fuer(DateTime(2025, 7, 25)),
        'Urlaub an der See',
      );

      await tester.pumpWidget(
        app(SingleChildScrollView(child: KalenderGruppe(library))),
      );
      await takte(tester);
      expect(find.text('Familie'), findsOneWidget);
      expect(find.text(de.einstKalenderTermineMitFotos(2)), findsOneWidget);
      // Ohne Server keine Abo-Adresse und kein Schalter für Partner.
      expect(find.text(de.einstKalenderNurDatei), findsOneWidget);
      expect(find.text(de.einstKalenderAboFeld), findsNothing);
      expect(find.text(de.einstKalenderAnPartner), findsNothing);

      await tippe(tester, find.byType(Switch));
      await takte(tester);
      expect(library.termine, isEmpty);
      expect(library.tagestitel.value.istLeer, isTrue);

      await tippe(tester, find.byType(Switch));
      await takte(tester);
      expect(library.termine, hasLength(2));

      await tippe(tester, find.byTooltip(de.einstKalenderEntfernen));
      await tester.pumpAndSettle();
      await tippe(tester, find.text(de.allgEntfernen));
      await takte(tester);
      expect(find.text(de.einstKalenderKeiner), findsOneWidget);
      expect(library.termine, isEmpty);
      expect(library.db.kalendertermine, isEmpty);
    });

    testWidgets('Termin als Album: legt es an und füllt es', (tester) async {
      await tester.runAsync(() async {
        await library.kalender.dateiHinzufuegen('Familie', ics);
        await library.ladeTermine();
      });
      await tester.pumpWidget(
        app(SingleChildScrollView(child: Terminalben(library: library))),
      );
      await takte(tester);
      // Urlaub hat nur ein Foto – zu wenig für ein Album.
      expect(find.text('Sommerfest'), findsOneWidget);
      expect(find.text('Urlaub an der See'), findsNothing);
      expect(find.textContaining('4 Fotos'), findsOneWidget);

      await tester.tap(find.text(de.vorschlaegeTerminAnlegen));
      await takte(tester);
      final alben = await tester.runAsync(() => db.select(db.albums).get());
      expect(alben!.single.name, 'Sommerfest');
      final drin = await tester.runAsync(() => db.select(db.albumAssets).get());
      expect(drin, hasLength(4));
      // Angelegt ist es kein Vorschlag mehr.
      expect(find.text('Sommerfest'), findsNothing);
    });
  });

  testWidgets('der Tageskopf trägt den Termin', (tester) async {
    final wurzel = Directory.systemTemp.createTempSync('pv_kalender_kopf_');
    addTearDown(() => wurzel.deleteSync(recursive: true));
    final paths = await tester.runAsync(
      () => StoragePaths.forTesting(Directory(p.join(wurzel.path, 'l'))),
    );
    Rasterzeile zeile(String id, DateTime wann) => Rasterzeile.aus(
      AssetData(
        id: id,
        relativePath: 'originals/$id.jpg',
        originalFileName: '$id.jpg',
        type: 'IMAGE',
        fileSizeBytes: 1000,
        checksum: id,
        fileCreatedAt: wann,
        importedAt: wann,
        widthPx: 3000,
        heightPx: 2000,
        isFavorite: false,
        isArchived: false,
        isTrashed: false,
        isLocked: false,
        faceScanExcluded: false,
        gpsGeprueft: false,
        datumGeschaetzt: false,
        datumGeprueft: false,
        ortGeerbt: false,
        videobilderGeprueft: false,
        backedUp: false,
        autoBackedUp: false,
        facesScanned: false,
        ocrScanned: false,
        aiCaptionScanned: false,
        aiCaptionEdited: false,
        aiTagsScanned: false,
        transkriptGeprueft: false,
        isStackCover: false,
        rating: 0,
      ),
    );
    final titel = Tagestitel([
      Termin(
        titel: 'Sommerfest',
        von: DateTime(2025, 6, 14),
        bis: DateTime(2025, 6, 15),
        ganztaegig: true,
      ),
    ]);
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        app(
          MonthGroupedAssetGrid(
            assets: [
              zeile('a', DateTime(2025, 6, 15, 9, 3)),
              zeile('b', DateTime(2025, 6, 14, 15, 12)),
            ],
            paths: paths!,
            onTap: (_) {},
            mitTagen: true,
            tagestitel: titel.fuer,
          ),
        ),
      );
      await tester.pump();
    });
    final mitTermin = find.textContaining('· Sommerfest');
    expect(mitTermin, findsOneWidget);
    expect(
      (tester.widget<Text>(mitTermin)).data,
      startsWith(
        tagesbeschriftung(
          DateTime(2025, 6, 14),
          de,
          'de',
          heute: DateTime.now(),
        ),
      ),
    );
  });
}
