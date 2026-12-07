// #542 Punkt 2: Favoriten und gewählte Alben des Telefons kommen bei der
// Sicherung in die Bibliothek – nur hinzufügen, jedes nur einmal, und ein
// Album der Bibliothek je Album des Telefons.
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/sicherung.dart';
import 'package:photo_vault_mobil/sicherung/dienst.dart';
import 'package:photo_vault_mobil/sicherung/kamerarolle.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';
import 'package:photo_vault_mobil/sicherung/uebernahme.dart';

Rolleneintrag _eintrag(String id, {bool favorit = false}) => Rolleneintrag(
  id: id,
  geaendert: DateTime(2026, 6, 1),
  aufgenommen: DateTime(2026, 6, 1, 12),
  video: false,
  dateien: (_) async => null,
  favorit: favorit,
);

class _Rolle implements Kamerarolle {
  _Rolle(this.liste);

  final List<Rolleneintrag> liste;

  @override
  Future<List<Rolleneintrag>> eintraege({required bool videos}) async => liste;

  @override
  Future<void> aufraeumen() async {}

  @override
  Future<int> loesche(List<String> ids) async => 0;

  @override
  Future<List<String>> vorhanden(List<String> ids) async => ids;
}

void main() {
  late Directory ordner;
  late Sicherungsstand stand;
  late AppDatabase db;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_uebernahme_');
    stand = Sicherungsstand.oeffne(ordner);
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    stand.schliesse();
    await db.close();
    ordner.deleteSync(recursive: true);
  });

  Future<void> aufnahme(String id, {bool favorit = false}) => db.insertAsset(
    AssetsCompanion.insert(
      id: id,
      originalFileName: '$id.jpg',
      relativePath: 'originals/$id.jpg',
      checksum: 'pruef-$id',
      type: 'IMAGE',
      fileCreatedAt: DateTime(2026, 6, 1),
      importedAt: DateTime(2026, 6, 2),
      isFavorite: Value(favorit),
    ),
  );

  void gesichert(String lokal, String aufnahme) => stand.erledige(
    lokal,
    DateTime(2026, 6, 1),
    ausgang: 'hochgeladen',
    aufnahme: aufnahme,
  );

  Future<bool> favorit(String id) async => (await (db.select(
    db.assets,
  )..where((t) => t.id.equals(id))).getSingle()).isFavorite;

  Future<Set<String>> inhalt(String albumId) async => {
    for (final z in await (db.select(
      db.albumAssets,
    )..where((t) => t.albumId.equals(albumId))).get())
      z.assetId,
  };

  Uebernahme uebernahme() => Uebernahme(stand: stand, db: db);

  test('ausgeschaltet geschieht nichts', () async {
    await aufnahme('a1');
    gesichert('l1', 'a1');
    final r = await uebernahme().fuehreAus(
      [_eintrag('l1', favorit: true)],
      [
        const Telefonalbum(id: 't1', name: 'Urlaub', eintraege: {'l1'}),
      ],
    );
    expect(r, (favoriten: 0, inAlben: 0));
    expect(await favorit('a1'), isFalse);
    expect(await db.alleAlben(), isEmpty);
  });

  test('Favoriten: nur hinzufügen und jeden nur einmal', () async {
    stand.einstellungen = const Sicherungseinstellungen(
      favoritenUebernehmen: true,
    );
    await aufnahme('a1');
    await aufnahme('a2', favorit: true);
    gesichert('l1', 'a1');
    gesichert('l2', 'a2');
    gesichert('l3', 'a3'); // gesichert, aber die Kopie kennt sie noch nicht
    final alle = [
      _eintrag('l1', favorit: true),
      _eintrag('l2'), // am Telefon kein Favorit – bleibt es in Photo Vault
      _eintrag('l3', favorit: true),
      _eintrag('l4', favorit: true), // noch nicht gesichert
    ];

    expect((await uebernahme().fuehreAus(alle, const [])).favoriten, 1);
    expect(await favorit('a1'), isTrue);
    expect(await favorit('a2'), isTrue, reason: 'nie zurückgenommen');

    // In Photo Vault zurückgenommen: kommt nicht wieder. a3 ist jetzt da.
    await db.setFavorite('a1', false);
    await aufnahme('a3');
    expect((await uebernahme().fuehreAus(alle, const [])).favoriten, 1);
    expect(await favorit('a1'), isFalse);
    expect(await favorit('a3'), isTrue);
  });

  test('Alben: einmal angelegt, danach nur dazu, nie entfernt', () async {
    stand.einstellungen = const Sicherungseinstellungen(
      albenUebernehmen: ['t1'],
    );
    for (final id in ['a1', 'a2', 'a3']) {
      await aufnahme(id);
    }
    gesichert('l1', 'a1');
    gesichert('l2', 'a2');
    var urlaub = const Telefonalbum(
      id: 't1',
      name: 'Urlaub',
      eintraege: {'l1', 'l2', 'l9'},
    );
    // Ein Album, das nicht gewählt ist, bleibt aussen vor.
    const anderes = Telefonalbum(id: 't9', name: 'Anderes', eintraege: {'l1'});

    expect(
      (await uebernahme().fuehreAus(const [], [urlaub, anderes])).inAlben,
      2,
    );
    final alben = await db.alleAlben();
    expect([for (final a in alben) a.name], ['Urlaub']);
    final id = alben.single.id;
    expect(await inhalt(id), {'a1', 'a2'});
    expect(stand.albumZu('t1'), id);

    // In Photo Vault herausgenommen; am Telefon kommt ein Foto dazu.
    await db.nimmAusAlbum(id, ['a2']);
    gesichert('l3', 'a3');
    urlaub = const Telefonalbum(
      id: 't1',
      name: 'Urlaub',
      eintraege: {'l1', 'l2', 'l3'},
    );
    expect((await uebernahme().fuehreAus(const [], [urlaub])).inAlben, 1);
    expect(await db.alleAlben(), hasLength(1), reason: 'kein zweites Album');
    expect(await inhalt(id), {'a1', 'a3'});
  });

  test(
    'ein gleichnamiges Album wird genommen, ein gelöschtes bleibt fort',
    () async {
      stand.einstellungen = const Sicherungseinstellungen(
        albenUebernehmen: ['t1'],
      );
      await aufnahme('a1');
      await aufnahme('a2');
      gesichert('l1', 'a1');
      await db.fuehreAus(AlbumAnlegen('schon', 'urlaub ', DateTime(2025)));
      const urlaub = Telefonalbum(id: 't1', name: 'Urlaub', eintraege: {'l1'});

      await uebernahme().fuehreAus(const [], [urlaub]);
      expect(await db.alleAlben(), hasLength(1));
      expect(await inhalt('schon'), {'a1'});

      // In Photo Vault gelöscht: Die Sicherung legt es nicht neu an.
      await db.nimmAusAlbum('schon', ['a1'], albumLoeschen: true);
      gesichert('l2', 'a2');
      const mehr = Telefonalbum(
        id: 't1',
        name: 'Urlaub',
        eintraege: {'l1', 'l2'},
      );
      expect((await uebernahme().fuehreAus(const [], [mehr])).inAlben, 0);
      expect(await db.alleAlben(), isEmpty);

      // Abgewählt und wieder gewählt: ein frisches Album.
      stand.vergissAlbum('t1');
      expect((await uebernahme().fuehreAus(const [], [mehr])).inAlben, 2);
      expect([for (final a in await db.alleAlben()) a.name], ['Urlaub']);
    },
  );

  test('der Dienst übernimmt nach dem Zählen; abwählen vergisst die '
      'Zuordnung', () async {
    await aufnahme('a1');
    gesichert('l1', 'a1');
    final dienstordner = Directory.systemTemp.createTempSync('pv_uebern_d_');
    addTearDown(() => dienstordner.deleteSync(recursive: true));
    Sicherungsstand.oeffne(dienstordner)
      ..einstellungen = const Sicherungseinstellungen(
        an: true,
        favoritenUebernehmen: true,
        albenUebernehmen: ['t1'],
      )
      ..erledige(
        'l1',
        DateTime(2026, 6, 1),
        ausgang: 'hochgeladen',
        aufnahme: 'a1',
      )
      ..schliesse();
    final gefragt = <List<String>>[];
    final d = Sicherungsdienst(
      ordner: dienstordner,
      server: Uri.parse('http://localhost:1/'),
      token: 'pv1_test',
      kopie: db,
      rolle: (_) => _Rolle([_eintrag('l1', favorit: true)]),
      telefonalben: (alben) async {
        gefragt.add(alben);
        return [
          const Telefonalbum(id: 't1', name: 'Urlaub', eintraege: {'l1'}),
        ];
      },
    )..zugriff = Zugriff.erlaubt;
    addTearDown(d.dispose);

    await d.zaehleUngesicherte();
    expect(gefragt, [
      ['t1'],
    ]);
    expect(await favorit('a1'), isTrue);
    final alben = await db.alleAlben();
    expect([for (final a in alben) a.name], ['Urlaub']);

    await d.setze(d.einstellungen.mit(albenUebernehmen: const []));
    final nachher = Sicherungsstand.oeffne(dienstordner);
    addTearDown(nachher.schliesse);
    expect(nachher.albumZu('t1'), isNull);
    expect(nachher.uebernommenIn('t1'), isEmpty);
  });

  testWidgets('die Schalter auf der Sicherungsseite', (tester) async {
    final dienstordner = Directory.systemTemp.createTempSync('pv_uebern_s_');
    addTearDown(() => dienstordner.deleteSync(recursive: true));
    Sicherungsstand.oeffne(dienstordner)
      ..einstellungen = const Sicherungseinstellungen(
        albenUebernehmen: ['t1', 't2'],
      )
      ..schliesse();
    final d = Sicherungsdienst(
      ordner: dienstordner,
      server: Uri.parse('http://localhost:1/'),
      token: 'pv1_test',
    );
    addTearDown(d.dispose);
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Sicherungsseite(dienst: d),
      ),
    );
    await tester.pumpAndSettle();
    final t = AppTexte.of(tester.element(find.byType(Sicherungsseite)));
    expect(find.text(t.sicherungAlbenUebernehmenAnzahl(2)), findsOneWidget);

    expect(d.einstellungen.favoritenUebernehmen, isFalse, reason: 'aus');
    await tester.tap(find.text(t.sicherungFavoritenUebernehmen));
    await tester.pumpAndSettle();
    expect(d.einstellungen.favoritenUebernehmen, isTrue);
  });
}
