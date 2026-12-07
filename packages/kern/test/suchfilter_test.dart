// #539: Die Inhaltssuche des Telefons rechnet der Server – dafür müssen
// sich die Filter als Adresse schreiben lassen, und zwar nur dann, wenn
// dabei nichts verloren geht.
import 'package:kern/services/search_filters.dart';
import 'package:kern/services/suchlauf.dart';
import 'package:test/test.dart';

void main() {
  group('alsParameter', () {
    test('leer bleibt leer', () {
      expect(const Suchfilter().alsParameter, isEmpty);
    });

    test('hin und zurück über ausParametern', () {
      final f = Suchfilter(
        personen: const ['p1', 'p2'],
        land: 'Italien',
        stadt: 'Rom',
        von: DateTime(2019, 3, 4),
        bis: DateTime(2019, 12, 31),
        art: MediaTypeFilter.video,
        favoriten: true,
        kamera: 'X100V',
        ohneAlbum: true,
        herkunft: Aufnahmeherkunft.empfangen,
      );
      final p = f.alsParameter;
      expect(p['von'], ['2019-03-04']);
      expect(p['bis'], ['2019-12-31']);
      expect(p['person'], ['p1', 'p2']);
      final zurueck = Suchfilter.ausParametern(p);
      expect(zurueck.alsFilter.toJson(), f.alsFilter.toJson());
    });

    test('Bilder heissen bild', () {
      expect(const Suchfilter(art: MediaTypeFilter.image).alsParameter, {
        'art': ['bild'],
      });
    });
  });

  group('ausKriterien', () {
    test('was sich schreiben lässt, kommt als Suchfilter', () {
      final f = SearchFilters(
        personIds: const ['p1'],
        locationCountry: 'Italien',
        startDate: DateTime(2019),
        endDate: DateTime(2019, 12, 31),
        mediaType: MediaTypeFilter.video,
        favoritesOnly: true,
        query: 'Strand',
      );
      final s = Suchfilter.ausKriterien(f);
      expect(s, isNotNull);
      expect(s!.personen, ['p1']);
      expect(s.land, 'Italien');
      expect(s.von, DateTime(2019));
      expect(s.art, MediaTypeFilter.video);
      expect(s.favoriten, isTrue);
    });

    test('Suchtext und Textart zählen nicht', () {
      expect(
        Suchfilter.ausKriterien(
          const SearchFilters(query: 'Hund', textMode: SearchTextMode.ueberall),
        ),
        isNotNull,
      );
    });

    test('Sterne, Farben, Schlagwörter und „ohne“ nicht', () {
      for (final f in [
        const SearchFilters(minRating: 4),
        const SearchFilters(colorLabels: {'rot'}),
        const SearchFilters(tagIds: ['t1']),
        const SearchFilters(ohnePersonIds: ['p2']),
        const SearchFilters(locationState: 'Bayern'),
        const SearchFilters(nurGeschaetztesDatum: true),
        const SearchFilters(minIso: 1600),
      ]) {
        expect(Suchfilter.ausKriterien(f), isNull, reason: '${f.toJson()}');
      }
    });

    test('eine Uhrzeit im Datum lässt sich nicht schreiben', () {
      expect(
        Suchfilter.ausKriterien(
          SearchFilters(startDate: DateTime(2019, 1, 1, 12)),
        ),
        isNull,
      );
    });
  });
}
