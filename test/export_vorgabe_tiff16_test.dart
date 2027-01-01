import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/l10n/app_localizations_de.dart';
import 'package:photo_vault/screens/export_presets_screen.dart';
import 'package:photo_vault/services/develop_render.dart';
import 'package:photo_vault/services/export_service.dart';
import 'package:photo_vault/state/library_state.dart';

/// Das Format einer Exportvorgabe (#788): JPEG oder 16-Bit-TIFF mit
/// Entwicklung – gespeichert in der Vorgabe, genannt in ihrer
/// Zusammenfassung, und unter Linux und Windows gesperrt mit Grund.
void main() {
  final de = AppTexteDe();
  late Directory wurzel;
  late AppDatabase db;
  late LibraryState library;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_vorgabe_tiff16_');
    db = AppDatabase(NativeDatabase.memory());
    library = LibraryState()
      ..db = db
      ..paths = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'l')),
      );
  });

  tearDown(() async {
    DevelopRender.istMassgeblichFuerTests = null;
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<void> editorOeffnen(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: ExportPresetsScreen(library: library),
      ),
    );
    await weiter(tester);
    await tester.tap(find.byTooltip(de.exportVorgabeNeu));
    await weiter(tester);
    await tester.enterText(
      find.widgetWithText(TextField, de.exportVorgabeName),
      'Druck',
    );
  }

  testWidgets('als 16-Bit-TIFF: ohne JPEG-Qualität, gespeichert und '
      'genannt', (tester) async {
    DevelopRender.istMassgeblichFuerTests = false;
    await editorOeffnen(tester);
    final qualitaet = find.textContaining('JPEG-Qualität');
    expect(qualitaet, findsOneWidget);

    await tester.tap(find.text(de.exportVorgabeFormatTiff16));
    await weiter(tester);
    expect(qualitaet, findsNothing);
    expect(find.text(de.exportVorgabeFormatTiff16Hinweis), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, de.allgSpeichern));
    await weiter(tester);
    final v = (await db.alleExportPresets()).single;
    expect((v.nachJpeg, v.format), (true, exportformatTiff16));
    expect(
      vorgabeZusammenfassung(de, v),
      startsWith(de.exportVorgabeTiff16Voll),
    );
    expect(Exportvorgabe.ausPreset(v).tiff16, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('unter Linux und Windows gesperrt, mit Grund; eine JPEG-'
      'Vorgabe bleibt ohne Format', (tester) async {
    DevelopRender.istMassgeblichFuerTests = true;
    await editorOeffnen(tester);
    expect(find.text(de.exportTiff16NurMac), findsOneWidget);
    await tester.tap(find.text(de.exportVorgabeFormatTiff16));
    await weiter(tester);
    expect(find.textContaining('JPEG-Qualität'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, de.allgSpeichern));
    await weiter(tester);
    expect((await db.alleExportPresets()).single.format, isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}

/// Kein `pumpAndSettle`: Die Liste zeigt beim Laden einen Kreisel.
Future<void> weiter(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}
