import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/eigene_orte.dart';
import 'package:kern/services/reihenfolge.dart';
import 'package:kern/services/sortierung.dart';
import 'package:photo_vault/services/suchsatz.dart';

/// Die Rechnungen hinter #542: Stellen für die Reihenfolge von Hand und
/// die eine Antwort auf „liegt das Foto in diesem Ort?“.
void main() {
  group('neueStellen', () {
    test('das erste Ziehen nummeriert die ganze Reihe', () {
      final neu = neueStellen(
        reihe: ['a', 'b', 'c'],
        stellen: const {},
        bewegt: ['c'],
        vor: 'a',
      );
      expect(neu, {'c': 1024, 'a': 2048, 'b': 3072});
    });

    test('danach bekommt nur das gezogene eine neue Stelle', () {
      final stellen = {'a': 1024.0, 'b': 2048.0, 'c': 3072.0, 'd': 4096.0};
      // d zwischen a und b.
      expect(
        neueStellen(
          reihe: ['a', 'b', 'c', 'd'],
          stellen: stellen,
          bewegt: ['d'],
          vor: 'b',
        ),
        {'d': 1536},
      );
      // a ans Ende.
      expect(
        neueStellen(
          reihe: ['a', 'b', 'c', 'd'],
          stellen: stellen,
          bewegt: ['a'],
        ),
        {'a': 4096 + 1024},
      );
      // Zwei auf einmal an den Anfang, in ihrer Reihenfolge.
      final zwei = neueStellen(
        reihe: ['a', 'b', 'c', 'd'],
        stellen: stellen,
        bewegt: ['c', 'd'],
        vor: 'a',
      );
      expect(zwei.keys, ['c', 'd']);
      expect(zwei['c']! < zwei['d']!, isTrue);
      expect(zwei['d']! < 1024, isTrue);
    });

    test('vor sich selbst ändert nichts', () {
      expect(
        neueStellen(
          reihe: ['a', 'b'],
          stellen: const {'a': 1, 'b': 2},
          bewegt: ['a'],
          vor: 'a',
        ),
        isEmpty,
      );
    });

    test('liegen die Nachbarn zu eng, wird neu nummeriert', () {
      final neu = neueStellen(
        reihe: ['a', 'b', 'c'],
        stellen: const {'a': 1, 'b': 1 + 1e-7, 'c': 5},
        bewegt: ['c'],
        vor: 'b',
      );
      expect(neu, {'a': 1024, 'c': 2048, 'b': 3072});
    });

    test('ein Foto ohne Stelle (neu im Album) nummeriert neu', () {
      final neu = neueStellen(
        reihe: ['a', 'b', 'neu'],
        stellen: const {'a': 1024, 'b': 2048},
        bewegt: ['b'],
        vor: 'a',
      );
      expect(neu, {'b': 1024, 'a': 2048, 'neu': 3072});
    });

    test('Albumsortierung: Vorgabe als null, eigene als Wort', () {
      expect(Albumsortierung.alsWert(rastersortierungVorgabe), isNull);
      expect(Albumsortierung.alsWert(null), 'eigene');
      expect(Albumsortierung.alsWert(Rastersortierung.name), 'name');
      expect(Albumsortierung.raster(null), rastersortierungVorgabe);
      expect(Albumsortierung.raster('eigene'), isNull);
      // Ein Wert einer neueren Fassung gilt als Vorgabe.
      expect(Albumsortierung.raster('zufall'), rastersortierungVorgabe);
      expect(Albumsortierung.gueltig('zufall'), isFalse);
    });
  });

  group('eigene Orte', () {
    EigenerOrtData ort(
      String id, {
      double breite = 54.3201,
      double laenge = 10.1287,
      double radius = 200,
      bool privat = false,
      bool zuhause = false,
    }) => EigenerOrtData(
      id: id,
      name: id,
      breite: breite,
      laenge: laenge,
      radiusM: radius,
      privatzone: privat,
      zuhause: zuhause,
      angelegtAm: DateTime(2026),
    );

    test('drin ist, was im Kreis liegt – auch am Rand', () {
      final o = ort('heim');
      expect(liegtImOrt(o, 54.3201, 10.1287), isTrue);
      // Rund 150 m nördlich: drin; rund 300 m: draussen.
      expect(liegtImOrt(o, 54.3201 + 150 / 111195, 10.1287), isTrue);
      expect(liegtImOrt(o, 54.3201 + 300 / 111195, 10.1287), isFalse);
      expect(liegtImOrt(o, null, null), isFalse);
      // Das Rechteck für SQL schliesst den Kreis ein.
      final u = ortsumriss(o);
      for (final (b, l) in [
        (54.3201 + 199 / 111195, 10.1287),
        (54.3201, 10.1287 + 199 / (111195 * 0.583)),
      ]) {
        expect(liegtImOrt(o, b, l), isTrue);
        expect(b >= u.breiteMin && b <= u.breiteMax, isTrue);
        expect(l >= u.laengeMin && l <= u.laengeMax, isTrue);
      }
    });

    test('Privatzonen: nur Orte mit dem Zeichen, und nur mit mitOrt', () {
      final zonen = Privatzonen([
        ort('heim', privat: true),
        ort('kita', breite: 54.33, privat: false),
      ]);
      expect(zonen.zonen.map((z) => z.id), ['heim']);
      expect(zonen.enthaelt(54.3201, 10.1287), isTrue);
      expect(zonen.enthaelt(54.33, 10.1287), isFalse);
      expect(zonen.ortErlaubt(true, 54.3201, 10.1287), isFalse);
      expect(zonen.ortErlaubt(true, 48.1, 11.5), isTrue);
      expect(zonen.ortErlaubt(false, 48.1, 11.5), isFalse);
      expect(Privatzonen.keine.ortErlaubt(true, 54.3201, 10.1287), isTrue);
    });

    test('der kleinste Ort zuerst; ein festes Zuhause für die Reisen', () {
      final viertel = ort('viertel', radius: 2000);
      final kita = ort('kita', radius: 50);
      expect(orteBei([viertel, kita], 54.3201, 10.1287).map((o) => o.id), [
        'kita',
        'viertel',
      ]);
      expect(festesZuhause([viertel, kita]), isNull);
      expect(festesZuhause([viertel, ort('heim', zuhause: true)]), (
        breite: 54.3201,
        laenge: 10.1287,
      ));
    });

    test('der Satz „Ort: Zuhause“ wird zum Filter auf den eigenen Ort', () {
      final d = deuteSuchsatz(
        'Ort: Zuhause im Schnee',
        vokabular: const Suchvokabular(
          eigeneOrte: {'o-heim': 'Zuhause'},
          staedte: ['Kiel'],
        ),
        heute: DateTime(2026, 12, 7),
      );
      expect(d.filter.eigenerOrtId, 'o-heim');
      expect(d.rest, 'Schnee');
      // Auch ohne „Ort:“, und neben einer Stadt.
      final ohne = deuteSuchsatz(
        'Zuhause in Kiel',
        vokabular: const Suchvokabular(
          eigeneOrte: {'o-heim': 'Zuhause'},
          staedte: ['Kiel'],
        ),
        heute: DateTime(2026, 12, 7),
      );
      expect(ohne.filter.eigenerOrtId, 'o-heim');
      expect(ohne.filter.locationCity, 'Kiel');
    });
  });
}
