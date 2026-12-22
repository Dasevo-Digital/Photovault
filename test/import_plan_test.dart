import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:crypto/crypto.dart';
import 'package:kern/services/import_koordinator.dart';
import 'package:kern/services/import_plan.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/ordnernamen.dart';
import 'package:kern/services/pruefsumme.dart' show beiGanzemLesen;
import 'package:kern/services/regelpruefung.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/screens/import_plan_screen.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

void main() {
  late AppDatabase db;
  late Directory temp;
  late StoragePaths pfade;
  late ImportService importe;
  late ImportPlanDienst dienst;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_importplan_');
    db = AppDatabase(NativeDatabase.memory());
    pfade = await StoragePaths.forTesting(
      Directory(p.join(temp.path, 'bibliothek')),
    );
    importe = ImportService(db, pfade);
    dienst = ImportPlanDienst(db, importe);
  });
  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  Future<String> foto(String name, List<int> bytes) async {
    final f = File(p.join(temp.path, name));
    await f.writeAsBytes(bytes);
    await f.setLastModified(DateTime(2026, 6, 1, 10));
    return f.path;
  }

  test(
    'Vorschau unterscheidet vorhandene und ausgewählte Dubletten ohne Schreibzugriff',
    () async {
      final alt = await foto('alt.jpg', [1, 2]);
      await importe.importFile(alt);
      final neu = await foto('neu.jpg', [3, 4]);
      final doppelt = await foto('kopie.jpg', [3, 4]);
      final fremd = await foto('notiz.txt', [7]);
      final vorher = await db.select(db.assets).get();
      final dateienVorher = await pfade.originalsDir
          .list(recursive: true)
          .toList();
      final plan = await dienst.erstelle([alt, neu, doppelt, fremd]);
      expect(plan.eintraege.map((e) => e.art), [
        ImportPlanArt.vorhanden,
        ImportPlanArt.neu,
        ImportPlanArt.doppelt,
        ImportPlanArt.format,
      ]);
      expect(plan.originalBytes, 2);
      expect(plan.eintraege[1].angaben!.datum, DateTime(2026, 6, 1, 10));
      expect(plan.eintraege[1].angaben!.datumGeschaetzt, isTrue);
      expect(await db.select(db.assets).get(), vorher);
      expect(
        (await pfade.originalsDir.list(recursive: true).toList()).map(
          (f) => f.path,
        ),
        dateienVorher.map((f) => f.path),
      );
    },
  );

  test(
    'Dateiname und Endung verwenden dieselbe Regelauswertung wie der Import',
    () async {
      await db.fuehreAus(AlbumAnlegen('urlaub', 'Urlaub', DateTime(2026)));
      await db.fuehreAus(
        RegelSpeichern(
          AutomationRulesCompanion.insert(
            id: 'r1',
            name: 'Urlaubsbilder',
            triggerType: 'dateiname',
            aiTagTerm: const Value('URLAUB'),
            targetAlbumId: const Value('urlaub'),
            autoFavorite: const Value(true),
          ),
        ),
      );
      await db.fuehreAus(
        RegelSpeichern(
          AutomationRulesCompanion.insert(
            id: 'r2',
            name: 'Foto',
            triggerType: 'dateiendung',
            aiTagTerm: const Value('.jpg, jpeg'),
          ),
        ),
      );
      await db.fuehreAus(
        RegelSpeichern(
          AutomationRulesCompanion.insert(
            id: 'r3',
            name: 'Nach Analyse',
            triggerType: 'aiTag',
            aiTagTerm: const Value('Berge'),
          ),
        ),
      );
      final quelle = await foto('urlaub.JPG', [8, 9]);
      final plan = await dienst.erstelle([quelle]);
      final e = plan.eintraege.single;
      expect(e.alben, ['Urlaub']);
      expect(e.favorit, isTrue);
      expect(e.regeln, ['Urlaubsbilder', 'Foto']);
      expect(plan.spaetereRegeln, 1);
      expect(plan.dateiregeln, isTrue);
      final regeln = await db.allAutomationRules();
      expect(
        regeln
            .where((r) => regelTrifftZu(r, dateiname: 'urlaub.JPG'))
            .map((r) => r.name),
        e.regeln,
      );
      expect((await db.assetsInAlbumOnce('urlaub')), isEmpty);
      expect((await db.select(db.assets).get()), isEmpty);
    },
  );

  // Mit und ohne Prüfsumme im Plan (#677): Ohne sie schützen Grösse und
  // Änderungszeit, wie beim Hochladen zum Server.
  for (final mitSumme in [false, true]) {
    test(
      'bestätigter Plan lehnt nachträglich veränderte Dateien ohne Importreste ab'
      '${mitSumme ? ' (Prüfsumme im Plan)' : ''}',
      () async {
        if (mitSumme) {
          // Eine Aufnahme gleicher Grösse: Dann rechnet der Plan die Summe.
          await importe.importFile(await foto('gleich.jpg', [1, 1]));
        }
        final quelle = await foto('a.jpg', [3, 6]);
        final plan = await dienst.erstelle([quelle]);
        expect(plan.pruefsummen[quelle], mitSumme ? isNotNull : isNull);
        final vorher = await db.select(db.assets).get();
        File(quelle).writeAsBytesSync([9, 9]);
        final r = await importe.importFile(
          quelle,
          erwartetePruefsumme: plan.pruefsummen[quelle],
          erwarteteAngaben: plan.eintraege.single.angaben,
        );
        expect(r.outcome, ImportOutcome.failed);
        expect(
          (r.grund as FormatException?)?.message,
          'pv_import_quelle_geaendert',
        );
        expect(await db.select(db.assets).get(), vorher);
        expect(
          await pfade.originalsDir
              .list(recursive: true)
              .where((f) => f is File)
              .length,
          vorher.length,
        );
      },
    );
  }

  // Die Prüfung las jede Datei ganz, um ihre Prüfsumme zu rechnen, und der
  // Import las sie beim Kopieren ein zweites Mal (#677). Gebraucht wird die
  // Summe vorab nur, wo es eine Dublette geben kann: bei gleicher Grösse.
  test('Prüfung und Import lesen eine neue Datei nur einmal ganz', () async {
    final alt = await foto('alt.jpg', [1, 2]);
    await importe.importFile(alt);
    final gelesen = <String, int>{};
    beiGanzemLesen = (pfad) => gelesen[pfad] = (gelesen[pfad] ?? 0) + 1;
    addTearDown(() => beiGanzemLesen = null);

    final neu = await foto('neu.jpg', [3, 4, 5]);
    final gleichGross = await foto('gleich.jpg', [6, 7]);
    final kopie1 = await foto('k1.jpg', [8, 8, 8, 8]);
    final kopie2 = await foto('k2.jpg', [8, 8, 8, 8]);
    final plan = await dienst.erstelle([alt, neu, gleichGross, kopie1, kopie2]);
    expect(plan.eintraege.map((e) => e.art), [
      ImportPlanArt.vorhanden,
      ImportPlanArt.neu,
      ImportPlanArt.neu,
      ImportPlanArt.neu,
      ImportPlanArt.doppelt,
    ]);
    expect(gelesen, {alt: 1, gleichGross: 1, kopie1: 1, kopie2: 1});
    expect(plan.pruefsummen[neu], isNull);

    final stand = await ImportKoordinator(
      db: db,
      importe: importe,
      nachbearbeiten: (_, {bool regelnAnwenden = true}) async {},
      starteAnalyse: () async {},
    ).importiere([neu, gleichGross, kopie1], plan: plan).toList();
    expect(gelesen[neu], 1, reason: 'bisher zweimal: Prüfung und Kopie');
    expect(gelesen[gleichGross], 2);
    expect(gelesen[kopie1], 2);

    // Die Prüfsumme kennt dann erst der Import – er reicht sie weiter, für
    // die Quittung.
    final summe = sha256.convert([3, 4, 5]).toString();
    final zuNeu = stand.singleWhere((s) => s.pfad == neu);
    expect(zuNeu.assetId, isNotNull);
    expect(zuNeu.pruefsumme, summe);
    expect((await db.assetById(zuNeu.assetId!))!.checksum, summe);
    expect(
      (await db.select(db.assets).get()).map((a) => a.originalFileName),
      unorderedEquals(['alt.jpg', 'neu.jpg', 'gleich.jpg', 'k1.jpg']),
    );
  });

  // Eine Aufnahme ohne bekannte Grösse (0, aus der Zeit vor dem Feld)
  // kann jede sein: Dann rechnet der Plan wie bisher jede Summe.
  test(
    'ohne bekannte Grösse in der Bibliothek rechnet der Plan alle Summen',
    () async {
      final alt = await foto('alt.jpg', [1, 2]);
      final r = await importe.importFile(alt);
      await (db.update(db.assets)..where((t) => t.id.equals(r.assetId!))).write(
        const AssetsCompanion(fileSizeBytes: Value(0)),
      );
      final neu = await foto('neu.jpg', [3, 4, 5]);
      final plan = await dienst.erstelle([neu]);
      expect(plan.pruefsummen[neu], sha256.convert([3, 4, 5]).toString());
    },
  );

  // Eine `.xmp`-Beilage neben ihrem Foto stand als „Format wird nicht
  // unterstützt“ da, obwohl der Import ihre Angaben übernimmt (IMP-082).
  // Eine Beilage ohne Foto in der Auswahl bleibt, was sie ist.
  test(
    'Beilagen neben ihrem Foto sind Beilagen, keine fremden Dateien',
    () async {
      final jpg = await foto('foto.jpg', [1, 2]);
      final lightroom = await foto('foto.xmp', [3]);
      final raw = await foto('bild.JPG', [4, 5]);
      final darktable = await foto('bild.JPG.xmp', [6]);
      final allein = await foto('allein.xmp', [7]);
      final notiz = await foto('notiz.txt', [8]);
      final plan = await dienst.erstelle([
        jpg,
        lightroom,
        raw,
        darktable,
        allein,
        notiz,
      ]);
      final art = {for (final e in plan.eintraege) p.basename(e.pfad): e};
      expect(art['foto.xmp']!.art, ImportPlanArt.beilage);
      expect(art['foto.xmp']!.beilageZu, jpg);
      expect(art['bild.JPG.xmp']!.art, ImportPlanArt.beilage);
      expect(art['bild.JPG.xmp']!.beilageZu, raw);
      expect(art['allein.xmp']!.art, ImportPlanArt.format);
      expect(art['notiz.txt']!.art, ImportPlanArt.format);
      expect(art['foto.jpg']!.art, ImportPlanArt.neu);
    },
  );

  // Liegen beide Beilagen, liest der Import nur die zuletzt geänderte
  // (neuesteXmpBeilage); die andere kommt nicht mit.
  test('von zwei Beilagen eines Fotos ist nur die neuere seine', () async {
    final jpg = await foto('paar.jpg', [1, 2]);
    final alt = await foto('paar.xmp', [3]);
    final neu = await foto('paar.jpg.xmp', [4]);
    await File(neu).setLastModified(DateTime(2026, 6, 2, 10));
    final plan = await dienst.erstelle([jpg, alt, neu]);
    final art = {for (final e in plan.eintraege) p.basename(e.pfad): e};
    expect(art['paar.jpg.xmp']!.art, ImportPlanArt.beilage);
    expect(art['paar.jpg.xmp']!.beilageZu, jpg);
    expect(art['paar.xmp']!.art, ImportPlanArt.format);
  });

  test(
    'Regelstand erkennt Änderungen, bleibt bei neuen fremden Tags und Favoriten stabil',
    () async {
      final vorher = await dienst.aktuellerRegelstand();
      await db.fuehreAus(
        RegelSpeichern(
          AutomationRulesCompanion.insert(
            id: 'r',
            name: 'Neu',
            triggerType: 'dateiname',
            aiTagTerm: const Value('probe'),
          ),
        ),
      );
      final nachher = await dienst.aktuellerRegelstand();
      expect(nachher, isNot(vorher));
      final r = await importe.importFile(await foto('a.jpg', [6, 7]));
      await db.tagAsset(r.assetId!, 'ohne Regel');
      await db.setFavorite(r.assetId!, true);
      expect(await dienst.aktuellerRegelstand(), nachher);
    },
  );

  test(
    'Abbruch und fehlende Quellen erzeugen weder Dateien noch Metadaten',
    () async {
      final quelle = await foto('a.jpg', [3, 6]);
      await expectLater(
        dienst.erstelle([quelle], abgebrochen: () => true),
        throwsA(isA<ImportPlanAbgebrochen>()),
      );
      final plan = await dienst.erstelle([p.join(temp.path, 'fehlt.jpg')]);
      expect(plan.eintraege.single.art, ImportPlanArt.fehler);
      expect(await db.select(db.assets).get(), isEmpty);
    },
  );

  test(
    'Ordnerscan führt nicht aus versteckten Ordnern oder über Verzeichnisverweise hinaus',
    () async {
      final ordner = await Directory(p.join(temp.path, 'eingang')).create();
      File(p.join(ordner.path, 'sichtbar.jpg')).writeAsBytesSync([3]);
      final versteckt = await Directory(
        p.join(ordner.path, '.versteckt'),
      ).create();
      File(p.join(versteckt.path, 'innen.jpg')).writeAsBytesSync([4]);
      if (!Platform.isWindows) {
        await Link(p.join(ordner.path, 'verweis')).create(temp.path);
      }
      expect(
        (await ImportPlanDienst.dateienImOrdner(ordner.path)).map(p.basename),
        ['sichtbar.jpg'],
      );
    },
  );
  test(
    'bestätigte Vorschau und echter Import erzeugen dieselben Alben, Tags und Favoriten',
    () async {
      await db.fuehreAus(AlbumAnlegen('album', 'Album', DateTime(2026)));
      await db.upsertAutomationRule(
        AutomationRulesCompanion.insert(
          id: 'r',
          name: 'Dateiregel',
          triggerType: 'dateiendung',
          aiTagTerm: const Value('jpg'),
          targetAlbumId: const Value('album'),
          autoFavorite: const Value(true),
        ),
      );
      await db.customStatement(
        "INSERT INTO tags (id, name) VALUES ('t', 'Dateiregel-Tag')",
      );
      await db.setAutomationRuleTags('r', ['t']);
      await db.fuehreAus(const AuswertenNachImportSetzen(false));
      final quelle = await foto('probe.jpg', [7, 5, 3]);
      final plan = await dienst.erstelle([quelle]);
      final library = LibraryState()
        ..db = db
        ..paths = pfade
        ..importService = importe;
      try {
        final ergebnisse = await library.importFiles([
          quelle,
        ], plan: plan).toList();
        final id = ergebnisse.last.assetId!;
        expect(
          (await db.assetById(id))!.isFavorite,
          plan.eintraege.single.favorit,
        );
        expect(
          (await db.tagsForAsset(id)).map((t) => t.name),
          plan.eintraege.single.tags,
        );
        expect((await db.assetsInAlbumOnce('album')).map((a) => a.id), [id]);
      } finally {
        library.dispose();
      }
    },
  );

  test(
    'lokaler Import verwirft einen bestätigten Plan mit inzwischen geänderten Regeln',
    () async {
      final quelle = await foto('probe.jpg', [7, 8, 9]);
      final plan = await dienst.erstelle([quelle]);
      await db.upsertAutomationRule(
        AutomationRulesCompanion.insert(
          id: 'neu',
          name: 'Neu',
          triggerType: 'dateiname',
        ),
      );
      final library = LibraryState()
        ..db = db
        ..paths = pfade
        ..importService = importe;
      try {
        await expectLater(
          library.importFiles([quelle], plan: plan).drain<void>(),
          throwsFormatException,
        );
        expect(await db.select(db.assets).get(), isEmpty);
      } finally {
        library.dispose();
      }
    },
  );

  testWidgets(
    'Importvorschau markiert Dubletten und bleibt beim Verlassen ohne Schreibwirkung',
    (t) async {
      final neu = (await t.runAsync(() => foto('probe.jpg', [5, 10, 15])))!;
      final doppelt = (await t.runAsync(() => foto('kopie.jpg', [5, 10, 15])))!;
      final library = LibraryState()
        ..db = db
        ..paths = pfade
        ..importService = importe;
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          supportedLocales: AppTexte.supportedLocales,
          localizationsDelegates: AppTexte.localizationsDelegates,
          home: ImportPlanScreen(library: library, dateien: [neu, doppelt]),
        ),
      );
      // Dateimetadaten werden vom Betriebssystem gelesen, außerhalb der
      // virtuellen Testuhr. Auf das fertige Ergebnis statt eine feste Zeit warten.
      for (
        var i = 0;
        i < 100 && find.text('1 Datei importieren').evaluate().isEmpty;
        i++
      ) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await t.pump();
      }
      expect(find.text('1 Datei importieren'), findsOneWidget);
      expect(
        find.textContaining('Identischer Inhalt bereits in dieser Auswahl'),
        findsOneWidget,
      );
      await t.pumpWidget(const SizedBox.shrink());
      expect(await db.select(db.assets).get(), isEmpty);
      library.dispose();
    },
  );

  // Bei vielen Ordnern stand die Prüfung nach jedem Haken (#674): Jede Zeile
  // der Ordnervorschläge zählte bei jedem Aufbau alle Dateien samt
  // `p.dirname` durch, und alle Zeilen wurden gebaut. Gemessen 1,8 s bei
  // 20.000 Dateien in 150 Ordnern.
  testWidgets('ein Haken bei 20.000 Dateien in 150 Ordnern geht sofort', (
    t,
  ) async {
    final wurzel = p.join(temp.path, 'archiv');
    final ordner = [
      for (var i = 0; i < 150; i++)
        p.join(wurzel, '${2000 + i ~/ 12}', '${i % 12 + 1} Feier $i'),
    ];
    final eintraege = [
      for (var i = 0; i < 20000; i++)
        ImportPlanEintrag(
          pfad: p.join(ordner[i % 150], 'IMG_$i.jpg'),
          art: ImportPlanArt.neu,
          angaben: ImportDateiangaben(
            pfad: p.join(ordner[i % 150], 'IMG_$i.jpg'),
            pruefsumme: null,
            bytes: 1000,
            datum: DateTime(2003, 12, 24),
            datumGeschaetzt: false,
            istBild: true,
          ),
        ),
    ];
    final plan = ImportPlan(
      eintraege: eintraege,
      regelstand: 'probe',
      am: DateTime(2026),
      spaetereRegeln: 0,
      ordnervorschlaege: [for (final o in ordner) ordnervorschlagAus(o)],
    );
    final library = LibraryState()
      ..db = db
      ..paths = pfade
      ..importService = importe;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        supportedLocales: AppTexte.supportedLocales,
        localizationsDelegates: AppTexte.localizationsDelegates,
        home: ImportPlanScreen(
          library: library,
          dateien: [for (final e in eintraege) e.pfad],
          dienst: _FesterPlan(db, importe, plan),
        ),
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('20000 Dateien importieren'), findsOneWidget);
    // Die erste Ordnerzeile zählt ihre gewählten Fotos.
    final ersterOrdner = p.basename(ordner.first);
    expect(find.text('$ersterOrdner · 134 Fotos'), findsOneWidget);
    // Gebaut wird nur, was zu sehen ist.
    expect(find.textContaining(' Feier 149 · '), findsNothing);

    final uhr = Stopwatch()..start();
    await t.tap(find.byType(CheckboxListTile).first);
    await t.pump();
    uhr.stop();
    expect(find.text('19999 Dateien importieren'), findsOneWidget);
    expect(find.text('$ersterOrdner · 133 Fotos'), findsOneWidget);
    expect(
      uhr.elapsedMilliseconds,
      lessThan(500),
      reason: 'bisher Sekunden je Haken',
    );
    await t.pumpWidget(const SizedBox.shrink());
    library.dispose();
  });
}

/// Ein Plan, der schon feststeht – ohne eine Datei zu lesen.
class _FesterPlan extends ImportPlanDienst {
  _FesterPlan(super.db, super.importe, this.plan);
  final ImportPlan plan;

  @override
  Future<ImportPlan> erstelle(
    List<String> dateien, {
    bool Function()? abgebrochen,
    void Function(int fertig, int gesamt)? fortschritt,
    Map<String, String>? pruefsummen,
  }) async => plan;
}
