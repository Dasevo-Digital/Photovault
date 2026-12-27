// #701: Ein Tipp auf das Widget „Fotos aus …“ öffnet das Foto in der App;
// unter Android bekommt das Widget Verbindung und App-Sperre.
import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/gemeinsam.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/betrachter.dart';
import 'package:photo_vault_mobil/seiten/start.dart';
import 'package:photo_vault_mobil/sitzung.dart';
import 'package:photo_vault_mobil/widgetziel.dart';

import 'hilfen/kopie.dart';

const _widgetkanal = MethodChannel('de.dasevo.photovault/widgetziel');
const _gemeinsam = MethodChannel('de.dasevo.photovault/gemeinsam');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boten =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    boten.setMockMethodCallHandler(_widgetkanal, null);
    boten.setMockMethodCallHandler(_gemeinsam, null);
    debugDefaultTargetPlatformOverride = null;
  });

  group('Widgetziel', () {
    test('liest Foto und Teilung, leere Angaben zählen nicht', () {
      expect(Widgetziel.aus(null), isNull);
      expect(Widgetziel.aus({'id': ''}), isNull);
      expect(Widgetziel.aus({'id': 'a1'}), const Widgetziel(aufnahme: 'a1'));
      expect(
        Widgetziel.aus({'id': 'a1', 'geteilt': 't1'}),
        const Widgetziel(aufnahme: 'a1', geteilt: 't1'),
      );
      expect(
        Widgetziel.aus({'id': 'a1', 'geteilt': ''}),
        const Widgetziel(aufnahme: 'a1'),
      );
    });

    test('holt das gemerkte Foto über den Kanal ab', () async {
      final aufrufe = <String>[];
      boten.setMockMethodCallHandler(_widgetkanal, (c) async {
        aufrufe.add(c.method);
        return {'id': 'a1', 'geteilt': 't9'};
      });
      for (final p in [TargetPlatform.iOS, TargetPlatform.android]) {
        debugDefaultTargetPlatformOverride = p;
        expect(
          await Widgetkanal.offenes(),
          const Widgetziel(aufnahme: 'a1', geteilt: 't9'),
        );
      }
      // Am Rechner gibt es das Widget nicht.
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      expect(await Widgetkanal.offenes(), isNull);
      expect(aufrufe, ['offen', 'offen']);
    });

    test('ohne Gegenstelle nichts', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(await Widgetkanal.offenes(), isNull);
    });
  });

  group('Gemeinsam unter Android (#701)', () {
    test('Verbindung und App-Sperre ja, Backup-Ausnahme nein', () async {
      final aufrufe = <String>[];
      boten.setMockMethodCallHandler(_gemeinsam, (c) async {
        aufrufe.add(c.method);
        return null;
      });
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await Gemeinsam.setze(Uri.parse('https://server.test'), 'geheim');
      await Gemeinsam.setzeAppSperre(true);
      await Gemeinsam.loesche();
      await Gemeinsam.ohneBackup('/irgendwo');
      expect(aufrufe, ['setze', 'appSperre', 'loesche']);
    });
  });

  group('oeffneWidgetziel', () {
    Future<(Sitzung, BuildContext)> baue(WidgetTester tester) async {
      final ordner = Directory.systemTemp.createTempSync('pv_widget_701_');
      addTearDown(() => ordner.deleteSync(recursive: true));
      final db = testkopie();
      addTearDown(db.close);
      final pfade = (await tester.runAsync(
        () => StoragePaths.forTesting(ordner),
      ))!;
      for (final (id, gesperrt) in [
        ('frei', false),
        ('zu', true),
        ('zwei', false),
      ]) {
        await db.insertAsset(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: 'originals/$id.jpg',
            checksum: 'pruef-$id',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2024, 5, 1),
            importedAt: DateTime(2026),
            isLocked: Value(gesperrt),
          ),
        );
      }
      final sitzung = Sitzung()
        ..db = db
        ..paths = pfade;
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: Scaffold(body: Text('start')),
        ),
      );
      return (sitzung, tester.element(find.text('start')));
    }

    Future<void> ende(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 10));
    }

    testWidgets('öffnet das eigene Foto im Betrachter', (tester) async {
      final (sitzung, context) = await baue(tester);
      unawaited(
        oeffneWidgetziel(context, sitzung, const Widgetziel(aufnahme: 'frei')),
      );
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      final b = tester.widget<Betrachter>(find.byType(Betrachter));
      expect([for (final z in b.zeilen) z.id], ['frei']);
      expect(b.gast, isFalse);
      await ende(tester);
    });

    testWidgets('gesperrte und unbekannte Fotos öffnen nichts', (tester) async {
      final (sitzung, context) = await baue(tester);
      for (final id in ['zu', 'gibt-es-nicht']) {
        await tester.runAsync(
          () => oeffneWidgetziel(context, sitzung, Widgetziel(aufnahme: id)),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(Betrachter), findsNothing, reason: id);
      }
      await ende(tester);
    });

    group('auf der Startseite', () {
      late List<String> abgeholt;
      late List<Object?> antworten;

      /// Die App mit der Startseite; [antworten] sind der Reihe nach, was
      /// `offen` sagt (eine Future wartet), danach nichts.
      Future<void> starte(WidgetTester tester) async {
        final (sitzung, _) = await baue(tester);
        abgeholt = [];
        boten.setMockMethodCallHandler(_widgetkanal, (c) async {
          abgeholt.add(c.method);
          if (antworten.isEmpty) return null;
          final a = antworten.removeAt(0);
          return a is Future ? await a : a;
        });
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('de'),
            localizationsDelegates: AppTexte.localizationsDelegates,
            supportedLocales: AppTexte.supportedLocales,
            home: Start(sitzung: sitzung),
          ),
        );
        await tester.pumpAndSettle();
      }

      /// Wie die App, wenn unter iOS ein Tipp aufs Widget kommt.
      Future<void> neu(WidgetTester tester) async {
        await boten.handlePlatformMessage(
          _widgetkanal.name,
          _widgetkanal.codec.encodeMethodCall(const MethodCall('neu')),
          (_) {},
        );
        await tester.pump();
      }

      Future<void> bisGeladen(WidgetTester tester) async {
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pumpAndSettle();
      }

      List<List<String>> offene(WidgetTester tester) => [
        for (final b in tester.widgetList<Betrachter>(
          find.byType(Betrachter, skipOffstage: false),
        ))
          [for (final z in b.zeilen) z.id],
      ];

      testWidgets('ein zweiter Tipp öffnet sein Foto, auch wenn das erste '
          'noch offen ist', (tester) async {
        antworten = [null];
        await starte(tester);
        expect(abgeholt, ['offen']);

        antworten = [
          {'id': 'frei'},
        ];
        await neu(tester);
        await bisGeladen(tester);
        expect(offene(tester), [
          ['frei'],
        ]);

        antworten = [
          {'id': 'zwei'},
        ];
        await neu(tester);
        await bisGeladen(tester);
        expect(abgeholt, ['offen', 'offen', 'offen']);
        expect(offene(tester), [
          ['frei'],
          ['zwei'],
        ]);
        await ende(tester);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

      testWidgets('ein Tipp, während die Frage noch läuft, wird gleich danach '
          'abgeholt', (tester) async {
        final erste = Completer<Object?>();
        antworten = [erste.future];
        await starte(tester);
        expect(abgeholt, ['offen']);

        // Die Szene merkt sich das Foto erst nach der ersten Frage.
        antworten = [
          {'id': 'frei'},
        ];
        await neu(tester);
        expect(abgeholt, ['offen'], reason: 'die erste läuft noch');
        erste.complete(null);
        await bisGeladen(tester);
        expect(abgeholt, ['offen', 'offen']);
        expect(offene(tester), [
          ['frei'],
        ]);
        await ende(tester);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    });
  });
}
