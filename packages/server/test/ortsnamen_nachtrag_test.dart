import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:kern/db/database.dart';
import 'package:kern/services/reverse_geocoder.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/abgleich_api.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Fehlende Ortsnamen trägt der Server nach (#629).
///
/// Bis 3.87.1 löste er Namen nur beim Import auf. Kam eine Koordinate
/// später und ohne Namen – von einem Gerät ohne Ortsverzeichnis, von einem
/// älteren Rechner, aus der Fotokammer –, blieb die Aufnahme für immer
/// ohne: Eine verbundene Kopie darf sie nicht selbst schreiben, und das
/// Werkzeug am Rechner wies verbunden mit „läuft am Server“ ab.
void main() {
  late Directory ordner;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_ortsnamen_');
  });

  tearDown(() => ordner.delete(recursive: true));

  const goslar = (51.90425, 10.42766);
  const hannover = (52.37052, 9.73322);

  Future<ReverseGeocoder> verzeichnis() async {
    final staedte = File('${ordner.path}/cities1000.txt')
      ..writeAsStringSync(
        '2910831\tHannover\tHannover\t\t52.37052\t9.73322\tP\tPPLA\tDE\t\t06\t\t\t\t515140\t\t55\tEurope/Berlin\t2024-01-01\n'
        '2918632\tGoslar\tGoslar\t\t51.90425\t10.42766\tP\tPPLA3\tDE\t\t06\t\t\t\t50782\t\t255\tEurope/Berlin\t2024-01-01\n',
      );
    final regionen = File('${ordner.path}/admin1CodesASCII.txt')
      ..writeAsStringSync('DE.06\tLower Saxony\tLower Saxony\t2862926\n');
    final laender = File('${ordner.path}/countryInfo.txt')
      ..writeAsStringSync(
        '# Kopf\n'
        'DE\tDEU\t276\tDE\tGermany\tBerlin\t357021\t82927922\tEU\t.de\tEUR\tEuro\t49\t\t\tde-DE\t2921044\tCH,DK\t\n',
      );
    return ReverseGeocoder.loadFromFiles(
      citiesFile: staedte,
      admin1File: regionen,
      countryFile: laender,
    );
  }

  Future<void> foto(
    AppDatabase db,
    String id, {
    (double, double)? ort,
    String? land,
    bool papierkorb = false,
  }) => db
      .into(db.assets)
      .insert(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'p-$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2026, 6, 1),
          importedAt: DateTime(2026, 6, 1),
          latitude: Value(ort?.$1),
          longitude: Value(ort?.$2),
          locationCountry: Value(land),
          isTrashed: Value(papierkorb),
        ),
      );

  group('der Auswertungslauf', () {
    test('trägt fehlende Namen nach und meldet sie den Geräten', () async {
      final b = await Bibliothek.oeffne(
        Directory('${ordner.path}/bib'),
        ortsverzeichnis: await verzeichnis(),
      );
      final db = b.db;
      await foto(db, 'goslar', ort: goslar);
      await foto(db, 'benannt', ort: goslar, land: 'Von Hand');
      await foto(db, 'weg', ort: hannover, papierkorb: true);
      await foto(db, 'ohneOrt');
      final vorher = await b.protokoll.stand();

      final dienst = Auswertungsdienst(b);
      await dienst.jetzt();
      await dienst.beende();

      final g = (await db.assetById('goslar'))!;
      expect(g.locationCity, 'Goslar');
      expect(g.locationState, 'Lower Saxony');
      expect(g.locationCountry, 'Germany');
      expect(
        (await db.assetById('benannt'))!.locationCountry,
        'Von Hand',
        reason: 'ein vorhandener Name bleibt',
      );
      expect((await db.assetById('weg'))!.locationCountry, isNull);
      expect((await db.assetById('ohneOrt'))!.locationCountry, isNull);
      expect(
        await b.protokoll.stand(),
        greaterThan(vorher),
        reason: 'sonst erführen die verbundenen Geräte nichts davon',
      );
      await b.schliesse();
    });

    test('ohne Ortsverzeichnis bleibt alles, wie es ist', () async {
      final b = await Bibliothek.oeffne(Directory('${ordner.path}/bib'));
      await foto(b.db, 'goslar', ort: goslar);
      final dienst = Auswertungsdienst(b);
      await dienst.jetzt();
      await dienst.beende();
      expect((await b.db.assetById('goslar'))!.locationCountry, isNull);
      await b.schliesse();
    });
  });

  group('ein Befehl stösst den Lauf an', () {
    test('nur ein Ort ohne Namen und die Übersetzung', () {
      bool b(Befehl<Object?> befehl) => Abgleichsapi.brauchtAuswertung(befehl);
      expect(b(const OrtSetzen(['a'], 51.9, 10.4)), isTrue);
      expect(
        b(
          const OrtSetzen(
            ['a'],
            51.9,
            10.4,
            land: 'Germany',
            region: 'Lower Saxony',
            stadt: 'Goslar',
          ),
        ),
        isFalse,
      );
      expect(
        b(const OrtSetzen(['a'], null, null)),
        isFalse,
        reason: 'ein entfernter Ort braucht keinen Namen',
      );
      expect(b(const OrtsvorschlagUebernehmen(['a'], 51.9, 10.4)), isTrue);
      expect(
        b(
          const OrtsvorschlagUebernehmen(
            ['a'],
            51.9,
            10.4,
            land: 'Germany',
            region: 'Lower Saxony',
            stadt: 'Goslar',
          ),
        ),
        isFalse,
      );
      expect(
        b(
          const OrteAusSpurSetzen([
            (
              assetId: 'a',
              breite: 51.9,
              laenge: 10.4,
              land: 'Germany',
              region: 'Lower Saxony',
              ort: 'Goslar',
            ),
            (
              assetId: 'b',
              breite: 51.9,
              laenge: 10.4,
              land: null,
              region: null,
              ort: null,
            ),
          ]),
        ),
        isTrue,
      );
      expect(b(const BeschreibungenUebersetzenSetzen(true)), isTrue);
      expect(b(const BeschreibungenUebersetzenSetzen(false)), isFalse);
      expect(b(const BewertungSetzen(['a'], 3)), isFalse);
    });

    test('über die Schnittstelle, einzeln und im Stapel', () async {
      final sdb = Serverdatenbank.imSpeicher();
      final konten = Kontodienst(
        sdb,
        Tresorschluessel(List.filled(32, 9)),
        passwort: const Passwort(speicher: 64, durchgaenge: 1),
        totpPflicht: false,
      );
      final bibliotheken = Bibliotheken(
        wurzel: Directory('${ordner.path}/bibliotheken'),
        eingang: Directory('${ordner.path}/eingang'),
        ruhe: const Duration(milliseconds: 50),
        ortsverzeichnis: await verzeichnis(),
      );
      addTearDown(() async {
        await bibliotheken.schliesseAlle();
        sdb.schliesse();
      });
      final erika = await konten.legeAn('erika', 'ein langes passwort');
      final bereich = await bibliotheken.fuer(erika.id);
      final db = bereich.bibliothek.db;
      await foto(db, 'einzeln');
      await foto(db, 'gestapelt');
      // Der Lauf, den das Öffnen anstösst, ist vorbei: Was danach Namen
      // bekommt, verdankt sie dem Befehl.
      await bereich.auswertung.jetzt();

      final api = baueApi(konten: konten, bibliotheken: bibliotheken);
      final token = konten.meldeAn(erika.id, 'Handy', 'x').token;
      Future<void> schicke(Object inhalt) async {
        final r = await api(
          Request(
            'POST',
            Uri.parse('http://server/api/v1/befehle'),
            headers: {
              'authorization': 'Bearer $token',
              'content-type': 'application/json',
            },
            body: jsonEncode(inhalt),
          ),
        );
        expect(r.statusCode, 200, reason: await r.readAsString());
      }

      await schicke(OrtSetzen(['einzeln'], goslar.$1, goslar.$2).alsJson());
      await schicke({
        'befehle': [
          {
            'kennung': 'k1',
            ...OrtsvorschlagUebernehmen(
              ['gestapelt'],
              hannover.$1,
              hannover.$2,
            ).alsJson(),
          },
        ],
      });

      Future<String?> stadt(String id) async =>
          (await db.assetById(id))!.locationCity;
      final ende = DateTime.now().add(const Duration(seconds: 10));
      while ((await stadt('einzeln') == null ||
              await stadt('gestapelt') == null) &&
          DateTime.now().isBefore(ende)) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(await stadt('einzeln'), 'Goslar');
      expect(await stadt('gestapelt'), 'Hannover');
    });
  });
}
