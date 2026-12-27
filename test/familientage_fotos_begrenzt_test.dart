import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/erinnerungsfilter.dart';
import 'package:kern/services/familientage.dart' show Familientagart;
import 'package:kern/services/rueckblickseite.dart';
import 'package:kern/services/stammbaum.dart' show Verwandtschaft;

/// **Die Familientage lasen alle Fotos der Beteiligten (#679).**
///
/// Je Geburtstag holte der Rückblick alle Fotos der Person als volle
/// Zeilen und suchte die Geburtstage in Dart heraus, bei einem Paar las er
/// dreimal alle Fotos (je Person und zusammen) und nahm davon zwölf. Jetzt
/// fragt die Datenbank nur die Geburtstage ab bzw. begrenzt mit `LIMIT`.
///
/// Geprüft wird, dass dabei dieselben Fotos in derselben Reihenfolge
/// herauskommen: gegen den früheren Weg, der hier wörtlich steht, an einer
/// gemischten Bibliothek mit Papierkorb, Tresor, Archiv, Live-Foto-Videos,
/// Stapeln und einem Erinnerungsfilter.
void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  // ---- Der frühere Weg ----------------------------------------------------

  // Seit #718 ohne Archiviertes, wie der übrige Rückblick.
  Future<List<AssetData>> alleVon(List<String> ids) async => [
    for (final a in await db.filtereErinnerungsaufnahmen(
      await db.assetsFuerPersonen(ids),
    ))
      if (!a.isArchived) a,
  ];

  Future<List<String>> frueherGeburtstag(
    String id,
    DateTime geburt,
    int hoechstens,
  ) async {
    final alle = await alleVon([id]);
    bool amGeburtstag(DateTime d) {
      if (d.month != geburt.month) return false;
      if (d.day == geburt.day) return true;
      final schaltjahr = DateTime(d.year, 2, 29).month == 2;
      return geburt.month == 2 &&
          geburt.day == 29 &&
          d.day == 28 &&
          !schaltjahr;
    }

    final jeJahr = <int, List<AssetData>>{};
    for (final a in alle) {
      if (!amGeburtstag(a.fileCreatedAt)) continue;
      final liste = jeJahr.putIfAbsent(a.fileCreatedAt.year, () => []);
      if (liste.length < 3) liste.add(a);
    }
    if (jeJahr.isEmpty) return [for (final a in alle.take(hoechstens)) a.id];
    final jahre = jeJahr.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final j in jahre) ...jeJahr[j]!,
    ].take(hoechstens).map((a) => a.id).toList();
  }

  Future<List<String>> frueherVon(List<String> ids, int hoechstens) async {
    if (ids.length == 1) {
      return [for (final a in (await alleVon(ids)).take(hoechstens)) a.id];
    }
    final je = [
      for (final id in ids) await db.assetsFuerPersonen([id]),
    ];
    final beiAllen = je.skip(1).fold({
      for (final a in je.first) a.id,
    }, (s, liste) => s.intersection({for (final a in liste) a.id}));
    final alle = await alleVon(ids);
    final gemeinsam = [
      for (final a in alle)
        if (beiAllen.contains(a.id)) a,
    ];
    return [
      for (final a in (gemeinsam.isNotEmpty ? gemeinsam : alle).take(
        hoechstens,
      ))
        a.id,
    ];
  }

  // ---- Die Bibliothek -----------------------------------------------------

  final geburt = {
    'anna': DateTime(2018, 6, 14),
    'cleo': DateTime(2020, 2, 29),
    'ben': DateTime(2015, 3, 2),
  };

  Future<void> baueBibliothek() async {
    Future<void> person(String id, {DateTime? geboren, DateTime? tot}) =>
        db.createPerson(
          PeopleCompanion.insert(
            id: id,
            name: id,
            geburtsdatum: Value(geboren),
            sterbedatum: Value(tot),
          ),
        );
    for (final MapEntry(:key, :value) in geburt.entries) {
      await person(key, geboren: value);
    }
    await person(
      'oma',
      geboren: DateTime(1926, 10, 10),
      tot: DateTime(2010, 3, 1),
    );
    for (final id in ['paul', 'klara', 'max', 'lea', 'dora']) {
      await person(id);
    }
    await db.fuegeBeziehungHinzu('paul', 'klara', Verwandtschaft.partner);
    await db.fuegeBeziehungHinzu('max', 'lea', Verwandtschaft.partner);
    for (final (id, wer, datum) in [
      ('h1', 'paul', DateTime(2001, 10, 12)),
      ('h2', 'max', DateTime(2005, 5, 5)),
    ]) {
      await db.fuegeEreignisHinzu(
        LebensereignisseCompanion.insert(
          id: id,
          personId: wer,
          art: 'hochzeit',
          datum: Value(datum),
        ),
      );
    }
    await db.createAlbum(
      AlbumsCompanion.insert(
        id: 'privat',
        name: 'Privat',
        createdAt: DateTime(2026, 1, 1),
      ),
    );

    final zufall = math.Random(679);
    final imAlbum = <String>[];
    // Max und Lea sind nie zusammen auf einem Bild: Dann bleiben es die
    // neuesten von beiden.
    const leute = ['anna', 'cleo', 'ben', 'oma', 'paul', 'klara', 'dora'];
    for (var i = 0; i < 600; i++) {
      final id = 'a$i';
      final jahr = 2012 + zufall.nextInt(15);
      final DateTime tag = switch (zufall.nextInt(10)) {
        0 || 1 => DateTime(jahr, 6, 14),
        2 => DateTime(jahr, 2, 28),
        3 => DateTime(jahr, 2, 29), // in Nicht-Schaltjahren der 1. März
        4 => DateTime(jahr, 3, 1),
        _ => DateTime(jahr, 1 + zufall.nextInt(12), 1 + zufall.nextInt(28)),
      };
      // Je Aufnahme eine eigene Sekunde: Bei gleicher Zeit wäre die
      // Reihenfolge in beiden Wegen dem Zufall überlassen.
      final wann = tag.add(
        Duration(hours: zufall.nextInt(24), minutes: zufall.nextInt(60)),
      );
      final stueck = switch (zufall.nextInt(20)) {
        0 => 'papierkorb',
        1 => 'tresor',
        2 => 'archiv',
        3 => 'livevideo',
        4 => 'stapel',
        5 => 'album',
        _ => '',
      };
      await db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'c$id',
          type: stueck == 'livevideo' ? 'VIDEO' : 'IMAGE',
          fileCreatedAt: wann.add(Duration(seconds: i % 60, milliseconds: i)),
          importedAt: DateTime(2026),
          isTrashed: Value(stueck == 'papierkorb'),
          isLocked: Value(stueck == 'tresor'),
          isArchived: Value(stueck == 'archiv'),
          linkedAssetId: Value(stueck == 'livevideo' ? 'a0' : null),
          stackId: Value(stueck == 'stapel' ? 's$i' : null),
          isStackCover: Value(stueck == 'stapel' ? false : true),
        ),
      );
      if (stueck == 'album') imAlbum.add(id);
      final aufBild = [
        for (final p in leute)
          if (zufall.nextInt(10) < 3) p,
        if (zufall.nextInt(10) < 2) (zufall.nextBool() ? 'max' : 'lea'),
      ];
      for (final p in aufBild) {
        await db
            .into(db.faces)
            .insert(
              FacesCompanion.insert(
                id: 'f$id$p',
                assetId: id,
                personId: Value(p),
                boxX: 0.1,
                boxY: 0.1,
                boxW: 0.2,
                boxH: 0.2,
              ),
            );
      }
    }
    await db.addAssetsToAlbum('privat', imAlbum);
    await db.setzeErinnerungsfilter(
      Erinnerungsfilter(
        personen: ['dora'],
        alben: ['privat'],
        zeitraeume: [(von: '2019-06-01', bis: '2019-06-30')],
      ),
    );
  }

  test('dieselben Fotos wie vorher, in derselben Reihenfolge', () async {
    await baueBibliothek();
    final gesehen = <Familientagart>{};
    var paareMitGemeinsamen = 0, paareOhne = 0;
    for (final heute in [
      DateTime(2026, 6, 14), // Anna
      DateTime(2026, 2, 28), // Cleo, 2026 ohne 29. Februar
      DateTime(2028, 2, 29), // Cleo im Schaltjahr
      DateTime(2026, 3, 1), // Ben in einem Tag, Omas Todestag
      DateTime(2026, 10, 12), // Paul und Klara
      DateTime(2026, 5, 5), // Max und Lea
    ]) {
      for (final hoechstens in [2, 12, 500]) {
        final tage = await familientageMitFotos(
          db,
          heute: heute,
          hoechstensFotos: hoechstens,
        );
        expect(tage, isNotEmpty, reason: '$heute');
        for (final f in tage) {
          final ids = f.tag.personen;
          final neu = [for (final a in f.fotos) a.id];
          final vorher =
              f.tag.art == Familientagart.geburtstag && ids.length == 1
              ? await frueherGeburtstag(
                  ids.single,
                  geburt[ids.single]!,
                  hoechstens,
                )
              : await frueherVon(ids, hoechstens);
          expect(neu, vorher, reason: '$heute ${f.tag.art} $ids $hoechstens');
          expect(f.fotos.where((a) => a.isArchived), isEmpty);
          expect(neu.length, lessThanOrEqualTo(hoechstens));
          gesehen.add(f.tag.art);
          if (ids.length == 2 && hoechstens == 500) {
            final gemeinsam = (await db.assetsFuerPersonen([ids.first]))
                .map((a) => a.id)
                .toSet()
                .intersection({
                  for (final a in await db.assetsFuerPersonen([ids.last])) a.id,
                });
            gemeinsam.isEmpty ? paareOhne++ : paareMitGemeinsamen++;
          }
        }
      }
    }
    // Alle Wege kamen vor.
    expect(gesehen, Familientagart.values.toSet());
    expect(paareMitGemeinsamen, greaterThan(0));
    expect(paareOhne, greaterThan(0));
  });

  test('ohne Fotos am Geburtstag die neuesten, ohne Fotos gar keine', () async {
    await db.createPerson(
      PeopleCompanion.insert(
        id: 'ida',
        name: 'Ida',
        geburtsdatum: Value(DateTime(2010, 8, 3)),
      ),
    );
    expect(
      (await familientageMitFotos(
        db,
        heute: DateTime(2026, 8, 3),
      )).single.fotos,
      isEmpty,
    );
    expect(await db.geburtstagsaufnahmen('ida', DateTime(2010, 8, 3)), isEmpty);
    expect(await db.erinnerungsfotosVon(['ida'], hoechstens: 0), isEmpty);
    expect(await db.erinnerungsfotosVon([], hoechstens: 5), isEmpty);
  });
}
