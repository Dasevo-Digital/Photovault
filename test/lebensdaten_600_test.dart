import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/datierung.dart';
import 'package:kern/services/gesichtsuebersicht.dart';

void main() {
  group('Lebensdaten grenzen die Datierung ein (#600)', () {
    const geschaetzt = Datierung(
      jahr: 1968,
      von: 1950,
      bis: 1989,
      verteilung: {},
    );

    test('Geburt und Tod schneiden die Spanne zu', () {
      final d = grenzeAufLebenszeit(
        geschaetzt,
        fruehestens: 1975,
        spaetestens: 1985,
        namen: ['Anna'],
      );
      expect((d.von, d.bis, d.jahr), (1975, 1985, 1975));
      expect(d.eingegrenztDurch, ['Anna']);
      expect(d.belastbar, isTrue);
    });

    test('nichts zu begrenzen: dieselbe Schätzung', () {
      expect(
        identical(
          grenzeAufLebenszeit(geschaetzt, fruehestens: 1940, namen: ['Opa']),
          geschaetzt,
        ),
        isTrue,
      );
    });

    test('Widerspruch: die Lebensdaten gelten', () {
      final d = grenzeAufLebenszeit(
        geschaetzt,
        fruehestens: 1995,
        namen: ['Ben'],
      );
      // Geboren 1995, Schätzung bis 1989: gleich breit ab der Geburt.
      expect((d.von, d.bis, d.jahr), (1995, 2034, 1995));
      final tot = grenzeAufLebenszeit(geschaetzt, spaetestens: 1940);
      expect((tot.von, tot.bis), (1901, 1940));
      final beides = grenzeAufLebenszeit(
        geschaetzt,
        fruehestens: 1992,
        spaetestens: 1994,
      );
      expect((beides.von, beides.bis), (1992, 1994));
    });
  });

  group('Gesichtsvorschläge achten auf das Geburtsjahr (#600)', () {
    late AppDatabase db;
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      Future<void> foto(
        String id,
        DateTime zeit, {
        bool geraten = false,
        DateTime? bis,
      }) => db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: id,
              type: 'IMAGE',
              fileCreatedAt: zeit,
              importedAt: DateTime(2026),
              datumGeschaetzt: Value(geraten),
              datumBis: Value(bis),
            ),
          );
      await foto('vorher', DateTime(1975, 6));
      await foto('geraten', DateTime(1975, 6), geraten: true);
      await foto('spanne', DateTime(2020), bis: DateTime.utc(1979));
      await foto('nachher', DateTime(1985));
      await foto('gleichesJahr', DateTime(1980, 3));
      await db.createPerson(
        PeopleCompanion.insert(
          id: 'anna',
          name: 'Anna',
          geburtsdatum: Value(DateTime(1980, 7, 14)),
        ),
      );
      final v = Float32List(128)..[0] = 1;
      for (final a in [
        'vorher',
        'geraten',
        'spanne',
        'nachher',
        'gleichesJahr',
      ]) {
        await db
            .into(db.faces)
            .insert(
              FacesCompanion.insert(
                id: 'g_$a',
                assetId: a,
                boxX: 0.1,
                boxY: 0.1,
                boxW: 0.2,
                boxH: 0.2,
                embedding: Value(Uint8List.view(v.buffer)),
              ),
            );
      }
    });
    tearDown(() => db.close());

    test('vor dem Geburtsjahr verlässlich datiert: unmöglich', () async {
      expect(await db.unmoeglicheGesichterFuer('anna'), {
        'g_vorher',
        'g_spanne',
      });
      // Je Block nur seine Gesichter (#618).
      expect(
        await db.unmoeglicheGesichterFuer(
          'anna',
          nurGesichter: ['g_vorher', 'g_nachher'],
        ),
        {'g_vorher'},
      );
      expect(
        await db.unmoeglicheGesichterFuer('anna', nurGesichter: []),
        isEmpty,
      );
      final stoff = await vorschlagsstoffFuer(db, 'anna');
      expect(stoff.kandidaten.keys.toSet(), {
        'g_geraten',
        'g_nachher',
        'g_gleichesJahr',
      });
    });

    test('die Wiedererkennung merkt Unmögliches nicht vor', () async {
      await db.merkeVorschlaege([
        for (final a in ['vorher', 'nachher'])
          (faceId: 'g_$a', personId: 'anna', wert: 0.9),
      ], uebernehmen: false);
      final vorgemerkt = await db.vorschlaegeFuerPerson('anna');
      expect(vorgemerkt.map((v) => v.gesicht.id), ['g_nachher']);
    });

    test('zugeordnet vor der Geburt: ein Widerspruch', () async {
      await (db.update(db.faces)
            ..where((t) => t.id.isIn(['g_vorher', 'g_nachher', 'g_geraten'])))
          .write(const FacesCompanion(personId: Value('anna')));
      final w = await db.vorDerGeburtZugeordnet('anna');
      expect(w.map((a) => a.id), ['vorher']);
    });

    test('ohne Geburtsdatum bleibt alles offen', () async {
      await db.createPerson(PeopleCompanion.insert(id: 'ben', name: 'Ben'));
      expect(await db.unmoeglicheGesichterFuer('ben'), isEmpty);
    });

    test('Lebensspanne je Foto aus den benannten Personen', () async {
      await db.createPerson(
        PeopleCompanion.insert(
          id: 'opa',
          name: 'Opa',
          geburtsdatum: Value(DateTime(1920)),
          sterbedatum: Value(DateTime(1990, 2)),
        ),
      );
      await (db.update(db.faces)..where((t) => t.id.equals('g_geraten'))).write(
        const FacesCompanion(personId: Value('anna')),
      );
      await db
          .into(db.faces)
          .insert(
            FacesCompanion.insert(
              id: 'g_opa',
              assetId: 'geraten',
              personId: const Value('opa'),
              boxX: 0.5,
              boxY: 0.1,
              boxW: 0.2,
              boxH: 0.2,
            ),
          );
      final l = await db.lebensspannenAufFotos(['geraten', 'nachher']);
      expect(l.keys, ['geraten']);
      expect(l['geraten']!.fruehestens, 1980);
      expect(l['geraten']!.spaetestens, 1990);
      expect(l['geraten']!.namen, ['Anna', 'Opa']);
    });
  });
}
