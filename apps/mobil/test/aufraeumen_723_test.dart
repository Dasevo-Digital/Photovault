import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/aufraeumen.dart';
import 'package:photo_vault_mobil/sitzung.dart';

import 'hilfen/kopie.dart';

/// #723 auf dem Telefon: dieselben Listen wie am Rechner, dieselben
/// Befehle – und der Papierkorb erst nach der Rückfrage.
void main() {
  Future<(Sitzung, AppDatabase, List<Befehl<Object?>>)> sitzung(
    WidgetTester tester,
  ) async {
    final ordner = Directory.systemTemp.createTempSync('pv_aufraeumen_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final db = testkopie();
    addTearDown(db.close);
    await tester.runAsync(() async {
      for (var i = 0; i < 3; i++) {
        await db.insertAsset(
          AssetsCompanion.insert(
            id: 's$i',
            originalFileName: 'Screenshot_$i.png',
            relativePath: 'originals/Screenshot_$i.png',
            checksum: 'pruef-$i',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2026, 6, 1, 12, i),
            importedAt: DateTime(2026),
            fileSizeBytes: Value(1024 * 1024 * (i + 1)),
          ),
        );
      }
    });
    final befehle = <Befehl<Object?>>[];
    db.befehlsbeobachter.add((b, _) => befehle.add(b));
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    return (
      Sitzung()
        ..db = db
        ..paths = pfade,
      db,
      befehle,
    );
  }

  Future<void> ruhe(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('durchsehen: behalten, Archiv, Papierkorb nach Rückfrage', (
    tester,
  ) async {
    final t = lookupAppTexte(const Locale('de'));
    final (s, db, befehle) = await sitzung(tester);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(body: Aufraeumen(sitzung: s)),
      ),
    );
    await ruhe(tester);
    expect(find.text(t.aufrAnzahl(3, '6.0 MB')), findsOneWidget);
    await tester.tap(find.text(t.aufrListeBildschirmfotos));
    await ruhe(tester);

    // Neueste zuerst: s2, s1, s0.
    await tester.tap(find.text(t.aufrBehalten));
    await ruhe(tester);
    await tester.tap(find.text(t.aufrArchiv));
    await ruhe(tester);
    await tester.tap(find.text(t.aufrPapierkorb));
    await ruhe(tester);
    expect(find.text(t.aufrBilanz(1, 1, 1)), findsOneWidget);
    expect(
      (await tester.runAsync(() => db.assetById('s0')))!.isTrashed,
      isFalse,
    );

    await tester.tap(find.text(t.aufrInDenPapierkorb));
    await ruhe(tester);
    expect(find.text(t.aufrPapierkorbFrage(1, '1.0 MB')), findsOneWidget);
    await tester.tap(
      find.widgetWithText(FilledButton, t.aufrInDenPapierkorb).last,
    );
    await ruhe(tester);
    expect(
      (await tester.runAsync(() => db.assetById('s0')))!.isTrashed,
      isTrue,
    );
    expect(find.text(t.aufrGewonnen('1.0 MB')), findsOneWidget);
    expect(befehle.map((b) => b.art), [
      'aufraeumenBehalten',
      'archivSetzen',
      'inDenPapierkorb',
    ]);

    // Zurück in der Übersicht ist die Liste leer.
    Navigator.of(tester.element(find.text(t.aufrFertigTitel))).pop();
    await ruhe(tester);
    expect(find.text(t.aufrAnzahl(0, '0 KB')), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
