// #653: Die Liste holt die Angaben nur für die Zeilen, die sie zeigt, und
// eine neue Liste fragt nur die sichtbaren neu nach.
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/listenangaben.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/listengliederung.dart';
import 'package:kern/services/listenspalten.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/listenvorrat.dart';
import 'package:photo_vault_mobil/seiten/raster.dart';
import 'package:photo_vault_mobil/seiten/zeitleiste.dart';
import 'package:photo_vault_mobil/sitzung.dart';

import 'hilfen/kopie.dart';

Rasterzeile _zeile(String id, DateTime wann, {String? hersteller}) =>
    Rasterzeile(
      id: id,
      type: 'IMAGE',
      originalFileName: '$id.jpg',
      relativePath: 'originals/$id.jpg',
      thumbnailRelativePath: null,
      fileCreatedAt: wann,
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
      cameraMake: hersteller,
      isLocked: false,
    );

List<Rasterzeile> _viele(int n) => [
  for (var i = 0; i < n; i++)
    _zeile('f$i', DateTime(2025, 6, 28).subtract(Duration(minutes: i * 7))),
];

void main() {
  late Directory ordner;
  late Sitzung sitzung;

  Future<void> aufbauen(WidgetTester tester) async {
    ordner = Directory.systemTemp.createTempSync('pv_liste_653_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final db = testkopie();
    addTearDown(db.close);
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    sitzung = Sitzung()
      ..db = db
      ..paths = pfade;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Widget app(Widget kind) => MaterialApp(
    locale: const Locale('de'),
    localizationsDelegates: AppTexte.localizationsDelegates,
    supportedLocales: AppTexte.supportedLocales,
    home: Scaffold(body: kind),
  );

  testWidgets('nur die sichtbaren Zeilen holen ihre Angaben, eine neue '
      'Liste fragt nur sie neu', (tester) async {
    await aufbauen(tester);
    final gefragt = <List<String>>[];
    final vorrat = Listenvorrat((ids) async {
      gefragt.add(ids);
      return {
        for (final id in ids) id: Listenangaben(kameramodell: 'Modell $id'),
      };
    });
    addTearDown(vorrat.dispose);
    var zeilen = _viele(3000);
    late StateSetter neu;
    await tester.pumpWidget(
      app(
        StatefulBuilder(
          builder: (context, setState) {
            neu = setState;
            vorrat.neueListe(zeilen);
            return AufnahmenRaster(
              sitzung: sitzung,
              zeilen: zeilen,
              nachTagen: true,
              liste: Listenansicht(
                angaben: vorrat,
                gliederung: ListenGruppierung.monat,
                spalten: Listenspaltenwahl.vorgabe,
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final erste = gefragt.expand((g) => g).toSet();
    expect(erste, contains('f0'));
    expect(erste.length, lessThan(100), reason: 'nicht alle 3000');
    // Die Angaben kommen in der Zeile an.
    expect(find.textContaining('Modell f0'), findsOneWidget);

    // Dieselbe Liste noch einmal gebaut (etwa eine Meldung der
    // Sicherung): nichts Neues zu holen.
    gefragt.clear();
    neu(() {});
    await tester.pumpAndSettle();
    expect(gefragt, isEmpty);

    // Eine neue Liste (eine Änderung an der Tabelle): nur die sichtbaren
    // noch einmal, und bis dahin bleiben die alten Angaben stehen.
    neu(() => zeilen = List.of(zeilen));
    await tester.pump();
    expect(find.textContaining('Modell f0'), findsOneWidget);
    await tester.pumpAndSettle();
    final zweite = gefragt.expand((g) => g).toSet();
    expect(zweite, contains('f0'));
    expect(zweite.length, lessThan(100));

    // Weiter unten: nur, was dort neu zu sehen ist.
    gefragt.clear();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    final unten = gefragt.expand((g) => g).toSet();
    expect(unten, isNotEmpty);
    expect(unten, isNot(contains('f0')));
    expect(unten.length, lessThan(100));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('nach Kamera gliedert die Zeitleiste mit den Modellen aus der '
      'schmalen Abfrage', (tester) async {
    await aufbauen(tester);
    await tester.runAsync(() async {
      for (final (id, modell, tag) in [
        ('a', 'Pixel 9', 3),
        ('b', null, 2),
        ('c', 'EOS R6', 1),
      ]) {
        await sitzung.db.insertAsset(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: 'originals/$id.jpg',
            checksum: 'pruef-$id',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2025, 6, tag, 12),
            importedAt: DateTime(2026),
            cameraModel: Value(modell),
          ),
        );
      }
    });
    await sitzung.setzeAnsicht(
      alsListe: true,
      gliederung: ListenGruppierung.kamera,
    );
    await tester.pumpWidget(app(Zeitleiste(sitzung: sitzung)));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    final t = AppTexte.of(tester.element(find.byType(AufnahmenRaster)));
    expect(find.text('EOS R6'), findsOneWidget);
    expect(find.text('Pixel 9'), findsOneWidget);
    expect(find.text(t.listeOhneKamera), findsOneWidget);
    // Alphabetisch, ohne Angabe am Ende.
    final zeilen = tester
        .widget<AufnahmenRaster>(find.byType(AufnahmenRaster))
        .zeilen;
    expect([for (final z in zeilen) z.id], ['c', 'a', 'b']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
  });

  test('kameramodelle nennt nur Aufnahmen mit Modell', () async {
    final db = testkopie();
    addTearDown(db.close);
    for (final (id, modell) in [('a', 'Pixel 9'), ('b', null), ('c', '')]) {
      await db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2025),
          importedAt: DateTime(2026),
          cameraModel: Value(modell),
        ),
      );
    }
    expect(await db.kameramodelle(), {'a': 'Pixel 9'});
  });
}
