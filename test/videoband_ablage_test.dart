import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/dv_band.dart';
import 'package:photo_vault/services/videoband.dart';
import 'package:photo_vault/services/videoband_ablage.dart';
import 'package:photo_vault/state/library_state.dart';

import 'hilfen/dv_bilder.dart';

/// Ein zerlegtes Band in der Bibliothek (#762): Der Szenenplan teilt und
/// legt zusammen; beim Ablegen wird jede Szene eine eigene Aufnahme mit
/// ihrem Datum, das Band bleibt bitgleich und hängt im Archiv mit einem
/// Album oder als Stapel an seinen Szenen.
/// Vergleichbar: [AufnahmeDatierung] kennt kein `==`.
(DateTime, DateTime, Datierungsgenauigkeit)? bereich(AufnahmeDatierung? d) =>
    d == null ? null : (d.von, d.bis, d.genauigkeit);

void main() {
  final t1 = DateTime(1994, 7, 15, 14, 30);
  final t2 = DateTime(1994, 7, 15, 16, 5, 10);
  final t3 = DateTime(1994, 7, 16, 10);

  group('Szenenplan', () {
    Bandanalyse analyse(List<double> grenzen, {double dauer = 20}) =>
        Bandanalyse(
          pfad: '/band.mp4',
          dauer: dauer,
          grenzen: grenzen,
          quelle: Szenenquelle.bildinhalt,
          bildrate: 25,
        );

    test('aus den Grenzen der Analyse', () {
      final plan = Szenenplan(analyse([5, 12]));
      expect(
        [for (final s in plan.szenen) (s.start, s.ende)],
        [(0.0, 5.0), (5.0, 12.0), (12.0, 20.0)],
      );
      expect(plan.szenen.every((s) => s.uebernehmen && !s.hatDatum), isTrue);
    });

    test('teilen auf ein Bild genau, nicht zu knapp', () {
      final plan = Szenenplan(analyse([5]));
      plan.szenen[1].uebernehmen = false;
      plan.szenen[1].datierung = AufnahmeDatierung.jahr(1994);
      expect(plan.kannTeilen(1, 5.2), isFalse, reason: 'unter 0,5 s');
      expect(plan.kannTeilen(1, 19.8), isFalse);
      plan.teile(1, 9.013);
      expect(
        [for (final s in plan.szenen) (s.start, s.ende)],
        [(0.0, 5.0), (5.0, 9.0), (9.0, 20.0)],
      );
      // Die neue Hälfte erbt Auswahl und die Datierung von Hand.
      expect(plan.szenen[2].uebernehmen, isFalse);
      expect(
        bereich(plan.szenen[2].datierung),
        bereich(AufnahmeDatierung.jahr(1994)),
      );
    });

    test('eine gelesene Einblendung gilt nur für den Anfang', () {
      final plan = Szenenplan(analyse([]));
      plan.szenen[0]
        ..datierung = AufnahmeDatierung.tag(DateTime(1994, 7, 15))
        ..ausEinblendung = true;
      plan.teile(0, 10);
      expect(plan.szenen[1].datierung, isNull);
    });

    test('zusammenlegen', () {
      final plan = Szenenplan(analyse([5, 12]));
      plan.szenen[1].datierung = AufnahmeDatierung.jahr(1995);
      plan.legeZusammen(0);
      expect(
        [for (final s in plan.szenen) (s.start, s.ende)],
        [(0.0, 12.0), (12.0, 20.0)],
      );
      // Ohne eigenes Datum übernimmt die erste das der zweiten.
      expect(
        bereich(plan.szenen[0].datierung),
        bereich(AufnahmeDatierung.jahr(1995)),
      );
      plan.legeZusammen(1); // die letzte: nichts
      expect(plan.szenen, hasLength(2));
    });

    test('beim DV-Band kommt die Zeit jeder neuen Szene aus dem Band', () {
      final zeiten = Int64List(250);
      for (var i = 0; i < 250; i++) {
        zeiten[i] = dvSekunden(t1) + i ~/ 25;
      }
      final band = DvBand(
        pal: true,
        versaetze: Int64List.fromList([for (var i = 0; i < 250; i++) i]),
        zeiten: zeiten,
      );
      final plan = Szenenplan(
        Bandanalyse(
          pfad: '/band.dv',
          dauer: band.dauer,
          grenzen: const [],
          quelle: Szenenquelle.bildinhalt,
          dv: band,
          bildrate: 25,
        ),
      );
      expect(plan.szenen.single.bandzeit, t1);
      plan.teile(0, 4);
      expect(plan.szenen[1].bandzeit, t1.add(const Duration(seconds: 4)));
    });
  });

  group('ablegen', () {
    late Directory wurzel;
    late AppDatabase db;
    late StoragePaths pfade;
    late LibraryState library;
    late String bandPfad;
    late Uint8List bandBytes;

    setUp(() async {
      wurzel = Directory.systemTemp.createTempSync('pv_videoband_');
      db = AppDatabase(NativeDatabase.memory());
      pfade = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'lib')),
      );
      library = LibraryState()
        ..db = db
        ..paths = pfade
        ..importService = ImportService(db, pfade);
      bandBytes = dvBand([(t1, 40), (t2, 30), (t3, 30)]);
      bandPfad = p.join(wurzel.path, 'Urlaub 1994.dv');
      File(bandPfad).writeAsBytesSync(bandBytes);
    });
    tearDown(() async {
      await db.close();
      wurzel.deleteSync(recursive: true);
    });

    Future<(Bandanalyse, Bandergebnis)> lege({
      Bandablage ablage = Bandablage.archiv,
      AufnahmeDatierung? vorgabe,
      AufnahmeDatierung? dritte,
      String? beschreibung,
    }) async {
      final a = await analysiereBand(bandPfad);
      final plan = Szenenplan(a);
      plan.szenen[2].datierung = dritte;
      final e = await legeBandAb(
        library,
        bandPfad: bandPfad,
        szenen: [
          for (final s in plan.szenen)
            Szenenauftrag(
              start: s.start,
              ende: s.ende,
              zeitpunkt: s.bandzeit,
              datierung: s.datierung,
            ),
        ],
        schneide: (start, ende, ziel) => schneideSzene(a, start, ende, ziel),
        ablage: ablage,
        vorgabe: vorgabe,
        beschreibung: beschreibung,
      );
      return (a, e);
    }

    test('jede Szene eine Aufnahme mit ihrem Datum', () async {
      final (a, e) = await lege(
        dritte: AufnahmeDatierung.monat(1994, 8),
        beschreibung: 'Sommer an der See',
      );
      expect(a.quelle, Szenenquelle.bandzeit);
      expect(a.grenzen, [40 / 25, 70 / 25]);
      expect(e.neu, 3);
      expect(e.duplikate, 0);
      expect(e.fehler, 0);
      expect(e.szenen, hasLength(3));

      final band = (await db.assetById(e.bandId!))!;
      expect(
        await pfade.absolute(band.relativePath).readAsBytes(),
        bandBytes,
        reason: 'das Band bitgleich in der Bibliothek',
      );
      expect(File(bandPfad).readAsBytesSync(), bandBytes);
      // Das Band steht beim Datum seiner ersten Aufnahme.
      expect(band.fileCreatedAt, t1);
      expect(band.datumGeschaetzt, isTrue);

      final erste = (await db.assetById(e.szenen[0]))!;
      final zweite = (await db.assetById(e.szenen[1]))!;
      final dritte = (await db.assetById(e.szenen[2]))!;
      expect(erste.type, 'VIDEO');
      expect(erste.originalFileName, 'Urlaub 1994_Szene_001.dv');
      expect(erste.fileCreatedAt, t1);
      expect(erste.datumGeschaetzt, isFalse);
      expect(
        await pfade.absolute(erste.relativePath).readAsBytes(),
        bandBytes.sublist(0, 40 * 144000),
      );
      expect(zweite.fileCreatedAt, t2);
      expect(
        await pfade.absolute(zweite.relativePath).readAsBytes(),
        bandBytes.sublist(40 * 144000, 70 * 144000),
      );
      // Ein Datum von Hand geht der Zeit im Band vor.
      expect(
        bereich(dritte.kalenderdatierung),
        bereich(AufnahmeDatierung.monat(1994, 8)),
      );
      expect(dritte.fileCreatedAt, DateTime(1994, 8, 16, 12));
      expect(dritte.datumGeschaetzt, isTrue);
      for (final x in [band, erste, zweite, dritte]) {
        expect(x.description, 'Sommer an der See');
      }
    });

    test('Szenen ohne Zeit bekommen die Vorgabe des Bandes', () async {
      // Ohne Zeit im Band: über Standbilder liesse sich unter macOS hier
      // nichts lesen – deshalb das Band mit der Zeit, aber nach dem Bild
      // geplant, und die Szenen ohne Zeit von Hand.
      final a = await analysiereBand(bandPfad);
      final e = await legeBandAb(
        library,
        bandPfad: bandPfad,
        szenen: [
          const Szenenauftrag(start: 0, ende: 1.6),
          Szenenauftrag(
            start: 1.6,
            ende: a.dauer,
            datierung: AufnahmeDatierung.tag(DateTime(1994, 8, 3)),
          ),
        ],
        schneide: (start, ende, ziel) => schneideSzene(a, start, ende, ziel),
        vorgabe: AufnahmeDatierung.jahr(1994),
      );
      final erste = (await db.assetById(e.szenen[0]))!;
      final zweite = (await db.assetById(e.szenen[1]))!;
      expect(
        bereich(erste.kalenderdatierung),
        bereich(AufnahmeDatierung.jahr(1994)),
      );
      expect(erste.fileCreatedAt, DateTime(1994, 7, 2, 12));
      expect(erste.datumGeschaetzt, isTrue);
      expect(
        bereich(zweite.kalenderdatierung),
        bereich(AufnahmeDatierung.tag(DateTime(1994, 8, 3))),
      );
      expect(zweite.fileCreatedAt, DateTime(1994, 8, 3, 12));
      final band = (await db.assetById(e.bandId!))!;
      expect(band.fileCreatedAt, DateTime(1994, 7, 2, 12));
    });

    test('ohne alles: neben die Nachbarszene mit Datum', () async {
      final a = await analysiereBand(bandPfad);
      final e = await legeBandAb(
        library,
        bandPfad: bandPfad,
        szenen: [
          const Szenenauftrag(start: 0, ende: 0.8),
          Szenenauftrag(start: 0.8, ende: 1.6, zeitpunkt: t1),
          const Szenenauftrag(start: 1.6, ende: 2.8),
          Szenenauftrag(start: 2.8, ende: a.dauer),
        ],
        schneide: (start, ende, ziel) => schneideSzene(a, start, ende, ziel),
      );
      final s = [for (final id in e.szenen) (await db.assetById(id))!];
      expect([for (final x in s) x.fileCreatedAt], [t1, t1, t1, t1]);
      expect([for (final x in s) x.datumGeschaetzt], [true, false, true, true]);
      expect(s.every((x) => x.kalenderdatierung == null), isTrue);
    });

    test(
      'Archiv: das Band ausserhalb der Zeitleiste, alles im Album',
      () async {
        final (_, e) = await lege();
        final band = (await db.assetById(e.bandId!))!;
        expect(band.isArchived, isTrue);
        for (final id in e.szenen) {
          final s = (await db.assetById(id))!;
          expect(s.isArchived, isFalse);
          expect(s.stackId, isNull, reason: 'einzeln in der Zeitleiste');
        }
        final alben = await db.alleAlben();
        final album = alben.singleWhere((a) => a.name == 'Urlaub 1994');
        expect(e.gruppe, album.id);
        final drin = await (db.select(
          db.albumAssets,
        )..where((t) => t.albumId.equals(album.id))).get();
        expect(drin.map((x) => x.assetId).toSet(), {e.bandId, ...e.szenen});
      },
    );

    test('Stapel: das Band als Hauptbild über seinen Szenen', () async {
      final (_, e) = await lege(ablage: Bandablage.stapel);
      final band = (await db.assetById(e.bandId!))!;
      expect(band.isArchived, isFalse);
      expect(band.stackId, e.gruppe);
      expect(band.isStackCover, isTrue);
      for (final id in e.szenen) {
        final s = (await db.assetById(id))!;
        expect(s.stackId, e.gruppe);
        expect(s.isStackCover, isFalse);
      }
      expect(await db.alleAlben(), isEmpty);
    });

    test('ein zweites Mal: nichts doppelt, dasselbe Album', () async {
      final (_, erst) = await lege();
      final (_, noch) = await lege();
      expect(noch.bandId, erst.bandId);
      expect(noch.neu, 0);
      expect(noch.duplikate, 3);
      expect(noch.szenen, erst.szenen);
      expect(await db.select(db.assets).get(), hasLength(4));
      expect(
        (await db.alleAlben()).where((a) => a.name == 'Urlaub 1994'),
        hasLength(1),
      );
    });

    test('was sich nicht schneiden lässt, zählt als Fehler', () async {
      final a = await analysiereBand(bandPfad);
      final e = await legeBandAb(
        library,
        bandPfad: bandPfad,
        szenen: [
          const Szenenauftrag(start: 0, ende: 1.6),
          Szenenauftrag(start: 1.6, ende: a.dauer),
        ],
        schneide: (start, ende, ziel) async =>
            start == 0 ? null : schneideSzene(a, start, ende, ziel),
      );
      expect(e.fehler, 1);
      expect(e.szenen, hasLength(1));
    });
  });
}
