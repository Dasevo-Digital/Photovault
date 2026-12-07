// #540: Mehrere Originale teilen und „Aufs Gerät“ – mit Fortschritt,
// Abbrechen, Teilergebnis und ohne Doppelte.
import 'dart:async';
import 'dart:io';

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
  final gespeichert = <String>[];
  final kennungen = <String>{};

  @override
  Future<bool> zugriff() async => true;

  @override
  Future<({String id, DateTime geaendert})?> speichere(
    File f,
    Rasterzeile z,
  ) async {
    gespeichert.add(z.id);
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

  Future<AppTexte> blatt(WidgetTester tester, List<String> ids) async {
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
            zeilen: [for (final id in ids) _zeile(id)],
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
}
