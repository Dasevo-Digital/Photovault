import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:abgleich_ui/l10n/sync_texte.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gelaende/diashow.dart';
import 'package:gelaende/flugvideo.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/als_jpeg.dart' show teilordnerWurzel;
import 'package:photo_vault_mobil/seiten/diashow.dart' show diashowWachHalten;
import 'package:photo_vault_mobil/seiten/erstelltes_video.dart';
import 'package:photo_vault_mobil/seiten/jahresfilm.dart';
import 'package:photo_vault_mobil/seiten/personen.dart';
import 'package:photo_vault_mobil/seiten/raster.dart' show AufnahmenRaster;
import 'package:photo_vault_mobil/seiten/rueckblick.dart';
import 'package:photo_vault_mobil/sitzung.dart';
import 'package:teilen_ui/collage.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Der Jahresrückblick auf dem Telefon zum Jahresende: Höhepunkte (#686),
/// der Jahresfilm (#685) und die Jahrescollage „12 Monate“ (#687).
void main() {
  late Directory ordner;
  late AppDatabase db;
  late Sitzung sitzung;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_jahresrueckblick_');
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
    ordner.deleteSync(recursive: true);
  });

  Future<void> aufnahme(
    String id,
    DateTime wann, {
    String typ = 'IMAGE',
    String? land,
    String? ort,
  }) => db.insertAsset(
    AssetsCompanion.insert(
      id: id,
      originalFileName: '$id.jpg',
      relativePath: 'originals/$id.jpg',
      checksum: 'pruef-$id',
      type: typ,
      fileCreatedAt: wann,
      importedAt: DateTime(2026),
      locationCountry: Value(land),
      locationCity: Value(ort),
    ),
  );

  Future<void> einrichten(WidgetTester tester) async {
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    sitzung = Sitzung()
      ..db = db
      ..paths = pfade;
    // Hoch genug, dass die ganze Seite auf einmal steht.
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> zeige(WidgetTester tester, int jahr) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: const [
          ...AppTexte.localizationsDelegates,
          SyncTexte.delegate,
        ],
        supportedLocales: AppTexte.supportedLocales,
        home: Jahresrueckblick(sitzung: sitzung, jahr: jahr),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Höhepunkte (#686)', () {
    testWidgets('jede belegte Angabe als Karte', (tester) async {
      await einrichten(tester);
      // Das Vorjahr: Hamburg.
      await aufnahme(
        'alt',
        DateTime(2025, 6, 1, 12),
        land: 'Germany',
        ort: 'Hamburg',
      );
      // Zwei Fotos in Tokio am 4. März, zwei Aufnahmen in Leipzig im Juli.
      await aufnahme(
        'tokio-1',
        DateTime(2026, 3, 4, 10),
        land: 'Japan',
        ort: 'Tokyo',
      );
      await aufnahme(
        'tokio-2',
        DateTime(2026, 3, 4, 11),
        land: 'Japan',
        ort: 'Tokyo',
      );
      await aufnahme(
        'leipzig',
        DateTime(2026, 7, 14, 9),
        land: 'Germany',
        ort: 'Leipzig',
      );
      await aufnahme(
        'leipzig-film',
        DateTime(2026, 7, 14, 10),
        typ: 'VIDEO',
        land: 'Germany',
        ort: 'Leipzig',
      );
      await db
          .into(db.people)
          .insert(PeopleCompanion.insert(id: 'p1', name: 'Testkind'));
      for (final id in ['tokio-1', 'tokio-2']) {
        await db
            .into(db.faces)
            .insert(
              FacesCompanion.insert(
                id: 'g-$id',
                assetId: id,
                personId: const Value('p1'),
                boxX: 0.1,
                boxY: 0.1,
                boxW: 0.2,
                boxH: 0.2,
              ),
            );
      }
      await db
          .into(db.reisen)
          .insert(
            ReisenCompanion.insert(
              id: 'r1',
              name: 'Japanreise',
              von: DateTime(2026, 3, 3),
              bis: DateTime(2026, 3, 12),
              angelegtAm: DateTime(2026, 3, 13),
            ),
          );

      await zeige(tester, 2026);
      expect(find.text('Höhepunkte'), findsOneWidget);

      expect(find.text('Tag mit den meisten Aufnahmen'), findsOneWidget);
      expect(find.text('Mittwoch, 4. März'), findsOneWidget);
      expect(find.text('2 Fotos'), findsOneWidget);

      // Japan ist neu; Tokio sagt das Land schon, Leipzig ist ein neuer
      // Ort in einem bekannten Land. Die Länder auf Deutsch.
      expect(find.text('Zum ersten Mal in'), findsOneWidget);
      expect(find.text('Japan'), findsOneWidget);
      expect(find.text('Neue Orte: Leipzig'), findsOneWidget);

      // Je Fotos, Videos und Tage, wie am Rechner und im Web (#695).
      expect(find.text('Im Vergleich zu 2025'), findsOneWidget);
      expect(find.text('+2 Fotos · +1 Video · +1 Tag'), findsOneWidget);
      expect(find.text('2025: 1 Foto · 1 Tag'), findsOneWidget);

      expect(find.text('Am häufigsten im Bild'), findsOneWidget);
      expect(find.text('Längste Reise'), findsOneWidget);
      expect(find.textContaining('10 Tage · '), findsOneWidget);

      // Die Person öffnet ihre Seite.
      await tester.tap(find.text('Am häufigsten im Bild'));
      await tester.pumpAndSettle();
      expect(find.byType(PersonSeite), findsOneWidget);
    });

    testWidgets('der stärkste Tag zeigt genau die Aufnahmen, die er zählt '
        '(#692)', (tester) async {
      await einrichten(tester);
      await aufnahme('a', DateTime(2026, 3, 4, 10));
      await aufnahme('b', DateTime(2026, 3, 4, 11));
      await aufnahme('anderer', DateTime(2026, 3, 5, 11));
      // Ein Scan, auf den 4. März datiert: Das Dateidatum ist ein anderes,
      // gezählt und gezeigt wird er nach seiner Datierung.
      await db.insertAsset(
        AssetsCompanion.insert(
          id: 'scan',
          originalFileName: 'scan.jpg',
          relativePath: 'originals/scan.jpg',
          checksum: 'pruef-scan',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2019, 8, 1, 12),
          importedAt: DateTime(2026),
          datumVon: Value(DateTime.utc(2026, 3, 4)),
          datumBis: Value(DateTime.utc(2026, 3, 5)),
          datumGenauigkeit: const Value('tag'),
        ),
      );
      // Geraten: weder in der Zahl noch in der Liste.
      await db.insertAsset(
        AssetsCompanion.insert(
          id: 'geraten',
          originalFileName: 'geraten.jpg',
          relativePath: 'originals/geraten.jpg',
          checksum: 'pruef-geraten',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2026, 3, 4, 12),
          importedAt: DateTime(2026),
          datumGeschaetzt: const Value(true),
        ),
      );
      await zeige(tester, 2026);
      expect(find.text('Mittwoch, 4. März'), findsOneWidget);
      expect(find.text('3 Fotos'), findsOneWidget);

      await tester.tap(find.text('Tag mit den meisten Aufnahmen'));
      await tester.pumpAndSettle();
      final raster = tester.widget<AufnahmenRaster>(
        find.byType(AufnahmenRaster),
      );
      expect([for (final z in raster.zeilen) z.id], ['scan', 'a', 'b']);
    });

    testWidgets('nichts belegt: keine Karten, kein Abschnitt', (tester) async {
      await einrichten(tester);
      // Ein einziges Foto, kein Vorjahr, keine Orte, niemand, keine Reise.
      await aufnahme('einzeln', DateTime(2026, 5, 1, 12));
      await zeige(tester, 2026);
      expect(find.text('Dein Jahr 2026'), findsOneWidget);
      expect(find.text('Höhepunkte'), findsNothing);
      expect(find.text('Tag mit den meisten Aufnahmen'), findsNothing);
      expect(find.text('Zum ersten Mal in'), findsNothing);
      expect(find.textContaining('Im Vergleich zu'), findsNothing);
      expect(find.text('Am häufigsten im Bild'), findsNothing);
      expect(find.text('Längste Reise'), findsNothing);
    });

    testWidgets('nur der Vergleich: genau eine Karte', (tester) async {
      await einrichten(tester);
      await aufnahme('vorher-1', DateTime(2025, 2, 1, 12));
      await aufnahme('vorher-2', DateTime(2025, 2, 2, 12));
      await aufnahme('jetzt', DateTime(2026, 5, 1, 12));
      await zeige(tester, 2026);
      expect(find.text('Höhepunkte'), findsOneWidget);
      expect(find.text('\u22121 Foto · \u22121 Tag'), findsOneWidget);
      expect(find.text('Tag mit den meisten Aufnahmen'), findsNothing);
      expect(find.text('Zum ersten Mal in'), findsNothing);
    });
  });

  group('Jahresfilm (#685)', () {
    late _Schreiber schreiber;
    final wach = <bool>[];

    setUp(() {
      schreiber = _Schreiber();
      jahresfilmSchreiber = schreiber;
      wach.clear();
      diashowWachHalten = (an) async => wach.add(an);
      teilordnerWurzel = ordner;
      VideoPlayerPlatform.instance = _KeinSpieler();
    });

    tearDown(() {
      jahresfilmSchreiber = null;
      teilordnerWurzel = null;
    });

    Future<void> fotos(Map<int, int> jeMonat) async {
      for (final MapEntry(key: monat, value: n) in jeMonat.entries) {
        for (var i = 0; i < n; i++) {
          await aufnahme('m$monat-$i', DateTime(2026, monat, 3 + i, 10, 17));
        }
      }
    }

    testWidgets('je Monat ein Kapitel, am Ende die Zahlen, danach die Seite '
        'zum Ansehen', (tester) async {
      await einrichten(tester);
      await fotos({1: 2, 3: 3, 10: 1});
      await zeige(tester, 2026);

      await tester.tap(find.text('Jahresfilm erstellen'));
      await tester.pumpAndSettle();
      // Die Länge: Titel, drei Monatskarten, sechs Fotos, Schluss.
      final dauer = diashowAblaufDauer(jahresfilmAblauf([2, 3, 1]));
      expect(dauer, isNot(diashowDauer(6)), reason: 'nicht die flache Show');
      final laenge =
          '${dauer.inMinutes}:${'${dauer.inSeconds % 60}'.padLeft(2, '0')}';
      expect(find.text('Jahresfilm 2026'), findsOneWidget);
      expect(find.textContaining('6 Fotos, Länge $laenge min'), findsOneWidget);

      await tester.tap(find.text('Erstellen'));
      // Der Ordner für das Video entsteht wirklich auf der Platte.
      for (var i = 0; i < 20 && schreiber.dauer == null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(schreiber.dauer, dauer, reason: 'der Weg mit Kapiteln');
      expect(schreiber.ziel, endsWith('/Jahresfilm 2026.mp4'));
      expect(
        (schreiber.breite, schreiber.hoehe),
        (diashowBreite, diashowHoehe),
      );
      // Das erste Bild ist die Titelkarte, sie malt sich ohne Fotos.
      expect(schreiber.titelGemalt, isTrue);
      expect(wach, [true, false], reason: 'das Display bleibt nur dabei an');

      // Fertig: dieselbe Seite wie nach der Diashow als Video (#623).
      expect(find.byType(ErstelltesVideo), findsOneWidget);
      expect(find.widgetWithText(AppBar, 'Jahresfilm 2026'), findsOneWidget);
    });

    testWidgets('abbrechen schreibt nichts', (tester) async {
      await einrichten(tester);
      await fotos({5: 2});
      await zeige(tester, 2026);
      await tester.tap(find.text('Jahresfilm erstellen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(schreiber.dauer, isNull);
      expect(wach, isEmpty);
    });

    testWidgets('ohne Videoschreiber oder ohne Fotos kein Knopf', (
      tester,
    ) async {
      await einrichten(tester);
      // Nur ein Video: kein Foto für den Film.
      await aufnahme('film', DateTime(2026, 5, 1, 12), typ: 'VIDEO');
      await zeige(tester, 2026);
      expect(find.text('Dein Jahr 2026'), findsOneWidget);
      expect(find.text('Jahresfilm erstellen'), findsNothing);

      // Mit Fotos, aber ohne Videoschreiber (etwa unter Android).
      await fotos({5: 2});
      jahresfilmSchreiber = null;
      await tester.pumpWidget(const SizedBox());
      await zeige(tester, 2026);
      expect(find.text('Jahresfilm erstellen'), findsNothing);
    });
  });

  group('Jahrescollage (#687)', () {
    Future<void> monate(List<int> monate) async {
      for (final m in monate) {
        await aufnahme('m$m-a', DateTime(2026, m, 3, 10, 17));
        await aufnahme('m$m-b', DateTime(2026, m, 4, 10, 17));
      }
    }

    testWidgets('nur, wenn der Server sie zeichnet', (tester) async {
      await einrichten(tester);
      await monate([1, 3, 7]);
      await zeige(tester, 2026);
      expect(find.text('Dein Jahr 2026'), findsOneWidget);
      expect(find.text('Collage „12 Monate“'), findsNothing);

      // Die Sitzung erfährt es vom Server erst nach dem Start.
      sitzung
        ..jahrescollageMoeglich = true
        ..notifyListeners();
      await tester.pump();
      expect(find.text('Collage „12 Monate“'), findsOneWidget);
    });

    testWidgets('ein Monat allein ist keine Collage', (tester) async {
      await einrichten(tester);
      await monate([5]);
      sitzung.jahrescollageMoeglich = true;
      await zeige(tester, 2026);
      expect(find.text('Dein Jahr 2026'), findsOneWidget);
      expect(find.text('Collage „12 Monate“'), findsNothing);
    });

    testWidgets('beginnt mit den Monatsbesten in Monatsfolge, quer, mit '
        'dem Jahr, und speichert am Server', (tester) async {
      await einrichten(tester);
      final bild = img.Image(width: 30, height: 20);
      img.fill(bild, color: img.ColorRgb8(200, 30, 30));
      final jpeg = img.encodeJpg(bild);
      final gefragt = <Map<String, Object?>>[];
      final v = Serververbindung(
        Uri.parse('https://fotos.example/'),
        't',
        client: MockClient((r) async {
          if (r.url.path == '/api/v1/collage') {
            final daten = (jsonDecode(r.body) as Map).cast<String, Object?>();
            gefragt.add(daten);
            if (daten['vorschau'] != true) {
              return http.Response(
                jsonEncode({'aufnahme': 'neu', 'ausgang': 'imported'}),
                201,
                headers: {'content-type': 'application/json'},
              );
            }
          }
          return http.Response.bytes(
            jpeg,
            200,
            headers: {'content-type': 'image/jpeg'},
          );
        }),
      );
      sitzung = _OhneAbgleich()
        ..db = db
        ..paths = sitzung.paths
        ..abgleich = Abgleich(db, v)
        ..jahrescollageMoeglich = true;
      await monate([7, 1, 3]);
      await zeige(tester, 2026);
      Future<void> warte() async {
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
      }

      await tester.tap(find.text('Collage „12 Monate“'));
      await warte();
      expect(find.byType(Collageseite), findsOneWidget);
      final vorschau = gefragt.first;
      expect(vorschau['vorschau'], isTrue);
      expect(vorschau['vorlage'], 'monate');
      expect(vorschau['format'], 'quer');
      expect(vorschau['jahr'], 2026);
      expect(
        [for (final id in vorschau['ids']! as List) '$id'.split('-').first],
        ['m1', 'm3', 'm7'],
        reason: 'je Monat eins, Januar zuerst',
      );

      await tester.tap(find.text('Speichern'));
      await warte();
      final gespeichert = gefragt.last;
      expect(gespeichert['vorschau'], isNull);
      expect(gespeichert['vorlage'], 'monate');
      expect(gespeichert['jahr'], 2026);
      expect(find.byType(Collageseite), findsNothing);
      expect(
        find.text(
          'Collage gespeichert – sie steht in der Zeitleiste am '
          '31. Dezember 2026.',
        ),
        findsOneWidget,
      );
    });
  });
}

/// Schreibt kein Video, merkt sich nur, wie es aussehen sollte.
class _Schreiber implements Videoschreiber {
  Duration? dauer;
  String? ziel;
  int? breite;
  int? hoehe;
  var titelGemalt = false;

  @override
  Future<bool> moeglich() async => true;

  @override
  Future<Videoergebnis> schreibe({
    required File ziel,
    required int breite,
    required int hoehe,
    required Duration dauer,
    required void Function(ui.Canvas leinwand, ui.Size flaeche, double t)
    maleBild,
    Future<void> Function(double t)? vorBild,
    void Function(double anteil)? fortschritt,
    bool Function()? abbruch,
  }) async {
    this.dauer = dauer;
    this.ziel = ziel.path;
    this.breite = breite;
    this.hoehe = hoehe;
    await vorBild?.call(0);
    final rekorder = ui.PictureRecorder();
    maleBild(ui.Canvas(rekorder), const ui.Size(192, 108), 0);
    rekorder.endRecording().dispose();
    titelGemalt = true;
    fortschritt?.call(1);
    return (ausgang: Videoausgang.fertig, meldung: null);
  }
}

/// Spielt nichts ab – die Seite danach zeigt dann ihren Hinweis.
class _KeinSpieler extends VideoPlayerPlatform {
  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async =>
      throw PlatformException(code: 'kein-spieler');
}

/// Eine Sitzung, deren Abgleich nichts tut – der Server ist eine Attrappe.
class _OhneAbgleich extends Sitzung {
  @override
  Future<void> gleicheAb() async {}
}
