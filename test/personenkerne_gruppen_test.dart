import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/embedding_codec.dart';
import 'package:kern/services/face_clustering_service.dart';
import 'package:photo_vault/screens/people_screen.dart';

class _Zaehler extends QueryInterceptor {
  final abfragen = <String>[];

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    abfragen.add(statement);
    return executor.runSelect(statement, args);
  }
}

/// #536: Das automatische Gruppieren holte die Gesichter jeder benannten
/// Person mit einer eigenen Abfrage, um ihren Mittelpunkt zu bilden – bei
/// 300 Personen 300 Runden über die Isolat-Grenze. Jetzt sind es zwei,
/// gleich wie viele Personen es gibt, mit demselben Ergebnis.
void main() {
  late _Zaehler zaehler;
  late AppDatabase db;

  setUp(() async {
    zaehler = _Zaehler();
    db = AppDatabase(NativeDatabase.memory().interceptWith(zaehler));
  });
  tearDown(() => db.close());

  Uint8List vektor(int saat) => blobFromEmbeddingFloats(
    Float32List.fromList([
      for (var i = 0; i < 128; i++) ((saat * 31 + i * 7) % 13) - 6.0,
    ]),
  );

  Future<void> bibliothek(int personen) async {
    Future<void> foto(String id, {bool weg = false, bool zu = false}) =>
        db.insertAsset(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: 'originals/$id.jpg',
            checksum: id,
            type: 'IMAGE',
            fileCreatedAt: DateTime(2024),
            importedAt: DateTime(2026),
            isTrashed: Value(weg),
            isLocked: Value(zu),
          ),
        );
    await foto('offen');
    await foto('papierkorb', weg: true);
    await foto('gesperrt', zu: true);
    var n = 0;
    Future<void> gesicht(String foto, String? person, {bool mit = true}) =>
        db.insertFace(
          FacesCompanion.insert(
            id: 'g${n++}',
            assetId: foto,
            personId: Value(person),
            boxX: 0,
            boxY: 0,
            boxW: 0.1,
            boxH: 0.1,
            embedding: mit ? Value(vektor(n)) : const Value.absent(),
          ),
        );
    for (var i = 0; i < personen; i++) {
      await db.createPerson(PeopleCompanion.insert(id: 'p$i', name: 'P$i'));
      await gesicht('offen', 'p$i');
      await gesicht('offen', 'p$i');
      // Wie bisher zählen weggelegte Fotos nicht mit.
      await gesicht('papierkorb', 'p$i');
      await gesicht('gesperrt', 'p$i');
    }
    // Eine Person ohne eine einzige Einbettung bekommt keinen Mittelpunkt.
    await db.createPerson(
      PeopleCompanion.insert(id: 'leer', name: 'Ohne Einbettung'),
    );
    await gesicht('offen', 'leer', mit: false);
    // Unbenannte Gesichter gehören zu keiner Person.
    await gesicht('offen', null);
  }

  /// Der Weg bis #536: eine Abfrage je Person.
  Future<Map<String, Float32List>> wieBisher() async {
    final ergebnis = <String, Float32List>{};
    for (final p in await db.select(db.people).get()) {
      final vektoren = [
        for (final f in await db.facesForPerson(p.id))
          if (f.embedding != null) floatsFromEmbeddingBlob(f.embedding!),
      ];
      if (vektoren.isNotEmpty) {
        ergebnis[p.id] = meanNormalizedEmbedding(vektoren);
      }
    }
    return ergebnis;
  }

  test('zwei Abfragen, gleich wie viele Personen', () async {
    for (final anzahl in [3, 25]) {
      await db.delete(db.faces).go();
      await db.delete(db.people).go();
      await db.delete(db.assets).go();
      await bibliothek(anzahl);
      zaehler.abfragen.clear();
      final kerne = await personenkerneFuerGruppen(db);
      expect(zaehler.abfragen, hasLength(2), reason: '$anzahl Personen');
      expect(kerne, hasLength(anzahl));
    }
  });

  test('dasselbe Ergebnis wie eine Abfrage je Person', () async {
    await bibliothek(6);
    final bisher = await wieBisher();
    final jetzt = await personenkerneFuerGruppen(db);
    expect(
      [for (final p in jetzt.keys) p.id],
      [for (var i = 0; i < 6; i++) 'p$i'],
      reason: 'in der Reihenfolge der Personen, ohne die ohne Einbettung',
    );
    for (final e in jetzt.entries) {
      expect(e.value, orderedEquals(bisher[e.key.id]!), reason: e.key.id);
    }
  });
}
