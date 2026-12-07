import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/abgleich/protokoll.dart';
import 'package:kern/auswertung/auswertungen.dart';
import 'package:kern/auswertung/modelle.dart';
import 'package:kern/befehle/befehl.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/aufnahmeangaben.dart';
import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/clip_service.dart';
import 'package:kern/services/embedding_codec.dart';
import 'package:kern/services/face_postprocess.dart' show Letterbox;
import 'package:kern/services/import_service.dart';
import 'package:kern/services/modell_halter.dart';
import 'package:kern/services/papierkorb_leeren.dart';
import 'package:kern/services/search_filters.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/tierausschnitte.dart';
import 'package:kern/services/tiererkennung.dart';
import 'package:kern/services/tiervorschlag.dart';
import 'package:path/path.dart' as p;

/// Tiere wiedererkennen (#542): die Rechnungen ohne Modell, der Lauf mit
/// ersetzten Modellen, Benennen, Vorschläge, Suche und was beim Löschen
/// und Sperren mit den Funden geschieht.
void main() {
  group('YOLOX auslesen', () {
    /// Eine Rohausgabe, in der nur die angegebenen Zeilen etwas sagen.
    Float32List roh(
      List<
        ({
          int stufe,
          int gx,
          int gy,
          double dx,
          double dy,
          double w,
          double h,
          double objekt,
          int klasse,
          double wert,
        })
      >
      zeilen,
    ) {
      final r = Float32List(yoloxZeilen * yoloxSpalten);
      const stufen = [(8, 80, 0), (16, 40, 6400), (32, 20, 8000)];
      for (final z in zeilen) {
        final (schritt, gitter, start) = stufen[z.stufe];
        final o = (start + z.gy * gitter + z.gx) * yoloxSpalten;
        r[o] = z.dx;
        r[o + 1] = z.dy;
        // Die Grösse kommt logarithmisch, in Schritten der Stufe.
        r[o + 2] = math.log(z.w / schritt);
        r[o + 3] = math.log(z.h / schritt);
        r[o + 4] = z.objekt;
        r[o + 5 + z.klasse] = z.wert;
      }
      return r;
    }

    test('ein Hund wird ein Kasten relativ zum Bild, oben links im Rand', () {
      // 1280 × 640: in der Eingabe 640 × 320, darunter Rand.
      final rahmen = Letterbox.fuer(1280, 640, seite: yoloxSeite);
      expect((rahmen.breite, rahmen.hoehe), (640, 320));
      final boxen = yoloxAuswerten(
        roh([
          // Mitte (16·(10+0,5), 16·(10+0,5)) = (168, 168), 160 × 120.
          (
            stufe: 1,
            gx: 10,
            gy: 10,
            dx: 0.5,
            dy: 0.5,
            w: 160,
            h: 120,
            objekt: 0.9,
            klasse: Tierart.hund.cocoKlasse,
            wert: 0.8,
          ),
        ]),
        rahmen,
      );
      expect(boxen, hasLength(1));
      final b = boxen.single;
      expect(b.art, Tierart.hund);
      expect(b.sicherheit, closeTo(0.72, 1e-6));
      expect(b.x, closeTo(88 / 640, 1e-6));
      expect(b.y, closeTo(108 / 320, 1e-6));
      expect(b.w, closeTo(160 / 640, 1e-6));
      expect(b.h, closeTo(120 / 320, 1e-6));
    });

    test('Personen zählen nicht, zu kleine und zu unsichere Kästen auch '
        'nicht, und doppelte fallen weg – auch über die Arten', () {
      final rahmen = Letterbox.fuer(640, 640, seite: yoloxSeite);
      final boxen = yoloxAuswerten(
        roh([
          // Eine Person (Klasse 0), sehr sicher.
          (
            stufe: 2,
            gx: 5,
            gy: 5,
            dx: 0.5,
            dy: 0.5,
            w: 200,
            h: 300,
            objekt: 0.99,
            klasse: 0,
            wert: 0.99,
          ),
          // Eine Katze, sicher …
          (
            stufe: 1,
            gx: 20,
            gy: 20,
            dx: 0,
            dy: 0,
            w: 200,
            h: 200,
            objekt: 0.9,
            klasse: Tierart.katze.cocoKlasse,
            wert: 0.9,
          ),
          // … und fast derselbe Kasten als Hund, weniger sicher.
          (
            stufe: 1,
            gx: 20,
            gy: 20,
            dx: 0.3,
            dy: 0.2,
            w: 190,
            h: 210,
            objekt: 0.9,
            klasse: Tierart.hund.cocoKlasse,
            wert: 0.6,
          ),
          // Ein winziger Hund (10 Punkte, unter 4 % von 640).
          (
            stufe: 0,
            gx: 2,
            gy: 2,
            dx: 0,
            dy: 0,
            w: 10,
            h: 10,
            objekt: 0.95,
            klasse: Tierart.hund.cocoKlasse,
            wert: 0.95,
          ),
          // Ein unsicheres Pferd (0,5 · 0,5 = 0,25).
          (
            stufe: 2,
            gx: 15,
            gy: 2,
            dx: 0,
            dy: 0,
            w: 100,
            h: 100,
            objekt: 0.5,
            klasse: Tierart.pferd.cocoKlasse,
            wert: 0.5,
          ),
        ]),
        rahmen,
      );
      expect(boxen, hasLength(1));
      expect(boxen.single.art, Tierart.katze);
    });

    test('Eingabe: BGR, Rand 114, Bild oben links', () {
      final bild = img.Image(width: 20, height: 10);
      img.fill(bild, color: img.ColorRgb8(10, 20, 30));
      final e = yoloxEingabe(bild);
      expect((e.rahmen.breite, e.rahmen.hoehe), (640, 320));
      const flaeche = yoloxSeite * yoloxSeite;
      expect(e.daten[0], 30, reason: 'Blau zuerst');
      expect(e.daten[flaeche], 20);
      expect(e.daten[2 * flaeche], 10);
      expect(e.daten[400 * yoloxSeite + 5], 114, reason: 'Rand unten');
    });
  });

  group('Ausschnitt und Einbettung', () {
    test('quadratisch um die Mitte, am Rand abgeschnitten', () {
      final bild = img.Image(width: 400, height: 200);
      final mitte = tierAusschnitt(
        bild,
        const Tierbox(Tierart.hund, 1, 0.25, 0.25, 0.25, 0.5),
      );
      // Kasten 100 × 100 → Seite 110.
      expect((mitte.width, mitte.height), (110, 110));
      final rand = tierAusschnitt(
        bild,
        const Tierbox(Tierart.katze, 1, 0, 0, 0.1, 0.5),
      );
      expect(rand.width, lessThan(rand.height + 1));
      expect(rand.height, lessThanOrEqualTo(200));
    });

    test('DINOv2-Eingabe: RGB, normiert wie ImageNet', () {
      final weiss = img.Image(width: 30, height: 30);
      img.fill(weiss, color: img.ColorRgb8(255, 255, 255));
      final e = dinoEingabe(weiss);
      expect(e.length, 3 * dinoSeite * dinoSeite);
      expect(e[0], closeTo((1 - 0.485) / 0.229, 1e-4));
      expect(e[dinoSeite * dinoSeite], closeTo((1 - 0.456) / 0.224, 1e-4));
      expect(e[2 * dinoSeite * dinoSeite], closeTo((1 - 0.406) / 0.225, 1e-4));
    });
  });

  group('Vorauswahl über CLIP', () {
    test('ein Hundebild kommt durch, ein Personenbild nicht', () async {
      final schranke = await Tierschranke.aus(
        (satz) async => _einheit(_saetze.indexOf(satz)),
      );
      expect(schranke.laesstDurch(_einheit(0)), isTrue);
      expect(schranke.wahrscheinlichkeit(_einheit(0)), greaterThan(0.99));
      expect(schranke.laesstDurch(_einheit(4)), isFalse);
      expect(schranke.wahrscheinlichkeit(_einheit(4)), lessThan(0.01));
    });
  });

  group('Vorschläge und Gruppen', () {
    test('ein unbenannter Fund nahe einem Tier bekommt es vorgeschlagen; '
        'ähnliche ohne Vorschlag bilden eine Gruppe', () {
      final ergebnis = tiervorschlaege([
        (id: 'b1', tierId: 'bello', vektor: _richtung(0, 0)),
        (id: 'b2', tierId: 'bello', vektor: _richtung(0, 0.1)),
        (id: 'neu1', tierId: null, vektor: _richtung(0, 0.2)),
        (id: 'm1', tierId: null, vektor: _richtung(10, 0)),
        (id: 'm2', tierId: null, vektor: _richtung(10, 0.15)),
        (id: 'fremd', tierId: null, vektor: _richtung(20, 0)),
      ]);
      expect(ergebnis.vorschlaege.keys, ['neu1']);
      expect(ergebnis.vorschlaege['neu1']!.tierId, 'bello');
      expect(ergebnis.gruppen, [
        ['m1', 'm2'],
      ]);
    });

    test('ohne benanntes Tier gibt es nur Gruppen', () {
      final ergebnis = tiervorschlaege([
        (id: 'a', tierId: null, vektor: _richtung(0, 0)),
        (id: 'b', tierId: null, vektor: _richtung(0, 0.1)),
      ]);
      expect(ergebnis.vorschlaege, isEmpty);
      expect(ergebnis.gruppen.single, unorderedEquals(['a', 'b']));
    });
  });

  group('Lauf, Benennen und Lebenslauf eines Fundes', () {
    late Directory temp;
    late AppDatabase db;
    late StoragePaths paths;
    late _Tiere tiere;
    late Auswertungen auswertungen;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('pv_tiere_');
      db = AppDatabase(NativeDatabase.memory());
      paths = await StoragePaths.forTesting(
        Directory(p.join(temp.path, 'library')),
      );
      tiere = _Tiere();
      final modelle = Modelle()
        ..tierHalter = ModellHalter<Tiererkennung>(
          name: 'Tiere',
          installiert: true,
          laden: () async => tiere,
          entsorgen: (_) async {},
        )
        ..clipTextHalter = ModellHalter<ClipService>(
          name: 'CLIP-Text',
          installiert: true,
          laden: () async => _ClipText(),
          entsorgen: (_) async {},
        )
        ..clipBildHalter = ModellHalter<ClipService>(
          name: 'CLIP-Bild',
          installiert: true,
          laden: () async => throw StateError('im Test nicht gebraucht'),
          entsorgen: (_) async {},
        );
      auswertungen = Auswertungen(
        db: db,
        paths: paths,
        modelle: modelle,
        bildwerkzeuge: const KeineBildwerkzeuge(),
      );
    });

    tearDown(() async {
      await db.close();
      await temp.delete(recursive: true);
    });

    var fotos = 0;
    Future<AssetData> foto(String name, {int? bildvektor}) async {
      // Jedes Foto anders, sonst wäre das zweite ein Duplikat.
      fotos++;
      final bild = img.Image(width: 120, height: 80);
      img.fill(bild, color: img.ColorRgb8(180, 10 * fotos, 90));
      final f = File(p.join(temp.path, name))
        ..writeAsBytesSync(img.encodeJpg(bild));
      final r = await ImportService(
        db,
        paths,
        bildwerkzeuge: const KeineBildwerkzeuge(),
      ).importFile(f.path);
      final id = r.assetId!;
      if (bildvektor != null) {
        await db.saveEmbedding(id, _einheit(bildvektor));
      }
      return (await db.assetById(id))!;
    }

    Future<Set<String>> durchsucht() async => {
      for (final z
          in await db
              .customSelect(
                "SELECT asset_id FROM ergebnisherkunft WHERE art = 'tiere'",
              )
              .get())
        z.read<String>('asset_id'),
    };

    test('die Vorauswahl lässt nur das Tierfoto zum Erkenner; ohne '
        'Bildeinbettung wartet ein Foto auf den nächsten Lauf', () async {
      final hund = await foto('hund.jpg', bildvektor: 0);
      final leute = await foto('leute.jpg', bildvektor: 4);
      final offen = await foto('offen.jpg');

      final lauf = await auswertungen.stufe(Analysestufe.tiere).toList();
      expect(lauf.last.total, 3);
      expect(tiere.erkannt, 1, reason: 'nur das Hundefoto');
      expect(await durchsucht(), {hund.id, leute.id});
      expect(await durchsucht(), isNot(contains(offen.id)));

      final funde = await db.tierfundeAufAufnahme(hund.id);
      expect(funde, hasLength(1));
      final f = funde.single;
      expect(f.art, 'hund');
      expect(f.tierId, isNull);
      expect(f.ausschnitt, 'tiere/${f.id}.jpg');
      expect(paths.absolute(f.ausschnitt!).existsSync(), isTrue);
      expect(floatsFromEmbeddingBlob(f.einbettung!), hasLength(384));

      // Ein zweiter Lauf hat nichts mehr zu tun – ausser dem Foto ohne
      // Einbettung.
      await auswertungen.stufe(Analysestufe.tiere).toList();
      expect(tiere.erkannt, 1);
    });

    test('benennen, umbenennen, zusammenführen, beiseitelegen – und '
        'die Suche findet den Namen', () async {
      final a = await foto('a.jpg', bildvektor: 0);
      final b = await foto('b.jpg', bildvektor: 1);
      await auswertungen.backfillTiere().toList();
      final fa = (await db.tierfundeAufAufnahme(a.id)).single;
      final fb = (await db.tierfundeAufAufnahme(b.id)).single;

      await db.fuehreAus(const TierAnlegen('t1', 'Bello', tierart: 'hund'));
      await db.fuehreAus(TierfundeZuordnen([fa.id], 't1'));
      expect((await db.tierMitKennung('t1'))!.titelbild, fa.ausschnitt);
      expect(
        [for (final t in await db.tiereAufAufnahme(a.id)) t.name],
        ['Bello'],
      );

      await db.fuehreAus(const TierAnlegen('t2', 'Belo'));
      await db.fuehreAus(TierfundeZuordnen([fb.id], 't2'));
      await db.fuehreAus(
        const TiereZusammenfuehren(behalten: 't1', entfernen: 't2'),
      );
      expect(await db.tierAnzahlen(), {'t1': 2});
      expect(await db.tierMitKennung('t2'), isNull);

      await db.fuehreAus(const TierUmbenennen('t1', 'Bello der Grosse'));
      expect(await db.textfundstellen('bello'), unorderedEquals([a.id, b.id]));
      expect(await db.textfundstellen('grosse'), hasLength(2));

      final mitFilter = await db.searchAssets(
        const SearchFilters(tierIds: ['t1']),
      );
      expect([for (final x in mitFilter) x.id], unorderedEquals([a.id, b.id]));

      await db.fuehreAus(TierfundeBeiseitelegen([fb.id], true));
      final weg = (await db.tierfundeAufAufnahme(b.id)).single;
      expect(weg.beiseite, isTrue);
      expect(weg.tierId, isNull, reason: 'beiseite heisst ohne Namen');
      expect(await db.textfundstellen('bello'), [a.id]);

      final angaben = (await aufnahmeangaben(db, a.id))!;
      expect([for (final t in angaben.tiere) t.name], ['Bello der Grosse']);

      await db.fuehreAus(const TierLoeschen('t1'));
      expect(await db.alleTiere(), isEmpty);
      expect((await db.tierfundeAufAufnahme(a.id)).single.tierId, isNull);
    });

    test('ein erneuter Lauf lässt benannte Funde stehen und legt keinen '
        'zweiten an derselben Stelle an', () async {
      final a = await foto('a.jpg', bildvektor: 0);
      await auswertungen.backfillTiere().toList();
      final erster = (await db.tierfundeAufAufnahme(a.id)).single;
      await db.fuehreAus(const TierAnlegen('t1', 'Minka'));
      await db.fuehreAus(TierfundeZuordnen([erster.id], 't1'));

      // Als wäre ein neues Modell gekommen: Die Aufnahme gilt als offen.
      await db.customStatement(
        "DELETE FROM ergebnisherkunft WHERE art = 'tiere'",
      );
      tiere.boxen = const [
        Tierbox(Tierart.hund, 0.8, 0.21, 0.2, 0.5, 0.5), // dieselbe Stelle
        Tierbox(Tierart.katze, 0.7, 0.75, 0.1, 0.2, 0.3), // eine neue
      ];
      await auswertungen.backfillTiere().toList();
      final funde = await db.tierfundeAufAufnahme(a.id);
      expect(funde, hasLength(2));
      expect(funde.where((f) => f.tierId == 't1').single.id, erster.id);
      expect(funde.where((f) => f.tierId == null).single.art, 'katze');
    });

    test('fehlt ein Ausschnitt (zurückgeholte Sicherung), wird er aus Kasten '
        'und Bild nachgezeichnet', () async {
      final a = await foto('a.jpg', bildvektor: 0);
      await auswertungen.backfillTiere().toList();
      final f = (await db.tierfundeAufAufnahme(a.id)).single;
      final datei = paths.absolute(f.ausschnitt!);
      await datei.delete();
      expect(await zeichneTierausschnitteNach(db, paths), 1);
      expect(datei.existsSync(), isTrue);
      expect(img.decodeJpg(datei.readAsBytesSync())!.width, greaterThan(10));
      expect(await zeichneTierausschnitteNach(db, paths), 0);
    });

    test('Löschen nimmt Funde und Ausschnitte mit, Sperren hängt das '
        'Profilbild um', () async {
      final a = await foto('a.jpg', bildvektor: 0);
      final b = await foto('b.jpg', bildvektor: 0);
      await auswertungen.backfillTiere().toList();
      final fa = (await db.tierfundeAufAufnahme(a.id)).single;
      final fb = (await db.tierfundeAufAufnahme(b.id)).single;
      await db.fuehreAus(const TierAnlegen('t1', 'Bello'));
      await db.fuehreAus(TierfundeZuordnen([fa.id, fb.id], 't1'));
      await db.fuehreAus(TierTitelbildSetzen('t1', fa.ausschnitt!));

      // Der Ausschnitt geht mit der Aufnahme in den Tresor und aus ihm.
      expect(await dateienDerAufnahme(db, paths, a), contains(fa.ausschnitt));

      await db.setAssetsLocked([a.id], true);
      await db.verlegeProfilbilderVon([a.id]);
      expect((await db.tierMitKennung('t1'))!.titelbild, fb.ausschnitt);
      expect(await db.tiereAufAufnahme(b.id), hasLength(1));
      expect(await db.tierAnzahlen(), {
        't1': 1,
      }, reason: 'gesperrt zählt nicht');

      await db.deleteAssetRows([b.id]);
      expect(await db.tierfundeAufAufnahme(b.id), isEmpty);
      expect(
        (await db.tierMitKennung('t1'))!.titelbild,
        isNull,
        reason: 'der einzige übrige Fund ist gesperrt',
      );
    });
  });

  group('Abgleich', () {
    // Zwei Datenbanken je Prüfung sind hier die Absicht.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    late AppDatabase server, geraet;
    late Protokoll ps, pg;

    setUp(() async {
      server = AppDatabase(NativeDatabase.memory());
      geraet = AppDatabase(NativeDatabase.memory());
      ps = Protokoll(server);
      pg = Protokoll(geraet);
      await ps.richteEin(mitschreiben: -1);
      await pg.richteEin(mitschreiben: 0);
    });
    tearDown(() async {
      await server.close();
      await geraet.close();
    });

    /// Holt alles seit [nach] über JSON und wendet es auf dem Gerät an.
    Future<int> gleicheAb(int nach) async {
      var stand = nach;
      while (true) {
        final s = await ps.seit(stand, anzahl: 50);
        final ueberDasNetz = [
          for (final z in s.zeilen)
            Zeilenstand.ausJson(
              (jsonDecode(jsonEncode(z.alsJson())) as Map)
                  .cast<String, Object?>(),
            ),
        ];
        await geraet.transaction(() => pg.wendeAn(ueberDasNetz));
        stand = s.bis;
        if (!s.mehr) return stand;
      }
    }

    test('Tiere, Funde samt Einbettung und Namen kommen auf dem Gerät an; '
        'gelöscht wird mit', () async {
      for (final db in [server, geraet]) {
        await db
            .into(db.assets)
            .insert(
              AssetsCompanion.insert(
                id: 'a1',
                originalFileName: 'a1.jpg',
                relativePath: 'originals/a1.jpg',
                checksum: 'a1',
                type: 'IMAGE',
                fileCreatedAt: DateTime(2026),
                importedAt: DateTime(2026),
              ),
            );
      }
      final stand0 = await ps.stand();
      await server.legeTierfundeAn([
        TierfundeCompanion.insert(
          id: 'f1',
          assetId: 'a1',
          art: 'katze',
          sicherheit: 0.8,
          boxX: 0.1,
          boxY: 0.2,
          boxW: 0.3,
          boxH: 0.4,
          ausschnitt: const Value('tiere/f1.jpg'),
          einbettung: Value(blobFromEmbeddingFloats(_richtung(3, 0.5))),
        ),
      ]);
      await server.fuehreAus(
        const TierAnlegen('t1', 'Minka', tierart: 'katze'),
      );
      await server.fuehreAus(const TierfundeZuordnen(['f1'], 't1'));
      final stand = await gleicheAb(stand0);

      final tier = (await geraet.alleTiere()).single;
      expect(
        (tier.id, tier.name, tier.art, tier.titelbild),
        ('t1', 'Minka', 'katze', 'tiere/f1.jpg'),
      );
      final fund = (await geraet.tierfundeAufAufnahme('a1')).single;
      expect((fund.tierId, fund.art, fund.boxW), ('t1', 'katze', 0.3));
      expect(
        floatsFromEmbeddingBlob(fund.einbettung!)[3],
        closeTo(math.cos(0.5), 1e-6),
      );
      expect(await geraet.textfundstellen('minka'), ['a1']);

      await server.fuehreAus(const TierLoeschen('t1'));
      await server.deleteAssetRows(['a1']);
      await gleicheAb(stand);
      expect(await geraet.alleTiere(), isEmpty);
      expect(await geraet.tierfundeAufAufnahme('a1'), isEmpty);
    });
  });
}

/// Die Sätze der Vorauswahl in der Reihenfolge, in der [_ClipText] ihnen
/// eine Richtung gibt: 0–2 Tiere, ab 3 das Übrige.
const _saetze = [...Tierschranke.tierSaetze, ...Tierschranke.andereSaetze];

/// Ein Einheitsvektor in Richtung [i] (von 16).
Float32List _einheit(int i) => Float32List(16)..[i] = 1;

/// Ein Einheitsvektor der Länge 384, um [winkel] aus der Achse [achse]
/// zur nächsten gedreht.
Float32List _richtung(int achse, double winkel) {
  final v = Float32List(384);
  v[achse] = math.cos(winkel);
  v[achse + 1] = math.sin(winkel);
  return v;
}

class _ClipText implements ClipService {
  @override
  Future<Float32List> embedText(String text) async =>
      _einheit(_saetze.indexOf(text));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Findet auf jedem Bild dieselben Tiere und bettet jedes gleich ein.
class _Tiere implements Tiererkennung {
  var erkannt = 0;
  List<Tierbox> boxen = const [Tierbox(Tierart.hund, 0.9, 0.2, 0.2, 0.5, 0.5)];

  @override
  Future<List<Tierbox>> erkenne(img.Image bild) async {
    erkannt++;
    return boxen;
  }

  @override
  Future<Float32List> einbetten(img.Image ausschnitt) async =>
      normiert(List.filled(Tiererkennung.einbettungsLaenge, 1.0));

  @override
  Future<void> dispose() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
