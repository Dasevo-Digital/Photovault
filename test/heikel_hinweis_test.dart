import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/heikle_fotos.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/widgets/heikel_hinweis.dart';

final t = lookupAppTexte(const Locale('de'));

/// Heikle Fotos vor dem Teilen am Rechner (#727): der Dialog, und was nach
/// jeder Wahl geteilt wird – mit erfundenen Vektoren, ohne Modell.
void main() {
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState bib;
  late List<AssetData> aufnahmen;

  final pruefung = Heikelpruefung([
    (
      heikel: [
        Float32List.fromList([1, 0, 0]),
      ],
      neutral: [
        Float32List.fromList([0, 1, 0]),
      ],
    ),
  ]);

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_heikel_');
    db = AppDatabase(NativeDatabase.memory());
    final pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    bib = LibraryState()
      ..db = db
      ..paths = pfade
      ..backupService = BackupService(db, pfade);
    for (final (id, v) in [
      ('a', [0.25, 0.35, 0.9]),
      ('b', [0.35, 0.25, 0.9]),
    ]) {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: 'pruef-$id',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2025, 7, 1),
              importedAt: DateTime(2026),
            ),
          );
      await db.saveEmbedding(id, Float32List.fromList(v));
    }
    aufnahmen = [(await db.assetById('a'))!, (await db.assetById('b'))!];
  });

  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  /// Öffnet die Prüfung und tippt [wahl]; gibt zurück, was geteilt würde.
  Future<Heikelergebnis?> teile(
    WidgetTester tester,
    String? wahl, {
    Heikelpruefung? mit,
  }) async {
    Heikelergebnis? ergebnis;
    var fertig = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                ergebnis = await heikleVorDemTeilen(
                  context,
                  bib,
                  aufnahmen,
                  pruefung: mit,
                );
                fertig = true;
              },
              child: const Text('teilen'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('teilen'));
    for (var i = 0; i < 5 && !fertig; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    if (wahl != null) {
      expect(find.text(t.heikelTitel), findsOneWidget);
      expect(find.text(t.heikelText(1)), findsOneWidget);
      await tester.tap(find.text(wahl));
      for (var i = 0; i < 5 && !fertig; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
    }
    expect(fertig, isTrue);
    return ergebnis;
  }

  testWidgets('„Weglassen“: nur das harmlose Foto geht hinaus', (tester) async {
    final r = await teile(tester, t.heikelWeglassen, mit: pruefung);
    expect([for (final a in r!.assets) a.id], ['a']);
    await tester.runAsync(r.geteilt);
    expect(await db.trotzdemGeteilteUnter(['a', 'b']), isEmpty);
  });

  testWidgets('„Trotzdem teilen“: alles, und nach dem Teilen keine Frage '
      'mehr', (tester) async {
    final r = await teile(tester, t.heikelTrotzdem, mit: pruefung);
    expect([for (final a in r!.assets) a.id], ['a', 'b']);
    // Gemerkt erst, wenn das Paket bzw. die Weitergabe steht.
    expect(await db.trotzdemGeteilteUnter(['a', 'b']), isEmpty);
    await tester.runAsync(r.geteilt);
    expect(await db.trotzdemGeteilteUnter(['a', 'b']), {'b'});
    // Beim nächsten Teilen kein Dialog.
    final wieder = await teile(tester, null, mit: pruefung);
    expect([for (final a in wieder!.assets) a.id], ['a', 'b']);
  });

  testWidgets('„Trotzdem teilen“, dann abgebrochen: beim nächsten Mal wieder '
      'gefragt', (tester) async {
    // Etwa die Passphrase nicht gesetzt: geteilt() kommt nie.
    await teile(tester, t.heikelTrotzdem, mit: pruefung);
    expect(await db.trotzdemGeteilteUnter(['a', 'b']), isEmpty);
    final wieder = await teile(tester, t.heikelWeglassen, mit: pruefung);
    expect([for (final a in wieder!.assets) a.id], ['a']);
  });

  testWidgets('abgebrochen: nichts wird geteilt', (tester) async {
    expect(await teile(tester, t.allgAbbrechen, mit: pruefung), isNull);
  });

  testWidgets('ohne Textmodell wird ohne Frage geteilt wie bisher', (
    tester,
  ) async {
    final r = await teile(tester, null);
    expect([for (final a in r!.assets) a.id], ['a', 'b']);
  });
}
