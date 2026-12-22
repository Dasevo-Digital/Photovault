import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';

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

/// Gesichter- und Tierabfragen, die die Aufnahme nur zum Filtern brauchen
/// (Papierkorb, gesperrter Ordner), lasen über den Verbund jede Spalte der
/// Aufnahme mit (#650): drift nimmt ohne `useColumns: false` die ganze
/// verbundene Tabelle ins SELECT, und je Gesicht entstand eine Fotozeile,
/// die niemand ansah. Die Integritätsprüfung las dazu alle Aufnahmen und
/// alle Gesichter samt Einbettung als ganze Zeilen.
///
/// Geprüft wird an der mitgeschriebenen SQL – keine Spalte der nur
/// filternden Tabelle im Ergebnis – und dass dabei dieselben Zeilen
/// herauskommen.
void main() {
  late AppDatabase db;
  late _Mitschrift mitschrift;

  setUp(() async {
    mitschrift = _Mitschrift();
    db = AppDatabase(NativeDatabase.memory().interceptWith(mitschrift));
    Future<void> foto(
      String id, {
      bool papierkorb = false,
      bool gesperrt = false,
      int jahr = 2024,
    }) => db.insertAsset(
      AssetsCompanion.insert(
        id: id,
        originalFileName: '$id.jpg',
        relativePath: 'originals/$id.jpg',
        checksum: id,
        type: 'IMAGE',
        fileCreatedAt: DateTime(jahr),
        importedAt: DateTime(2026),
        isTrashed: Value(papierkorb),
        isLocked: Value(gesperrt),
        thumbnailRelativePath: Value('thumbs/$id.jpg'),
        ocrText: const Value('viel Text'),
      ),
    );
    Future<void> gesicht(
      String id,
      String asset, {
      String? person,
      bool beiseite = false,
      String? vorschlag,
      bool mitAusschnitt = true,
    }) => db.insertFace(
      FacesCompanion.insert(
        id: id,
        assetId: asset,
        personId: Value(person),
        isIgnored: Value(beiseite),
        vorschlagPersonId: Value(vorschlag),
        vorschlagWert: Value(vorschlag == null ? null : 0.7),
        boxX: 0.1,
        boxY: 0.1,
        boxW: 0.2,
        boxH: 0.2,
        embedding: Value(Uint8List(2048)),
        cropRelativePath: Value(mitAusschnitt ? 'faces/$id.jpg' : null),
      ),
    );
    await foto('a1');
    await foto('a2', papierkorb: true);
    await foto('a3', gesperrt: true);
    await foto('alt', jahr: 1950);
    await db.createPerson(
      PeopleCompanion.insert(
        id: 'p1',
        name: 'Anna',
        geburtsdatum: Value(DateTime(1980)),
      ),
    );
    await gesicht('benannt', 'a1', person: 'p1');
    await gesicht('offen', 'a1');
    await gesicht('beiseite', 'a1', beiseite: true);
    await gesicht('vorschlag', 'a1', vorschlag: 'p1');
    await gesicht('imPapierkorb', 'a2', person: 'p1');
    await gesicht('gesperrt', 'a3');
    await gesicht('ohneAusschnitt', 'a1', mitAusschnitt: false);
    await gesicht('vorDerGeburt', 'alt', person: 'p1');

    await db.tierAnlegen('t1', 'Bello');
    TierfundeCompanion fund(String id, String asset, {bool beiseite = false}) =>
        TierfundeCompanion.insert(
          id: id,
          assetId: asset,
          tierId: const Value('t1'),
          art: 'hund',
          sicherheit: 0.9,
          boxX: 0.1,
          boxY: 0.1,
          boxW: 0.2,
          boxH: 0.2,
          ausschnitt: Value('tiere/$id.jpg'),
          einbettung: Value(Uint8List(2048)),
          beiseite: Value(beiseite),
        );
    await db.legeTierfundeAn([
      fund('tf1', 'a1'),
      fund('tf2', 'a1', beiseite: true),
      fund('tf3', 'a2'),
    ]);
    mitschrift.abfragen.clear();
  });
  tearDown(() => db.close());

  /// Führt [lauf] aus und prüft, dass keine der Abfragen dabei eine
  /// Spalte von [tabelle] ins Ergebnis nahm.
  Future<T> ohneSpaltenVon<T>(String tabelle, Future<T> Function() lauf) async {
    mitschrift.abfragen.clear();
    final ergebnis = await lauf();
    expect(mitschrift.abfragen, isNotEmpty);
    for (final a in mitschrift.abfragen) {
      expect(a, isNot(contains('AS "$tabelle.')), reason: a);
    }
    return ergebnis;
  }

  Set<String> ids(Iterable<FaceData> gesichter) => {
    for (final g in gesichter) g.id,
  };

  test('Gesichterlisten lesen keine Aufnahmespalten', () async {
    expect(ids(await ohneSpaltenVon('assets', db.unassignedFaces)), {
      'offen',
      'vorschlag',
      'ohneAusschnitt',
    });
    expect(ids(await ohneSpaltenVon('assets', db.allUnassignedFaces)), {
      'offen',
      'vorschlag',
      'ohneAusschnitt',
    });
    expect(ids(await ohneSpaltenVon('assets', db.ignoredFaces)), {'beiseite'});
    expect(ids(await ohneSpaltenVon('assets', () => db.facesForPerson('p1'))), {
      'benannt',
      'vorDerGeburt',
    });
    expect(
      ids(await ohneSpaltenVon('assets', db.gesichterFuerWiedererkennung)),
      {'offen', 'vorschlag', 'ohneAusschnitt'},
    );
    expect(
      ids(await ohneSpaltenVon('assets', db.offeneVorschlaegeMitEinbettung)),
      {'vorschlag'},
    );
    expect(ids(await ohneSpaltenVon('assets', db.gesichterOhneSchaerfe)), {
      'benannt',
      'offen',
      'beiseite',
      'vorschlag',
      'imPapierkorb',
      'vorDerGeburt',
    });
    final vorschlaege = await ohneSpaltenVon(
      'assets',
      () => db.vorschlaegeFuerPerson('p1'),
    );
    expect([for (final v in vorschlaege) v.gesicht.id], ['vorschlag']);
  });

  test(
    'ein Gesicht vor der Geburt: die Aufnahme ohne Gesichtsspalten',
    () async {
      final fotos = await ohneSpaltenVon(
        'faces',
        () => db.vorDerGeburtZugeordnet('p1'),
      );
      expect([for (final a in fotos) a.id], ['alt']);
    },
  );

  test('Tierfunde lesen keine Aufnahmespalten', () async {
    expect(
      [
        for (final f in await ohneSpaltenVon('assets', db.sichtbareTierfunde))
          f.id,
      ],
      ['tf1'],
    );
    expect(
      [
        for (final f in await ohneSpaltenVon(
          'assets',
          db.beiseitegelegteTierfunde,
        ))
          f.id,
      ],
      ['tf2'],
    );
    final tiere = await ohneSpaltenVon(
      'tierfunde',
      () => db.tiereAufAufnahme('a1'),
    );
    expect([for (final t in tiere) t.id], ['t1']);
  });

  test('Profilbilder beim Sperren: Ersatz ohne Aufnahmespalten', () async {
    await db.setPersonCover('p1', 'faces/vorDerGeburt.jpg');
    await db.tierTitelbildSetzen('t1', 'tiere/tf1.jpg');
    // Wie beim Sperren: Die Aufnahme ist schon gesperrt, wenn die
    // Profilbilder umziehen.
    await (db.update(db.assets)..where((t) => t.id.equals('alt'))).write(
      const AssetsCompanion(isLocked: Value(true)),
    );
    await ohneSpaltenVon('assets', () => db.verlegeProfilbilderVon(['alt']));
    await ohneSpaltenVon('assets', () => db.verlegeTierbilderVon(['a1']));
    final anna = await db.watchPerson('p1').first;
    expect(anna?.coverFaceCropPath, 'faces/benannt.jpg');
    expect((await db.tierMitKennung('t1'))?.titelbild, isNull);
  });

  test('Integritätsprüfung: nur Pfade, keine ganzen Zeilen', () async {
    final pfade = await db.aufnahmepfadeZurPruefung();
    for (final a in mitschrift.abfragen) {
      expect(a, isNot(contains('ocr_text')), reason: a);
    }
    final ganz = await db.allAssetsForIntegrityCheck();
    expect(
      {
        for (final a in pfade)
          (
            a.id,
            a.relativePath,
            a.thumbnailRelativePath,
            a.checksum,
            a.isLocked,
          ),
      },
      {
        for (final a in ganz)
          (
            a.id,
            a.relativePath,
            a.thumbnailRelativePath,
            a.checksum,
            a.isLocked,
          ),
      },
    );

    mitschrift.abfragen.clear();
    final ausschnitte = await db.gesichtsausschnitte();
    for (final a in mitschrift.abfragen) {
      expect(a, isNot(contains('embedding')), reason: a);
    }
    expect(
      {for (final f in ausschnitte) (f.faceId, f.pfad)},
      {
        for (final f in await db.allFaces())
          if (f.cropRelativePath != null) (f.id, f.cropRelativePath!),
      },
    );
  });
}
