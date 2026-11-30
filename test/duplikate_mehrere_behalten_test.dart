import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/clip_service.dart';
import 'package:kern/services/duplicate_selection.dart';
import 'package:kern/services/modell_halter.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/duplicates_screen.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/services/meldungsdienst.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';
import 'package:photo_vault/widgets/meldungsfenster.dart';

/// Mehr als ein Foto einer Duplikatgruppe behalten (#514). Bisher behielt
/// „Behalten“ genau dieses eine und legte alle anderen in den Papierkorb –
/// wer zwei Fassungen behalten wollte, etwa zwei Ausschnitte, kam nur über
/// „Keine Duplikate“ und das Löschen von Hand ans Ziel.
void main() {
  AssetData foto(
    String id, {
    int breite = 4000,
    bool favorit = false,
    int sterne = 0,
    int tag = 1,
  }) => AssetData(
    id: id,
    originalFileName: '$id.jpg',
    relativePath: 'originals/$id.jpg',
    checksum: id,
    type: 'IMAGE',
    fileSizeBytes: 1000,
    fileCreatedAt: DateTime(2024, 5, tag),
    importedAt: DateTime(2024, 6),
    isFavorite: favorit,
    rating: sterne,
    widthPx: breite,
    heightPx: 3000,
    isTrashed: false,
    isLocked: false,
    backedUp: false,
    autoBackedUp: false,
    facesScanned: false,
    ocrScanned: false,
    aiCaptionScanned: false,
    aiTagsScanned: false,
    isStackCover: false,
    aiCaptionEdited: false,
    faceScanExcluded: false,
    gpsGeprueft: false,
    datumGeschaetzt: false,
    datumGeprueft: false,
    ortGeerbt: false,
    videobilderGeprueft: false,
    transkriptGeprueft: false,
    isArchived: false,
  );

  group('Regeln', () {
    test('der Vorschlag ist das beste Foto, bei mehreren ausgezeichneten '
        'alle ausgezeichneten', () {
      expect(vorgeschlageneAuswahl([foto('a', breite: 2000), foto('b')]), {
        'b',
      });
      expect(
        vorgeschlageneAuswahl([
          foto('a', favorit: true),
          foto('b', sterne: 3),
          foto('c'),
        ]),
        {'a', 'b'},
      );
    });

    test('der Plan behält die Auswahl, führt auf das beste davon zusammen '
        'und ohne Auswahl gibt es keinen', () {
      final gruppe = [foto('a', breite: 2000), foto('b'), foto('c', tag: 2)];
      final plan = aufraeumplan(gruppe, {'a', 'c'})!;
      expect(plan.weg, ['b']);
      expect(plan.behaltenId, 'c', reason: 'volle Auflösung vor der kleinen');
      expect(plan.alleBehalten, ['a', 'c']);
      expect(aufraeumplan(gruppe, {}), isNull);
      expect(
        aufraeumplan(gruppe, {'x'}),
        isNull,
        reason: 'nicht in der Gruppe',
      );
      expect(aufraeumplan(gruppe, {'a', 'b', 'c'})!.weg, isEmpty);
    });
  });

  group('Ansicht', () {
    late Directory tempRoot;
    late AppDatabase db;
    late LibraryState library;

    setUp(() async {
      tempRoot = Directory.systemTemp.createTempSync('pv_dupl_mehrere_');
      db = AppDatabase(NativeDatabase.memory());
      final paths = await StoragePaths.forTesting(
        Directory(p.join(tempRoot.path, 'lib')),
      );
      library = LibraryState()
        ..db = db
        ..paths = paths
        ..backupService = BackupService(db, paths)
        ..clipBildHalter = ModellHalter<ClipService>(
          name: 'CLIP-Bild',
          installiert: true,
          laden: () async => throw StateError('im Test wird nichts geladen'),
          entsorgen: (_) async {},
        );
    });

    tearDown(() async {
      await db.close();
      tempRoot.deleteSync(recursive: true);
      melde.verlaufLeeren();
    });

    Float32List vektor(double kippe) {
      final v = Float32List(512);
      v[0] = 1.0;
      v[1] = kippe;
      return v;
    }

    /// Drei fast gleiche Fotos; „c“ hat die meisten Pixel und ist damit
    /// der Vorschlag.
    Future<void> legeGruppe() async {
      for (final (id, kippe, breite) in [
        ('a', 0.01, 3000),
        ('b', 0.02, 3000),
        ('c', 0.015, 4000),
      ]) {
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
                widthPx: Value(breite),
                heightPx: const Value(3000),
                thumbnailRelativePath: Value('thumbs/$id.jpg'),
              ),
            );
        await db.saveEmbedding(id, vektor(kippe));
      }
    }

    Future<void> zeige(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          theme: buildDarkTheme(),
          builder: (context, kind) => mitMeldungen(kind),
          home: DuplicatesScreen(library: library),
        ),
      );
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) return;
      }
      fail('der Durchlauf kam nicht zum Ende');
    }

    Future<void> warte(WidgetTester tester) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<Set<String>> imPapierkorb() async => {
      for (final a in await db.assetsByIds(['a', 'b', 'c']))
        if (a.isTrashed) a.id,
    };

    /// Der „Behalten“-Schalter unter dem Foto [id] (die Kacheln stehen in
    /// der Reihenfolge der Gruppe).
    Finder behalten(int index) => find.text('Behalten').at(index);

    testWidgets('zwei behalten: eines geht in den Papierkorb, die beiden '
        'gelten danach nicht mehr als Duplikate', (tester) async {
      await legeGruppe();
      await zeige(tester);
      // Vorgeschlagen ist eines, also gehen zwei.
      expect(find.text('2 in den Papierkorb'), findsOneWidget);

      final reihenfolge = [
        for (final e in find.textContaining('.jpg').evaluate())
          (e.widget as Text).data!,
      ];
      final b = reihenfolge.indexOf('b.jpg');
      await tester.tap(behalten(b));
      await tester.pump();
      expect(find.text('1 in den Papierkorb'), findsOneWidget);

      await tester.tap(find.text('1 in den Papierkorb'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('2 Fotos behalten und 1 in den Papierkorb'),
        findsOneWidget,
      );
      await tester.tap(find.text('In den Papierkorb'));
      await warte(tester);

      expect(await imPapierkorb(), {'a'});
      expect(await db.zaehleDuplikatAusnahmen(), 1, reason: 'b und c');
      expect(find.text('Keine Gruppen gefunden'), findsOneWidget);
      library.clearEmbeddingCaches();
    });

    testWidgets('alle gewählt heisst „Alle behalten“ und nimmt die Gruppe '
        'aus', (tester) async {
      await legeGruppe();
      await zeige(tester);
      final reihenfolge = [
        for (final e in find.textContaining('.jpg').evaluate())
          (e.widget as Text).data!,
      ];
      for (final id in ['a', 'b']) {
        await tester.tap(behalten(reihenfolge.indexOf('$id.jpg')));
        await tester.pump();
      }
      await tester.tap(find.text('Alle behalten'));
      await warte(tester);

      expect(await imPapierkorb(), isEmpty);
      expect(await db.zaehleDuplikatAusnahmen(), 3);
      library.clearEmbeddingCaches();
    });

    testWidgets('ohne Auswahl lässt sich nichts aufräumen, und „Kopien in den '
        'Papierkorb“ folgt der Auswahl', (tester) async {
      await legeGruppe();
      await zeige(tester);
      expect(find.text('2 Kopien in den Papierkorb'), findsOneWidget);
      final reihenfolge = [
        for (final e in find.textContaining('.jpg').evaluate())
          (e.widget as Text).data!,
      ];
      // Den Vorschlag abwählen: nichts mehr gewählt.
      await tester.tap(behalten(reihenfolge.indexOf('c.jpg')));
      await tester.pump();
      final knopf = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('3 in den Papierkorb'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(knopf.onPressed, isNull);
      expect(find.text('2 Kopien in den Papierkorb'), findsNothing);
      expect(find.text('3 Kopien in den Papierkorb'), findsNothing);

      // a und c behalten: Der Knopf oben räumt nur b weg.
      await tester.tap(behalten(reihenfolge.indexOf('a.jpg')));
      await tester.tap(behalten(reihenfolge.indexOf('c.jpg')));
      await tester.pump();
      await tester.tap(find.text('1 Kopie in den Papierkorb'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('In den Papierkorb').last);
      await warte(tester);
      expect(await imPapierkorb(), {'b'});
      expect(await db.zaehleDuplikatAusnahmen(), 1);
      library.clearEmbeddingCaches();
    });
  });
}
