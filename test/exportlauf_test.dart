import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/services/export_service.dart';
import 'package:photo_vault/services/exportlauf.dart';
import 'package:photo_vault/services/meldungsdienst.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/widgets/exportlauf_dialog.dart';

/// Export vieler Fotos (#659): Er lief Foto für Foto, und das Fenster dazu
/// hatte keinen Abbrechen-Knopf. Jetzt laufen einige nebeneinander, und
/// ein Abbruch hinterlässt keine halbe Datei.
void main() {
  late Directory temp;
  late AppDatabase db;
  late StoragePaths paths;
  late ImportService importe;
  late Directory ziel;

  setUp(() async {
    temp = Directory.systemTemp.createTempSync('pv_exportlauf_');
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(
      Directory(p.join(temp.path, 'bibliothek')),
    );
    importe = ImportService(db, paths);
    ziel = Directory(p.join(temp.path, 'ziel'))..createSync();
  });

  tearDown(() async {
    await db.close();
    temp.deleteSync(recursive: true);
  });

  /// [anzahl] Fotos, alle unter demselben Namen, jedes mit eigenem Inhalt.
  Future<(List<AssetData>, Set<String>)> gleichnamige(int anzahl) async {
    final assets = <AssetData>[];
    final inhalte = <String>{};
    for (var i = 0; i < anzahl; i++) {
      final inhalt = [1, 2, 3, i];
      inhalte.add(inhalt.join(','));
      final quelle = File(p.join(temp.path, 'karte$i', 'IMG_0001.JPG'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(inhalt);
      final r = await importe.importFile(quelle.path);
      expect(r.outcome, ImportOutcome.imported);
      assets.add((await db.assetById(r.assetId!))!);
    }
    return (assets, inhalte);
  }

  List<String> namen(String endung) => [
    for (final f in ziel.listSync())
      if (p.extension(f.path) == endung) p.basename(f.path),
  ]..sort();

  /// Was im Zielordner liegt, ist ganz: jede Datei der Inhalt genau einer
  /// Quelle, jede mit ihrer Beilage, und keine Zwischendatei.
  void allesGanz(Set<String> inhalte, int anzahl) {
    final fotos = namen('.JPG');
    expect(fotos, hasLength(anzahl));
    expect(namen('.xmp'), hasLength(anzahl));
    expect(namen('.tmp'), isEmpty, reason: 'keine halbe Datei');
    expect(
      ziel.listSync().where((f) => p.basename(f.path).startsWith('.')),
      isEmpty,
    );
    final gelesen = {
      for (final f in fotos)
        File(p.join(ziel.path, f)).readAsBytesSync().join(','),
    };
    expect(gelesen, hasLength(anzahl), reason: 'nichts überschrieben');
    expect(inhalte.containsAll(gelesen), isTrue);
    for (final f in fotos) {
      expect(
        File(p.join(ziel.path, p.setExtension(f, '.xmp'))).existsSync(),
        isTrue,
        reason: 'Beilage zu $f',
      );
    }
  }

  // Ob ein Name frei ist, prüfte der Export, bevor er schrieb. Laufen
  // mehrere nebeneinander, fanden zwei gleichnamige denselben freien Namen.
  test(
    '20 gleichnamige Fotos nebeneinander ergeben 20 Dateien samt Beilagen',
    () async {
      final (assets, inhalte) = await gleichnamige(20);
      final bilanz = await Exportlauf(
        ExportService(paths),
        ziel.path,
        nebeneinander: 4,
      ).laufe(assets);

      expect(bilanz.exportiert, 20);
      expect(bilanz.abgebrochen, isFalse);
      // Für „Zuletzt geteilt“ (#764): alle, in der Reihenfolge des Laufs,
      // auch wenn sie nebeneinander in anderer fertig wurden.
      expect(bilanz.exportierteIds, [for (final a in assets) a.id]);
      allesGanz(inhalte, 20);
      expect(namen('.JPG'), [
        'IMG_0001 (1).JPG',
        'IMG_0001 (10).JPG',
        'IMG_0001 (11).JPG',
        'IMG_0001 (12).JPG',
        'IMG_0001 (13).JPG',
        'IMG_0001 (14).JPG',
        'IMG_0001 (15).JPG',
        'IMG_0001 (16).JPG',
        'IMG_0001 (17).JPG',
        'IMG_0001 (18).JPG',
        'IMG_0001 (19).JPG',
        'IMG_0001 (2).JPG',
        'IMG_0001 (3).JPG',
        'IMG_0001 (4).JPG',
        'IMG_0001 (5).JPG',
        'IMG_0001 (6).JPG',
        'IMG_0001 (7).JPG',
        'IMG_0001 (8).JPG',
        'IMG_0001 (9).JPG',
        'IMG_0001.JPG',
      ]);
    },
  );

  test('Abbruch nach dem fünften: fünf ganze Dateien, sonst nichts', () async {
    final (assets, inhalte) = await gleichnamige(10);
    final lauf = Exportlauf(ExportService(paths), ziel.path, nebeneinander: 1);
    final bilanz = await lauf.laufe(
      assets,
      fortschritt: (n) {
        if (n == 5) lauf.abbrechen();
      },
    );
    expect(bilanz.abgebrochen, isTrue);
    expect(bilanz.exportiert, 5);
    expect(bilanz.exportierteIds, [for (final a in assets.take(5)) a.id]);
    allesGanz(inhalte, 5);
  });

  test('Abbruch mit mehreren nebeneinander: was da liegt, ist ganz', () async {
    final (assets, inhalte) = await gleichnamige(12);
    final lauf = Exportlauf(ExportService(paths), ziel.path, nebeneinander: 4);
    final bilanz = await lauf.laufe(
      assets,
      fortschritt: (n) {
        if (n == 5) lauf.abbrechen();
      },
    );
    expect(bilanz.abgebrochen, isTrue);
    expect(bilanz.exportiert, inInclusiveRange(5, 8));
    allesGanz(inhalte, bilanz.exportiert);
  });

  // Wer mitten im Schreiben abbricht, findet keine halbe Datei: Sie
  // entsteht unter einem Zwischennamen und heisst erst ganz geschrieben
  // wie das Ergebnis.
  test(
    'ein Foto, das beim Abbruch in Arbeit war, hinterlässt nichts',
    () async {
      final (assets, _) = await gleichnamige(1);
      var gefragt = 0;
      // Erst beim dritten Mal – nach dem Schreiben, vor dem Umbenennen.
      await expectLater(
        ExportService(paths).exportAsset(
          assets.single,
          ziel.path,
          abgebrochen: () => ++gefragt > 2,
        ),
        throwsA(isA<ExportAbgebrochen>()),
      );
      expect(gefragt, 3);
      expect(ziel.listSync(), isEmpty);
    },
  );

  // Das Fenster hatte keinen Knopf: Wer versehentlich ein paar tausend
  // Fotos exportierte, konnte nur die App beenden.
  testWidgets('das Fenster bricht ab und sagt, was vollständig ankam', (
    t,
  ) async {
    final (assets, _) = (await t.runAsync(() => gleichnamige(8)))!;
    final library = LibraryState()
      ..db = db
      ..paths = paths;
    late BuildContext kontext;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        supportedLocales: AppTexte.supportedLocales,
        localizationsDelegates: AppTexte.localizationsDelegates,
        home: Builder(
          builder: (c) {
            kontext = c;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final vorher = melde.verlauf.length;
    var fertig = false;
    unawaited(
      exportiereMitFortschritt(
        kontext,
        library,
        assets,
        ziel.path,
      ).then((_) => fertig = true),
    );
    await t.pump();
    expect(find.textContaining('Exportiere'), findsOneWidget);
    await t.tap(find.text('Abbrechen'));
    await t.pump();
    expect(find.textContaining('Wird abgebrochen'), findsOneWidget);
    // Die Dateien schreibt das Betriebssystem, ausserhalb der virtuellen
    // Testuhr: auf das Ende warten statt eine feste Zeit.
    for (var i = 0; i < 300 && !fertig; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await t.pump();
    }
    expect(fertig, isTrue);
    expect(find.byType(AlertDialog), findsNothing);
    final meldung = melde.verlauf.first;
    expect(melde.verlauf.length, vorher + 1);
    expect(meldung.art, Meldungsart.warnung);
    expect(meldung.text, startsWith('Export abgebrochen: '));
    expect(namen('.tmp'), isEmpty);
    expect(namen('.JPG').length, lessThan(8));
    library.dispose();
  });
}
