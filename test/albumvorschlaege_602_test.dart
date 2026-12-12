import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/albumvorschlaege.dart';

Float32List _vektor(double s, int k) {
  final v = Float32List(64);
  v[0] = s;
  v[k] = math.sqrt(1 - s * s);
  return v;
}

void main() {
  test('Bild allein, oder ähnlich mit Zeit oder Personen (#602)', () {
    final v = waehleAlbumvorschlaege(
      aehnlich: {'sehr': 0.9, 'zeit': 0.75, 'leute': 0.74, 'nur': 0.75},
      wann: {
        'sehr': DateTime(2020),
        'zeit': DateTime(2024, 8, 12),
        'leute': DateTime(2019),
        'nur': DateTime(2019),
      },
      von: DateTime(2024, 8, 1),
      bis: DateTime(2024, 8, 10),
      personenJeFoto: {
        'leute': {'anna'},
        'nur': {'gast'},
      },
      albumPersonen: {'anna'},
    );
    expect(v.map((x) => x.id), ['sehr', 'zeit', 'leute']);
    expect(v[1].imZeitraum, isTrue);
    expect(v[2].gleichePersonen, isTrue);
  });

  test('aus der Bibliothek: nur Sichtbares ausserhalb des Albums', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    Future<void> foto(String id, Float32List v, {bool weg = false}) async {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: id,
              type: 'IMAGE',
              fileCreatedAt: DateTime(2024, 8, 5),
              importedAt: DateTime(2026),
              isTrashed: Value(weg),
            ),
          );
      await db.saveEmbedding(id, v);
    }

    await foto('drin', _vektor(1, 1));
    await foto('passt', _vektor(0.9, 2));
    await foto('fremd', _vektor(0.3, 3));
    await foto('papierkorb', _vektor(0.95, 4), weg: true);
    await db.fuehreAus(AlbumAnlegen('urlaub', 'Urlaub', DateTime(2026)));
    await db.fuehreAus(const AlbumFuellen('urlaub', ['drin']));
    final v = await albumvorschlaegeFuer(db, 'urlaub');
    expect(v.map((x) => x.asset.id), ['passt']);
    expect(v.single.vorschlag.imZeitraum, isTrue);
  });
}
