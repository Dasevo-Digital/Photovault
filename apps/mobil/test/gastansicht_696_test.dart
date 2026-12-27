// #696: Gastansicht – nur die gewählten Fotos, keine Knöpfe zum Teilen,
// Löschen oder für die Angaben, Verlassen nur mit der Gerätesperre.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/app_sperre.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/betrachter.dart';
import 'package:photo_vault_mobil/seiten/gastansicht.dart';
import 'package:photo_vault_mobil/sitzung.dart';
import 'package:photo_view/photo_view_gallery.dart';

import 'hilfen/kopie.dart';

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
  latitude: 47.5,
  longitude: 9.7,
  cameraMake: null,
  isLocked: false,
  stadt: 'Lindau',
);

void main() {
  late Sitzung sitzung;
  late List<String> gefragt;
  late bool antwort;
  late bool geraetHatSperre;

  Future<AppTexte> oeffne(WidgetTester tester, {int anzahl = 3}) async {
    final ordner = Directory.systemTemp.createTempSync('pv_gast_696_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final db = testkopie();
    addTearDown(db.close);
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    gefragt = [];
    antwort = false;
    geraetHatSperre = true;
    sitzung = Sitzung()
      ..db = db
      ..paths = pfade
      ..appSperre = AppSperre(
        pruefe: (grund) async {
          gefragt.add(grund);
          return antwort;
        },
        verfuegbar: () async => geraetHatSperre,
        abdecken: (_) async {},
        teileZustand: (_) async {},
        beiSperre: () async {},
        laufzeit: () async => 0,
      );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => starteGastansicht(context, sitzung, [
                for (var i = 0; i < anzahl; i++) _zeile('g$i'),
              ]),
              child: const Text('zeigen'),
            ),
          ),
        ),
      ),
    );
    return AppTexte.of(tester.element(find.text('zeigen')));
  }

  Future<void> starte(WidgetTester tester, AppTexte t) async {
    await tester.tap(find.text('zeigen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.gastStarten));
    await tester.pumpAndSettle();
  }

  Future<void> ende(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
  }

  testWidgets('nur die gewählten, ohne Teilen, Löschen und Angaben', (
    tester,
  ) async {
    final t = await oeffne(tester, anzahl: 5);
    await starte(tester, t);
    expect(find.byType(Betrachter), findsOneWidget);
    expect(
      tester.widget<PhotoViewGallery>(find.byType(PhotoViewGallery)).itemCount,
      5,
      reason: 'Wischen endet nach dem fünften',
    );
    for (final knopf in [
      t.betrachterTeilen,
      t.betrachterAngaben,
      t.betrachterPapierkorb,
      t.betrachterFavorit,
      t.betrachterMehr,
    ]) {
      expect(find.byTooltip(knopf), findsNothing, reason: knopf);
    }
    expect(find.byTooltip(t.gastBeenden), findsOneWidget);
    // Kein Ort für VoiceOver und TalkBack.
    final ansage = tester.getSemantics(find.byType(Betrachter));
    expect(ansage.toStringDeep(), isNot(contains('Lindau')));
    await ende(tester);
  });

  testWidgets('Zurück fragt nach der Gerätesperre; Abbrechen lässt sie '
      'stehen', (tester) async {
    final t = await oeffne(tester);
    await starte(tester, t);

    // Zurück (Android) mit „Abbrechen“ an der Sperre: bleibt.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(gefragt, [t.gastBeendenGrund]);
    expect(find.byType(Betrachter), findsOneWidget);

    // Der Knopf mit dem Schloss, diesmal bestätigt: weg.
    antwort = true;
    await tester.tap(find.byTooltip(t.gastBeenden));
    await tester.pumpAndSettle();
    expect(gefragt, hasLength(2));
    expect(find.byType(Betrachter), findsNothing);
    expect(find.text('zeigen'), findsOneWidget);
    await ende(tester);
  });

  testWidgets('nach einem App-Wechsel fragt sie, nicht nach Face ID allein', (
    tester,
  ) async {
    final t = await oeffne(tester);
    await starte(tester, t);

    // Der Dialog von Face ID macht die App nur inaktiv: keine Frage.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(gefragt, isEmpty);

    // Wirklich weg und wieder da: Abbrechen lässt sie stehen.
    for (final z in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(z);
    }
    await tester.pumpAndSettle();
    expect(gefragt, [t.gastBeendenGrund]);
    expect(find.byType(Betrachter), findsOneWidget);
    await ende(tester);
  });

  testWidgets('ohne Gerätesperre startet sie nicht', (tester) async {
    final t = await oeffne(tester);
    geraetHatSperre = false;
    await tester.tap(find.text('zeigen'));
    await tester.pumpAndSettle();
    expect(find.text(t.gastOhneSperre), findsOneWidget);
    expect(find.text(t.gastStarten), findsNothing);
    expect(find.byType(Betrachter), findsNothing);
    await ende(tester);
  });

  testWidgets('Abbrechen vor dem Start zeigt nichts', (tester) async {
    final t = await oeffne(tester);
    await tester.tap(find.text('zeigen'));
    await tester.pumpAndSettle();
    expect(find.text(t.gastText(3)), findsOneWidget);
    await tester.tap(find.text(t.abbrechen));
    await tester.pumpAndSettle();
    expect(find.byType(Betrachter), findsNothing);
    await ende(tester);
  });

  test('die App-Sperre der Sitzung prüft, sonst eine eigene', () {
    final eigene = AppSperre();
    expect(identical(gastschloss(Sitzung()..appSperre = eigene), eigene), true);
    expect(gastschloss(Sitzung()), isA<AppSperre>());
  });
}
