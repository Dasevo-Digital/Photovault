import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/camera_presets_screen.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';

/// Urheber und Copyright je Kamera (#542): Der Dialog der Kamera-Presets
/// nimmt sie auf, die Liste zeigt sie, und leer gelassen heisst „die
/// Vorlage der Bibliothek“.
void main() {
  final t = lookupAppTexte(const Locale('de'));
  late AppDatabase db;
  late LibraryState library;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    library = LibraryState()..db = db;
  });

  tearDown(() async {
    library.dispose();
    await db.close();
  });

  /// Die Ströme der Datenbank brauchen echte Zeit.
  Future<void> warte(WidgetTester tester, [int runden = 10]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('anlegen mit Urheber und Copyright, dann wieder leeren', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: CameraPresetsScreen(library: library),
      ),
    );
    await warte(tester);

    await tester.tap(find.byType(FloatingActionButton));
    await warte(tester);
    expect(find.text(t.presetUrheberText('{jahr}')), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, t.presetHersteller),
      'Canon',
    );
    await tester.enterText(
      find.widgetWithText(TextField, t.presetModell),
      'Canon EOS R10',
    );
    await tester.enterText(
      find.widgetWithText(TextField, t.presetUrheber),
      ' Anna ',
    );
    await tester.enterText(
      find.widgetWithText(TextField, t.presetRechte),
      '© {jahr} Anna',
    );
    await tester.tap(find.widgetWithText(FilledButton, t.allgSpeichern));
    await warte(tester);

    var k = (await tester.runAsync(
      () => db.select(db.cameraPresets).getSingle(),
    ))!;
    expect((k.urheber, k.rechte), ('Anna', '© {jahr} Anna'));
    expect(find.textContaining(t.presetZeileUrheber('Anna')), findsOneWidget);
    final vorlagen = (await tester.runAsync(db.urhebervorlagen))!;
    expect(vorlagen.fuer('Canon', 'Canon EOS R10', 2022).rechte, '© 2022 Anna');

    // Wieder geleert: Dann gilt die Vorlage der Bibliothek.
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await warte(tester);
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, t.presetUrheber))
          .controller!
          .text,
      'Anna',
    );
    await tester.enterText(find.widgetWithText(TextField, t.presetUrheber), '');
    await tester.enterText(find.widgetWithText(TextField, t.presetRechte), '');
    await tester.tap(find.widgetWithText(FilledButton, t.allgSpeichern));
    await warte(tester);
    k = (await tester.runAsync(() => db.select(db.cameraPresets).getSingle()))!;
    expect((k.urheber, k.rechte), (null, null));
    expect(find.textContaining(t.presetZeileUrheber('Anna')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
