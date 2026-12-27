// #540: Mehrere Originale teilen und „Aufs Gerät“ – mit Fortschritt,
// Abbrechen, Teilergebnis und ohne Doppelte.
import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/auswahl.dart';
import 'package:photo_vault_mobil/sicherung/dienst.dart';
import 'package:photo_vault_mobil/sicherung/kamerarolle.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';
import 'package:photo_vault_mobil/sitzung.dart';

Rasterzeile _zeile(String id) => Rasterzeile(
  id: id,
  type: 'IMAGE',
  originalFileName: '$id.jpg',
  relativePath: 'originals/$id.jpg',
  thumbnailRelativePath: null,
  fileCreatedAt: DateTime(2025),
  durationSeconds: null,
  isFavorite: false,
  isStackCover: false,
  stackId: null,
  stackSize: null,
  linkedAssetId: null,
  rating: 0,
  colorLabel: null,
  widthPx: null,
  heightPx: null,
  latitude: null,
  longitude: null,
  cameraMake: null,
  isLocked: false,
);

/// Die Fotomediathek zum Schein: merkt, was abgelegt wurde.
class _Ablage extends Geraeteablage {
  _Ablage({this.livePhotos = false});

  final gespeichert = <String>[];
  final kennungen = <String>{};

  /// Was jeweils mitkam (#706).
  final angaben = <String, Geraeteangaben>{};

  @override
  final bool livePhotos;

  @override
  Future<bool> zugriff() async => true;

  @override
  Future<({String id, DateTime geaendert})?> speichere(
    File f,
    Rasterzeile z,
    Geraeteangaben angaben,
  ) async {
    gespeichert.add(z.id);
    this.angaben[z.id] = angaben;
    kennungen.add('lokal-${z.id}');
    return (id: 'lokal-${z.id}', geaendert: DateTime(2026, 1, 1));
  }
}

/// Eine Kamerarolle, in der liegt, was die Ablage dorthin gelegt hat.
class _Rolle implements Kamerarolle {
  _Rolle(this.ablage);
  final _Ablage ablage;

  @override
  Future<List<Rolleneintrag>> eintraege({required bool videos}) async =>
      const [];

  @override
  Future<void> aufraeumen() async {}

  @override
  Future<int> loesche(List<String> ids) async => 0;

  @override
  Future<List<String>> vorhanden(List<String> ids) async =>
      ids.where(ablage.kennungen.contains).toList();
}

void main() {
  late Directory ordner;
  late Sitzung sitzung;
  late List<List<String>> geteilt;

  /// Was beim Holen eines Originals geschieht, das nicht in der Kopie liegt.
  late Future<void> Function(String relativ) holen;

  Future<void> aufbauen(
    WidgetTester tester, {
    List<String> da = const [],
  }) async {
    ordner = Directory.systemTemp.createTempSync('pv_originale_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    await tester.runAsync(() async {
      for (final id in da) {
        final f = pfade.absolute('originals/$id.jpg');
        await f.parent.create(recursive: true);
        await f.writeAsBytes([1, 2, 3]);
      }
    });
    holen = (r) async => throw const FileSystemException('kein Server');
    pfade.beschaffe = (r) => holen(r);
    sitzung = Sitzung()
      ..db = db
      ..paths = pfade;
    geteilt = [];
    final vorher = Auswahlleiste.teilen;
    Auswahlleiste.teilen = (dateien, namen) async => geteilt.add(namen);
    addTearDown(() => Auswahlleiste.teilen = vorher);
  }

  Future<AppTexte> blatt(
    WidgetTester tester,
    List<String> ids, {
    List<Rasterzeile>? zeilen,
  }) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomSheet: Auswahlleiste(
            sitzung: sitzung,
            zeilen: zeilen ?? [for (final id in ids) _zeile(id)],
            aufheben: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return AppTexte.of(tester.element(find.byType(Auswahlleiste)));
  }

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pump();
  }

  /// Lässt echte Ein- und Ausgabe laufen, bis [da] gilt (höchstens zwei
  /// Sekunden) – das Laden prüft Dateien auf der Platte.
  Future<void> bis(WidgetTester tester, bool Function() da) async {
    for (var i = 0; i < 100 && !da(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(da(), isTrue);
    await tester.pumpAndSettle();
  }

  bool zu(AppTexte t) => find.text(t.originaleLaden).evaluate().isEmpty;

  Future<void> teileOriginale(WidgetTester tester, AppTexte t) async {
    await tippe(tester, find.text(t.auswahlTeilen));
    await tester.pumpAndSettle();
    await tippe(tester, find.text(t.teilenOriginal));
  }

  testWidgets('scheitert ein Original, werden die anderen trotzdem geteilt', (
    tester,
  ) async {
    await aufbauen(tester, da: ['a1', 'a3']);
    final t = await blatt(tester, ['a1', 'a2', 'a3']);
    await teileOriginale(tester, t);
    await bis(tester, () => geteilt.isNotEmpty);

    expect(geteilt, [
      ['a1.jpg', 'a3.jpg'],
    ]);
    expect(find.text(t.originaleNurTeils(2, 3)), findsOneWidget);
  });

  testWidgets('„Abbrechen“ während des Ladens teilt nichts', (tester) async {
    await aufbauen(tester);
    final weiter = Completer<void>();
    var geholt = 0;
    holen = (_) {
      geholt++;
      return weiter.future;
    };
    final t = await blatt(tester, ['a1', 'a2']);
    await teileOriginale(tester, t);
    await bis(tester, () => geholt == 1);
    expect(find.text(t.originaleStand(0, 2)), findsOneWidget);

    await tester.tap(find.text(t.abbrechen));
    await tester.pump();
    weiter.complete();
    await bis(tester, () => zu(t));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    expect(geteilt, isEmpty);
    expect(geholt, 1, reason: 'a2 wird nicht mehr geholt');
  });

  testWidgets('„Bisherige teilen“ teilt, was schon geladen ist', (
    tester,
  ) async {
    await aufbauen(tester, da: ['a1']);
    final haengt = Completer<void>();
    var geholt = 0;
    holen = (_) {
      geholt++;
      return haengt.future;
    };
    final t = await blatt(tester, ['a1', 'a2', 'a3']);
    await teileOriginale(tester, t);
    await bis(tester, () => geholt == 1);
    expect(find.text(t.originaleStand(1, 3)), findsOneWidget);

    await tester.tap(find.text(t.originaleBisherigeTeilen));
    await tester.pump();
    // Das gerade ladende kommt noch an, gilt aber nicht mehr.
    haengt.complete();
    await bis(tester, () => geteilt.isNotEmpty);
    expect(geteilt, [
      ['a1.jpg'],
    ]);
  });

  testWidgets('„Aufs Gerät“ zweimal legt nichts doppelt ab', (tester) async {
    await aufbauen(tester, da: ['a1']);
    final ablage = _Ablage();
    final vorher = Auswahlleiste.ablage;
    Auswahlleiste.ablage = ablage;
    addTearDown(() => Auswahlleiste.ablage = vorher);
    final stand = Directory('${ordner.path}/sicherung')..createSync();
    Sicherungsstand.oeffne(stand).schliesse();
    final d = Sicherungsdienst(
      ordner: stand,
      server: Uri.parse('http://localhost:1/'),
      token: 'pv1_test',
      rolle: (_) => _Rolle(ablage),
    );
    addTearDown(d.dispose);
    sitzung.sicherung = d;

    // Erster Versuch: a2 lässt sich nicht laden, a1 landet auf dem Gerät.
    var t = await blatt(tester, ['a1', 'a2']);
    await tippe(tester, find.text(t.auswahlHerunterladen));
    await bis(tester, () => find.byType(SnackBar).evaluate().isNotEmpty);
    expect(ablage.gespeichert, ['a1']);
    expect(
      find.text('${t.auswahlGespeichert(1)} ${t.originaleFehlgeschlagen(1)}'),
      findsOneWidget,
    );

    // Zweiter Versuch, jetzt mit a2: a1 liegt schon dort.
    await tester.runAsync(() async {
      final f = sitzung.paths.absolute('originals/a2.jpg');
      await f.writeAsBytes([4, 5, 6]);
    });
    // Die Meldung vom ersten Mal muss erst weg.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    t = await blatt(tester, ['a1', 'a2']);
    await tippe(tester, find.text(t.auswahlHerunterladen));
    await bis(tester, () => find.byType(SnackBar).evaluate().isNotEmpty);
    expect(ablage.gespeichert, ['a1', 'a2']);
    expect(
      find.text('${t.auswahlGespeichert(1)} ${t.auswahlSchonAufDemGeraet(1)}'),
      findsOneWidget,
    );
  });

  group('#706: Live Photos, Datum und Ort', () {
    Rasterzeile zeile({
      String id = 'foto',
      String type = 'IMAGE',
      String? partner,
      double? lat,
      double? lon,
      bool gesperrt = false,
      AufnahmeDatierung? datierung,
      DateTime? zeit,
    }) => Rasterzeile(
      id: id,
      type: type,
      originalFileName: type == 'VIDEO' ? '$id.mov' : '$id.jpg',
      relativePath: type == 'VIDEO' ? 'originals/$id.mov' : 'originals/$id.jpg',
      thumbnailRelativePath: null,
      fileCreatedAt:
          zeit ??
          (datierung != null
              ? kalenderAnker(datierung.von)
              : DateTime(2024, 7, 3, 18, 45)),
      datierung: datierung,
      durationSeconds: null,
      isFavorite: false,
      isStackCover: false,
      stackId: null,
      stackSize: null,
      linkedAssetId: partner,
      rating: 0,
      colorLabel: null,
      widthPx: null,
      heightPx: null,
      latitude: lat,
      longitude: lon,
      cameraMake: null,
      isLocked: gesperrt,
    );

    test('das angezeigte Datum geht mit, eine Datierung mittags', () {
      expect(
        Geraeteangaben.fuer(zeile()).aufgenommen,
        DateTime(2024, 7, 3, 18, 45),
      );
      // Ein Scan, am Rechner auf Juni 1987 datiert: der erste Tag, mittags
      // – um Mitternacht rutschte er westlich der Zone auf den 31. Mai.
      expect(
        Geraeteangaben.fuer(
          zeile(datierung: AufnahmeDatierung.monat(1987, 6)),
        ).aufgenommen,
        DateTime(1987, 6, 1, 12),
      );
    });

    test('der Ort nur, wenn es einen gibt und nichts gesperrt ist', () {
      expect(Geraeteangaben.fuer(zeile(lat: 47.5, lon: 9.7)).ort, (
        breite: 47.5,
        laenge: 9.7,
      ));
      expect(Geraeteangaben.fuer(zeile()).ort, isNull);
      expect(
        Geraeteangaben.fuer(zeile(lat: 47.5, lon: 9.7, gesperrt: true)).ort,
        isNull,
      );
    });

    Future<void> mitLivePhoto(WidgetTester tester) async {
      await aufbauen(tester, da: ['foto']);
      await sitzung.db.insertAsset(
        AssetsCompanion.insert(
          id: 'foto',
          originalFileName: 'foto.jpg',
          relativePath: 'originals/foto.jpg',
          checksum: 'pruef-foto',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2024, 7, 3, 18, 45),
          importedAt: DateTime(2026),
          linkedAssetId: const Value('video'),
        ),
      );
      await sitzung.db.insertAsset(
        AssetsCompanion.insert(
          id: 'video',
          originalFileName: 'video.mov',
          relativePath: 'originals/video.mov',
          checksum: 'pruef-video',
          type: 'VIDEO',
          fileCreatedAt: DateTime(2024, 7, 3, 18, 45),
          importedAt: DateTime(2026),
          linkedAssetId: const Value('foto'),
        ),
      );
      await tester.runAsync(() async {
        await sitzung.paths.absolute('originals/video.mov').writeAsBytes([
          7,
          8,
          9,
        ]);
      });
    }

    testWidgets('unter iOS kommt der Bewegungsteil mit', (tester) async {
      await mitLivePhoto(tester);
      final ablage = _Ablage(livePhotos: true);
      final vorher = Auswahlleiste.ablage;
      Auswahlleiste.ablage = ablage;
      addTearDown(() => Auswahlleiste.ablage = vorher);

      final t = await blatt(
        tester,
        const [],
        zeilen: [zeile(partner: 'video', lat: 47.5, lon: 9.7)],
      );
      await tippe(tester, find.text(t.auswahlHerunterladen));
      await bis(tester, () => find.byType(SnackBar).evaluate().isNotEmpty);
      final a = ablage.angaben['foto']!;
      expect(
        a.bewegung?.path,
        sitzung.paths.absolute('originals/video.mov').path,
      );
      expect(a.aufgenommen, DateTime(2024, 7, 3, 18, 45));
      expect(a.ort, (breite: 47.5, laenge: 9.7));
      expect(find.text(t.auswahlGespeichert(1)), findsOneWidget);
    });

    testWidgets('ohne Live Photos (Android) wird das Video nicht geladen', (
      tester,
    ) async {
      await mitLivePhoto(tester);
      final geholt = <String>[];
      holen = (r) async => geholt.add(r);
      final ablage = _Ablage();
      final vorher = Auswahlleiste.ablage;
      Auswahlleiste.ablage = ablage;
      addTearDown(() => Auswahlleiste.ablage = vorher);

      final t = await blatt(
        tester,
        const [],
        zeilen: [zeile(partner: 'video')],
      );
      await tippe(tester, find.text(t.auswahlHerunterladen));
      await bis(tester, () => find.byType(SnackBar).evaluate().isNotEmpty);
      expect(ablage.angaben['foto']!.bewegung, isNull);
      expect(geholt, isEmpty);
    });
  });
}
