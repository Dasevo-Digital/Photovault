import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/auswertung/auswertungen.dart';
import 'package:kern/auswertung/modelle.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/embedding_codec.dart';
import 'package:kern/services/personenvorschlag.dart';
import 'package:kern/services/storage_paths.dart';

/// **Die Erkennung war da – gefragt hat sie niemand.**
///
/// `personenvorschlag()` rechnet seit langem, wer auf einem Gesicht zu
/// sehen sein koennte. Aufgerufen wurde sie an drei Stellen, und alle
/// drei setzen voraus, dass jemand ein Gesicht **anschaut**. Nach einem
/// Import lagen die neuen Gesichter deshalb da. An der echten Bibliothek
/// endete das so: 2473 Gesichter zugeordnet, 14.065 von Hand
/// beiseitegelegt – die Warteschlange war nicht abgearbeitet, sondern
/// weggeraeumt. 960 der Weggelegten liegen ueber der Schwelle einer
/// inzwischen benannten Person.
///
/// Geprueft wird hier, was der neue Lauf schreibt und was die Zahlen
/// darauf melden – vor allem die Grenzen: Beiseitegelegtes bleibt
/// draussen, solange niemand ausdruecklich danach fragt.
void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Uint8List vektor(List<double> werte) =>
      blobFromEmbeddingFloats(Float32List.fromList(werte));

  Future<void> foto(String id, {bool papierkorb = false}) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2026, 5, 1),
          importedAt: DateTime(2026, 5, 1),
          isTrashed: Value(papierkorb),
        ),
      );

  Future<void> gesicht(
    String id, {
    required String assetId,
    String? personId,
    List<double>? einbettung,
    bool beiseite = false,
    String? vorschlag,
    double? wert,
    DateTime? geprueft,
    bool automatisch = false,
  }) => db
      .into(db.faces)
      .insert(
        FacesCompanion.insert(
          id: id,
          assetId: assetId,
          boxX: 0,
          boxY: 0,
          boxW: 1,
          boxH: 1,
          personId: Value(personId),
          embedding: Value(einbettung == null ? null : vektor(einbettung)),
          isIgnored: Value(beiseite),
          vorschlagPersonId: Value(vorschlag),
          vorschlagWert: Value(wert),
          vorschlagGeprueftAm: Value(geprueft),
          automatischZugeordnet: Value(automatisch),
        ),
      );

  Future<String> person(String name) async {
    final id = 'p_$name';
    await db.into(db.people).insert(PeopleCompanion.insert(id: id, name: name));
    return id;
  }

  group('was der Lauf ansieht', () {
    test(
      'geprueft ist geprueft – der zweite Lauf faengt nicht von vorn an',
      () async {
        await foto('a');
        await gesicht('offen', assetId: 'a', einbettung: [1, 0]);
        await gesicht(
          'schon',
          assetId: 'a',
          einbettung: [1, 0],
          geprueft: DateTime(2026, 5, 2),
        );

        expect(
          [for (final g in await db.gesichterFuerWiedererkennung()) g.id],
          ['offen'],
        );
        // Und mit „alle" sind beide wieder dabei – der Weg, nachdem neue
        // Personen benannt wurden.
        expect((await db.gesichterFuerWiedererkennung(alle: true)).length, 2);
      },
    );

    test('beiseitegelegte bleiben draussen, bis jemand danach fragt', () async {
      await foto('a');
      await gesicht('weg', assetId: 'a', einbettung: [1, 0], beiseite: true);

      expect(await db.countWiedererkennungOffen(), 0);
      expect(await db.countWiedererkennungOffen(beiseite: true), 1);
    });

    test(
      'ohne Einbettung und im Papierkorb ist nichts zu vergleichen',
      () async {
        await foto('a');
        await foto('weg', papierkorb: true);
        await gesicht('ohne', assetId: 'a');
        await gesicht('imMuell', assetId: 'weg', einbettung: [1, 0]);

        expect(await db.countWiedererkennungOffen(), 0);
      },
    );
  });

  group('was der Lauf schreibt', () {
    test(
      'die Marke wird auch dann gesetzt, wenn nichts gefunden wurde',
      () async {
        await foto('a');
        await gesicht('fremd', assetId: 'a', einbettung: [0, 1]);

        await db.merkeVorschlaege([
          (faceId: 'fremd', personId: null, wert: null),
        ]);

        final g = await (db.select(
          db.faces,
        )..where((t) => t.id.equals('fremd'))).getSingle();
        expect(g.vorschlagPersonId, isNull);
        expect(g.vorschlagGeprueftAm, isNotNull);
        // Und damit ist er aus dem naechsten Lauf heraus – sonst begaenne
        // jeder Lauf wieder bei allen.
        expect(await db.countWiedererkennungOffen(), 0);
      },
    );
  });

  group('was die Zahlen melden', () {
    test('gezaehlt wird, was auf eine Entscheidung wartet', () async {
      final anna = await person('Anna');
      await foto('a');
      await gesicht(
        'warte',
        assetId: 'a',
        einbettung: [1, 0],
        vorschlag: anna,
        wert: 0.8,
        geprueft: DateTime(2026, 5, 2),
      );
      await gesicht(
        'nichts',
        assetId: 'a',
        einbettung: [0, 1],
        geprueft: DateTime(2026, 5, 2),
      );
      await gesicht(
        'weggelegt',
        assetId: 'a',
        einbettung: [1, 0],
        beiseite: true,
        vorschlag: anna,
        wert: 0.9,
        geprueft: DateTime(2026, 5, 2),
      );

      expect(await db.countVorschlaege(), 1);
      expect(await db.countVorschlaege(beiseite: true), 1);

      final jePerson = await db.vorschlaegeJePerson();
      expect(jePerson.single.person.name, 'Anna');
      expect(jePerson.single.anzahl, 1);
    });

    test(
      'je Person absteigend nach Aehnlichkeit – das Sicherste zuerst',
      () async {
        final anna = await person('Anna');
        await foto('a');
        await gesicht(
          'mittel',
          assetId: 'a',
          einbettung: [1, 0],
          vorschlag: anna,
          wert: 0.7,
        );
        await gesicht(
          'sicher',
          assetId: 'a',
          einbettung: [1, 0],
          vorschlag: anna,
          wert: 0.9,
        );

        final liste = await db.vorschlaegeFuerPerson(anna);
        expect([for (final v in liste) v.gesicht.id], ['sicher', 'mittel']);
        expect(liste.first.aehnlichkeit, 0.9);
      },
    );
  });

  group('die stille Luecke', () {
    test('beiseitegelegt und nie verglichen wird eigens gezaehlt', () async {
      await foto('a');
      await gesicht('weg1', assetId: 'a', einbettung: [1, 0], beiseite: true);
      await gesicht('weg2', assetId: 'a', einbettung: [1, 0], beiseite: true);
      // Schon angesehen: kein offener Posten mehr.
      await gesicht(
        'weg3',
        assetId: 'a',
        einbettung: [1, 0],
        beiseite: true,
        geprueft: DateTime(2026, 5, 2),
      );
      // Nicht beiseite: gehoert in die andere Zahl.
      await gesicht('offen', assetId: 'a', einbettung: [1, 0]);

      expect(await db.countBeiseiteNieVerglichen(), 2);
      // Und die Zahl, an der die Karte haengt, meldet davon nichts – das
      // ist der Grund, warum es die zweite ueberhaupt gibt.
      expect(await db.countVorschlaege(), 0);
      expect(await db.countVorschlaege(beiseite: true), 0);
    });

    test('nach dem Durchgang ist die Zahl weg, auch ohne Treffer', () async {
      await foto('a');
      await gesicht('weg', assetId: 'a', einbettung: [1, 0], beiseite: true);
      expect(await db.countBeiseiteNieVerglichen(), 1);

      await db.merkeVorschlaege([(faceId: 'weg', personId: null, wert: null)]);

      expect(await db.countBeiseiteNieVerglichen(), 0);
    });
  });

  group('was nach der Entscheidung passiert', () {
    test(
      'sichere Vorschläge werden ab der Schwelle von selbst übernommen',
      () async {
        await foto('a');
        final anna = await person('Anna');
        await gesicht('sicher', assetId: 'a', einbettung: [1, 0]);
        await gesicht('unsicher', assetId: 'a', einbettung: [1, 0]);
        await gesicht(
          'beiseite',
          assetId: 'a',
          einbettung: [1, 0],
          beiseite: true,
        );
        Future<void> lauf() => db.merkeVorschlaege([
          (faceId: 'sicher', personId: anna, wert: 0.81),
          (faceId: 'unsicher', personId: anna, wert: 0.55),
          (faceId: 'beiseite', personId: anna, wert: 0.95),
        ]);
        Future<FaceData> g(String id) async => (await (db.select(
          db.faces,
        )..where((t) => t.id.equals(id))).getSingle());

        // Ohne Schwelle: alles bleibt Vorschlag.
        await lauf();
        expect((await g('sicher')).personId, isNull);
        expect((await g('sicher')).vorschlagPersonId, anna);

        await db.setVorschlaegeAutomatischAb(0.7);
        await lauf();
        final sicher = await g('sicher');
        expect(sicher.personId, anna);
        expect(sicher.automatischZugeordnet, isTrue);
        expect(sicher.vorschlagPersonId, isNull, reason: 'erledigt');
        final unsicher = await g('unsicher');
        expect(unsicher.personId, isNull);
        expect(unsicher.vorschlagPersonId, anna, reason: 'wartet weiter');
        expect(
          (await g('beiseite')).personId,
          isNull,
          reason: 'Beiseitegelegtes bleibt liegen',
        );
        // Die Person hat damit ein Titelbild bekommen, wie bei einem Ja.
        expect((await db.vorschlaegeJePerson()).single.anzahl, 1);
      },
    );

    test('ein angenommener Vorschlag verschwindet aus der Schlange', () async {
      final anna = await person('Anna');
      await foto('a');
      await gesicht(
        'ja',
        assetId: 'a',
        einbettung: [1, 0],
        vorschlag: anna,
        wert: 0.9,
      );

      await db.assignFacesToPerson(['ja'], anna);

      final g = await (db.select(
        db.faces,
      )..where((t) => t.id.equals('ja'))).getSingle();
      expect(g.personId, anna);
      expect(g.vorschlagPersonId, isNull);
      expect(await db.countVorschlaege(), 0);
    });

    test('ein abgelehnter auch – aber die Marke bleibt stehen', () async {
      final anna = await person('Anna');
      await foto('a');
      await gesicht(
        'nein',
        assetId: 'a',
        einbettung: [1, 0],
        vorschlag: anna,
        wert: 0.9,
        geprueft: DateTime(2026, 5, 2),
      );

      await db.verwirfVorschlaege(['nein']);

      final g = await (db.select(
        db.faces,
      )..where((t) => t.id.equals('nein'))).getSingle();
      expect(g.vorschlagPersonId, isNull);
      expect(
        g.vorschlagGeprueftAm,
        isNotNull,
        reason: 'sonst stuende dieselbe Frage sofort wieder da',
      );
      expect(await db.countVorschlaege(), 0);
      expect(await db.countWiedererkennungOffen(), 0);
    });
  });

  group('ganze Gruppen, wenn alle Treffer übereinstimmen (#282)', () {
    Future<FaceData> g(String id) async => (await (db.select(
      db.faces,
    )..where((t) => t.id.equals(id))).getSingle());

    test('einig und einer sicher: die ganze Gruppe', () async {
      await foto('a');
      final anna = await person('Anna');
      final bert = await person('Bert');
      await gesicht('e1', assetId: 'a', vorschlag: anna, wert: 0.74);
      await gesicht('e2', assetId: 'a', vorschlag: anna, wert: 0.52);
      await gesicht('e3', assetId: 'a', vorschlag: anna, wert: 0.48);
      // Gemischt: einer zeigt auf Bert.
      await gesicht('m1', assetId: 'a', vorschlag: anna, wert: 0.9);
      await gesicht('m2', assetId: 'a', vorschlag: bert, wert: 0.6);
      // Einig, aber keiner sicher genug.
      await gesicht('s1', assetId: 'a', vorschlag: bert, wert: 0.6);
      await gesicht('s2', assetId: 'a', vorschlag: bert, wert: 0.55);
      final gruppen = [
        ['e1', 'e2', 'e3'],
        ['m1', 'm2'],
        ['s1', 's2'],
      ];

      expect(await db.uebernimmEinigeGruppen(gruppen), 0, reason: 'aus');
      await db.setVorschlaegeAutomatischAb(0.7);
      expect(await db.uebernimmEinigeGruppen(gruppen), 3);
      for (final id in ['e1', 'e2', 'e3']) {
        final f = await g(id);
        expect(f.personId, anna, reason: id);
        expect(f.automatischZugeordnet, isTrue);
      }
      for (final id in ['m1', 'm2', 's1', 's2']) {
        expect((await g(id)).personId, isNull, reason: id);
      }
    });

    test('ein beiseitegelegtes Gesicht hält die Gruppe zurück', () async {
      await foto('a');
      final anna = await person('Anna');
      await db.setVorschlaegeAutomatischAb(0.7);
      await gesicht('b1', assetId: 'a', vorschlag: anna, wert: 0.8);
      await gesicht(
        'b2',
        assetId: 'a',
        vorschlag: anna,
        wert: 0.6,
        beiseite: true,
      );
      expect(
        await db.uebernimmEinigeGruppen([
          ['b1', 'b2'],
        ]),
        0,
      );
    });

    test('der Lauf der Wiedererkennung gruppiert selbst', () async {
      await foto('a');
      final anna = await person('Anna');
      await gesicht('k1', assetId: 'a', personId: anna, einbettung: [1, 0, 0]);
      // Drei neue: einander sehr ähnlich, alle nahe an Anna, nur einer
      // über der Schwelle für das Übernehmen.
      await gesicht('n1', assetId: 'a', einbettung: [0.96, 0.28, 0]);
      await gesicht('n2', assetId: 'a', einbettung: [0.8, 0.6, 0]);
      await gesicht('n3', assetId: 'a', einbettung: [0.84, 0.54, 0]);
      await db.setVorschlaegeAutomatischAb(0.95);
      final auswertungen = Auswertungen(
        db: db,
        paths: await StoragePaths.forTesting(
          Directory.systemTemp.createTempSync('pv_einig_'),
        ),
        modelle: Modelle(),
        gesichtsschwelle: () => 0.5,
      );
      await auswertungen.backfillWiedererkennung().drain<void>();
      for (final id in ['n1', 'n2', 'n3']) {
        expect((await g(id)).personId, anna, reason: id);
      }
    });
  });

  group('ein Fehlgriff verstärkt sich nicht (#626)', () {
    // Gemeldet: Eine unbekannte Person wurde ständig als dieselbe bekannte
    // Person erkannt, und gelöst kam sie wieder.
    Future<Auswertungen> lauf() async => Auswertungen(
      db: db,
      paths: await StoragePaths.forTesting(
        Directory.systemTemp.createTempSync('pv_fehlgriff_'),
      ),
      modelle: Modelle(),
      gesichtsschwelle: () => 0.5,
    );

    Future<FaceData> g(String id) =>
        (db.select(db.faces)..where((t) => t.id.equals(id))).getSingle();

    test('eine ungeprüfte automatische Zuordnung ist kein Vorbild', () async {
      await foto('a');
      final emil = await person('Emil');
      await gesicht(
        'echt',
        assetId: 'a',
        personId: emil,
        einbettung: [1, 0, 0],
      );
      // Der Fehlgriff: jemand ganz anderes, ohne Rückfrage unter Emil.
      await gesicht(
        'fremd',
        assetId: 'a',
        personId: emil,
        einbettung: [0, 1, 0],
        automatisch: true,
      );
      // Sein Doppelgänger kommt neu dazu. Mit dem Fehlgriff im Kern läge
      // er bei 0,77 – weit über der Schwelle.
      await gesicht('doppel', assetId: 'a', einbettung: [0.1, 0.99, 0]);

      expect(
        [
          for (final e in await db.einbettungenZugeordneterGesichter())
            e.personId,
        ],
        [emil],
      );
      await (await lauf()).backfillWiedererkennung().drain<void>();
      expect((await g('doppel')).vorschlagPersonId, isNull);
    });

    test('gelöst bleibt gelöst, auch nach einem Lauf mit „alle“', () async {
      await foto('a');
      final emil = await person('Emil');
      await gesicht('k1', assetId: 'a', personId: emil, einbettung: [1, 0, 0]);
      await gesicht(
        'k2',
        assetId: 'a',
        personId: emil,
        einbettung: [0.95, 0.31, 0],
      );
      await gesicht(
        'falsch',
        assetId: 'a',
        personId: emil,
        einbettung: [0.9, 0.43, 0],
        automatisch: true,
        geprueft: DateTime(2026, 5, 2),
      );
      await db.setVorschlaegeAutomatischAb(0.8);

      await db.fuehreAus(const ZuordnungLoesen('falsch'));
      expect(await db.abgelehnteGesichterFuer(emil), {'falsch'});
      expect(await db.abgelehntePersonenFuerGesicht('falsch'), {emil});

      await (await lauf()).backfillWiedererkennung(alle: true).drain<void>();
      final f = await g('falsch');
      expect(f.personId, isNull, reason: 'nicht wieder übernommen');
      expect(f.vorschlagPersonId, isNull, reason: 'nicht wieder vorgeschlagen');
    });

    test(
      'ohne mitgegebene Schwelle gilt die der Bibliothek (Server)',
      () async {
        // Der Server baut seine Auswertungen ohne Schwelle und rechnete
        // deshalb mit 0,363, obwohl der Regler auf 0,55 stand.
        await foto('a');
        final emil = await person('Emil');
        await gesicht(
          'k1',
          assetId: 'a',
          personId: emil,
          einbettung: [1, 0, 0],
        );
        await gesicht('aehnlich', assetId: 'a', einbettung: [0.8, 0.6, 0]);
        await db.setFaceSimilarityThreshold(0.9);

        final amServer = Auswertungen(
          db: db,
          paths: await StoragePaths.forTesting(
            Directory.systemTemp.createTempSync('pv_server_schwelle_'),
          ),
          modelle: Modelle(),
        );
        await amServer.backfillWiedererkennung().drain<void>();
        expect(amServer.gesichtsschwelle(), 0.9);
        expect(
          (await g('aehnlich')).vorschlagPersonId,
          isNull,
          reason: '0,8 liegt unter den eingestellten 0,9',
        );
      },
    );

    test('Vorschläge unter der heutigen Schwelle räumt der Lauf weg', () async {
      await foto('a');
      final emil = await person('Emil');
      await gesicht('k1', assetId: 'a', personId: emil, einbettung: [1, 0, 0]);
      final frueher = DateTime(2026, 5, 2);
      await gesicht(
        'alt',
        assetId: 'a',
        einbettung: [0.4, 0.92, 0],
        vorschlag: emil,
        wert: 0.4,
        geprueft: frueher,
      );
      await gesicht(
        'gut',
        assetId: 'a',
        einbettung: [0.6, 0.8, 0],
        vorschlag: emil,
        wert: 0.6,
        geprueft: frueher,
      );

      await (await lauf()).backfillWiedererkennung().drain<void>();
      expect((await g('alt')).vorschlagPersonId, isNull);
      expect((await g('alt')).vorschlagGeprueftAm, isNotNull);
      expect((await g('gut')).vorschlagPersonId, emil);
    });

    test(
      'weit unter der Schwelle wird nichts als Ablehnung verbucht',
      () async {
        // Eine solche Ablehnung sagte nichts über die Schwelle der Person,
        // könnte sie aber nach unten ziehen (siehe leiteSchwelleAb).
        await foto('a');
        final emil = await person('Emil');
        await gesicht(
          'k1',
          assetId: 'a',
          personId: emil,
          einbettung: [1, 0, 0],
        );
        await gesicht(
          'irrtum',
          assetId: 'a',
          personId: emil,
          einbettung: [0, 0, 1],
        );

        await db.fuehreAus(const ZuordnungLoesen('irrtum'));
        expect((await g('irrtum')).personId, isNull);
        expect(await db.gesichtsRueckmeldungen(emil), isEmpty);
      },
    );
  });

  group('die Rechnung selbst', () {
    test('der Kern einer Person zieht ein aehnliches Gesicht an', () async {
      final anna = await person('Anna');
      await foto('a');
      await gesicht(
        'anna1',
        assetId: 'a',
        personId: anna,
        einbettung: [1, 0, 0],
      );
      await gesicht(
        'anna2',
        assetId: 'a',
        personId: anna,
        einbettung: [0.9, 0.1, 0],
      );

      final roh = await db.einbettungenZugeordneterGesichter();
      final kerne = personenkerne([
        for (final e in roh)
          (personId: e.personId, vektor: floatsFromEmbeddingBlob(e.vektor)),
      ]);
      expect(kerne.single.personId, anna);

      final nah = besterTreffer(
        Float32List.fromList([0.95, 0.05, 0]),
        kerne,
        schwelleFuer: (_) => 0.55,
      );
      expect(nah?.personId, anna);

      final fremd = besterTreffer(
        Float32List.fromList([0, 0, 1]),
        kerne,
        schwelleFuer: (_) => 0.55,
      );
      expect(fremd, isNull, reason: 'lieber nichts sagen als raten');
    });
  });
}
