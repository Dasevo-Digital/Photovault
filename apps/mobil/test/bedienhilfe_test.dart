// #540: Kacheln und Bildlaufleiste für VoiceOver und TalkBack.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/raster.dart';
import 'package:photo_vault_mobil/sitzung.dart';

Rasterzeile _zeile(
  String id, {
  String type = 'IMAGE',
  double? dauer,
  bool favorit = false,
  int sterne = 0,
  String? farbe,
  DateTime? wann,
}) => Rasterzeile(
  id: id,
  type: type,
  originalFileName: '$id.jpg',
  relativePath: 'originals/$id.jpg',
  thumbnailRelativePath: null,
  fileCreatedAt: wann ?? DateTime(2024, 5, 3, 12),
  durationSeconds: dauer,
  isFavorite: favorit,
  isStackCover: false,
  stackId: null,
  stackSize: null,
  linkedAssetId: null,
  rating: sterne,
  colorLabel: farbe,
  widthPx: null,
  heightPx: null,
  latitude: null,
  longitude: null,
  cameraMake: null,
  isLocked: false,
);

Future<Sitzung> _sitzung(WidgetTester tester, List<String> ids) async {
  final ordner = Directory.systemTemp.createTempSync('pv_bedienhilfe_');
  addTearDown(() => ordner.deleteSync(recursive: true));
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  await tester.runAsync(() async {
    for (final id in ids) {
      await db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2024, 5, 3),
          importedAt: DateTime(2026),
        ),
      );
    }
  });
  final pfade = (await tester.runAsync(() => StoragePaths.forTesting(ordner)))!;
  return Sitzung()
    ..db = db
    ..paths = pfade;
}

Widget _app(Sitzung sitzung, List<Rasterzeile> zeilen) => MaterialApp(
  locale: const Locale('de'),
  localizationsDelegates: AppTexte.localizationsDelegates,
  supportedLocales: AppTexte.supportedLocales,
  home: Scaffold(
    body: AufnahmenRaster(sitzung: sitzung, zeilen: zeilen),
  ),
);

void main() {
  testWidgets('eine Kachel sagt, was sie zeigt, und ob sie gewählt ist', (
    tester,
  ) async {
    final griff = tester.ensureSemantics();
    final zeilen = [
      _zeile('v', type: 'VIDEO', dauer: 32, favorit: true, sterne: 4),
      _zeile('f', farbe: 'red'),
    ];
    final sitzung = await _sitzung(tester, ['v', 'f']);
    await tester.pumpWidget(_app(sitzung, zeilen));
    await tester.pumpAndSettle();
    final t = AppTexte.of(tester.element(find.byType(AufnahmenRaster)));

    const video = 'Video 0:32, 3. Mai 2024, Favorit, 4 Sterne';
    expect(kachelbeschreibung(t, 'de', zeilen[0]), video);
    expect(find.bySemanticsLabel(video), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel(video)),
      isSemantics(
        isButton: true,
        isImage: true,
        hasTapAction: true,
        hasLongPressAction: true,
      ),
    );
    expect(
      find.bySemanticsLabel('Foto, 3. Mai 2024, Farbmarke Rot'),
      findsOneWidget,
    );

    // Lange drücken – auch über die Bedienhilfe – wählt; danach sagt die
    // Kachel „ausgewählt“.
    tester.semantics.longPress(find.semantics.byLabel(video));
    await tester.pumpAndSettle();
    expect(find.text(t.auswahlAnzahl(1)), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel(video)),
      isSemantics(isSelected: true),
    );
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Foto, 3. Mai 2024, Farbmarke Rot'),
      ),
      isSemantics(isSelected: false),
    );
    griff.dispose();
  });

  testWidgets('die Bildlaufleiste ist ein Regler mit Monat und springt '
      'monatsweise', (tester) async {
    final griff = tester.ensureSemantics();
    final zeilen = [
      for (var m = 12; m >= 1; m--)
        for (var i = 0; i < 12; i++)
          _zeile('m$m-$i', wann: DateTime(2024, m, 10)),
    ];
    final sitzung = await _sitzung(tester, [for (final z in zeilen) z.id]);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: AufnahmenRaster(
            sitzung: sitzung,
            zeilen: zeilen,
            nachTagen: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final t = AppTexte.of(tester.element(find.byType(AufnahmenRaster)));
    final regler = find.bySemanticsLabel(t.bildlaufleiste);
    expect(regler, findsOneWidget);
    var knoten = tester.getSemantics(regler);
    expect(
      knoten,
      isSemantics(
        isSlider: true,
        hasIncreaseAction: true,
        hasDecreaseAction: false,
        value: 'Dezember 2024',
      ),
    );

    tester.semantics.increase(find.semantics.byLabel(t.bildlaufleiste));
    await tester.pumpAndSettle();
    knoten = tester.getSemantics(regler);
    expect(
      knoten,
      isSemantics(value: 'November 2024', hasDecreaseAction: true),
    );

    tester.semantics.decrease(find.semantics.byLabel(t.bildlaufleiste));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(regler), isSemantics(value: 'Dezember 2024'));
    griff.dispose();
  });

  testWidgets('das Raster erfüllt die Richtlinien für Bedienhilfen', (
    tester,
  ) async {
    final griff = tester.ensureSemantics();
    final zeilen = [
      for (var i = 0; i < 12; i++)
        _zeile('k$i', favorit: i.isEven, sterne: i % 5),
    ];
    final sitzung = await _sitzung(tester, [for (final z in zeilen) z.id]);
    await tester.pumpWidget(_app(sitzung, zeilen));
    await tester.pumpAndSettle();

    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    griff.dispose();
  });
}
