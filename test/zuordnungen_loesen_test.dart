import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/embedding_codec.dart';
import 'package:photo_vault/state/library_state.dart';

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

/// „Unpassende Gesichter“ lösen (#652): Bisher ging je markiertem Gesicht
/// ein eigener [ZuordnungLoesen], und jeder las alle Gesichter der Person
/// samt Einbettung, um ihren Kern zu bilden – 50 Fremde unter 3.000
/// Gesichtern hiessen 150.000 gelesene Zeilen, 50 Transaktionen und
/// verbunden 50 Befehle an den Server. Jetzt ein [ZuordnungenLoesen]: ein
/// Kern je Person, gebildet ohne alle gelösten Gesichter.
///
/// Den Sammelbefehl kennt ein älterer Server nicht. Verbunden geht er nur
/// hinaus, wenn der Server ihn meldet, sonst wie bisher je Gesicht einer.
void main() {
  late AppDatabase db;
  late _Mitschrift mitschrift;

  /// Ein Vektor im Winkel [grad] zur ersten Achse.
  Uint8List vektor(double grad) {
    final w = grad * math.pi / 180;
    final v = Float32List(512);
    v[0] = math.cos(w);
    v[1] = math.sin(w);
    return blobFromEmbeddingFloats(v);
  }

  var n = 0;
  Future<void> gesicht(String id, String person, double grad) async {
    await db.insertAsset(
      AssetsCompanion.insert(
        id: 'a$id',
        originalFileName: '$id.jpg',
        relativePath: 'originals/$id.jpg',
        checksum: 'c$id',
        type: 'IMAGE',
        fileCreatedAt: DateTime(2025, 1, 1, 0, n++),
        importedAt: DateTime(2026),
      ),
    );
    await db.insertFace(
      FacesCompanion.insert(
        id: id,
        assetId: 'a$id',
        personId: Value(person),
        boxX: 0.1,
        boxY: 0.1,
        boxW: 0.2,
        boxH: 0.2,
        embedding: Value(vektor(grad)),
        cropRelativePath: Value('faces/$id.jpg'),
      ),
    );
  }

  setUp(() async {
    mitschrift = _Mitschrift();
    db = AppDatabase(NativeDatabase.memory().interceptWith(mitschrift));
    await db.createPerson(PeopleCompanion.insert(id: 'anna', name: 'Anna'));
    await db.createPerson(PeopleCompanion.insert(id: 'bert', name: 'Bert'));
    for (var i = 0; i < 20; i++) {
      await gesicht('anna$i', 'anna', 0);
    }
    // Fremde, falsch bestätigt: drei, die Anna halb ähneln (cos 60° = 0,5
    // liegt über der Schwelle 0,363, sie kämen wieder), einer ganz anders.
    for (var i = 0; i < 3; i++) {
      await gesicht('halb$i', 'anna', 60);
    }
    await gesicht('quer', 'anna', 90);
    for (var i = 0; i < 5; i++) {
      await gesicht('bert$i', 'bert', 0);
    }
    await gesicht('fremdBeiBert', 'bert', 60);
  });
  tearDown(() => db.close());

  /// Wie oft [AppDatabase.facesForPerson] lief.
  int kernlesungen() => mitschrift.abfragen
      .where((a) => a.contains('INNER JOIN "assets"'))
      .where((a) => a.contains('"faces"."person_id" = ?'))
      .length;

  Future<Map<String, ({bool angenommen, double wert})>> rueckmeldungen(
    String person,
  ) async => {
    for (final r in await (db.select(
      db.faceMatchFeedback,
    )..where((t) => t.personId.equals(person))).get())
      r.faceId: (angenommen: r.accepted, wert: r.similarity),
  };

  group('der Sammelbefehl', () {
    test('ein Kern je Person statt einem je Gesicht', () async {
      final ids = ['halb0', 'halb1', 'halb2', 'quer', 'fremdBeiBert'];
      mitschrift.abfragen.clear();
      await db.fuehreAus(ZuordnungenLoesen(ids));
      // Zwei Personen, zwei Kerne – einzeln waren es fünf.
      expect(kernlesungen(), 2);

      final gesichter = await (db.select(
        db.faces,
      )..where((t) => t.id.isIn(ids))).get();
      expect(gesichter.map((f) => f.personId), everyElement(isNull));
      expect(
        {for (final f in await db.facesForPerson('anna')) f.id},
        {for (var i = 0; i < 20; i++) 'anna$i'},
      );
    });

    test('gemessen am Kern ohne alle gelösten Gesichter', () async {
      await db.fuehreAus(
        const ZuordnungenLoesen(['halb0', 'halb1', 'halb2', 'quer']),
      );
      final anna = await rueckmeldungen('anna');
      // Die drei halb Ähnlichen kämen wieder: abgelehnt, mit ihrer
      // Ähnlichkeit zum reinen Kern. Der Quere liegt weit unter der
      // Schwelle und sagt über sie nichts.
      expect(anna.keys.toSet(), {'halb0', 'halb1', 'halb2'});
      for (final r in anna.values) {
        expect(r.angenommen, isFalse);
        expect(r.wert, closeTo(0.5, 1e-6));
      }
      expect(await rueckmeldungen('bert'), isEmpty);
    });

    test('ein einzelnes Gesicht wie bisher', () async {
      await db.fuehreAus(const ZuordnungLoesen('halb0'));
      final anna = await rueckmeldungen('anna');
      expect(anna.keys, ['halb0']);
      // Einzeln steckten die beiden anderen noch im Kern.
      expect(anna['halb0']!.wert, greaterThan(0.5));
    });

    test('eine Transaktion: Beobachter wachen einmal auf', () async {
      var wellen = 0;
      final abo = db
          .tableUpdates(TableUpdateQuery.onAllTables([db.faces]))
          .listen((_) => wellen++);
      addTearDown(abo.cancel);
      await db.fuehreAus(
        const ZuordnungenLoesen(['halb0', 'halb1', 'halb2', 'quer']),
      );
      await pumpEventQueue();
      expect(wellen, 1);
    });
  });

  group('am Rechner', () {
    final basis = Uri(scheme: 'http', host: 'server', path: '/');
    late List<Befehl<Object?>> gesendet;

    setUp(() {
      gesendet = [];
      db.befehlsbeobachter.add((b, _) => gesendet.add(b));
    });

    /// Eine Bibliothek, deren Befehle wie verbunden über die Umleitung
    /// gehen; [zustand] antwortet für den Server.
    LibraryState verbunden(Future<http.Response> Function() zustand) {
      db.umleitung = <T>(Befehl<T> b) => b.anwenden(db);
      return LibraryState()
        ..db = db
        ..verbindung = Verbindungsdatei(
          server: basis,
          konto: 'probe',
          geraet: 'Rechner',
          token: 'pv1_probe',
        )
        ..abgleich = Abgleich(
          db,
          Serververbindung(
            basis,
            'pv1_probe',
            client: MockClient((r) async {
              if (r.url.path.endsWith('/zustand')) return zustand();
              return http.Response('unerwartet', 500);
            }),
          ),
        );
    }

    http.Response funktionen(Map<String, int> f) => http.Response(
      jsonEncode({'funktionen': f}),
      200,
      headers: {'content-type': 'application/json'},
    );

    const ids = ['halb0', 'halb1', 'quer'];

    test('ohne Server ein Befehl', () async {
      await (LibraryState()..db = db).zuordnungenLoesen(ids);
      expect(gesendet, hasLength(1));
      expect((gesendet.single as ZuordnungenLoesen).gesichtIds, ids);
    });

    test('verbunden mit einem Server, der ihn kennt: ein Befehl', () async {
      await verbunden(
        () async => funktionen({'zuordnungenLoesen': 1}),
      ).zuordnungenLoesen(ids);
      expect(gesendet.map((b) => b.art), ['zuordnungenLoesen']);
    });

    test('ein älterer Server bekommt je Gesicht einen', () async {
      await verbunden(
        () async => funktionen({'papierkorb': 1}),
      ).zuordnungenLoesen(ids);
      expect([for (final b in gesendet) (b as ZuordnungLoesen).gesichtId], ids);
    });

    test('ist der Server nicht zu erreichen, auch', () async {
      await verbunden(
        () async => throw const SocketException('weg'),
      ).zuordnungenLoesen(ids);
      expect(gesendet.map((b) => b.art), everyElement('zuordnungLoesen'));
      expect(gesendet, hasLength(3));
      final gesichter = await (db.select(
        db.faces,
      )..where((t) => t.id.isIn(ids))).get();
      expect(gesichter.map((f) => f.personId), everyElement(isNull));
    });
  });
}
