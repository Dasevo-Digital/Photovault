import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/collage.dart';
import 'package:kern/services/erinnerungsfilter.dart';
import 'package:kern/services/rueckblickseite.dart';

/// Der Jahresrückblick an einer Bibliothek mit zwei Jahren: Höhepunkte
/// (#686), Jahresfilm (#685), Monatsbeste (#687) und die Karte zum
/// Jahresende (#684) – gesperrte Aufnahmen und der Erinnerungsfilter wie
/// im übrigen Rückblick.
void main() {
  late AppDatabase db;

  Future<void> aufnahme(
    String id,
    DateTime wann, {
    bool video = false,
    bool favorit = false,
    String? land,
    String? ort,
    bool gesperrt = false,
    bool geraten = false,
    bool archiviert = false,
  }) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: '$id.jpg',
          checksum: id,
          type: video ? 'VIDEO' : 'IMAGE',
          fileCreatedAt: wann,
          importedAt: wann,
          isFavorite: Value(favorit),
          isLocked: Value(gesperrt),
          isArchived: Value(archiviert),
          datumGeschaetzt: Value(geraten),
          locationCountry: Value(land),
          locationCity: Value(ort),
        ),
      );

  Future<void> gesicht(String id, String asset, String person) => db.insertFace(
    FacesCompanion.insert(
      id: id,
      assetId: asset,
      boxX: 0,
      boxY: 0,
      boxW: .2,
      boxH: .2,
      personId: Value(person),
    ),
  );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    // 2025: Bonn und Paris; Japan nur gesperrt.
    await aufnahme(
      'alt1',
      DateTime(2025, 3, 1, 12),
      land: 'Germany',
      ort: 'Bonn',
    );
    await aufnahme(
      'alt2',
      DateTime(2025, 8, 9, 12),
      land: 'France',
      ort: 'Paris',
    );
    await aufnahme(
      'alt3',
      DateTime(2025, 9, 9, 12),
      land: 'Japan',
      ort: 'Kyoto',
      gesperrt: true,
    );
    // 2026.
    await aufnahme('a', DateTime(2026, 1, 5, 12), land: 'Germany', ort: 'Bonn');
    await aufnahme(
      'd',
      DateTime(2026, 5, 2, 10),
      land: 'Germany',
      ort: 'Goslar',
    );
    await aufnahme(
      'e',
      DateTime(2026, 5, 2, 11),
      land: 'Germany',
      ort: 'Goslar',
    );
    await aufnahme('f', DateTime(2026, 5, 2, 12), video: true);
    await aufnahme('c', DateTime(2026, 10, 1, 12), land: 'Japan', ort: 'Tokyo');
    await aufnahme(
      'b',
      DateTime(2026, 10, 3, 12),
      favorit: true,
      land: 'Japan',
      ort: 'Kyoto',
    );
    await aufnahme(
      'gesperrt',
      DateTime(2026, 7, 1, 12),
      favorit: true,
      gesperrt: true,
    );
    await aufnahme(
      'geraten',
      DateTime(2026, 2, 1, 12),
      land: 'Peru',
      geraten: true,
    );

    await db.fuehreAus(const PersonAnlegen('p', 'Person P'));
    await db.fuehreAus(const PersonAnlegen('q', 'Person Q'));
    await gesicht('f1', 'a', 'p');
    await gesicht('f2', 'b', 'p');
    await gesicht('f3', 'c', 'q');
    await gesicht('f4', 'gesperrt', 'q');
    await gesicht('f5', 'e', 'q');
    await gesicht('f6', 'e', 'p');
    await db.reiseAnlegen(
      ReisenCompanion.insert(
        id: 'r1',
        name: 'Japan',
        von: DateTime(2026, 10, 1),
        bis: DateTime(2026, 10, 10),
        angelegtAm: DateTime(2026, 11, 1),
      ),
      ['b', 'c'],
    );
    await db.reiseAnlegen(
      ReisenCompanion.insert(
        id: 'r2',
        name: 'Harz',
        von: DateTime(2026, 5, 1),
        bis: DateTime(2026, 5, 3),
        angelegtAm: DateTime(2026, 11, 1),
      ),
      ['d', 'e'],
    );
  });
  tearDown(() => db.close());

  test('Höhepunkte: jede Karte stimmt', () async {
    final i = await jahresinhalt(db, 2026);
    expect(i.zahlen.fotos, 6, reason: 'ohne das gesperrte');
    expect(i.zahlen.videos, 1);
    final h = i.hoehepunkte;
    expect(h.staerksterTag, (tag: DateTime(2026, 5, 2), fotos: 2, videos: 1));
    final erst = h.zumErstenMal!;
    expect(erst.laender, [
      (land: 'Japan', tag: DateTime(2026, 10, 1)),
    ], reason: 'Japan 2025 nur gesperrt, Peru nur geraten');
    expect([for (final o in erst.orte) o.ort], ['Goslar', 'Tokyo', 'Kyoto']);
    expect(h.vorjahr, (jahr: 2025, fotos: 2, videos: 0, tage: 2));
    expect(h.person?.person.id, 'p');
    expect(h.person?.anzahl, 3);
    expect(h.reise?.reise.id, 'r1');
    expect(h.reise?.tage, 10);
  });

  test('Film und Monatsbeste: in Monatsfolge, ohne Gesperrtes', () async {
    final i = await jahresinhalt(db, 2026);
    expect(
      [for (final k in i.film) '${k.monat}: ${k.fotos.map((a) => a.id)}'],
      ['1: (a)', '5: (d, e)', '10: (c, b)'],
    );
    expect(
      [for (final b in i.monatsbeste) (b.monat, b.foto.id)],
      [(1, 'a'), (5, 'd'), (10, 'b')],
    );
    expect([for (final a in i.auswahl) a.id], isNot(contains('gesperrt')));
  });

  test(
    'ein Jahr ohne Vorgänger und Reisen: keine Karte ohne Grundlage',
    () async {
      final i = await jahresinhalt(db, 2025);
      expect(i.hoehepunkte.zumErstenMal, isNull, reason: 'nichts davor');
      expect(i.hoehepunkte.vorjahr, isNull);
      expect(i.hoehepunkte.reise, isNull);
      expect(i.hoehepunkte.person, isNull);
      expect(i.hoehepunkte.staerksterTag, isNull);
      final leer = await jahresinhalt(db, 2020);
      expect(leer.film, isEmpty);
      expect(leer.monatsbeste, isEmpty);
    },
  );

  test('der Erinnerungsfilter: ausgenommen heisst nicht „nie dort“', () async {
    await db.setzeErinnerungsfilter(
      Erinnerungsfilter(
        zeitraeume: [
          (von: '2025-01-01', bis: '2025-12-31'),
          (von: '2026-10-01', bis: '2026-10-31'),
        ],
      ),
    );
    final i = await jahresinhalt(db, 2026);
    expect(i.hoehepunkte.vorjahr, isNull, reason: '2025 ist ausgenommen');
    // Bonn bleibt bekannt, obwohl 2025 aus den Rückblicken genommen ist.
    expect(
      [for (final o in i.hoehepunkte.zumErstenMal!.orte) o.ort],
      ['Goslar'],
    );
    expect([for (final k in i.film) k.monat], [1, 5]);
    expect(i.hoehepunkte.reise?.reise.id, 'r2');
  });

  test('Archiviertes zählt nicht und erscheint nirgends (#691)', () async {
    // Der März hat nur archivierte Fotos – ein Favorit in einem neuen Land
    // und zwei mit Person Q, die damit sonst am häufigsten im Bild wäre.
    await aufnahme(
      'archiv1',
      DateTime(2026, 3, 3, 12),
      favorit: true,
      land: 'Chile',
      ort: 'Santiago',
      archiviert: true,
    );
    await aufnahme('archiv2', DateTime(2026, 3, 4, 12), archiviert: true);
    await gesicht('f7', 'archiv1', 'q');
    await gesicht('f8', 'archiv2', 'q');

    final i = await jahresinhalt(db, 2026);
    expect(i.zahlen.fotos, 6);
    expect(i.zahlen.jeMonat[2], 0, reason: 'kein März');
    expect(i.zahlen.tage, 4, reason: 'der 3. und 4. März zählen nicht');
    expect(i.zahlen.laender, {
      'Germany',
      'Japan',
      'Peru',
    }, reason: 'ohne Chile');
    expect([for (final k in i.film) k.monat], [1, 5, 10]);
    expect([for (final b in i.monatsbeste) b.monat], [1, 5, 10]);
    expect([for (final a in i.auswahl) a.id], isNot(contains('archiv1')));
    expect(i.hoehepunkte.person?.person.id, 'p');
    expect(
      {for (final p in i.personen) p.person.id: p.anzahl},
      {'p': 3, 'q': 2},
    );
    expect(
      [for (final l in i.hoehepunkte.zumErstenMal!.laender) l.land],
      ['Japan'],
    );

    final karte = (await jahreskarte(db, 2026))!;
    expect(
      karte.zahlen.fotos + karte.zahlen.videos,
      (await db.assetCountsByYear())[2026],
      reason: 'wie die Jahreszahl im Kalender',
    );
    expect([for (final a in karte.vorschau) a.id], ['a', 'd', 'c', 'b']);
  });

  test('der stärkste Tag: Zahl und Liste aus derselben Menge (#692)', () async {
    Future<void> datiert(
      String id,
      DateTime dateidatum,
      String genauigkeit,
      DateTime von,
      DateTime bis,
    ) => db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: '$id.jpg',
            checksum: id,
            type: 'IMAGE',
            fileCreatedAt: dateidatum,
            importedAt: dateidatum,
            datumVon: Value(von),
            datumBis: Value(bis),
            datumGenauigkeit: Value(genauigkeit),
          ),
        );
    // Ein Scan, auf den 2. Mai datiert, mit dem Dateidatum des Scannens;
    // ein Foto vom selben Tag, aber nur auf Mai datiert; eins mit
    // geratenem Datum; eins archiviert.
    await datiert(
      'scan',
      DateTime(2019, 8, 1, 12),
      'tag',
      DateTime.utc(2026, 5, 2),
      DateTime.utc(2026, 5, 3),
    );
    await datiert(
      'mai',
      DateTime(2026, 5, 2, 9),
      'monat',
      DateTime.utc(2026, 5),
      DateTime.utc(2026, 6),
    );
    await aufnahme('geraten2', DateTime(2026, 5, 2, 15), geraten: true);
    await aufnahme('archiv', DateTime(2026, 5, 2, 16), archiviert: true);

    final rekord = (await jahresinhalt(db, 2026)).hoehepunkte.staerksterTag!;
    expect(rekord, (tag: DateTime(2026, 5, 2), fotos: 3, videos: 1));
    final liste = await aufnahmenDesTages(db, rekord.tag);
    expect([for (final a in liste) a.id], ['scan', 'd', 'e', 'f']);
    expect(liste.length, rekord.fotos + rekord.videos);
  });

  test(
    'Collagen der App zählen nicht und werden kein Monatsbestes (#693)',
    () async {
      final vorher = await jahresinhalt(db, 2026);
      final karteVorher = (await jahreskarte(db, 2026))!;
      Future<void> collage(String id, DateTime zeit) => db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: id,
              originalFileName: collageDateiname(zeit),
              relativePath: '$id.jpg',
              checksum: id,
              type: 'IMAGE',
              fileCreatedAt: zeit,
              importedAt: zeit,
              isFavorite: const Value(true),
            ),
          );
      // Die Jahrescollage am 31.12. – ein Favorit ohne andere Dezemberfotos,
      // sonst Dezember-Bestes – und eine gewöhnliche am stärksten Tag, beide
      // mit Person Q darauf.
      await collage('jahrescollage', jahrescollageZeit(2026));
      await collage('collage', DateTime(2026, 5, 2, 13));
      await gesicht('f9', 'jahrescollage', 'q');
      await gesicht('f10', 'collage', 'q');

      final i = await jahresinhalt(db, 2026);
      expect(i.zahlen.fotos, vorher.zahlen.fotos);
      expect(i.zahlen.tage, vorher.zahlen.tage);
      expect(i.zahlen.jeMonat, vorher.zahlen.jeMonat);
      expect(i.hoehepunkte.staerksterTag, vorher.hoehepunkte.staerksterTag);
      expect(
        [for (final b in i.monatsbeste) b.foto.id],
        [for (final b in vorher.monatsbeste) b.foto.id],
      );
      expect(
        [for (final k in i.film) k.monat],
        [for (final k in vorher.film) k.monat],
      );
      expect(
        [for (final a in i.auswahl) a.id],
        [for (final a in vorher.auswahl) a.id],
      );
      expect(
        {for (final p in i.personen) p.person.id: p.anzahl},
        {for (final p in vorher.personen) p.person.id: p.anzahl},
      );
      final karte = (await jahreskarte(db, 2026))!;
      expect(karte.zahlen.fotos, karteVorher.zahlen.fotos);
      expect(
        [for (final a in karte.vorschau) a.id],
        [for (final a in karteVorher.vorschau) a.id],
      );

      // Ein Foto, das nur so ähnlich heisst, ist keine Collage der App.
      await aufnahme('Collage vom Urlaub', DateTime(2026, 8, 8, 12));
      expect(
        (await jahresinhalt(db, 2026)).zahlen.fotos,
        vorher.zahlen.fotos + 1,
      );
    },
  );

  test('die Karte zum Jahresende: Zahlen wie die Seite, Vorschau', () async {
    final seite = await jahresinhalt(db, 2026);
    final karte = (await jahreskarte(db, 2026))!;
    expect(karte.jahr, 2026);
    expect(karte.zahlen.fotos, seite.zahlen.fotos);
    expect(karte.zahlen.videos, seite.zahlen.videos);
    expect(karte.zahlen.tage, seite.zahlen.tage);
    expect(karte.zahlen.laender, seite.zahlen.laender);
    expect([for (final a in karte.vorschau) a.id], ['a', 'd', 'c', 'b']);
    expect(await jahreskarte(db, 2020), isNull, reason: 'leeres Jahr');

    expect(
      (await jahresendkarte(db, heute: DateTime(2026, 12, 22)))?.jahr,
      2026,
    );
    expect(
      (await jahresendkarte(db, heute: DateTime(2027, 1, 31)))?.jahr,
      2026,
    );
    expect(await jahresendkarte(db, heute: DateTime(2026, 12, 19)), isNull);
    expect(await jahresendkarte(db, heute: DateTime(2027, 2, 1)), isNull);
    expect(
      await jahresendkarte(
        db,
        heute: DateTime(2026, 12, 22),
        weggeklickt: {2026},
      ),
      isNull,
    );
  });
}
