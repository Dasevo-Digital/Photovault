import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/services/native_image_converter.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/widgets/selection_action_bar.dart';

/// Der Schalter „HDR erhalten“ im Exportdialog (#669): nur, wo der Wandler
/// eine Gain Map schreiben kann, und vorgegeben aus.
void main() {
  late Directory temp;
  late AppDatabase db;
  late LibraryState library;
  var kann = true;

  setUp(() async {
    temp = Directory.systemTemp.createTempSync('pv_export_hdr_dialog_');
    db = AppDatabase(NativeDatabase.memory());
    library = LibraryState()
      ..db = db
      ..paths = await StoragePaths.forTesting(
        Directory(p.join(temp.path, 'lib')),
      );
    NativeImageConverter.kanalFuerTests = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('photo_vault/image_convert'),
          (aufruf) async => aufruf.method == 'canWriteGainMap' ? kann : null,
        );
  });
  tearDown(() async {
    NativeImageConverter.kanalFuerTests = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('photo_vault/image_convert'),
          null,
        );
    await db.close();
    temp.deleteSync(recursive: true);
  });

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => runBatchExport(context, library, const []),
            child: const Text('los'),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('los'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
  }

  testWidgets('mit Gain-Map-Wandler steht der Schalter da, aus', (
    tester,
  ) async {
    kann = true;
    await oeffne(tester);
    expect(find.text('HDR erhalten'), findsOneWidget);
    final schalter = find.byType(SwitchListTile);
    expect(tester.widget<SwitchListTile>(schalter).value, isFalse);
    await tester.tap(schalter);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(schalter).value, isTrue);
    // Geschlossen wird der Dialog ohne Fehler, auch während er ausblendet.
    await tester.tapAt(const Offset(5, 5));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('HDR erhalten'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ohne ihn fehlt der Schalter', (tester) async {
    kann = false;
    await oeffne(tester);
    expect(find.text('Gross – 4096 px'), findsOneWidget);
    expect(find.text('HDR erhalten'), findsNothing);
  });
}
