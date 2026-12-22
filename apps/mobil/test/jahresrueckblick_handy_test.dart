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
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/als_jpeg.dart' show teilordnerWurzel;
import 'package:photo_vault_mobil/seiten/diashow.dart' show diashowWachHalten;
import 'package:photo_vault_mobil/seiten/erstelltes_video.dart';
import 'package:photo_vault_mobil/seiten/jahresfilm.dart';
import 'package:photo_vault_mobil/seiten/personen.dart';
import 'package:photo_vault_mobil/seiten/rueckblick.dart';
import 'package:photo_vault_mobil/sitzung.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Der Jahresrückblick auf dem Telefon zum Jahresende: Höhepunkte (#686)
/// und der Jahresfilm (#685).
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

      expect(find.text('Im Vergleich zu 2025'), findsOneWidget);
      expect(find.text('2 Fotos mehr'), findsOneWidget);
      expect(find.text('2025: 1 Foto · 1 Tag'), findsOneWidget);

      expect(find.text('Am häufigsten im Bild'), findsOneWidget);
      expect(find.text('Längste Reise'), findsOneWidget);
      expect(find.textContaining('10 Tage · '), findsOneWidget);

      // Die Person öffnet ihre Seite.
      await tester.tap(find.text('Am häufigsten im Bild'));
      await tester.pumpAndSettle();
      expect(find.byType(PersonSeite), findsOneWidget);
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
      expect(find.text('1 Foto weniger'), findsOneWidget);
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
