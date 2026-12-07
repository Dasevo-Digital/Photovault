// #538: Alben, Schlagwörter und Farbmarken am Telefon pflegen.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/aufnahmeangaben.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/alben.dart';
import 'package:photo_vault_mobil/seiten/angaben.dart';
import 'package:photo_vault_mobil/seiten/auswahl.dart';
import 'package:photo_vault_mobil/sitzung.dart';

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('de'),
  localizationsDelegates: AppTexte.localizationsDelegates,
  supportedLocales: AppTexte.supportedLocales,
  home: home,
);

/// Eine Kopie mit den Aufnahmen [ids] im Album „album“, verbunden mit einem
/// Server, der jede Frage mit 404 beantwortet (älterer Server).
Future<(Sitzung, AppDatabase, List<Befehl<Object?>>)> _sitzung(
  WidgetTester tester,
  List<String> ids, {
  bool mitServer = true,
}) async {
  final ordner = Directory.systemTemp.createTempSync('pv_alben_pflegen_');
  addTearDown(() => ordner.deleteSync(recursive: true));
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final befehle = <Befehl<Object?>>[];
  await tester.runAsync(() async {
    for (final id in ids) {
      await db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2025),
          importedAt: DateTime(2026),
        ),
      );
    }
    await db.fuehreAus(
      AlbumAnlegen('album', 'Sommerurlaub in Italien 2024', DateTime(2026)),
    );
    await db.fuehreAus(AlbumFuellen('album', ids));
  });
  db.befehlsbeobachter.add((b, _) => befehle.add(b));
  final pfade = (await tester.runAsync(() => StoragePaths.forTesting(ordner)))!;
  final sitzung = Sitzung()
    ..db = db
    ..paths = pfade;
  if (mitServer) {
    final verbindung = Serververbindung(
      Uri.parse('https://fotos.example/'),
      't',
      client: MockClient((_) async => http.Response('', 404)),
    );
    sitzung.abgleich = Abgleich(db, verbindung);
  }
  return (sitzung, db, befehle);
}

Future<AlbumData> _album(WidgetTester tester, AppDatabase db) async =>
    (await tester.runAsync(db.alleAlben))!.single;

Future<void> _ruhe(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}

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
  latitude: null,
  longitude: null,
  cameraMake: null,
  isLocked: false,
);

/// Das Auswahlblatt allein, breit genug für alle Knöpfe.
Future<void> _blatt(
  WidgetTester tester,
  Sitzung sitzung,
  List<String> ids, {
  AlbumData? album,
}) async {
  tester.view.physicalSize = const Size(2400, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _app(
      Scaffold(
        body: const SizedBox.expand(),
        bottomSheet: Auswahlleiste(
          sitzung: sitzung,
          zeilen: [for (final id in ids) _zeile(id)],
          aufheben: () {},
          album: album,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tippe(WidgetTester tester, Finder f) async {
  // Das Blatt ist höchstens 640 breit; die Knöpfe lassen sich schieben.
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await _ruhe(tester);
}

void main() {
  testWidgets('die Titelleiste lässt dem Namen des Albums Platz, auch mit '
      'Server', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (sitzung, db, _) = await _sitzung(tester, ['a1']);
    final album = await _album(tester, db);
    await tester.pumpWidget(_app(AlbumSeite(sitzung: sitzung, album: album)));
    await _ruhe(tester);

    // Diashow und „⋯“; Kommentare erst, wenn das Album geteilt ist. Vorher
    // waren es mit Server sechs bis sieben.
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(IconButton),
      ),
      findsNWidgets(2),
    );
    final titel = tester.getSize(find.text(album.name));
    expect(titel.width, greaterThan(150));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('„Album löschen“ im Menü: nach Rückfrage ist das Album weg, '
      'die Fotos bleiben', (tester) async {
    final (sitzung, db, befehle) = await _sitzung(tester, ['a1', 'a2']);
    final album = await _album(tester, db);
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AlbumSeite(sitzung: sitzung, album: album),
                ),
              ),
              child: const Text('öffnen'),
            ),
          ),
        ),
      ),
    );
    await _tippe(tester, find.text('öffnen'));
    final t = AppTexte.of(tester.element(find.byType(AlbumSeite)));

    await _tippe(tester, find.byIcon(Icons.more_vert));
    await _tippe(tester, find.text(t.albumLoeschen));
    expect(find.text(t.albumLoeschenFrageGeteilt(album.name)), findsOneWidget);
    // Der Knopf im Dialog, nicht der Eintrag im Menü.
    await _tippe(tester, find.widgetWithText(FilledButton, t.albumLoeschen));

    expect(await tester.runAsync(db.alleAlben), isEmpty);
    expect((await tester.runAsync(db.alleAufnahmen))!.length, 2);
    expect(befehle.whereType<AusAlbumNehmen>().single.albumLoeschen, isTrue);
    expect(find.byType(AlbumSeite), findsNothing, reason: 'zurück');
  });

  testWidgets('„Aus Album“ nimmt die ganze Auswahl in einem Befehl heraus, '
      '„Rückgängig“ legt sie zurück', (tester) async {
    final (sitzung, db, befehle) = await _sitzung(tester, ['a1', 'a2', 'a3']);
    final album = await _album(tester, db);
    await _blatt(tester, sitzung, ['a1', 'a2'], album: album);
    final t = AppTexte.of(tester.element(find.byType(Auswahlleiste)));

    await _tippe(tester, find.text(t.auswahlAusAlbum));
    final drin = await tester.runAsync(
      () => db.imAlbum('album', ['a1', 'a2', 'a3']),
    );
    expect(drin, {'a3'});
    final b = befehle.whereType<AusAlbumNehmen>().single;
    expect(b.ids, ['a1', 'a2']);
    expect(b.albumLoeschen, isFalse);
    expect(find.text(t.auswahlAusAlbumFertig(2, album.name)), findsOneWidget);

    await _tippe(tester, find.text(t.variantenRueckgaengig));
    expect(
      await tester.runAsync(() => db.imAlbum('album', ['a1', 'a2', 'a3'])),
      {'a1', 'a2', 'a3'},
    );
  });

  testWidgets('„Titelbild“ nur bei einer Aufnahme, und es setzt das '
      'Titelbild', (tester) async {
    final (sitzung, db, _) = await _sitzung(tester, ['a1', 'a2']);
    final album = await _album(tester, db);
    await _blatt(tester, sitzung, ['a1', 'a2'], album: album);
    final t = AppTexte.of(tester.element(find.byType(Auswahlleiste)));
    expect(find.text(t.auswahlTitelbild), findsNothing);

    await _blatt(tester, sitzung, ['a2'], album: album);
    await _tippe(tester, find.text(t.auswahlTitelbild));
    expect((await _album(tester, db)).coverAssetId, 'a2');

    // Ohne Album gibt es beides nicht.
    await _blatt(tester, sitzung, ['a2']);
    expect(find.text(t.auswahlTitelbild), findsNothing);
    expect(find.text(t.auswahlAusAlbum), findsNothing);
  });

  testWidgets('Farbe für die Auswahl, mit „Rückgängig“', (tester) async {
    final (sitzung, db, _) = await _sitzung(tester, ['a1', 'a2']);
    await _blatt(tester, sitzung, ['a1', 'a2']);
    final t = AppTexte.of(tester.element(find.byType(Auswahlleiste)));
    Future<List<String?>> farben() async => [
      for (final id in ['a1', 'a2'])
        (await tester.runAsync(() => db.assetById(id)))!.colorLabel,
    ];

    await _tippe(tester, find.text(t.auswahlFarbe));
    await _tippe(tester, find.bySemanticsLabel(t.farbeGruen));
    expect(await farben(), ['green', 'green']);

    await _tippe(tester, find.text(t.variantenRueckgaengig));
    expect(await farben(), [null, null]);
  });

  testWidgets('Schlagwörter der Auswahl: hinzufügen für alle, entfernen '
      'nur von ihr – das Schlagwort bleibt', (tester) async {
    final (sitzung, db, _) = await _sitzung(tester, ['a1', 'a2', 'a3']);
    await tester.runAsync(
      () => db.fuehreAus(const SchlagwortAnheften(['a3'], 'Strand')),
    );
    await _blatt(tester, sitzung, ['a1', 'a2']);
    final t = AppTexte.of(tester.element(find.byType(Auswahlleiste)));
    Future<List<String>> von(String id) async => [
      for (final s in (await tester.runAsync(() => db.tagsForAsset(id)))!)
        s.name,
    ];

    await _tippe(tester, find.text(t.auswahlSchlagwort));
    expect(find.text(t.schlagwoerterKeine), findsOneWidget);
    await _tippe(tester, find.text(t.schlagwortHinzufuegen));
    // Klein geschrieben – es wird das vorhandene „Strand“.
    await tester.enterText(find.byType(TextField), 'strand');
    // Die Vorschläge liegen über dem Knopf; „Fertig“ auf der Tastatur.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _ruhe(tester);
    expect(await von('a1'), ['Strand']);
    expect(await von('a2'), ['Strand']);
    expect(find.text('Strand'), findsOneWidget);

    await _tippe(tester, find.byTooltip(t.schlagwortEntfernen('Strand')));
    expect(await von('a1'), isEmpty);
    expect(await von('a2'), isEmpty);
    expect(await von('a3'), ['Strand'], reason: 'nur von der Auswahl');
  });

  testWidgets('Angaben: Schlagwort hinzufügen und lösen, Farbmarke setzen '
      'und wieder abnehmen', (tester) async {
    final (sitzung, db, _) = await _sitzung(tester, ['a1'], mitServer: false);
    final angaben = (await tester.runAsync(() => aufnahmeangaben(db, 'a1')))!;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Angabenliste(sitzung: sitzung, angaben: angaben),
        ),
      ),
    );
    await _ruhe(tester);
    final t = AppTexte.of(tester.element(find.byType(Angabenliste)));
    Future<AssetData> a1() async =>
        (await tester.runAsync(() => db.assetById('a1')))!;

    await _tippe(tester, find.text(t.schlagwortHinzufuegen));
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Berge',
    );
    await _tippe(tester, find.text(t.schlagwortAnheften));
    expect(find.text('Berge'), findsOneWidget);
    expect(
      [
        for (final s in (await tester.runAsync(() => db.tagsForAsset('a1')))!)
          s.name,
      ],
      ['Berge'],
    );

    await _tippe(tester, find.byTooltip(t.schlagwortEntfernen('Berge')));
    expect(find.text('Berge'), findsNothing);
    expect(await tester.runAsync(() => db.tagsForAsset('a1')), isEmpty);
    // Das Schlagwort selbst bleibt (wie am Rechner).
    expect(
      [for (final s in (await tester.runAsync(db.alleTags))!) s.name],
      ['Berge'],
    );

    final blau = find.bySemanticsLabel(t.farbeBlau);
    await tester.ensureVisible(blau);
    await _tippe(tester, blau);
    expect((await a1()).colorLabel, 'blue');
    expect(tester.getSemantics(blau), isSemantics(isSelected: true));
    await _tippe(tester, blau);
    expect((await a1()).colorLabel, isNull);
  });
}
