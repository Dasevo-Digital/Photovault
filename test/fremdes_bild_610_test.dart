import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/fremdes_bild.dart';

Float32List _vektor(double s, int k) {
  final v = Float32List(64);
  v[0] = s;
  v[k] = math.sqrt(1 - s * s);
  return v;
}

void main() {
  late AppDatabase db;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    Future<void> foto(
      String id,
      String pruefsumme,
      double s,
      int k, {
      bool papierkorb = false,
    }) async {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: '$id.jpg',
              relativePath: 'originals/$id.jpg',
              checksum: pruefsumme,
              type: 'IMAGE',
              fileCreatedAt: DateTime(2025),
              importedAt: DateTime(2026),
              isTrashed: Value(papierkorb),
            ),
          );
      await db.saveEmbedding(id, _vektor(s, k));
    }

    await foto('original', 'abc', 1, 1);
    await foto('verkleinert', 'def', 0.98, 2);
    await foto('serie', 'ghi', 0.9, 3);
    await foto('geloescht', 'jkl', 0.99, 4, papierkorb: true);
  });
  tearDown(() => db.close());

  test('gleich, fast gleich und ähnlich getrennt (#610)', () async {
    final f = await sucheFremdesBild(
      db,
      pruefsumme: 'abc',
      vektor: _vektor(1, 1),
    );
    expect(f.gleich.map((a) => a.id), ['original']);
    expect(f.fastGleich.map((x) => x.asset.id), ['verkleinert']);
    expect(f.aehnlich.map((x) => x.asset.id), ['serie']);
  });

  test('ohne Bildvektor nur die genaue Antwort', () async {
    final f = await sucheFremdesBild(db, pruefsumme: 'zzz');
    expect(f.gleich, isEmpty);
    expect(f.fastGleich, isEmpty);
    expect(f.aehnlich, isEmpty);
  });
}
