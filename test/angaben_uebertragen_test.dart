import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/services/angaben_uebertragen.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/widgets/selection_action_bar.dart';

/// „Angaben übertragen“ (#511): Bewertung, Farbe, Favorit, Schlagwörter,
/// Beschreibung, Datum und Ort eines Fotos auf eine Auswahl – und alles
/// je Foto wieder zurück.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState library;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_angaben_');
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

  Future<void> foto(
    String id, {
    int sterne = 0,
    String? farbe,
    bool favorit = false,
    String? text,
    double? breite,
    double? laenge,
    String? stadt,
    String? land,
  }) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.JPG',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2024, 5, 1),
          importedAt: DateTime(2026),
          rating: Value(sterne),
          colorLabel: Value(farbe),
          isFavorite: Value(favorit),
          description: Value(text),
          latitude: Value(breite),
          longitude: Value(laenge),
          locationCity: Value(stadt),
          locationCountry: Value(land),
        ),
      );

  Future<AssetData> zeile(String id) async => (await db.assetById(id))!;

  Future<void> quelle() async {
    await foto(
      'q',
      sterne: 4,
      farbe: 'green',
      favorit: true,
      text: 'Sommerfest',
      breite: 52.37,
      laenge: 9.73,
      stadt: 'Hannover',
      land: 'Germany',
    );
    await db.fuehreAus(const SchlagwortAnheften(['q'], 'Familie'));
    await db.fuehreAus(const SchlagwortAnheften(['q'], 'Garten'));
    await db.fuehreAus(
      const SchlagwortAnheften(['q'], 'Baum', quelle: Tagquelle.ki),
    );
  }

  test('kopiert werden die von Hand vergebenen Schlagwörter, nicht die '
      'der Bilderkennung', () async {
    await quelle();
    final k = (await KopierteAngaben.von(db, 'q'))!;
    expect(k.schlagwoerter, ['Familie', 'Garten']);
    expect(k.bewertung, 4);
    expect(k.stadt, 'Hannover');
    expect(k.verfuegbar, Angabe.values.toSet());
    expect(
      k.vorauswahl.contains(Angabe.datum),
      isFalse,
      reason: 'allen denselben Zeitpunkt zu geben ist selten gewollt',
    );
  });

  test(
    'ohne Ort, Text und Schlagwörter gibt es sie nicht zu übertragen',
    () async {
      await foto('leer');
      final k = (await KopierteAngaben.von(db, 'leer'))!;
      expect(k.verfuegbar, {
        Angabe.bewertung,
        Angabe.farbe,
        Angabe.favorit,
        Angabe.datum,
      });
    },
  );

  test('nur das Gewählte geht über, Schlagwörter kommen hinzu, und '
      'Rückgängig stellt jedes Foto für sich wieder her', () async {
    await quelle();
    await foto(
      'a',
      sterne: 5,
      farbe: 'red',
      text: 'eigener Text',
      breite: 48.1,
      laenge: 11.5,
      stadt: 'München',
      land: 'Germany',
    );
    await foto('b');
    await db.fuehreAus(const SchlagwortAnheften(['a'], 'Urlaub'));
    final k = (await KopierteAngaben.von(db, 'q'))!;

    final zurueck = await uebertrageAngaben(
      library,
      k,
      ['a', 'b'],
      {Angabe.bewertung, Angabe.schlagwoerter, Angabe.ort},
    );

    for (final id in ['a', 'b']) {
      final z = await zeile(id);
      expect(z.rating, 4, reason: id);
      expect(z.latitude, closeTo(52.37, 1e-9), reason: id);
      expect(z.locationCity, 'Hannover', reason: id);
      expect(
        await db.handSchlagwoerter(id),
        containsAll(['Familie', 'Garten']),
      );
    }
    expect((await zeile('a')).colorLabel, 'red', reason: 'nicht gewählt');
    expect((await zeile('a')).description, 'eigener Text');
    expect(await db.handSchlagwoerter('a'), contains('Urlaub'));
    expect(await db.handSchlagwoerter('b'), isNot(contains('Baum')));

    await zurueck();
    final a = await zeile('a');
    expect(a.rating, 5);
    expect(a.locationCity, 'München');
    expect(a.latitude, closeTo(48.1, 1e-9));
    expect(await db.handSchlagwoerter('a'), ['Urlaub']);
    final b = await zeile('b');
    expect(b.rating, 0);
    expect(b.latitude, isNull);
    expect(b.locationCity, isNull);
    expect(await db.handSchlagwoerter('b'), isEmpty);
  });

  test('Beschreibung, Farbe und Favorit, und wieder zurück', () async {
    await quelle();
    await foto('a', text: 'alt');
    await foto('b');
    final k = (await KopierteAngaben.von(db, 'q'))!;
    final zurueck = await uebertrageAngaben(
      library,
      k,
      ['a', 'b'],
      {Angabe.beschreibung, Angabe.farbe, Angabe.favorit},
    );
    expect((await zeile('b')).description, 'Sommerfest');
    expect((await zeile('b')).colorLabel, 'green');
    expect((await zeile('b')).isFavorite, isTrue);
    await zurueck();
    expect((await zeile('a')).description, 'alt');
    expect((await zeile('b')).description ?? '', '');
    expect((await zeile('b')).isFavorite, isFalse);
  });

  testWidgets('der Dialog kreuzt alles ausser dem Datum an und graut '
      'Fehlendes aus', (tester) async {
    final k = KopierteAngaben(
      quelleId: 'q',
      dateiname: 'IMG_1.JPG',
      bewertung: 3,
      farbe: null,
      favorit: false,
      schlagwoerter: [],
      beschreibung: null,
      zeitpunkt: _zeit,
      breite: null,
      laenge: null,
      land: null,
      region: null,
      stadt: null,
    );
    Set<Angabe>? ergebnis;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => ergebnis = await showDialog<Set<Angabe>>(
              context: context,
              builder: (_) => AngabenDialog(angaben: k, anzahl: 3),
            ),
            child: const Text('auf'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('auf'));
    await tester.pumpAndSettle();
    expect(find.textContaining('„IMG_1.JPG“ auf 3 Fotos'), findsOneWidget);
    final ort = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Ort'),
    );
    expect(ort.onChanged, isNull);
    final datum = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Aufnahmezeit'),
    );
    expect(datum.value, isFalse);
    await tester.tap(find.text('Übertragen'));
    await tester.pumpAndSettle();
    expect(ergebnis, {Angabe.bewertung, Angabe.farbe, Angabe.favorit});
  });
}

final _zeit = DateTime(2024, 5, 1, 14, 30);
