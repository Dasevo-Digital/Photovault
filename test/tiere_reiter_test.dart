import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/embedding_codec.dart';
import 'package:kern/services/modell_halter.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/tiererkennung.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/tiere_screen.dart';
import 'package:photo_vault/state/library_state.dart';

/// Der Reiter „Tiere“ (#542): was er ohne Modell, mit offenen Fotos und
/// mit Funden zeigt – und dass Bestätigen und Benennen wirklich in der
/// Datenbank ankommen.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState library;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_tiere_reiter_');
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

  void mitModell() => library.modelle.tierHalter = ModellHalter<Tiererkennung>(
    name: 'Tiere',
    installiert: true,
    laden: () async => throw StateError('im Test wird nichts geladen'),
    entsorgen: (_) async {},
  );

  Future<void> aufnahme(String id) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'c_$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2026, 1, 1),
          importedAt: DateTime(2026, 1, 1),
        ),
      );

  /// Ein Vektor, der in Richtung [achse] zeigt, mit etwas [abweichung]
  /// auf der nächsten Achse.
  Uint8List vektor(int achse, [double abweichung = 0]) {
    final v = Float32List(8);
    v[achse] = 1;
    v[(achse + 1) % 8] = abweichung;
    return blobFromEmbeddingFloats(v);
  }

  Future<void> fund(String id, Uint8List einbettung, {String? tierId}) async {
    await aufnahme('a_$id');
    await db.legeTierfundeAn([
      TierfundeCompanion.insert(
        id: id,
        assetId: 'a_$id',
        art: 'hund',
        sicherheit: 0.9,
        boxX: 0.1,
        boxY: 0.1,
        boxW: 0.5,
        boxH: 0.5,
        einbettung: Value(einbettung),
      ),
    ]);
    if (tierId != null) await db.tierfundeZuordnen([id], tierId);
  }

  Future<void> takte(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Future<void> zeige(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(body: TierUebersicht(library: library)),
      ),
    );
    await takte(tester);
  }

  Future<void> abbauen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets('ohne Modell sagt der Reiter das, ohne Knopf', (tester) async {
    await tester.runAsync(() async {
      await aufnahme('a1');
      await zeige(tester);
      expect(find.textContaining('Ohne das Modell'), findsOneWidget);
      expect(find.text('Jetzt suchen'), findsNothing);
      await abbauen(tester);
    });
  });

  testWidgets('mit Modell: offene Fotos und der Knopf', (tester) async {
    await tester.runAsync(() async {
      mitModell();
      await aufnahme('a1');
      await aufnahme('a2');
      await zeige(tester);
      expect(
        find.text('2 Fotos sind noch nicht nach Tieren durchsucht.'),
        findsOneWidget,
      );
      expect(find.text('Jetzt suchen'), findsOneWidget);
      await abbauen(tester);
    });
  });

  testWidgets('ein ähnlicher Fund wird als Frage gestellt und lässt sich '
      'bestätigen', (tester) async {
    await tester.runAsync(() async {
      await db.tierAnlegen('bello', 'Bello', art: 'hund');
      await fund('f1', vektor(0), tierId: 'bello');
      await fund('f2', vektor(0, 0.1), tierId: 'bello');
      await fund('neu', vektor(0, 0.2));
      await fund('fremd', vektor(4));
      await zeige(tester);

      expect(find.text('Bello'), findsOneWidget);
      expect(find.text('2 Fotos'), findsOneWidget);
      expect(find.text('Ist das Bello?'), findsOneWidget);
      // Der fremde Fund ist allein und ohne Vorschlag.
      expect(find.text('Weitere ohne Namen'), findsOneWidget);

      await tester.tap(find.text('Alle bestätigen'));
      await takte(tester);
      final funde = {
        for (final f in await db.sichtbareTierfunde()) f.id: f.tierId,
      };
      expect(funde['neu'], 'bello');
      expect(funde['fremd'], isNull);
      expect(find.text('Ist das Bello?'), findsNothing);
      expect(find.text('3 Fotos'), findsOneWidget);
      await abbauen(tester);
    });
  });

  testWidgets('eine Gruppe ohne Namen wird mit einem neuen Namen benannt', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await fund('m1', vektor(2));
      await fund('m2', vektor(2, 0.05));
      await zeige(tester);
      expect(find.text('Ähnliche ohne Namen'), findsOneWidget);

      await tester.tap(find.text('Benennen …'));
      await takte(tester);
      expect(find.text('Wer ist das?'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Mimi');
      await tester.tap(find.text('Übernehmen'));
      await takte(tester);

      final tiere = await db.alleTiere();
      expect([for (final t in tiere) t.name], ['Mimi']);
      final funde = await db.sichtbareTierfunde();
      expect({for (final f in funde) f.tierId}, {tiere.single.id});
      expect(find.text('Mimi'), findsOneWidget);
      expect(find.text('Ähnliche ohne Namen'), findsNothing);
      await abbauen(tester);
    });
  });
}
