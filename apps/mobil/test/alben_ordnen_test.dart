// #542: Alben am Telefon ordnen – Ordner als Abschnitte, Beschreibung,
// Sortierung und eigene Reihenfolge; alles als Befehl und mit
// „Rückgängig“.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/reihenfolge.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/albenordnung.dart';
import 'package:photo_vault_mobil/seiten/alben.dart';
import 'package:photo_vault_mobil/seiten/albumreihenfolge.dart';
import 'package:photo_vault_mobil/sitzung.dart';

import 'hilfen/kopie.dart';

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('de'),
  localizationsDelegates: AppTexte.localizationsDelegates,
  supportedLocales: AppTexte.supportedLocales,
  home: home,
);

/// Eine Kopie mit den Alben „Sommer“ (oben), „Winter“ im Ordner „Reisen“
/// und dem leeren Ordner „Leer“; in „Sommer“ liegen drei Fotos.
Future<(Sitzung, AppDatabase, List<Befehl<Object?>>)> _sitzung(
  WidgetTester tester,
) async {
  final ordner = Directory.systemTemp.createTempSync('pv_alben_ordnen_');
  addTearDown(() => ordner.deleteSync(recursive: true));
  final db = testkopie();
  addTearDown(db.close);
  await tester.runAsync(() async {
    for (final (i, id) in ['f1', 'f2', 'f3'].indexed) {
      await db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2025, 1, 1 + i),
          importedAt: DateTime(2026),
        ),
      );
    }
    await db.fuehreAus(AlbumAnlegen('sommer', 'Sommer', DateTime(2026, 2)));
    await db.fuehreAus(AlbumAnlegen('winter', 'Winter', DateTime(2026, 1)));
    await db.fuehreAus(const AlbumFuellen('sommer', ['f1', 'f2', 'f3']));
    await db.fuehreAus(AlbumOrdnerAnlegen('reisen', 'Reisen', DateTime(2026)));
    await db.fuehreAus(
      AlbumOrdnerAnlegen('leer', 'Leer', DateTime(2026), position: 2),
    );
    await db.fuehreAus(const AlbumOrdnerAnordnen({'reisen': 1}));
    await db.fuehreAus(
      const AlbenEinordnen({'winter': (ordnerId: 'reisen', position: null)}),
    );
  });
  final befehle = <Befehl<Object?>>[];
  db.befehlsbeobachter.add((b, _) => befehle.add(b));
  final pfade = (await tester.runAsync(() => StoragePaths.forTesting(ordner)))!;
  final sitzung = Sitzung()
    ..db = db
    ..paths = pfade;
  return (sitzung, db, befehle);
}

Future<void> _ruhe(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Baut ab und lässt die Ströme der Kopie auslaufen.
Future<void> _ende(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
}

Future<void> _tippe(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await _ruhe(tester);
}

Future<AlbumData> _album(
  WidgetTester tester,
  AppDatabase db,
  String id,
) async => (await tester.runAsync(
  () => db.alleAlben(),
))!.firstWhere((a) => a.id == id);

Future<List<AlbumOrdnerData>> _ordner(
  WidgetTester tester,
  AppDatabase db,
) async => (await tester.runAsync(() => db.watchAlbumOrdner().first))!;

Future<List<String>> _reihe(WidgetTester tester, AppDatabase db) async => [
  for (final a in (await tester.runAsync(
    () => db.watchAlbumAssets('sommer').first,
  ))!)
    a.id,
];

/// Die Albenliste auf einem Telefon hochkant.
Future<AppTexte> _albenliste(WidgetTester tester, Sitzung sitzung) async {
  tester.view.physicalSize = const Size(400, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(Scaffold(body: Alben(sitzung: sitzung))));
  await _ruhe(tester);
  return AppTexte.of(tester.element(find.byType(Alben)));
}

/// Die Seite des Albums „Sommer“, geöffnet aus einer anderen.
Future<AppTexte> _albumseite(
  WidgetTester tester,
  Sitzung sitzung,
  AppDatabase db,
) async {
  final album = await _album(tester, db, 'sommer');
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
  return AppTexte.of(tester.element(find.byType(AlbumSeite)));
}

void main() {
  test('Abschnitte: oben, was in keinem Ordner liegt, dann jeder Ordner in '
      'seiner Reihenfolge; ein unbekannter Ordner fällt nach oben', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.fuehreAus(AlbumAnlegen('a', 'A', DateTime(2026, 3)));
    await db.fuehreAus(AlbumAnlegen('b', 'B', DateTime(2026, 2)));
    await db.fuehreAus(AlbumAnlegen('c', 'C', DateTime(2026, 1)));
    await db.fuehreAus(AlbumOrdnerAnlegen('o1', 'Eins', DateTime(2026)));
    await db.fuehreAus(AlbumOrdnerAnlegen('o2', 'Zwei', DateTime(2026)));
    await db.fuehreAus(const AlbumOrdnerAnordnen({'o2': 1, 'o1': 2}));
    await db.fuehreAus(
      const AlbenEinordnen({
        'a': (ordnerId: 'o1', position: null),
        'c': (ordnerId: 'weg', position: null),
      }),
    );
    final abschnitte = albenAbschnitte(
      await db.watchAlbums().first,
      await db.watchAlbumOrdner().first,
    );
    expect(
      [
        for (final a in abschnitte)
          '${a.ordner?.name ?? 'oben'}: ${a.alben.map((x) => x.name).join(' ')}',
      ],
      ['oben: B C', 'Zwei: ', 'Eins: A'],
    );
  });

  testWidgets('die Albenliste zeigt die Ordner als Abschnitte; ein langer '
      'Druck legt ein Album in einen Ordner, „Rückgängig“ holt es zurück', (
    tester,
  ) async {
    final (sitzung, db, befehle) = await _sitzung(tester);
    final t = await _albenliste(tester, sitzung);

    double y(Finder f) => tester.getTopLeft(f).dy;
    expect(find.text(t.navAlben), findsOneWidget);
    expect(y(find.text(t.navAlben)), lessThan(y(find.text('Sommer'))));
    expect(y(find.text('Sommer')), lessThan(y(find.text('Reisen'))));
    expect(y(find.text('Reisen')), lessThan(y(find.text('Winter'))));
    expect(y(find.text('Winter')), lessThan(y(find.text('Leer'))));
    expect(find.text(t.albenOrdnerLeer), findsOneWidget);

    await tester.longPress(find.text('Sommer'));
    await _ruhe(tester);
    // Im Blatt: der Ordner, nicht die Überschrift der Liste.
    await _tippe(tester, find.widgetWithText(ListTile, 'Reisen'));

    final b = befehle.whereType<AlbenEinordnen>().single;
    expect(b.alben['sommer']?.ordnerId, 'reisen');
    expect((await _album(tester, db, 'sommer')).ordnerId, 'reisen');
    expect(y(find.text('Reisen')), lessThan(y(find.text('Sommer'))));
    expect(find.text(t.albumVerschoben('Sommer')), findsOneWidget);

    await _tippe(tester, find.text(t.variantenRueckgaengig));
    expect((await _album(tester, db, 'sommer')).ordnerId, isNull);
    expect(befehle.whereType<AlbenEinordnen>(), hasLength(2));
    await _ende(tester);
  });

  testWidgets('„Nach hinten“ stellt ein Album hinter seinen Nachbarn', (
    tester,
  ) async {
    final (sitzung, db, befehle) = await _sitzung(tester);
    await tester.runAsync(
      () => db.fuehreAus(AlbumAnlegen('herbst', 'Herbst', DateTime(2026))),
    );
    final t = await _albenliste(tester, sitzung);
    expect(
      tester.getTopLeft(find.text('Sommer')).dx,
      lessThan(tester.getTopLeft(find.text('Herbst')).dx),
    );
    await tester.longPress(find.text('Sommer'));
    await _ruhe(tester);
    // Ganz vorn: „Nach vorn“ geht nicht.
    expect(
      tester
          .widget<ListTile>(find.widgetWithText(ListTile, t.albumNachVorn))
          .enabled,
      isFalse,
    );
    await _tippe(tester, find.text(t.albumNachHinten));
    expect(befehle.whereType<AlbenEinordnen>(), hasLength(1));
    final oben = [
      for (final a in (await tester.runAsync(() => db.watchAlbums().first))!)
        if (a.ordnerId == null) a.name,
    ];
    expect(oben, ['Herbst', 'Sommer']);
    expect(
      tester.getTopLeft(find.text('Herbst')).dx,
      lessThan(tester.getTopLeft(find.text('Sommer')).dx),
    );
    await _ende(tester);
  });

  testWidgets('Ordner anlegen, umbenennen und auflösen – Auflösen lässt die '
      'Alben oben und lässt sich zurücknehmen', (tester) async {
    final (sitzung, db, befehle) = await _sitzung(tester);
    final t = await _albenliste(tester, sitzung);

    await _tippe(tester, find.byTooltip(t.albenOrdnerNeu));
    await tester.enterText(find.byType(TextField), 'Familie');
    await _tippe(
      tester,
      find.widgetWithText(FilledButton, t.auswahlAlbumAnlegen),
    );
    expect(befehle.whereType<AlbumOrdnerAnlegen>().single.name, 'Familie');
    expect(find.text('Familie'), findsOneWidget);

    await _tippe(tester, find.byTooltip(t.albenOrdnerMenue('Reisen')));
    await _tippe(tester, find.text(t.albenOrdnerUmbenennen));
    await tester.enterText(find.byType(TextField), 'Fernreisen');
    await _tippe(tester, find.widgetWithText(FilledButton, t.speichern));
    expect(
      befehle.whereType<AlbumOrdnerUmbenennen>().single.name,
      'Fernreisen',
    );
    expect(find.text('Fernreisen'), findsOneWidget);

    await _tippe(tester, find.byTooltip(t.albenOrdnerMenue('Fernreisen')));
    await _tippe(tester, find.text(t.albenOrdnerAufloesen));
    expect(
      find.text(t.albenOrdnerAufloesenFrage('Fernreisen')),
      findsOneWidget,
    );
    await _tippe(
      tester,
      find.widgetWithText(FilledButton, t.albenOrdnerAufloesen),
    );
    expect(befehle.whereType<AlbumOrdnerLoeschen>().single.ordnerId, 'reisen');
    expect([
      for (final o in await _ordner(tester, db)) o.id,
    ], isNot(contains('reisen')));
    expect((await _album(tester, db, 'winter')).ordnerId, isNull);
    expect(find.text('Winter'), findsOneWidget, reason: 'nicht gelöscht');

    await _tippe(tester, find.text(t.variantenRueckgaengig));
    final zurueck = (await _ordner(
      tester,
      db,
    )).firstWhere((o) => o.id == 'reisen');
    expect(zurueck.name, 'Fernreisen');
    expect((await _album(tester, db, 'winter')).ordnerId, 'reisen');
    await _ende(tester);
  });

  testWidgets('Beschreibung: im Menü bearbeiten, über den Fotos zu sehen, '
      'mit „Rückgängig“', (tester) async {
    final (sitzung, db, befehle) = await _sitzung(tester);
    final t = await _albumseite(tester, sitzung, db);

    await _tippe(tester, find.byIcon(Icons.more_vert));
    await _tippe(tester, find.text(t.albumBeschreibungBearbeiten));
    await tester.enterText(find.byType(TextField), 'Zwei Wochen am Meer.');
    await _tippe(tester, find.widgetWithText(FilledButton, t.speichern));

    expect(
      befehle.whereType<AlbumBeschreibungSetzen>().single.beschreibung,
      'Zwei Wochen am Meer.',
    );
    expect((await _album(tester, db, 'sommer')).beschreibung, isNotNull);
    expect(find.text('Zwei Wochen am Meer.'), findsOneWidget);

    await _tippe(tester, find.text(t.variantenRueckgaengig));
    expect((await _album(tester, db, 'sommer')).beschreibung, isNull);
    expect(find.text('Zwei Wochen am Meer.'), findsNothing);
    await _ende(tester);
  });

  testWidgets('Sortierung „Eigene Reihenfolge“, dann Anordnen: ein Foto am '
      'Griff nach unten gezogen, „Rückgängig“ stellt es zurück', (
    tester,
  ) async {
    final (sitzung, db, befehle) = await _sitzung(tester);
    final vorher = await _reihe(tester, db);
    expect(vorher, ['f3', 'f2', 'f1'], reason: 'neueste zuerst');
    final t = await _albumseite(tester, sitzung, db);

    await _tippe(tester, find.byIcon(Icons.more_vert));
    await _tippe(tester, find.textContaining(t.albumSortierung));
    await _tippe(tester, find.text(t.albumEigeneReihenfolge));
    expect(
      befehle.whereType<AlbumSortierungSetzen>().single.sortierung,
      Albumsortierung.eigene,
    );
    expect(
      (await _album(tester, db, 'sommer')).sortierung,
      Albumsortierung.eigene,
    );
    // Ohne Stellen bleibt es, wie es war – nach Datum.
    expect(await _reihe(tester, db), vorher);

    await _tippe(tester, find.widgetWithText(SnackBarAction, t.albumAnordnen));
    expect(find.byType(AlbumAnordnen), findsOneWidget);
    expect(find.text(t.albumAnordnenHinweis), findsOneWidget);

    // Das oberste Foto am Griff ganz nach unten.
    final griff = find.byIcon(Icons.drag_handle).first;
    expect(tester.widget<Icon>(griff).semanticLabel, t.albumAnordnenGriff);
    final zug = await tester.startGesture(tester.getCenter(griff));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await zug.moveBy(const Offset(0, 30));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await zug.up();
    await _ruhe(tester);

    final gesetzt = befehle.whereType<AlbumReihenfolgeSetzen>().single;
    expect(gesetzt.albumId, 'sommer');
    expect(await _reihe(tester, db), ['f2', 'f1', 'f3']);
    expect(find.text(t.albumReihenfolgeGeaendert), findsOneWidget);
    double y(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(y('f2.jpg'), lessThan(y('f1.jpg')));
    expect(y('f1.jpg'), lessThan(y('f3.jpg')));

    await _tippe(tester, find.text(t.variantenRueckgaengig));
    expect(await _reihe(tester, db), vorher);
    expect(y('f3.jpg'), lessThan(y('f2.jpg')));

    await _tippe(tester, find.text(t.albumAnordnenFertig));
    expect(find.byType(AlbumAnordnen), findsNothing);
    expect(find.byType(AlbumSeite), findsOneWidget);
    await _ende(tester);
  });

  testWidgets('Anordnen setzt die eigene Reihenfolge, wenn das Album noch '
      'nach Datum steht', (tester) async {
    final (sitzung, db, befehle) = await _sitzung(tester);
    final t = await _albumseite(tester, sitzung, db);
    await _tippe(tester, find.byIcon(Icons.more_vert));
    await _tippe(tester, find.text(t.albumAnordnen));
    expect(find.byType(AlbumAnordnen), findsOneWidget);
    expect(
      befehle.whereType<AlbumSortierungSetzen>().single.sortierung,
      Albumsortierung.eigene,
    );
    await _ende(tester);
  });
}
