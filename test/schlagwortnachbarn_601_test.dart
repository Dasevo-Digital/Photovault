import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/schlagwortnachbarn.dart';

/// Ein normierter Vektor, der mit der Grundrichtung den Winkel zur
/// Ähnlichkeit [s] bildet – in eigener Nebenrichtung [k].
Float32List _vektor(double s, int k) {
  final v = Float32List(64);
  v[0] = s;
  v[k] = math.sqrt(1 - s * s);
  return v;
}

void main() {
  group('Schlagwörter aus ähnlichen Fotos (#601)', () {
    test('mehrfach getragen und ähnlich genug', () {
      final v = schlagwortvorschlaege(
        fotoId: 'neu',
        vektor: _vektor(1, 1),
        vektoren: {
          'a': _vektor(0.95, 2),
          'b': _vektor(0.9, 3),
          'c': _vektor(0.85, 4),
          'fern': _vektor(0.5, 5),
          'fern2': _vektor(0.5, 6),
        },
        tagsJeFoto: {
          'a': ['garten', 'opa'],
          'b': ['garten', 'opa'],
          'c': ['garten', 'wohnwagen'],
          'fern': ['strand'],
          'fern2': ['strand'],
        },
        namen: {
          'garten': 'Opas Garten',
          'opa': 'Opa',
          'wohnwagen': 'Wohnwagen',
          'strand': 'Strand',
        },
        schonDa: {'opa'},
      );
      expect(v.map((x) => x.name), ['Opas Garten']);
      expect(v.single.nachbarn, 3);
    });

    test('aus der Bibliothek: nur von Hand vergebene', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      Future<void> foto(String id, Float32List v) async {
        await db
            .into(db.assets)
            .insert(
              AssetsCompanion.insert(
                id: id,
                originalFileName: '$id.jpg',
                relativePath: 'originals/$id.jpg',
                checksum: id,
                type: 'IMAGE',
                fileCreatedAt: DateTime(2025),
                importedAt: DateTime(2026),
              ),
            );
        await db.saveEmbedding(id, v);
      }

      await foto('neu', _vektor(1, 1));
      await foto('a', _vektor(0.95, 2));
      await foto('b', _vektor(0.9, 3));
      await db.fuehreAus(const SchlagwortAnheften(['a', 'b'], 'Wohnwagen'));
      await db.fuehreAus(
        const SchlagwortAnheften(['a', 'b'], 'Camping', quelle: Tagquelle.ki),
      );
      final v = await schlagwortvorschlaegeFuer(db, 'neu');
      expect(v.map((x) => x.name), ['Wohnwagen']);
    });

    test('gemerkte Vektoren: neue Schlagwörter und Fotos kommen dazu '
        '(#617)', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      Future<void> foto(String id, Float32List v) async {
        await db
            .into(db.assets)
            .insert(
              AssetsCompanion.insert(
                id: id,
                originalFileName: '$id.jpg',
                relativePath: 'originals/$id.jpg',
                checksum: id,
                type: 'IMAGE',
                fileCreatedAt: DateTime(2025),
                importedAt: DateTime(2026),
              ),
            );
        await db.saveEmbedding(id, v);
      }

      await foto('neu', _vektor(1, 1));
      await foto('a', _vektor(0.95, 2));
      await foto('b', _vektor(0.9, 3));
      await db.fuehreAus(const SchlagwortAnheften(['a', 'b'], 'Wohnwagen'));
      expect((await schlagwortvorschlaegeFuer(db, 'neu')).map((x) => x.name), [
        'Wohnwagen',
      ]);

      // Ohne neue Einbettung: Die gemerkten Vektoren reichen.
      await db.fuehreAus(const SchlagwortAnheften(['a', 'b'], 'Zelt'));
      expect(
        (await schlagwortvorschlaegeFuer(db, 'neu')).map((x) => x.name),
        unorderedEquals(['Wohnwagen', 'Zelt']),
      );

      // Ein neues Foto zählt den Stand hoch; sein Vektor wird nachgeladen.
      await foto('c', _vektor(0.92, 4));
      await db.fuehreAus(const SchlagwortAnheften(['b', 'c'], 'Boot'));
      expect(
        (await schlagwortvorschlaegeFuer(db, 'neu')).map((x) => x.name),
        unorderedEquals(['Wohnwagen', 'Zelt', 'Boot']),
      );
    });
  });
}
