// #540: Der Satzleser des Rechners (kern suchsatz.dart) jetzt auch in der
// Suche der Handy-App – „Videos 2019 mit 4 Sternen“ wird zum Filter, der
// Rest geht an die Bildsuche, und „Wörtlich suchen“ nimmt es zurück.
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
import 'package:kern/services/search_filters.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/raster.dart';
import 'package:photo_vault_mobil/seiten/suche.dart';
import 'package:photo_vault_mobil/sitzung.dart';

/// Eine Kopie mit [aufnahmen] (Kennung → Art, Jahr, Sterne) und einem
/// Server ohne Modell für die Bildsuche; [gefragt] sammelt die Suchtexte,
/// die er einbetten sollte.
Future<(Sitzung, AppDatabase)> _sitzung(
  WidgetTester tester,
  Map<String, (String, int, int)> aufnahmen,
  List<String> gefragt,
) async {
  final ordner = Directory.systemTemp.createTempSync('pv_suche_satz_');
  addTearDown(() => ordner.deleteSync(recursive: true));
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  await tester.runAsync(() async {
    for (final MapEntry(key: id, value: (art, jahr, sterne))
        in aufnahmen.entries) {
      await db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: art,
          fileCreatedAt: DateTime(jahr, 7, 4),
          importedAt: DateTime(2026),
          rating: Value(sterne),
        ),
      );
    }
  });
  final pfade = (await tester.runAsync(() => StoragePaths.forTesting(ordner)))!;
  final verbindung = Serververbindung(
    Uri.parse('https://fotos.example/'),
    't',
    client: MockClient((r) async {
      // Den Suchvektor holt das Telefon nur noch, wenn der Satz Kriterien
      // hat, die der Server nicht kennt; sonst rechnet er (#539).
      if (r.url.path == '/api/v1/suche/text') {
        gefragt.add('${(jsonDecode(r.body) as Map)['text']}');
      }
      if (r.url.path == '/api/v1/suche') {
        gefragt.add(r.url.queryParameters['text']!);
      }
      return http.Response('{"fehler": "kein Modell"}', 404);
    }),
  );
  return (
    Sitzung()
      ..db = db
      ..paths = pfade
      ..abgleich = Abgleich(db, verbindung),
    db,
  );
}

Future<void> _ruhe(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pumpAndSettle();
}

List<String> _raster(WidgetTester tester) => [
  for (final z
      in tester.widget<AufnahmenRaster>(find.byType(AufnahmenRaster)).zeilen)
    z.id,
];

Future<AppTexte> _zeige(WidgetTester tester, Sitzung sitzung) async {
  tester.view.physicalSize = const Size(1200, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('de'),
      localizationsDelegates: AppTexte.localizationsDelegates,
      supportedLocales: AppTexte.supportedLocales,
      home: Scaffold(body: Suche(sitzung: sitzung)),
    ),
  );
  await tester.pumpAndSettle();
  return AppTexte.of(tester.element(find.byType(Suche)));
}

Future<void> _suche(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).first, text);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await _ruhe(tester);
}

Future<void> _abbauen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
}

void main() {
  const aufnahmen = {
    'v19gut': ('VIDEO', 2019, 5),
    'v19schwach': ('VIDEO', 2019, 2),
    'f19gut': ('IMAGE', 2019, 5),
    'v20gut': ('VIDEO', 2020, 4),
    'hund19': ('IMAGE', 2019, 0),
    'hund20': ('IMAGE', 2020, 0),
  };

  testWidgets('ein Satz wird zum Filter und zeigt, was gelesen wurde', (
    tester,
  ) async {
    final gefragt = <String>[];
    final (sitzung, _) = await _sitzung(tester, aufnahmen, gefragt);
    final t = await _zeige(tester, sitzung);

    await _suche(tester, 'Videos 2019 mit 4 Sternen');
    expect(_raster(tester), ['v19gut']);
    // Alles verstanden: Für die Bildsuche bleibt nichts übrig.
    expect(gefragt, isEmpty);
    expect(find.text(t.sucheSatzGelesen), findsOneWidget);
    for (final wort in ['Videos', '2019', '4 Sternen']) {
      expect(find.widgetWithText(Chip, wort), findsOneWidget, reason: wort);
    }

    // „Wörtlich suchen“: der ganze Satz an die Bildsuche, keine Filter.
    await tester.tap(find.byTooltip(t.sucheSatzWoertlich));
    await _ruhe(tester);
    expect(gefragt, ['Videos 2019 mit 4 Sternen']);
    expect(find.text(t.sucheSatzGelesen), findsNothing);
    expect(_raster(tester), isEmpty);
    await _abbauen(tester);
  });

  testWidgets('der Rest geht an die Bildsuche, mit dem gelesenen Zeitraum', (
    tester,
  ) async {
    final gefragt = <String>[];
    final (sitzung, _) = await _sitzung(tester, aufnahmen, gefragt);
    final t = await _zeige(tester, sitzung);

    await _suche(tester, 'hund 2019');
    expect(gefragt, ['hund']);
    // Ohne Modell sucht die App im Text – auch dort mit dem Zeitraum.
    expect(find.text(t.sucheKeinModell), findsOneWidget);
    expect(_raster(tester), ['hund19']);

    // Ein geänderter Text nimmt die gelesenen Filter mit.
    await tester.enterText(find.byType(TextField).first, 'hund');
    await tester.pump();
    expect(find.text(t.sucheSatzGelesen), findsNothing);
    await _abbauen(tester);
  });

  testWidgets('nach Text bleibt die Eingabe wörtlich', (tester) async {
    final gefragt = <String>[];
    final (sitzung, _) = await _sitzung(tester, aufnahmen, gefragt);
    final t = await _zeige(tester, sitzung);
    await tester.tap(find.text(t.sucheText));
    await tester.pumpAndSettle();

    await _suche(tester, 'hund 2019');
    expect(find.text(t.sucheSatzGelesen), findsNothing);
    // Kein Dateiname enthält „hund 2019“.
    expect(_raster(tester), isEmpty);
    expect(gefragt, isEmpty);
    await _abbauen(tester);
  });

  testWidgets('als Album gemerkt wird, was gelesen wurde', (tester) async {
    final (sitzung, db) = await _sitzung(tester, aufnahmen, []);
    final t = await _zeige(tester, sitzung);
    await _suche(tester, 'Videos 2019 mit 4 Sternen');

    await tester.tap(find.text(t.sucheAlsAlbum));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, t.albenName),
      'Gute Videos',
    );
    await tester.tap(find.text(t.albenMerken));
    await _ruhe(tester);

    final suche = (await tester.runAsync(db.gespeicherteSuchen))!.single;
    final f = db.decodeSavedSearchFilters(suche.filtersJson);
    expect(suche.name, 'Gute Videos');
    expect(f.minRating, 4);
    expect(f.mediaType, MediaTypeFilter.video);
    expect(f.startDate, DateTime(2019));
    expect(f.query, isEmpty);
    expect(f.textMode, SearchTextMode.context);
    await _abbauen(tester);
  });
}
