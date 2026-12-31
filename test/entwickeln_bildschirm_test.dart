import 'dart:io';
import 'dart:math' as math;
import 'package:photo_vault/services/library_location.dart';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:kern/db/database.dart';
import 'package:kern/services/bildzuschnitt.dart';
import 'package:kern/services/farbtabellen.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/develop_screen.dart';
import 'package:photo_vault/services/develop_render.dart';
import 'package:photo_vault/services/meldungsdienst.dart';
import 'package:photo_vault/services/native_image_converter.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault/theme/app_theme.dart';
import 'package:photo_vault/widgets/develop_preview.dart'
    show DevelopShaderPreview;

/// **Der Entwickeln-Bildschirm.**
///
/// Zwei Meldungen: Die KI-Restaurierung sagte „eingereiht" und danach
/// nichts mehr – ein Vorgang, der an einer echten Aufnahme rund hundert
/// Sekunden dauert, verschwand aus dem Blick genau des Bildschirms, auf
/// dem man ihn ausgelöst hat. Und der Verlauf zeigte eine Liste von
/// Zeitpunkten, ohne zu sagen, was an jedem davon getan wurde.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths paths;
  late AssetData foto;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_entw_');
    LibraryLocation.nutzeFuerTests(anker: wurzel);
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(Directory(p.join(wurzel.path, 'l')));

    // Der native Kanal antwortet im Pruefstand nicht von selbst. Ohne
    // diese Antwort bliebe der Bildschirm im Ladezustand stehen, und
    // geprueft waere gar nichts.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('photo_vault/image_convert'),
          (aufruf) async => switch (aufruf.method) {
            'lensCorrectionStatus' => 'keinRaw',
            _ => null,
          },
        );

    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'a1',
            originalFileName: 'a1.jpg',
            relativePath: 'originals/a1.jpg',
            checksum: 'c1',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2026, 3, 5),
            importedAt: DateTime(2026, 3, 6),
          ),
        );
    foto = (await db.assetById('a1'))!;
  });

  tearDown(() async {
    LibraryLocation.zuruecksetzenFuerTests();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('photo_vault/image_convert'),
          null,
        );
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  /// `pumpAndSettle` geht hier nicht: Ohne nativen Render bleibt im
  /// Bildbereich ein Ladering stehen, und ein Ring hoert nie auf.
  Future<void> takte(WidgetTester tester, [int wie = 40]) async {
    for (var i = 0; i < wie; i++) {
      await tester.pump(const Duration(milliseconds: 25));
    }
  }

  /// Wartet immer, bis der Bildschirm geladen hat: Bis dahin zeigt er nur
  /// einen Ladekreis und keinen Regler (#522). [bis]: Unter Last (die ganze
  /// Suite auf einmal) kommt der Stand aus der Datenbank später an; dann
  /// weiter takten, bis er da ist.
  Future<void> zeige(WidgetTester tester, {bool Function()? bis}) async {
    bool fertig() =>
        find.byType(Slider).evaluate().isNotEmpty && (bis?.call() ?? true);
    // Hoch genug, dass die ganze Reglerspalte ohne Rollen dasteht -
    // ein Regler ausserhalb des Bildes nimmt keine Geste an.
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        theme: buildDarkTheme(),
        home: DevelopScreen(asset: foto, db: db, paths: paths),
      ),
    );
    await tester.runAsync(() async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 25));
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      for (var i = 0; i < 200 && !fertig(); i++) {
        await tester.pump(const Duration(milliseconds: 25));
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    expect(
      find.byType(Slider),
      findsWidgets,
      reason: 'Der Bildschirm hat nicht fertig geladen.',
    );
    await takte(tester);
  }

  Future<void> abbauen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  /// Der Hinweis am Knopf der Beschneidungswarnung, solange der Shader
  /// zeichnen kann – woran ein Test erkennt, dass das Basisbild da ist.
  const shaderBereit =
      'Beschneidung anzeigen (Rot = ausgefressen, Blau = abgesoffen)';

  group('Ein unbearbeitetes Foto (#657)', () {
    /// **Unbearbeitete JPEG liefen in voller Auflösung.** Ohne
    /// gespeicherte Entwicklung zeigt der Bildschirm das Original, statt es
    /// einmal nativ zu rechnen – und nahm dafür die ganze Datei: Shader-
    /// Basis, gezeigtes Bild, Histogramm und Maskenwerkzeuge arbeiteten
    /// mit 24 oder 45 Megapixeln statt mit der Kante jeder anderen
    /// Vorschau. Gespeichert wird weiter aus dem Original.
    testWidgets('wird in der Kante der Vorschau bearbeitet', (tester) async {
      await tester.runAsync(() async {
        final datei = paths.absolute('originals/a1.jpg');
        await datei.parent.create(recursive: true);
        await datei.writeAsBytes(
          img.encodeJpg(img.Image(width: 2400, height: 1200)),
        );
      });
      await zeige(
        tester,
        bis: () => find.byTooltip(shaderBereit).evaluate().isNotEmpty,
      );

      final gezeigt = tester
          .widgetList<Image>(find.byType(Image))
          .map((b) => b.image)
          .whereType<MemoryImage>()
          .single
          .bytes;
      final bild = (await tester.runAsync(
        () async => img.decodeImage(gezeigt),
      ))!;
      expect((bild.width, bild.height), (1600, 800), reason: 'gezeigtes Bild');

      // Die Basis des Shaders ist zu sehen, solange die Beschneidungswarnung
      // an ist.
      await tester.tap(find.byTooltip(shaderBereit));
      await takte(tester, 4);
      final basis = tester
          .widget<DevelopShaderPreview>(find.byType(DevelopShaderPreview))
          .image;
      expect((basis.width, basis.height), (1600, 800), reason: 'Shader-Basis');
      await abbauen(tester);
    });
  });

  group('Der Fortschritt der Restaurierung', () {
    testWidgets('ohne Auftrag steht dort nichts', (tester) async {
      await zeige(tester);
      expect(find.text('KI-Restaurierung'), findsNothing);
      await abbauen(tester);
    });

    testWidgets('ein wartender Auftrag sagt, dass er wartet', (tester) async {
      await db.createRestoreJob(
        RestoreJobsCompanion.insert(
          id: 'j1',
          assetId: 'a1',
          status: 'queued',
          createdAt: DateTime(2026, 3, 6),
        ),
      );
      await zeige(
        tester,
        bis: () => find.textContaining('Wartet').evaluate().isNotEmpty,
      );
      expect(find.text('KI-Restaurierung'), findsOneWidget);
      expect(find.textContaining('Wartet'), findsOneWidget);
      await abbauen(tester);
    });

    testWidgets('ein laufender Auftrag zeigt Prozent und Restzeit', (
      tester,
    ) async {
      await db.createRestoreJob(
        RestoreJobsCompanion.insert(
          id: 'j1',
          assetId: 'a1',
          status: 'running',
          createdAt: DateTime.now().subtract(const Duration(seconds: 50)),
          startedAt: Value(
            DateTime.now().subtract(const Duration(seconds: 50)),
          ),
          tilesDone: const Value(10),
          tilesTotal: const Value(20),
        ),
      );
      await zeige(
        tester,
        bis: () => find.textContaining('50').evaluate().isNotEmpty,
      );
      expect(find.textContaining('50'), findsWidgets);
      await abbauen(tester);
    });

    testWidgets('der Auftrag eines anderen Fotos geht mich nichts an', (
      tester,
    ) async {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: 'a2',
              originalFileName: 'a2.jpg',
              relativePath: 'originals/a2.jpg',
              checksum: 'c2',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2026, 3, 5),
              importedAt: DateTime(2026, 3, 6),
            ),
          );
      await db.createRestoreJob(
        RestoreJobsCompanion.insert(
          id: 'j2',
          assetId: 'a2',
          status: 'running',
          createdAt: DateTime(2026, 3, 6),
        ),
      );
      await zeige(tester);
      expect(find.text('KI-Restaurierung'), findsNothing);
      await abbauen(tester);
    });
  });

  group('Der Verlauf', () {
    // Beide Renderwege (#690): Unter Linux und Windows rechnet der Shader
    // das gespeicherte Bild selbst (DevelopRender), unter macOS Core Image
    // über den Kanal. Im Prüfstand antwortet der Kanal sofort, der
    // Dart-Weg liest die Datei und wird hier nie fertig – wie ein Render,
    // der an einem grossen RAW noch rechnet. Der Verlauf darf an keinem
    // von beiden hängen.
    for (final (wie, dartWeg) in [
      ('wie unter macOS', false),
      ('wie unter Linux und Windows', true),
    ]) {
      group(wie, () {
        setUp(() => DevelopRender.istMassgeblichFuerTests = dartWeg);
        tearDown(() => DevelopRender.istMassgeblichFuerTests = null);

        testWidgets('haelt schon waehrend der Sitzung fest, was getan wurde', (
          tester,
        ) async {
          await zeige(tester);
          // Der Regler fuer die Belichtung steht ganz oben in der Spalte.
          final regler = find.byType(Slider).first;
          await tester.drag(regler, const Offset(60, 0));
          await takte(tester);

          await tester.tap(find.byIcon(Icons.history));
          await takte(tester, 20);

          // Nicht nur wann, auch was: Vorher stand hier eine Liste von
          // Zeitpunkten, und nichts sonst.
          expect(find.text('Diese Sitzung'), findsOneWidget);
          expect(find.text('Belichtung'), findsWidgets);
          expect(find.text('Stand beim Öffnen'), findsOneWidget);
          await abbauen(tester);
        });

        testWidgets('ohne jede Aenderung gibt es nichts zu zeigen', (
          tester,
        ) async {
          await zeige(tester);
          await tester.tap(find.byIcon(Icons.history));
          await takte(tester, 20);
          // Ein einziger Schritt ist kein Verlauf.
          expect(find.text('Diese Sitzung'), findsNothing);
          await abbauen(tester);
        });
      });
    }
  });
  group('Ansicht in Pixelgrösse (#662)', () {
    /// Was der Bildschirm über den Kanal rechnen lässt. Die Antwort ist
    /// ein graues JPEG in der verlangten Kante, wie Core Image es liefert.
    late List<Map<Object?, Object?>> renders;

    setUp(() async {
      DevelopRender.istMassgeblichFuerTests = false;
      // Auch unter Linux und Windows über den nachgebildeten Kanal (#690):
      // Ohne den Haken fragte isSupported dort gar nicht erst, es entstand
      // kein Vorschaubild, und die Pixelansicht wurde nie gebaut.
      NativeImageConverter.kanalFuerTests = true;
      renders = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('photo_vault/image_convert'),
            (aufruf) async {
              switch (aufruf.method) {
                case 'lensCorrectionStatus':
                  return 'keinRaw';
                case 'ping':
                  return true;
                case 'developImage':
                  final a = aufruf.arguments as Map<Object?, Object?>;
                  renders.add(a);
                  final kante = (a['maxDimension']! as int).clamp(1, 1600);
                  return img.encodeJpg(
                    img.Image(width: kante, height: (kante * 0.75).round()),
                  );
              }
              return null;
            },
          );
      await db.updateThumbnailInfo('a1', widthPx: 6000, heightPx: 4000);
      foto = (await db.assetById('a1'))!;
    });
    tearDown(() {
      DevelopRender.istMassgeblichFuerTests = null;
      NativeImageConverter.kanalFuerTests = null;
    });

    Future<void> waehle(WidgetTester tester, String eintrag) async {
      await tester.tap(find.byKey(const ValueKey('ansichtsschalter')));
      await takte(tester, 10);
      await tester.tap(find.text(eintrag).last);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await takte(tester, 20);
    }

    testWidgets('100 % rechnet nur den sichtbaren Ausschnitt', (tester) async {
      await zeige(tester);
      renders.clear();
      await waehle(tester, '100 %');

      expect(find.byKey(const ValueKey('pixelansicht')), findsOneWidget);
      final ausschnitt = renders.lastWhere(
        (r) => r.containsKey('zuschnittBreite'),
      );
      // Ein Stück aus der Mitte, gerechnet wie beim Speichern.
      expect(ausschnitt['zuschnittBreite']! as double, lessThan(0.5));
      expect(ausschnitt['quality'], 0.92);
      // Die lange Seite des Ausschnitts, in gespeicherten Punkten: Das
      // ganze Bild wird mit 4096 statt 6000 Punkten gespeichert.
      final lang = math.max(
        (ausschnitt['zuschnittBreite']! as double) * 6000,
        (ausschnitt['zuschnittHoehe']! as double) * 4000,
      );
      expect(
        ausschnitt['maxDimension'],
        closeTo(lang * 4096 / 6000, 1.5),
        reason: 'ein Punkt des Bildschirms je gespeichertem Punkt',
      );
      await abbauen(tester);
    });

    testWidgets('200 % zeigt halb so viel, Ziehen verschiebt', (tester) async {
      await zeige(tester);
      await waehle(tester, '100 %');
      final bei100 = renders.last['maxDimension']! as int;
      await waehle(tester, '200 %');
      final bei200 = renders.last;
      expect(bei200['maxDimension'], closeTo(bei100 / 2, 1));

      final links = bei200['zuschnittLinks']! as double;
      await tester.drag(
        find.byKey(const ValueKey('pixelansicht')),
        const Offset(-200, 0),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await takte(tester, 20);
      expect(
        renders.last['zuschnittLinks']! as double,
        greaterThan(links),
        reason: 'nach links gezogen heisst: weiter rechts im Bild',
      );
      await abbauen(tester);
    });

    testWidgets('Doppelklick passt wieder ein', (tester) async {
      await zeige(tester);
      await waehle(tester, '100 %');
      final ansicht = find.byKey(const ValueKey('pixelansicht'));
      await tester.tap(ansicht);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(ansicht);
      await takte(tester, 20);
      expect(ansicht, findsNothing);
      await abbauen(tester);
    });
  });

  group('Eine Farbtabelle von einem anderen Gerät (#739)', () {
    /// **Wer ohne die Datei speicherte, entfernte den Look für alle.** Bis
    /// 3.89 fiel der Pfad beim Öffnen weg, wenn die Tabelle hier fehlte;
    /// unter Windows stand er mit `\` in der Datenbank, und kein anderes
    /// Gerät fand sie.
    const pfad = 'luts/Film-0123456789abcdef.cube';
    late List<String> abgelegt;

    setUp(() async {
      DevelopRender.istMassgeblichFuerTests = false;
      melde.verlaufLeeren();
      abgelegt = [];
      paths.ablege = (relativ) async => abgelegt.add(relativ);
      await db.saveDevelopResult(
        'a1',
        settings: DevelopSettingsCompanion.insert(
          assetId: 'a1',
          exposure: const Value(0.5),
          // So schrieb ihn ein Windows-Rechner.
          lutPath: Value(pfad.replaceAll('/', r'\')),
          updatedAt: DateTime(2026, 3, 7),
        ),
        developedRelativePath: 'developed/a1.jpg',
      );
      foto = (await db.assetById('a1'))!;
    });
    tearDown(() {
      DevelopRender.istMassgeblichFuerTests = null;
      melde.verlaufLeeren();
    });

    Iterable<String> meldungen() => melde.verlauf.map((m) => m.text);

    Future<void> speichere(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Speichern'));
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 25));
      }
    }

    testWidgets('fehlt sie hier, bleibt sie eingetragen', (tester) async {
      await zeige(tester);
      expect(
        meldungen(),
        contains(contains('„Film“ fehlt auf diesem Rechner')),
      );

      await speichere(tester);
      expect(
        meldungen(),
        contains(contains('Ohne sie verlöre das Bild seinen Look')),
      );
      expect(abgelegt, isEmpty);
      final gespeichert = await tester.runAsync(
        () => db.developSettingsForAsset('a1'),
      );
      expect(gespeichert!.lutPath, pfad.replaceAll('/', r'\'));
      expect(find.byType(DevelopScreen), findsOneWidget);
      await abbauen(tester);
    });

    testWidgets('liegt sie hier, geht sie vor dem Speichern zum Server', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final datei = paths.absolute(pfad);
        await datei.parent.create(recursive: true);
        await datei.writeAsString(
          'LUT_3D_SIZE 2\n'
          '0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n',
        );
      });
      await zeige(tester);
      expect(meldungen(), isNot(contains(contains('fehlt auf diesem'))));

      await speichere(tester);
      // Mit `/`: So findet der Server sie, und so steht sie nach dem
      // Speichern in der Datenbank.
      expect(abgelegt, isNotEmpty);
      expect(abgelegt.first, pfad);
      await abbauen(tester);
    });

    testWidgets(
      'eine mit altem Namen geht unter ihrem eindeutigen zum Server',
      (tester) async {
        // So hiess sie bis 3.89. Unter diesem Namen abgelegt, überschrieben
        // zwei Rechner mit verschiedenen „Film.cube“ einander am Server.
        const alt = 'luts/Film.cube';
        const inhalt =
            'LUT_3D_SIZE 2\n'
            '0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n';
        await tester.runAsync(() async {
          final datei = paths.absolute(alt);
          await datei.parent.create(recursive: true);
          await datei.writeAsString(inhalt);
          await db.saveDevelopResult(
            'a1',
            settings: DevelopSettingsCompanion.insert(
              assetId: 'a1',
              exposure: const Value(0.5),
              lutPath: const Value(alt),
              updatedAt: DateTime(2026, 3, 8),
            ),
            developedRelativePath: 'developed/a1.jpg',
          );
          foto = (await db.assetById('a1'))!;
        });
        await zeige(tester);

        await speichere(tester);
        expect(abgelegt, isNotEmpty);
        expect(abgelegt, isNot(contains(alt)));
        expect(abgelegt.first, startsWith('luts/Film-'));
        expect(farbtabelleMitAltemNamen(abgelegt.first), isFalse);
        final kopie = await tester.runAsync(
          () => paths.absolute(abgelegt.first).readAsString(),
        );
        expect(kopie, inhalt);
        await abbauen(tester);
      },
    );

    /// Sichert den Reglerstand als Vorgabe [name] (#748).
    Future<void> sichereVorgabe(WidgetTester tester, String name) async {
      await tester.tap(find.byTooltip('Als Vorgabe sichern'));
      await takte(tester, 10);
      await tester.enterText(find.byType(TextField).last, name);
      await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 25));
      }
    }

    testWidgets('eine Vorgabe legt ihre Tabelle vorher ab – eine alte unter '
        'ihrem eindeutigen Namen (#748)', (tester) async {
      const alt = 'luts/Film.cube';
      const inhalt =
          'LUT_3D_SIZE 2\n'
          '0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n';
      await tester.runAsync(() async {
        final datei = paths.absolute(alt);
        await datei.parent.create(recursive: true);
        await datei.writeAsString(inhalt);
        await db.saveDevelopResult(
          'a1',
          settings: DevelopSettingsCompanion.insert(
            assetId: 'a1',
            exposure: const Value(0.5),
            lutPath: const Value(alt),
            updatedAt: DateTime(2026, 3, 8),
          ),
          developedRelativePath: 'developed/a1.jpg',
        );
        foto = (await db.assetById('a1'))!;
      });
      await zeige(tester);

      await sichereVorgabe(tester, 'Filmlook');
      expect(abgelegt, hasLength(1));
      expect(abgelegt.single, startsWith('luts/Film-'));
      final vorgabe = (await tester.runAsync(db.alleDevelopPresets))!.single;
      expect(vorgabe.name, 'Filmlook');
      expect(vorgabe.lutPath, abgelegt.single);
      expect(meldungen(), contains('Vorgabe „Filmlook“ gesichert'));
      await abbauen(tester);
    });

    testWidgets('fehlt sie, sichert „Als Vorgabe sichern“ nichts (#748)', (
      tester,
    ) async {
      await zeige(tester);
      await sichereVorgabe(tester, 'Ohne Tabelle');
      expect(
        meldungen(),
        contains(contains('Ohne sie verlöre das Bild seinen Look')),
      );
      expect(await tester.runAsync(db.alleDevelopPresets), isEmpty);
      expect(abgelegt, isEmpty);
      await abbauen(tester);
    });

    testWidgets('fehlt sie, sagt „Als Variante speichern“ das', (tester) async {
      // Bisher kam nur die allgemeine Meldung, die Variante lasse sich
      // nicht übernehmen.
      await zeige(tester);
      await tester.tap(find.byTooltip('Bearbeitungswerkzeuge'));
      await takte(tester, 10);
      await tester.tap(find.text('Als Variante speichern'));
      await takte(tester, 10);
      await tester.enterText(find.byType(TextField).last, 'Probe');
      await tester.tap(find.widgetWithText(FilledButton, 'Übernehmen'));
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 25));
      }
      expect(
        meldungen(),
        contains(contains('Ohne sie verlöre das Bild seinen Look')),
      );
      expect(
        meldungen(),
        isNot(contains(contains('Variante konnte nicht übernommen'))),
      );
      final varianten = await tester.runAsync(() => db.variantenFuer('a1'));
      expect(varianten, isEmpty);
      expect(abgelegt, isEmpty);
      await abbauen(tester);
    });
  });

  group('Mehrere Masken', () {
    /// **Nur die gewählte Maske wurde gespeichert.** Die Regler zeigen eine
    /// Maske zur Zeit. Wer an der ersten drehte und zur zweiten wechselte,
    /// verlor die erste, ohne dass etwas darauf hinwies.
    late int erste;
    late int zweite;

    Future<int> maske(String name) => db
        .into(db.developMasks)
        .insert(
          DevelopMasksCompanion.insert(
            assetId: 'a1',
            maskRelativePath: 'masken/$name.png',
            label: name,
            createdAt: DateTime(2026, 3, 7),
          ),
        );

    setUp(() async {
      erste = await maske('Himmel');
      zweite = await maske('Wiese');
    });

    double belichtung(WidgetTester tester) =>
        tester.widget<Slider>(find.byType(Slider).first).value;

    Future<void> ziehe(WidgetTester tester) async {
      final griff = await tester.startGesture(
        tester.getCenter(find.byType(Slider).first),
      );
      for (var i = 0; i < 6; i++) {
        await griff.moveBy(const Offset(8, 0));
        await tester.pump(const Duration(milliseconds: 25));
      }
      await griff.up();
      await takte(tester, 10);
    }

    Future<void> waehle(WidgetTester tester, String name) async {
      await tester.tap(find.text(name));
      await takte(tester, 10);
    }

    testWidgets('der Wechsel zur nächsten Maske verliert nichts', (
      tester,
    ) async {
      // Unter Last kommen die Masken später an als die festen Takte.
      await zeige(tester, bis: () => find.text('Himmel').evaluate().isNotEmpty);
      await waehle(tester, 'Himmel');
      expect(belichtung(tester), 0);
      await ziehe(tester);
      final gesetzt = belichtung(tester);
      expect(gesetzt, isNot(0));

      await waehle(tester, 'Wiese');
      expect(belichtung(tester), 0, reason: 'die zweite Maske ist unberührt');

      await waehle(tester, 'Himmel');
      expect(belichtung(tester), gesetzt);
      await abbauen(tester);
    });

    testWidgets(
      'beim Speichern landen alle Masken in der Datenbank',
      (tester) async {
        final bild = img.encodeJpg(img.Image(width: 8, height: 8));
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('photo_vault/image_convert'),
              (aufruf) async => switch (aufruf.method) {
                'lensCorrectionStatus' => 'keinRaw',
                'developImage' => bild,
                _ => null,
              },
            );
        await tester.runAsync(() async {
          final datei = paths.absolute('originals/a1.jpg');
          await datei.parent.create(recursive: true);
          await datei.writeAsBytes(bild);
        });
        // Unter Last kommen die Masken später an als die festen Takte.
        await zeige(
          tester,
          bis: () => find.text('Himmel').evaluate().isNotEmpty,
        );
        await waehle(tester, 'Himmel');
        await ziehe(tester);
        await waehle(tester, 'Wiese');
        await ziehe(tester);

        await tester.tap(find.byTooltip('Speichern'));
        // Datei und Datenbank laufen echt, der Takt des Bildschirms nicht:
        // Beides abwechselnd, bis der Bildschirm sich geschlossen hat.
        for (var i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 25));
          if (find.byType(DevelopScreen).evaluate().isEmpty) break;
        }

        final masken = await tester.runAsync(() => db.masksForAsset('a1'));
        final nachId = {for (final m in masken!) m.id: m};
        expect(nachId[erste]!.exposure, isNot(0));
        expect(nachId[zweite]!.exposure, isNot(0));
        await abbauen(tester);
      },
      // Unter Linux und Windows rendert der Shader; der braucht im
      // Prüfstand ein Fenster, das es hier nicht gibt.
      skip: !Platform.isMacOS,
    );
  });

  testWidgets(
    'ohne Original und ohne Server kein endloser Ladekreis (BEA-177)',
    (tester) async {
      // Verbunden, das Original liegt nicht hier, und der Server antwortet
      // nicht.
      paths.beschaffe = (_) async => throw Exception('keine Verbindung');
      // Unter Last kommen die Masken später an als die festen Takte.
      await zeige(tester, bis: () => find.text('Himmel').evaluate().isNotEmpty);
      // Das Nachsehen auf der Platte ist echte Ein-/Ausgabe.
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 25));
      }
      expect(
        find.text(
          'Das Original liegt nicht hier, und der Server ist nicht '
          'erreichbar.',
        ),
        findsWidgets,
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await abbauen(tester);
    },
  );

  group('Das Zurücksetzen', () {
    testWidgets('fragt vorher', (tester) async {
      await zeige(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Zurücksetzen'),
        ),
      );
      await takte(tester, 10);
      expect(find.text('Entwicklung entfernen?'), findsOneWidget);
      await tester.tap(find.text('Abbrechen'));
      await takte(tester, 10);
      expect(find.text('Entwicklung entfernen?'), findsNothing);
      await abbauen(tester);
    });
  });

  group(
    'Die Regler wirken beim Ziehen',
    () {
      /// **Sechs Regler zeigten waehrend des Ziehens nichts.** Die
      /// Live-Vorschau laeuft ueber den Shader, und der kann Schaerfe,
      /// Rauschunterdrueckung, Klarheit und Vignettierung gar nicht und
      /// den Weissabgleich nur genaehert (gemessen bis 6,1 % Abweichung).
      /// Sie standen deshalb auf `liveVorschau: false` – was hiess: der
      /// Regler bewegt sich, das Bild nicht, bis man loslaesst.
      ///
      /// Ein Render der Vorschau kostet gemessen 42 ms (6000×4000,
      /// Kante 1600). Waehrend des Ziehens nativ zu rechnen ist damit
      /// moeglich, und zwar genau statt genaehert.
      int rendervorgaenge = 0;

      setUp(() {
        rendervorgaenge = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('photo_vault/image_convert'),
              (aufruf) async {
                if (aufruf.method == 'developImage') rendervorgaenge++;
                return switch (aufruf.method) {
                  'lensCorrectionStatus' => 'keinRaw',
                  _ => null,
                };
              },
            );
      });

      /// Unter Last (die ganze Suite auf einmal) steht die Reglerspalte
      /// erst später da – vor der Zählung abwarten, nicht beim Ziehen.
      Future<void> zeigeMitReglern(WidgetTester tester) =>
          zeige(tester, bis: () => find.byType(Slider).evaluate().isNotEmpty);

      /// Zieht am Regler mit [beschriftung] in mehreren Schritten – so, wie
      /// ein Finger es tut, und nicht in einem Sprung. Gibt zurück, wie oft
      /// **vor** dem Loslassen gerechnet wurde.
      Future<int> ziehe(WidgetTester tester, String beschriftung) async {
        final zeile = find.ancestor(
          of: find.text(beschriftung),
          matching: find.byWidgetPredicate((w) => w is Column),
        );
        final regler = find.descendant(
          of: zeile,
          matching: find.byType(Slider),
        );
        final mitte = tester.getCenter(regler.first);
        final vorher = rendervorgaenge;
        final griff = await tester.startGesture(mitte);
        for (var i = 0; i < 6; i++) {
          await griff.moveBy(const Offset(8, 0));
          await takte(tester, 6);
        }
        final waehrend = rendervorgaenge - vorher;
        await griff.up();
        await takte(tester, 20);
        return waehrend;
      }

      testWidgets('die Vignettierung rechnet schon waehrend des Ziehens', (
        tester,
      ) async {
        await zeigeMitReglern(tester);
        final vorher = rendervorgaenge;
        await ziehe(tester, 'Vignettierung');
        // Mehr als der eine Render, der frueher erst nach dem Loslassen
        // kam: Das Bild ist dem Regler gefolgt.
        expect(
          rendervorgaenge - vorher,
          greaterThan(1),
          reason: 'waehrend des Ziehens wurde nicht gerechnet',
        );
        await abbauen(tester);
      });

      testWidgets('es laeuft trotzdem immer nur ein Render', (tester) async {
        // Ohne diese Regel waere eine langsame Datei - ein RAW geht durch
        // CIRAWFilter - eine Warteschlange, die nie leer wird.
        await zeigeMitReglern(tester);
        final vorher = rendervorgaenge;
        await ziehe(tester, 'Klarheit');
        final anzahl = rendervorgaenge - vorher;
        expect(anzahl, greaterThan(1));
        expect(
          anzahl,
          lessThanOrEqualTo(8),
          reason: 'je Bewegung hoechstens ein Render, plus Nachzuegler',
        );
        await abbauen(tester);
      });

      testWidgets('auch sie stehen danach im Verlauf', (tester) async {
        // Diese Regler laufen nicht ueber den Entpreller, und dort wird
        // der Schritt sonst festgehalten - ohne Nachfassen fehlten sie im
        // Verlauf ganz.
        await zeigeMitReglern(tester);
        await ziehe(tester, 'Klarheit');
        await tester.tap(find.byIcon(Icons.history));
        await takte(tester, 20);
        expect(find.text('Diese Sitzung'), findsOneWidget);
        expect(find.text('Klarheit'), findsWidgets);
        await abbauen(tester);
      });

      testWidgets('die Belichtung bleibt beim Shader', (tester) async {
        // Sie ist im Shader genau (0,1 % Abweichung) - dort waere ein
        // nativer Render je Bewegung verschenkte Arbeit. Das gilt aber
        // nur, wenn der Shader auch zeichnen kann: mit Basisbild, also
        // mit einem Original, das sich lesen laesst.
        await tester.runAsync(() async {
          final datei = paths.absolute('originals/a1.jpg');
          await datei.parent.create(recursive: true);
          await datei.writeAsBytes(
            img.encodeJpg(img.Image(width: 64, height: 48)),
          );
        });
        await zeige(
          tester,
          bis: () => find.byTooltip(shaderBereit).evaluate().isNotEmpty,
        );
        final vorher = rendervorgaenge;
        await ziehe(tester, 'Belichtung');
        expect(
          rendervorgaenge - vorher,
          lessThanOrEqualTo(2),
          reason: 'waehrend des Ziehens zeichnet der Shader',
        );
        await abbauen(tester);
      });

      /// **Zugeschnitten folgte das Bild erst nach dem Loslassen (#655).**
      /// Mit Zuschnitt oder Drehung zeigt der Bildschirm nie den Shader,
      /// sondern immer das nativ gerechnete Bild. Die Regler, die der
      /// Shader zeigen kann, liefen trotzdem ueber den Entpreller – und der
      /// schob seinen Render bei jedem Punkt Reglerweg weiter hinaus.
      /// Ebenso Kurve und Farbmischer, die erst am Ende ihrer Geste
      /// rechnen liessen.
      for (final beschriftung in ['Belichtung', 'Dynamik']) {
        testWidgets(
          'zugeschnitten rechnet $beschriftung schon waehrend des Ziehens',
          (tester) async {
            await db
                .into(db.developSettings)
                .insert(
                  DevelopSettingsCompanion.insert(
                    assetId: 'a1',
                    cropJson: Value(
                      Bildzuschnitt(links: 0.25, breite: 0.5).json,
                    ),
                    updatedAt: DateTime(2026, 3, 7),
                  ),
                );
            await zeigeMitReglern(tester);
            expect(
              await ziehe(tester, beschriftung),
              greaterThan(0),
              reason: 'vor dem Loslassen wurde nicht gerechnet',
            );
            await abbauen(tester);
          },
        );
      }
    },
    skip: Platform.isMacOS
        ? false
        : 'Der native Live-Render ist nur der maßgebliche macOS-Pfad.',
  );

  group(
    'Immer nur ein Render (#658)',
    () {
      /// **Zwei schnelle Änderungen rechneten nebeneinander.** Der
      /// Entpreller lässt je gesetzter Änderung einen Render durch – und
      /// startete ihn auch, wenn der vorige noch lief. Verworfen wurde nur
      /// dessen Ergebnis, nicht die Arbeit; unter Linux und Windows hiess
      /// das zwei Umwandlungen desselben RAW zugleich.
      var laufend = 0;
      var hoechstens = 0;
      var anzahl = 0;

      setUp(() {
        laufend = 0;
        hoechstens = 0;
        anzahl = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('photo_vault/image_convert'),
              (aufruf) async {
                if (aufruf.method == 'developImage') {
                  anzahl++;
                  laufend++;
                  if (laufend > hoechstens) hoechstens = laufend;
                  // Länger als der Entpreller: Die zweite Änderung kommt,
                  // während die erste noch gerechnet wird.
                  await Future<void>.delayed(const Duration(milliseconds: 400));
                  laufend--;
                  return null;
                }
                return switch (aufruf.method) {
                  'lensCorrectionStatus' => 'keinRaw',
                  _ => null,
                };
              },
            );
      });

      testWidgets('eine zweite Änderung wartet auf den laufenden', (
        tester,
      ) async {
        await zeige(tester);
        // Was das Öffnen rechnet, ist vorbei.
        await takte(tester, 40);
        expect(laufend, 0);
        hoechstens = 0;
        final vorher = anzahl;

        final schalter = find.text('Automatischer Weißabgleich');
        await tester.tap(schalter);
        // Der Entpreller ist durch, der erste Render läuft.
        await takte(tester, 12);
        await tester.tap(schalter);
        // Auch der zweite Entpreller ist durch; der erste rechnet noch.
        await takte(tester, 12);
        await takte(tester, 40);

        expect(hoechstens, 1, reason: 'zwei Render liefen zugleich');
        expect(
          anzahl - vorher,
          2,
          reason: 'der zweite Stand muss trotzdem gerechnet werden',
        );
        await abbauen(tester);
      });
    },
    skip: Platform.isMacOS
        ? false
        : 'Unter Linux und Windows rendert der Shader; der braucht im '
              'Prüfstand ein Fenster, das es hier nicht gibt.',
  );
}
