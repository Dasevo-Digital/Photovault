// #541: Die automatische Beschreibung als eigene übernehmen – bei den
// Angaben und für eine Auswahl.
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/aufnahmeangaben.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/angaben.dart';
import 'package:photo_vault_mobil/seiten/auswahl.dart';
import 'package:photo_vault_mobil/sitzung.dart';

Widget _app(Widget home, {String sprache = 'de'}) => MaterialApp(
  locale: Locale(sprache),
  localizationsDelegates: AppTexte.localizationsDelegates,
  supportedLocales: AppTexte.supportedLocales,
  home: Scaffold(body: home),
);

Future<(Sitzung, AppDatabase)> _sitzung(
  WidgetTester tester,
  Map<String, ({String? eigene, String? en, String? de})> aufnahmen,
) async {
  final ordner = Directory.systemTemp.createTempSync('pv_ki_beschreibung_');
  addTearDown(() => ordner.deleteSync(recursive: true));
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  await tester.runAsync(() async {
    for (final MapEntry(key: id, value: w) in aufnahmen.entries) {
      await db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2025),
          importedAt: DateTime(2026),
          description: Value(w.eigene),
          aiCaption: Value(w.en),
          aiCaptionDe: Value(w.de),
        ),
      );
    }
  });
  final pfade = (await tester.runAsync(() => StoragePaths.forTesting(ordner)))!;
  return (
    Sitzung()
      ..db = db
      ..paths = pfade,
    db,
  );
}

Rasterzeile _zeile(String id) => Rasterzeile(
  id: id,
  type: 'IMAGE',
  originalFileName: '$id.jpg',
  relativePath: 'originals/$id.jpg',
  thumbnailRelativePath: null,
  fileCreatedAt: DateTime(2025),
  durationSeconds: null,
  isFavorite: false,
  isStackCover: false,
  stackId: null,
  stackSize: null,
  linkedAssetId: null,
  rating: 0,
  colorLabel: null,
  widthPx: null,
  heightPx: null,
  latitude: null,
  longitude: null,
  cameraMake: null,
  isLocked: false,
);

Future<void> _ruhe(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('„Als Beschreibung übernehmen“ setzt die deutsche Fassung ins '
      'Feld und den Fokus dorthin; gespeichert wird erst mit „Speichern“', (
    tester,
  ) async {
    final (sitzung, db) = await _sitzung(tester, {
      'a1': (eigene: null, en: 'A dog on a beach', de: 'Ein Hund am Strand'),
    });
    final angaben = (await tester.runAsync(() => aufnahmeangaben(db, 'a1')))!;
    await tester.pumpWidget(
      _app(Angabenliste(sitzung: sitzung, angaben: angaben)),
    );
    await _ruhe(tester);
    final t = AppTexte.of(tester.element(find.byType(Angabenliste)));
    final feld = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == t.angabenBeschreibung,
    );

    await tester.tap(find.text(t.angabenKiUebernehmen));
    await tester.pumpAndSettle();
    final f = tester.widget<TextField>(feld);
    expect(f.controller!.text, 'Ein Hund am Strand');
    expect(f.focusNode!.hasFocus, isTrue);
    // Der Knopf hat seine Arbeit getan.
    expect(find.text(t.angabenKiUebernehmen), findsNothing);
    expect(
      (await tester.runAsync(() => db.assetById('a1')))!.description,
      isNull,
      reason: 'erst anpassen, dann speichern',
    );

    await tester.enterText(feld, 'Ein Hund am Strand von Sylt');
    await tester.tap(find.text(t.angabenSpeichern));
    await _ruhe(tester);
    expect(
      (await tester.runAsync(() => db.assetById('a1')))!.description,
      'Ein Hund am Strand von Sylt',
    );
  });

  testWidgets('für eine Auswahl nur, wo noch keine eigene steht – in der '
      'Sprache der Oberfläche', (tester) async {
    final (sitzung, db) = await _sitzung(tester, {
      'eigen': (eigene: 'Mein Text', en: 'A cat', de: 'Eine Katze'),
      'leer': (eigene: null, en: 'A dog', de: 'Ein Hund'),
      'blank': (eigene: '  ', en: 'A dog', de: 'Ein Hund'),
      'ohne': (eigene: null, en: null, de: null),
      'nurEn': (eigene: null, en: 'A bird', de: null),
    });
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        Auswahlleiste(
          sitzung: sitzung,
          zeilen: [
            for (final id in ['eigen', 'leer', 'blank', 'ohne', 'nurEn'])
              _zeile(id),
          ],
          aufheben: () {},
        ),
        sprache: 'en',
      ),
    );
    await tester.pumpAndSettle();
    final t = AppTexte.of(tester.element(find.byType(Auswahlleiste)));
    final knopf = find.text(t.auswahlKiBeschreibung);
    await tester.ensureVisible(knopf);
    await tester.pumpAndSettle();
    await tester.tap(knopf);
    await _ruhe(tester);

    Future<String?> von(String id) async =>
        (await tester.runAsync(() => db.assetById(id)))!.description;
    expect(await von('eigen'), 'Mein Text');
    expect(await von('leer'), 'A dog');
    expect(await von('blank'), 'A dog');
    expect(await von('ohne'), isNull);
    expect(await von('nurEn'), 'A bird');
    expect(find.text(t.auswahlKiBeschreibungFertig(3)), findsOneWidget);
  });
}
