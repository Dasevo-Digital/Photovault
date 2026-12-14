import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/damals_und_heute.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<AssetData> foto(
    String id,
    int jahr, {
    double breite = 48.13710,
    double laenge = 11.57540,
    bool papierkorb = false,
    List<double>? vektor,
  }) async {
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: 'originals/$id.jpg',
            checksum: 'pruef-$id',
            type: 'IMAGE',
            fileCreatedAt: DateTime(jahr, 6, 1),
            importedAt: DateTime(2026),
            latitude: Value(breite),
            longitude: Value(laenge),
            isTrashed: Value(papierkorb),
          ),
        );
    if (vektor != null) {
      await db.saveEmbedding(id, Float32List.fromList(vektor));
    }
    return (db.select(db.assets)..where((t) => t.id.equals(id))).getSingle();
  }

  test(
    'derselbe Ort, Jahre auseinander, ähnlichster Blick zuerst (#613)',
    () async {
      final heute = await foto('heute', 2025, vektor: [1, 0, 0]);
      // 30 m weiter, 15 Jahre früher, anderer Blick.
      await foto('anders', 2010, breite: 48.13737, vektor: [0, 1, 0]);
      // 60 m weiter, 20 Jahre früher, fast derselbe Blick.
      await foto('gleich', 2005, breite: 48.13764, vektor: [0.95, 0.1, 0]);
      // Zu nah an der Zeit.
      await foto('letztes_jahr', 2023);
      // Zu weit weg (rund 150 m).
      await foto('weit', 2000, breite: 48.13845);
      // Im Papierkorb.
      await foto('weg', 2000, papierkorb: true);

      final funde = await damalsUndHeute(db, heute);
      expect([for (final f in funde) f.asset.id], ['gleich', 'anders']);
      // Das Zählen fürs Infoblatt kommt mit Kennung, Ort und Datum aus.
      expect(await damalsAnzahl(db, heute), 2);
      expect(funde.first.jahre, 20);
      expect(funde.first.meter, closeTo(60, 3));

      // Ohne Vektoren: nach Abstand.
      final gezaehlt = await damalsUndHeute(db, heute, mitAehnlichkeit: false);
      expect([for (final f in gezaehlt) f.asset.id], ['anders', 'gleich']);
      expect(gezaehlt.first.aehnlichkeit, isNull);
    },
  );

  test('es zählt das angezeigte Datum, nicht die Dateizeit (#617)', () async {
    final heute = await foto('heute', 2025);
    // Die Datei ist von 2025, das Foto aber auf 2000 datiert.
    await foto('datiert', 2025, breite: 48.13737);
    await (db.update(db.assets)..where((t) => t.id.equals('datiert'))).write(
      AssetsCompanion(
        datumVon: Value(DateTime.utc(2000, 7, 1)),
        datumBis: Value(DateTime.utc(2000, 7, 2)),
      ),
    );
    expect(await damalsAnzahl(db, heute), 1);
    final funde = await damalsUndHeute(db, heute);
    expect([for (final f in funde) f.asset.id], ['datiert']);
    expect(funde.single.jahre, 25);
  });

  test('ohne Koordinate gibt es nichts', () async {
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'x',
            originalFileName: 'x.jpg',
            relativePath: 'originals/x.jpg',
            checksum: 'x',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2020),
            importedAt: DateTime(2026),
          ),
        );
    final x = await db.select(db.assets).getSingle();
    expect(await damalsUndHeute(db, x), isEmpty);
  });
}
