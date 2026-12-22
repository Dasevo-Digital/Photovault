import 'dart:io';

import 'package:abgleich_ui/l10n/sync_texte.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/jahresende.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/jahresende.dart';
import 'package:photo_vault_mobil/seiten/rueckblick.dart';
import 'package:photo_vault_mobil/sitzung.dart';

/// **#684: Zum Jahresende wies nichts auf den Jahresrückblick hin.** Er
/// steckt unter Bibliothek › Rückblick und sah das ganze Jahr gleich aus.
/// Jetzt steht vom 20.12. bis zum 31.01. oben in der Zeitleiste eine Karte
/// „Dein Jahr 2026“, die sich je Jahr wegklicken lässt.
void main() {
  late Directory ordner;
  late AppDatabase db;
  late Sitzung sitzung;
  late _Merker merker;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_jahresende_');
    db = AppDatabase(NativeDatabase.memory());
    merker = _Merker();
  });

  tearDown(() async {
    await db.close();
    ordner.deleteSync(recursive: true);
  });

  Future<void> aufnahme(String id, DateTime wann, {String typ = 'IMAGE'}) =>
      db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: typ,
          fileCreatedAt: wann,
          importedAt: DateTime(2026),
        ),
      );

  Future<void> einrichten(WidgetTester tester) async {
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    sitzung = Sitzung()
      ..db = db
      ..paths = pfade;
    await aufnahme('maerz', DateTime(2026, 3, 4, 10));
    await aufnahme('maerz-2', DateTime(2026, 3, 4, 11));
    await aufnahme('juli', DateTime(2026, 7, 14, 18));
    await aufnahme('film', DateTime(2026, 7, 15, 9), typ: 'VIDEO');
  }

  Future<void> zeige(
    WidgetTester tester, {
    DateTime? heute,
    DateTime Function() uhr = DateTime.now,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: const [
          ...AppTexte.localizationsDelegates,
          SyncTexte.delegate,
        ],
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: ListView(
            children: [
              JahresendKarte(
                // Je Tag ein neuer Zustand, wie nach einem Neustart.
                key: ValueKey(heute),
                sitzung: sitzung,
                heute: heute,
                uhr: uhr,
                merker: merker,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final titel = find.text('Dein Jahr 2026');

  testWidgets('steht vom 20.12. bis zum 31.01., davor und danach nicht', (
    tester,
  ) async {
    await einrichten(tester);
    await zeige(tester, heute: DateTime(2026, 12, 19));
    expect(titel, findsNothing);

    await zeige(tester, heute: DateTime(2026, 12, 20));
    expect(titel, findsOneWidget);
    // Die Zahlen wie auf der Seite des Rückblicks.
    expect(find.text('3 Fotos · 1 Video · 3 Tage'), findsOneWidget);

    await zeige(tester, heute: DateTime(2027, 1, 31));
    expect(titel, findsOneWidget, reason: 'im Januar das vergangene Jahr');

    await zeige(tester, heute: DateTime(2027, 2, 1));
    expect(titel, findsNothing);
  });

  testWidgets('ein leeres Jahr hat keine Karte', (tester) async {
    await einrichten(tester);
    await zeige(tester, heute: DateTime(2025, 12, 24));
    expect(find.textContaining('Dein Jahr'), findsNothing);
  });

  testWidgets('weggeklickt bleibt sie weg – im nächsten Jahr kommt sie '
      'wieder', (tester) async {
    await einrichten(tester);
    await zeige(tester, heute: DateTime(2026, 12, 22));
    expect(titel, findsOneWidget);

    await tester.tap(find.byTooltip('Karte ausblenden'));
    await tester.pumpAndSettle();
    expect(titel, findsNothing);
    expect(merker.jahre, {2026});
    expect(
      find.text(
        'Den Jahresrückblick findest du weiter unter Bibliothek › Rückblick.',
      ),
      findsOneWidget,
    );

    // Neu geöffnet (anderer Tag, neuer Zustand): weiter weg.
    await zeige(tester, heute: DateTime(2027, 1, 10));
    expect(titel, findsNothing);

    // Ein Jahr später: die Karte für 2027.
    await aufnahme('neu', DateTime(2027, 5, 1, 12));
    await zeige(tester, heute: DateTime(2027, 12, 20));
    expect(find.text('Dein Jahr 2027'), findsOneWidget);
  });

  testWidgets('über Nacht offen: am Morgen des 20.12. ist sie da', (
    tester,
  ) async {
    await einrichten(tester);
    var jetzt = DateTime(2026, 12, 19, 23, 59, 30);
    await zeige(tester, uhr: () => jetzt);
    expect(titel, findsNothing);

    jetzt = DateTime(2026, 12, 20, 0, 0, 30);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(titel, findsOneWidget);
  });

  testWidgets('ein Tipp öffnet den Jahresrückblick', (tester) async {
    await einrichten(tester);
    await zeige(tester, heute: DateTime(2026, 12, 28));
    await tester.tap(titel);
    await tester.pumpAndSettle();
    expect(find.byType(Jahresrueckblick), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Dein Jahr 2026'), findsOneWidget);
  });

  testWidgets('für Bildschirmleser ein Knopf mit Titel und Zahlen', (
    tester,
  ) async {
    final semantik = tester.ensureSemantics();
    await einrichten(tester);
    await zeige(tester, heute: DateTime(2026, 12, 28));
    expect(
      tester.getSemantics(find.byType(InkWell).first),
      isSemantics(
        label:
            'Dein Jahr 2026\n3 Fotos · 1 Video · 3 Tage\n'
            'Höhepunkte, die besten Fotos und dein Jahresfilm',
        isButton: true,
        hasTapAction: true,
        onTapHint: 'Jahresrückblick öffnen',
      ),
    );
    expect(
      tester.getSemantics(find.byTooltip('Karte ausblenden')),
      isSemantics(
        tooltip: 'Karte ausblenden',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantik.dispose();
  });

  testWidgets('grosse Schrift: nichts läuft über', (tester) async {
    await einrichten(tester);
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await zeige(tester, heute: DateTime(2026, 12, 28));
    expect(titel, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// Merkt sich die weggeklickten Jahre im Speicher statt in der Datei.
class _Merker implements JahresendeMerker {
  final jahre = <int>{};

  @override
  File get datei => File('unbenutzt');

  @override
  Future<Set<int>> weggeklickt() async => {...jahre};

  @override
  Future<void> wegklicken(int jahr) async => jahre.add(jahr);
}
