import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/services/meldungsdienst.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/widgets/asset_info_sheet.dart';
import 'package:photo_vault/widgets/selection_action_bar.dart';
import 'package:provider/provider.dart';

/// **Die KI-Beschreibung kam nie dort an, wo sie gebraucht wird (#541).**
///
/// Am Rechner liess sie sich im Infoblatt ändern, aber in XMP, Export,
/// Fotobuch und Sicherung geht nur die eigene Beschreibung. Wer den Satz
/// der KI dort haben wollte, musste ihn abschreiben – Foto für Foto.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths paths;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_ki_uebernehmen_');
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
  });

  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<AssetData> lege(
    String id, {
    String? englisch,
    String? deutsch,
    String? beschreibung,
    bool gesperrt = false,
  }) async {
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: 'originals/$id.jpg',
            checksum: id,
            fileCreatedAt: DateTime(2024, 5, 1),
            importedAt: DateTime(2024, 5, 2),
            type: 'IMAGE',
            aiCaption: Value(englisch),
            aiCaptionDe: Value(deutsch),
            aiCaptionScanned: Value(englisch != null || deutsch != null),
            description: Value(beschreibung),
            isLocked: Value(gesperrt),
          ),
        );
    return (await db.assetById(id))!;
  }

  Future<String?> beschreibungVon(String id) async =>
      (await db.assetById(id))!.description;

  group('Befehl für eine Auswahl', () {
    test('füllt nur leere Beschreibungen und zählt sie', () async {
      await lege('leer', englisch: 'a dog', deutsch: 'ein Hund');
      await lege('leerzeichen', englisch: 'a cat', beschreibung: '   ');
      await lege(
        'eigen',
        englisch: 'a boat',
        deutsch: 'ein Boot',
        beschreibung: 'Unser Boot am See',
      );
      await lege('ohne_ki');
      await lege(
        'gesperrt',
        englisch: 'secret',
        deutsch: 'geheim',
        gesperrt: true,
      );

      final n = await db.fuehreAus(
        const KiBeschreibungUebernehmen([
          'leer',
          'leerzeichen',
          'eigen',
          'ohne_ki',
          'gesperrt',
        ], deutsch: true),
      );

      expect(n, 2);
      expect(await beschreibungVon('leer'), 'ein Hund');
      expect(
        await beschreibungVon('leerzeichen'),
        'a cat',
        reason: 'ohne deutsche Fassung die englische statt gar keiner',
      );
      expect(
        await beschreibungVon('eigen'),
        'Unser Boot am See',
        reason: 'vorhandene eigene Texte bleiben',
      );
      expect(await beschreibungVon('ohne_ki'), isNull);
      expect(
        await beschreibungVon('gesperrt'),
        isNull,
        reason:
            'der Klartext eines gesperrten Fotos gehört nicht in die Spalte',
      );
    });

    test('englische Oberfläche nimmt das Original', () async {
      await lege('a', englisch: 'a dog on a beach', deutsch: 'ein Hund');
      await lege('b', deutsch: 'nur deutsch');
      final n = await db.fuehreAus(
        const KiBeschreibungUebernehmen(['a', 'b'], deutsch: false),
      );
      expect(n, 2);
      expect(await beschreibungVon('a'), 'a dog on a beach');
      expect(await beschreibungVon('b'), 'nur deutsch');
    });

    test('ein zweiter Lauf ändert nichts mehr', () async {
      await lege('a', englisch: 'a dog', deutsch: 'ein Hund');
      const befehl = KiBeschreibungUebernehmen(['a'], deutsch: true);
      expect(await db.fuehreAus(befehl), 1);
      expect(await db.fuehreAus(befehl), 0);
      expect(await beschreibungVon('a'), 'ein Hund');
    });

    test('der Befehl übersteht den Weg über den Server', () async {
      const befehl = KiBeschreibungUebernehmen(['a', 'b'], deutsch: true);
      final zurueck = Befehl.ausJson(befehl.alsJson());
      expect(zurueck, isA<KiBeschreibungUebernehmen>());
      zurueck as KiBeschreibungUebernehmen;
      expect(zurueck.ids, ['a', 'b']);
      expect(zurueck.deutsch, isTrue);
    });
  });

  group('Infoblatt', () {
    Future<void> zeigeInfo(WidgetTester tester, AssetData asset) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: Scaffold(
            body: AssetInfoSheet(
              asset: asset,
              db: db,
              paths: paths,
              onUpdated: (_) {},
              onClose: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }

    /// Das Feld der eigenen Beschreibung – erkennbar am Platzhalter.
    Finder eigenesFeld() => find.ancestor(
      of: find.text('Beschreibung hinzufügen'),
      matching: find.byType(TextField),
    );

    EditableText eigenesFeldText(WidgetTester tester) => tester.widget(
      find.descendant(of: eigenesFeld(), matching: find.byType(EditableText)),
    );

    testWidgets(
      'der Knopf übernimmt die deutsche Fassung und setzt den Cursor dorthin',
      (tester) async {
        final asset = await lege(
          'a',
          englisch: 'a dog on a beach',
          deutsch: 'ein Hund am Strand',
        );
        await zeigeInfo(tester, asset);
        expect(eigenesFeld(), findsOneWidget);
        // Steuerung und Fokus bleiben dieselben Objekte, auch wenn der
        // Platzhalter danach verschwindet.
        final feld = eigenesFeldText(tester);

        final knopf = find.text('Als Beschreibung übernehmen');
        await tester.ensureVisible(knopf);
        await tester.tap(knopf);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(await beschreibungVon('a'), 'ein Hund am Strand');
        expect(feld.controller.text, 'ein Hund am Strand');
        expect(
          feld.focusNode.hasFocus,
          isTrue,
          reason: 'zum Anpassen gleich dort weiterschreiben',
        );
        expect(
          feld.controller.selection,
          const TextSelection.collapsed(offset: 'ein Hund am Strand'.length),
        );
        expect(
          (await db.assetById('a'))!.aiCaptionDe,
          'ein Hund am Strand',
          reason: 'die KI-Fassung bleibt daneben stehen',
        );
      },
    );

    testWidgets('eine eigene Beschreibung wird nur nach Rückfrage ersetzt', (
      tester,
    ) async {
      final asset = await lege(
        'a',
        englisch: 'a dog',
        deutsch: 'ein Hund',
        beschreibung: 'Bello im Garten',
      );
      await zeigeInfo(tester, asset);

      final knopf = find.text('Als Beschreibung übernehmen');
      await tester.ensureVisible(knopf);
      await tester.tap(knopf);
      await tester.pumpAndSettle();
      expect(find.text('Eigene Beschreibung ersetzen?'), findsOneWidget);
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(await beschreibungVon('a'), 'Bello im Garten');

      await tester.tap(knopf);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Ersetzen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(await beschreibungVon('a'), 'ein Hund');
    });

    testWidgets('das KI-Feld zeigt, dass es sich ändern lässt', (tester) async {
      final asset = await lege('a', englisch: 'a dog', deutsch: 'ein Hund');
      await zeigeInfo(tester, asset);

      // Der Stift mit Erklärung sitzt im KI-Feld selbst.
      final stift = find.byTooltip('Bearbeitbar – hineinklicken und ändern');
      expect(stift, findsOneWidget);
      expect(
        find.descendant(of: stift, matching: find.byIcon(Icons.edit_outlined)),
        findsOneWidget,
      );

      final kiFeld = tester.widget<TextField>(
        find.ancestor(of: stift, matching: find.byType(TextField)),
      );
      expect(kiFeld.decoration?.filled, isTrue);
      expect(kiFeld.decoration?.border, isA<OutlineInputBorder>());
    });
  });

  testWidgets('Sammelbearbeitung: übernehmen, wo nichts steht, und zurück', (
    tester,
  ) async {
    await lege('a', englisch: 'a dog', deutsch: 'ein Hund');
    await lege(
      'b',
      englisch: 'a cat',
      deutsch: 'eine Katze',
      beschreibung: 'Mimi',
    );
    // Der Meldungsdienst ist ein Einzelstück: Was ein Test stehen lässt,
    // sähe der nächste.
    melde.verlaufLeeren();
    addTearDown(melde.verlaufLeeren);
    final library = LibraryState()
      ..db = db
      ..paths = paths;
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        locale: const Locale('de'),
        home: ChangeNotifierProvider<LibraryState>.value(
          value: library,
          child: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    runBatchEditMetadataDialog(context, library, ['a', 'b']),
                child: const Text('auf'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('auf'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final haken = find.widgetWithText(
      CheckboxListTile,
      'Wo keine Beschreibung steht, die KI-Beschreibung übernehmen',
    );
    await tester.ensureVisible(haken);
    await tester.tap(haken);
    await tester.pump();
    final feld = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Beschreibung (überschreibt bestehende)'),
    );
    expect(
      feld.enabled,
      isFalse,
      reason: 'ein Text für alle und die KI je Foto schlössen sich aus',
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(await beschreibungVon('a'), 'ein Hund');
    expect(await beschreibungVon('b'), 'Mimi');

    final meldung = melde.sichtbare.single;
    expect(meldung.text, 'KI-Beschreibung für 1 Foto übernommen');
    meldung.aktion!.beiDruck();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(await beschreibungVon('a'), anyOf(isNull, isEmpty));
    expect(await beschreibungVon('b'), 'Mimi');
  });
}
