import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/l10n/app_localizations_de.dart';
import 'package:photo_vault/services/develop_render.dart';
import 'package:photo_vault/services/export_service.dart';
import 'package:photo_vault/services/exportlauf.dart';
import 'package:photo_vault/services/meldungsdienst.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/widgets/exportlauf_dialog.dart';
import 'package:photo_vault/widgets/selection_action_bar.dart';

/// Export in mehreren Vorgaben auf einmal (#616, Punkt 7): dieselben Fotos
/// etwa in voller Auflösung, für das Web und für soziale Netze, jede
/// Vorgabe in ihrem Unterordner. Bis hierher nahm der Dialog genau eine.
void main() {
  final de = AppTexteDe();
  late Directory temp;
  late AppDatabase db;
  late StoragePaths paths;
  late Directory ziel;

  setUp(() async {
    temp = Directory.systemTemp.createTempSync('pv_export_mehrfach_');
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(
      Directory(p.join(temp.path, 'bibliothek')),
    );
    ziel = Directory(p.join(temp.path, 'ziel'))..createSync();
  });

  tearDown(() async {
    DevelopRender.istMassgeblichFuerTests = null;
    await db.close();
    temp.deleteSync(recursive: true);
  });

  Future<List<AssetData>> fotos(int anzahl) async {
    final assets = <AssetData>[];
    for (var i = 0; i < anzahl; i++) {
      final quelle = File(p.join(temp.path, 'karte', 'IMG_$i.JPG'))
        ..createSync(recursive: true)
        ..writeAsBytesSync([1, 2, 3, i]);
      final r = await ImportService(db, paths).importFile(quelle.path);
      assets.add((await db.assetById(r.assetId!))!);
    }
    return assets;
  }

  List<String> inhalt(String ordner) => [
    for (final f in Directory(p.join(ziel.path, ordner)).listSync())
      p.basename(f.path),
  ]..sort();

  // Kopiert wird ohne Rendern; zwei Vorgaben unterscheiden sich hier am
  // Namensmuster und an der Beilage.
  const original = Exportvorgabe();
  const nurBilder = Exportvorgabe(namensmuster: 'foto-{nr}', xmpDaneben: false);

  group('Unterordner', () {
    test('aus den Namen der Vorgaben, zulässig und eindeutig', () {
      expect(
        unterordnerNamen([
          'Gross – 4096 px',
          'Web/Social',
          'Druck: A4?',
          'web/social',
          '  Ende.  ',
          '...',
          'CON',
          'Gross – 4096 px',
        ]),
        [
          'Gross – 4096 px',
          'Web-Social',
          'Druck- A4-',
          'web-social (2)',
          'Ende',
          'Export',
          'CON-',
          'Gross – 4096 px (2)',
        ],
      );
    });
  });

  test(
    'jede Vorgabe in ihren Unterordner, der Fortschritt über alle',
    () async {
      final assets = await fotos(3);
      final stand = <int>[];
      final bilanz = await Mehrfachexport(ExportService(paths), ziel.path, [
        (ordner: 'Original', vorgabe: original),
        (ordner: 'Nur Bilder', vorgabe: nurBilder),
      ], nebeneinander: 1).laufe(assets, fortschritt: stand.add);

      expect(bilanz.exportiert, 6, reason: 'Dateien, nicht Fotos');
      expect(bilanz.abgebrochen, isFalse);
      expect(stand, [1, 2, 3, 4, 5, 6]);
      expect(bilanz.exportierteIds, [for (final a in assets) a.id]);
      expect(inhalt('Original'), [
        'IMG_0.JPG',
        'IMG_0.xmp',
        'IMG_1.JPG',
        'IMG_1.xmp',
        'IMG_2.JPG',
        'IMG_2.xmp',
      ]);
      expect(inhalt('Nur Bilder'), [
        'foto-0001.JPG',
        'foto-0002.JPG',
        'foto-0003.JPG',
      ]);
    },
  );

  test('ein Abbruch beendet den laufenden Teil, und kein weiterer beginnt; '
      'ein leerer neuer Ordner bleibt nicht liegen', () async {
    final assets = await fotos(4);
    // Schon da: bleibt, auch leer.
    Directory(p.join(ziel.path, 'Dritter')).createSync();
    late Mehrfachexport lauf;
    lauf = Mehrfachexport(ExportService(paths), ziel.path, [
      (ordner: 'Erster', vorgabe: original),
      (ordner: 'Zweiter', vorgabe: nurBilder),
      (ordner: 'Dritter', vorgabe: nurBilder),
    ], nebeneinander: 1);
    final bilanz = await lauf.laufe(
      assets,
      fortschritt: (n) {
        if (n == 2) lauf.abbrechen();
      },
    );
    expect(bilanz.abgebrochen, isTrue);
    expect(bilanz.exportiert, 2);
    expect(inhalt('Erster').where((n) => n.endsWith('.JPG')), hasLength(2));
    expect(Directory(p.join(ziel.path, 'Zweiter')).existsSync(), isFalse);
    expect(Directory(p.join(ziel.path, 'Dritter')).existsSync(), isTrue);
  });

  testWidgets('der Dialog bietet feste Grössen und eigene Vorgaben, nicht '
      'den Datenschutzexport, und gibt die Unterordner mit', (tester) async {
    DevelopRender.istMassgeblichFuerTests = true;
    await tester.runAsync(
      () => db.fuehreAus(
        ExportvorgabeSpeichern(
          ExportPresetsCompanion.insert(
            name: 'Web/Social',
            nachJpeg: const Value(true),
            maxKante: const Value(1080),
            erstelltAm: DateTime(2026, 12, 30),
          ),
        ),
      ),
    );
    final library = LibraryState()
      ..db = db
      ..paths = paths;
    await tester.binding.setSurfaceSize(const Size(900, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late BuildContext kontext;
    await tester.pumpWidget(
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
    List<Exportteil>? teile;
    var fertig = false;
    unawaited(
      frageMehrereVorgaben(kontext, library).then((t) {
        teile = t;
        fertig = true;
      }),
    );
    for (
      var i = 0;
      i < 20 && find.byType(AlertDialog).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(find.text(de.exportMehrfachTitel), findsOneWidget);
    expect(find.text(de.datenschutzExportTitel), findsNothing);
    // Unter Linux und Windows kein 16-Bit-TIFF mit Entwicklung.
    expect(find.text(de.exportTiff16), findsNothing);
    final los = find.widgetWithText(FilledButton, de.auswExportieren);
    expect(tester.widget<FilledButton>(los).onPressed, isNull);

    await tester.tap(find.text(de.exportWeb));
    await tester.tap(find.text('Web/Social'));
    await tester.pump();
    expect(tester.widget<FilledButton>(los).onPressed, isNotNull);
    await tester.tap(los);
    await tester.pump();
    await tester.pump();
    expect(fertig, isTrue);
    expect([for (final t in teile!) t.ordner], [de.exportWeb, 'Web-Social']);
    expect(teile![0].vorgabe.maxKante, 2048);
    expect(
      (teile![1].vorgabe.maxKante, teile![1].vorgabe.nachJpeg),
      (1080, true),
    );
    library.dispose();
  });

  testWidgets('das Fenster meldet Dateien und Unterordner', (tester) async {
    final assets = (await tester.runAsync(() => fotos(2)))!;
    final library = LibraryState()
      ..db = db
      ..paths = paths;
    late BuildContext kontext;
    await tester.pumpWidget(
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
        teile: const [
          (ordner: 'A', vorgabe: original),
          (ordner: 'B', vorgabe: nurBilder),
        ],
      ).then((_) => fertig = true),
    );
    await tester.pump();
    expect(find.textContaining('/ 4)'), findsOneWidget);
    for (var i = 0; i < 300 && !fertig; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(fertig, isTrue);
    expect(melde.verlauf.length, vorher + 1);
    expect(
      melde.verlauf.first.text,
      de.exportMehrfachFertig(4, 4, 2, ziel.path),
    );
    expect(melde.verlauf.first.art, Meldungsart.erfolg);
    library.dispose();
  });
}
