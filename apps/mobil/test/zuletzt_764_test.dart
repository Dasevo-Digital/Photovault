// #764 auf dem Telefon: Der Betrachter merkt sich, was zwei Sekunden zu
// sehen war – nie in der Gastansicht, nie gesperrt, nie im Papierkorb –,
// und die Seite „Zuletzt“ zeigt es in seiner Reihenfolge; „Verlauf
// leeren“ und der Schalter leeren es.
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/zuletzt.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/betrachter.dart';
import 'package:photo_vault_mobil/seiten/zuletzt.dart';
import 'package:photo_vault_mobil/sitzung.dart';
import 'package:photo_view/photo_view_gallery.dart';

import 'hilfen/kopie.dart';

void main() {
  late Directory ordner;
  late Sitzung sitzung;
  late AppDatabase db;
  late Zuletztablage ablage;

  Future<void> bereite(WidgetTester tester) async {
    final wurzel = Directory.systemTemp.createTempSync('pv_zuletzt_764_');
    addTearDown(() => wurzel.deleteSync(recursive: true));
    // Der Ordner der Kopie; Abmelden löscht ihn.
    ordner = Directory('${wurzel.path}/kopie')..createSync();
    db = testkopie();
    addTearDown(db.close);
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(Directory('${wurzel.path}/bibliothek')),
    ))!;
    sitzung = Sitzung(ordner: () async => ordner)
      ..db = db
      ..paths = pfade;
    await tester.runAsync(() async {
      for (final id in ['a', 'b', 'c', 'gesperrt']) {
        await db
            .into(db.assets)
            .insert(
              AssetsCompanion.insert(
                id: id,
                originalFileName: '$id.jpg',
                relativePath: 'originals/$id.jpg',
                checksum: 'p-$id',
                type: 'IMAGE',
                fileCreatedAt: DateTime(2026, 6, 1),
                importedAt: DateTime(2026, 6, 1),
                isLocked: Value(id == 'gesperrt'),
              ),
            );
      }
      ablage = await sitzung.zuletzt();
    });
  }

  Rasterzeile zeile(String id) => Rasterzeile(
    id: id,
    type: 'IMAGE',
    originalFileName: '$id.jpg',
    relativePath: 'originals/$id.jpg',
    thumbnailRelativePath: null,
    fileCreatedAt: DateTime(2026, 6, 1),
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
    isLocked: id == 'gesperrt',
  );

  Widget app(Widget kind) => MaterialApp(
    locale: const Locale('de'),
    localizationsDelegates: AppTexte.localizationsDelegates,
    supportedLocales: AppTexte.supportedLocales,
    home: Scaffold(body: kind),
  );

  /// Die Testuhr um [d] weiter, dann was an echten Abläufen wartet.
  Future<void> laufe(WidgetTester tester, Duration d) async {
    await tester.pump(d);
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  Future<void> ende(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  }

  void blaettere(WidgetTester tester, int seite) => tester
      .widget<PhotoViewGallery>(find.byType(PhotoViewGallery))
      .pageController!
      .jumpToPage(seite);

  List<String> ids() => [for (final e in ablage.angesehen) e.id];

  testWidgets('nach zwei Sekunden gemerkt, beim Durchwischen nicht, '
      'gesperrt nie', (tester) async {
    await bereite(tester);
    await tester.pumpWidget(
      app(
        Betrachter(
          sitzung: sitzung,
          zeilen: [zeile('a'), zeile('b'), zeile('c'), zeile('gesperrt')],
          start: 0,
        ),
      ),
    );
    await laufe(tester, const Duration(milliseconds: 1500));
    expect(ids(), isEmpty, reason: 'zu kurz');
    await laufe(tester, const Duration(milliseconds: 600));
    expect(ids(), ['a']);

    blaettere(tester, 1);
    await laufe(tester, const Duration(milliseconds: 900));
    blaettere(tester, 2);
    await laufe(tester, const Duration(milliseconds: 2100));
    expect(ids(), ['c', 'a'], reason: 'b nur kurz zu sehen');

    blaettere(tester, 3);
    await laufe(tester, const Duration(seconds: 3));
    expect(ids(), ['c', 'a'], reason: 'gesperrt');
    await ende(tester);
  });

  testWidgets('in der Gastansicht und im Papierkorb nichts', (tester) async {
    await bereite(tester);
    await tester.pumpWidget(
      app(
        Betrachter(
          sitzung: sitzung,
          zeilen: [zeile('a')],
          start: 0,
          gast: true,
        ),
      ),
    );
    await laufe(tester, const Duration(seconds: 3));
    expect(ids(), isEmpty);

    await tester.pumpWidget(
      app(
        Betrachter(
          sitzung: sitzung,
          zeilen: [zeile('b')],
          start: 0,
          imPapierkorb: true,
        ),
      ),
    );
    await laufe(tester, const Duration(seconds: 3));
    expect(ids(), isEmpty);

    // Und was ein Gast sonst auslöste, kommt auch nicht durch.
    sitzung.gastansichten.value = 1;
    await tester.runAsync(() => sitzung.merkeAngesehen('c'));
    await tester.runAsync(() => sitzung.merkeGeteilt(['c']));
    expect(ids(), isEmpty);
    expect(ablage.geteilt, isEmpty);
    sitzung.gastansichten.value = 0;
    await ende(tester);
  });

  testWidgets('die Seite zeigt die Reihenfolge ohne Gesperrtes; leeren und '
      'abschalten', (tester) async {
    await bereite(tester);
    await tester.runAsync(() async {
      for (final id in ['a', 'gesperrt', 'c', 'b']) {
        await sitzung.merkeAngesehen(id);
      }
    });
    await tester.pumpWidget(app(ZuletztSeite(sitzung: sitzung)));
    await laufe(tester, const Duration(milliseconds: 100));
    final raster = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == 'AufnahmenRaster',
    );
    expect(raster, findsOneWidget);
    expect(
      [for (final z in (tester.widget(raster) as dynamic).zeilen as List) z.id],
      ['b', 'c', 'a'],
    );

    await tester.tap(find.text('Verlauf leeren'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, 'Verlauf leeren'));
    await laufe(tester, const Duration(milliseconds: 400));
    await laufe(tester, const Duration(seconds: 3));
    expect(ids(), isEmpty);
    expect(find.textContaining('Noch nichts angesehen.'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await laufe(tester, const Duration(seconds: 3));
    expect(ablage.an, isFalse);
    await tester.runAsync(() => sitzung.merkeAngesehen('a'));
    expect(ids(), isEmpty);
    expect(find.text('Der Verlauf ist ausgeschaltet.'), findsOneWidget);
    await ende(tester);
  });

  testWidgets('eine neue Anmeldung beginnt den Verlauf neu', (tester) async {
    await bereite(tester);
    await tester.runAsync(() => sitzung.merkeAngesehen('a'));
    await tester.runAsync(ablage.geschrieben);
    final datei = File('${ordner.path}/zuletzt.json');
    expect(datei.existsSync(), isTrue);
    // Abmelden löscht den Ordner der Kopie – und den Verlauf darin.
    await tester.runAsync(sitzung.abmelden);
    expect(datei.existsSync(), isFalse);
    final neu = (await tester.runAsync(sitzung.zuletzt))!;
    expect(identical(neu, ablage), isFalse);
    expect(neu.angesehen, isEmpty);
    await ende(tester);
  });
}
