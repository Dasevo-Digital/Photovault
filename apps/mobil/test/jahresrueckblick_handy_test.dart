import 'dart:io';

import 'package:abgleich_ui/l10n/sync_texte.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/personen.dart';
import 'package:photo_vault_mobil/seiten/rueckblick.dart';
import 'package:photo_vault_mobil/sitzung.dart';

/// Der Jahresrückblick auf dem Telefon zum Jahresende: Höhepunkte (#686).
void main() {
  late Directory ordner;
  late AppDatabase db;
  late Sitzung sitzung;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_jahresrueckblick_');
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
    ordner.deleteSync(recursive: true);
  });

  Future<void> aufnahme(
    String id,
    DateTime wann, {
    String typ = 'IMAGE',
    String? land,
    String? ort,
  }) => db.insertAsset(
    AssetsCompanion.insert(
      id: id,
      originalFileName: '$id.jpg',
      relativePath: 'originals/$id.jpg',
      checksum: 'pruef-$id',
      type: typ,
      fileCreatedAt: wann,
      importedAt: DateTime(2026),
      locationCountry: Value(land),
      locationCity: Value(ort),
    ),
  );

  Future<void> einrichten(WidgetTester tester) async {
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    sitzung = Sitzung()
      ..db = db
      ..paths = pfade;
    // Hoch genug, dass die ganze Seite auf einmal steht.
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> zeige(WidgetTester tester, int jahr) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: const [
          ...AppTexte.localizationsDelegates,
          SyncTexte.delegate,
        ],
        supportedLocales: AppTexte.supportedLocales,
        home: Jahresrueckblick(sitzung: sitzung, jahr: jahr),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Höhepunkte (#686)', () {
    testWidgets('jede belegte Angabe als Karte', (tester) async {
      await einrichten(tester);
      // Das Vorjahr: Hamburg.
      await aufnahme(
        'alt',
        DateTime(2025, 6, 1, 12),
        land: 'Germany',
        ort: 'Hamburg',
      );
      // Zwei Fotos in Tokio am 4. März, zwei Aufnahmen in Leipzig im Juli.
      await aufnahme(
        'tokio-1',
        DateTime(2026, 3, 4, 10),
        land: 'Japan',
        ort: 'Tokyo',
      );
      await aufnahme(
        'tokio-2',
        DateTime(2026, 3, 4, 11),
        land: 'Japan',
        ort: 'Tokyo',
      );
      await aufnahme(
        'leipzig',
        DateTime(2026, 7, 14, 9),
        land: 'Germany',
        ort: 'Leipzig',
      );
      await aufnahme(
        'leipzig-film',
        DateTime(2026, 7, 14, 10),
        typ: 'VIDEO',
        land: 'Germany',
        ort: 'Leipzig',
      );
      await db
          .into(db.people)
          .insert(PeopleCompanion.insert(id: 'p1', name: 'Testkind'));
      for (final id in ['tokio-1', 'tokio-2']) {
        await db
            .into(db.faces)
            .insert(
              FacesCompanion.insert(
                id: 'g-$id',
                assetId: id,
                personId: const Value('p1'),
                boxX: 0.1,
                boxY: 0.1,
                boxW: 0.2,
                boxH: 0.2,
              ),
            );
      }
      await db
          .into(db.reisen)
          .insert(
            ReisenCompanion.insert(
              id: 'r1',
              name: 'Japanreise',
              von: DateTime(2026, 3, 3),
              bis: DateTime(2026, 3, 12),
              angelegtAm: DateTime(2026, 3, 13),
            ),
          );

      await zeige(tester, 2026);
      expect(find.text('Höhepunkte'), findsOneWidget);

      expect(find.text('Tag mit den meisten Aufnahmen'), findsOneWidget);
      expect(find.text('Mittwoch, 4. März'), findsOneWidget);
      expect(find.text('2 Fotos'), findsOneWidget);

      // Japan ist neu; Tokio sagt das Land schon, Leipzig ist ein neuer
      // Ort in einem bekannten Land. Die Länder auf Deutsch.
      expect(find.text('Zum ersten Mal in'), findsOneWidget);
      expect(find.text('Japan'), findsOneWidget);
      expect(find.text('Neue Orte: Leipzig'), findsOneWidget);

      expect(find.text('Im Vergleich zu 2025'), findsOneWidget);
      expect(find.text('2 Fotos mehr'), findsOneWidget);
      expect(find.text('2025: 1 Foto · 1 Tag'), findsOneWidget);

      expect(find.text('Am häufigsten im Bild'), findsOneWidget);
      expect(find.text('Längste Reise'), findsOneWidget);
      expect(find.textContaining('10 Tage · '), findsOneWidget);

      // Die Person öffnet ihre Seite.
      await tester.tap(find.text('Am häufigsten im Bild'));
      await tester.pumpAndSettle();
      expect(find.byType(PersonSeite), findsOneWidget);
    });

    testWidgets('nichts belegt: keine Karten, kein Abschnitt', (tester) async {
      await einrichten(tester);
      // Ein einziges Foto, kein Vorjahr, keine Orte, niemand, keine Reise.
      await aufnahme('einzeln', DateTime(2026, 5, 1, 12));
      await zeige(tester, 2026);
      expect(find.text('Dein Jahr 2026'), findsOneWidget);
      expect(find.text('Höhepunkte'), findsNothing);
      expect(find.text('Tag mit den meisten Aufnahmen'), findsNothing);
      expect(find.text('Zum ersten Mal in'), findsNothing);
      expect(find.textContaining('Im Vergleich zu'), findsNothing);
      expect(find.text('Am häufigsten im Bild'), findsNothing);
      expect(find.text('Längste Reise'), findsNothing);
    });

    testWidgets('nur der Vergleich: genau eine Karte', (tester) async {
      await einrichten(tester);
      await aufnahme('vorher-1', DateTime(2025, 2, 1, 12));
      await aufnahme('vorher-2', DateTime(2025, 2, 2, 12));
      await aufnahme('jetzt', DateTime(2026, 5, 1, 12));
      await zeige(tester, 2026);
      expect(find.text('Höhepunkte'), findsOneWidget);
      expect(find.text('1 Foto weniger'), findsOneWidget);
      expect(find.text('Tag mit den meisten Aufnahmen'), findsNothing);
      expect(find.text('Zum ersten Mal in'), findsNothing);
    });
  });
}
