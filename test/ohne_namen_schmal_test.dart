import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/gesichtsuebersicht.dart';

class _Mitschrift extends QueryInterceptor {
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

/// „Ohne Namen“ (Handy, Browser über den Server) und die Wiedererkennung
/// lasen für die Personenkerne jedes bestätigte Gesicht als ganze Zeile
/// und dazu die volle Zeile seiner Aufnahme (#638), obwohl sie nur Person
/// und Einbettung brauchen. Die 2000 offenen Gesichter, die gruppiert
/// werden, kamen ebenso mit ihrer Fotozeile. Jetzt nur die nötigen
/// Spalten – mit denselben Gruppen und demselben Vorschlag.
void main() {
  late AppDatabase db;
  late _Mitschrift mitschrift;

  /// Eine Einbettung, die mit wachsendem [x] von der ersten Achse weg zur
  /// zweiten dreht.
  Uint8List vektor(double x) {
    final v = Float32List(512);
    final laenge = math.sqrt(x * x + 1);
    v[0] = 1 / laenge;
    v[1] = x / laenge;
    return Uint8List.view(v.buffer);
  }

  final anna = vektor(0);
  final fremd = vektor(40);

  setUp(() async {
    mitschrift = _Mitschrift();
    db = AppDatabase(NativeDatabase.memory().interceptWith(mitschrift));
    Future<void> foto(String id, {bool papierkorb = false}) => db.insertAsset(
      AssetsCompanion.insert(
        id: id,
        originalFileName: '$id.jpg',
        relativePath: 'originals/$id.jpg',
        checksum: id,
        type: 'IMAGE',
        fileCreatedAt: DateTime(2025),
        importedAt: DateTime(2026),
        isTrashed: Value(papierkorb),
        ocrText: const Value('viel Text'),
      ),
    );
    Future<void> gesicht(
      String id,
      String aufnahme,
      Uint8List einbettung, {
      String? person,
      bool automatisch = false,
    }) => db.insertFace(
      FacesCompanion.insert(
        id: id,
        assetId: aufnahme,
        personId: Value(person),
        automatischZugeordnet: Value(automatisch),
        boxX: 0.1,
        boxY: 0.1,
        boxW: 0.2,
        boxH: 0.2,
        embedding: Value(einbettung),
        cropRelativePath: Value('faces/$id.jpg'),
      ),
    );
    for (final id in ['a1', 'a2', 'a3', 'a4']) {
      await foto(id);
    }
    await foto('weg', papierkorb: true);
    await db.createPerson(PeopleCompanion.insert(id: 'p1', name: 'Anna'));
    await gesicht('anna1', 'a1', anna, person: 'p1');
    await gesicht('anna2', 'a2', vektor(0.05), person: 'p1');
    // Zählen nicht zum Kern: ungeprüft zugeordnet und im Papierkorb.
    await gesicht('vermutet', 'a2', fremd, person: 'p1', automatisch: true);
    await gesicht('geloescht', 'weg', fremd, person: 'p1');
    // Offen: zwei wie Anna, eines für sich.
    await gesicht('offen1', 'a3', vektor(0.02));
    await gesicht('offen2', 'a4', vektor(0.03));
    await gesicht('einzeln', 'a4', fremd);
    mitschrift.abfragen.clear();
  });
  tearDown(() => db.close());

  void keineAufnahmespalten() {
    expect(mitschrift.abfragen, isNotEmpty);
    for (final a in mitschrift.abfragen) {
      expect(a, isNot(contains('AS "assets.')), reason: a);
    }
  }

  test('Personenkerne: nur Person und Einbettung der bestätigten', () async {
    final roh = await db.einbettungenZugeordneterGesichter();
    keineAufnahmespalten();
    final spalten = RegExp(
      r'AS "faces\.(\w+)"',
    ).allMatches(mitschrift.abfragen.single).map((m) => m[1]).toSet();
    expect(spalten, {'person_id', 'embedding'});
    expect([for (final e in roh) e.personId], ['p1', 'p1']);
    expect({for (final e in roh) e.vektor[1]}, {anna[1], vektor(0.05)[1]});
  });

  test('„Ohne Namen“: dieselben Gruppen ohne Fotozeilen', () async {
    final o = await gesichterOhneNamen(db);
    keineAufnahmespalten();
    expect(o.gruppen, hasLength(1));
    final gruppe = o.gruppen.single;
    expect({for (final f in gruppe.gesichter) f.id}, {'offen1', 'offen2'});
    // Die Gesichter kommen weiter als ganze Gesichtszeilen.
    expect(
      {for (final f in gruppe.gesichter) f.cropRelativePath},
      {'faces/offen1.jpg', 'faces/offen2.jpg'},
    );
    expect(gruppe.vorschlag?.id, 'p1');
    expect(gruppe.aehnlichkeit, greaterThan(0.99));
    expect((o.einzeln, o.angesehen, o.gesamt), (1, 3, 3));
  });
}
