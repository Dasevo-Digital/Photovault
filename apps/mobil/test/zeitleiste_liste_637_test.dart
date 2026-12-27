// #637: Die Zeitleiste als Liste rechnet ihre Köpfe und Zeilen nicht bei
// jedem Neubau neu, und formatiert wird nur, wo eine Gruppe beginnt.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/listenangaben.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/listengliederung.dart';
import 'package:kern/services/listenspalten.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/lokal/ungesichert.dart';
import 'package:photo_vault_mobil/seiten/listenvorrat.dart';
import 'package:photo_vault_mobil/seiten/raster.dart';
import 'package:photo_vault_mobil/seiten/zeitleiste.dart';
import 'package:photo_vault_mobil/sicherung/dienst.dart';
import 'package:photo_vault_mobil/sitzung.dart';

/// Eine Zeile, die zählt, wie oft jemand ihr Datum liest.
class _Zaehlzeile extends Rasterzeile {
  _Zaehlzeile(String id, DateTime wann, {super.datierung})
    : super(
        id: id,
        type: 'IMAGE',
        originalFileName: '$id.jpg',
        relativePath: 'originals/$id.jpg',
        thumbnailRelativePath: null,
        fileCreatedAt: wann,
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

  static var gelesen = 0;

  @override
  DateTime get fileCreatedAt {
    gelesen++;
    return super.fileCreatedAt;
  }
}

/// Je Monat von Juni bis April 2025 [jeMonat] Aufnahmen, neueste zuerst.
List<Rasterzeile> _dreiMonate(int jeMonat) => [
  for (final m in [6, 5, 4])
    for (var k = 0; k < jeMonat; k++)
      _Zaehlzeile(
        'f$m-$k',
        DateTime(2025, m, 28).subtract(Duration(minutes: k * 30)),
      ),
];

void main() {
  test('Köpfe entstehen nur beim Gruppenwechsel, nicht je Zeile', () {
    final zeilen = _dreiMonate(1000);
    var formatiert = 0;
    final eintraege = listenEintraege(
      zeilen,
      kopf: (z) {
        formatiert++;
        final d = z.fileCreatedAt.toLocal();
        return '${d.month}/${d.year}';
      },
      schluessel: (z) {
        final d = z.fileCreatedAt.toLocal();
        return d.year * 100 + d.month;
      },
    );
    expect(formatiert, 3, reason: 'einmal je Monat statt 3000-mal');
    expect(eintraege, hasLength(3003));
    expect(
      [
        for (final e in eintraege)
          if (e.kopf != null) (e.kopf, e.index),
      ],
      [('6/2025', 0), ('5/2025', 1000), ('4/2025', 2000)],
    );
    expect(eintraege[1], (kopf: null, index: 0));
    expect(eintraege.last, (kopf: null, index: 2999));
  });

  test('ohne Zahl entscheidet der Text – geschätzte Datierung dazwischen', () {
    final geschaetzt = AufnahmeDatierung.jahr(1985);
    final zeilen = [
      _Zaehlzeile('a', DateTime(2025, 6, 3)),
      _Zaehlzeile('b', DateTime(2025, 6, 2), datierung: geschaetzt),
      _Zaehlzeile('c', DateTime(2025, 6, 2), datierung: geschaetzt),
      _Zaehlzeile('d', DateTime(2025, 6, 1)),
    ];
    final eintraege = listenEintraege(
      zeilen,
      kopf: (z) => z.datierung != null ? '1985' : 'Juni 2025',
      schluessel: (z) => z.datierung != null ? null : 202506,
    );
    // Wie vorher, als jede Zeile ihren Text bekam: Nach der Schätzung
    // beginnt der Juni neu.
    expect(
      [
        for (final e in eintraege)
          if (e.kopf != null) (e.kopf, e.index),
      ],
      [('Juni 2025', 0), ('1985', 1), ('Juni 2025', 3)],
    );
    expect(listenEintraege(zeilen), [
      for (var i = 0; i < 4; i++) (kopf: null, index: i),
    ], reason: 'ohne Gliederung keine Köpfe');
  });

  testWidgets('ein Neubau mit derselben Liste rechnet sie nicht noch einmal '
      'durch', (tester) async {
    final ordner = Directory.systemTemp.createTempSync('pv_liste_637_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    final sitzung = Sitzung()
      ..db = db
      ..paths = pfade;
    final zeilen = _dreiMonate(1000);
    final angaben = Listenvorrat.fest(const <String, Listenangaben>{});
    addTearDown(angaben.dispose);
    late StateSetter neu;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              neu = setState;
              // Wie die Zeitleiste: bei jedem Bau eine neue Ansicht mit
              // denselben Angaben.
              return AufnahmenRaster(
                sitzung: sitzung,
                zeilen: zeilen,
                nachTagen: true,
                liste: Listenansicht(
                  angaben: angaben,
                  gliederung: ListenGruppierung.monat,
                  spalten: Listenspaltenwahl.vorgabe,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Juni 2025'), findsOneWidget);
    expect(find.text('f6-0.jpg'), findsOneWidget);

    // Etwa eine Meldung der Sicherung: Die Zeitleiste baut neu, die
    // Aufnahmen sind dieselben.
    for (var i = 0; i < 3; i++) {
      _Zaehlzeile.gelesen = 0;
      neu(() {});
      await tester.pump();
      expect(
        _Zaehlzeile.gelesen,
        lessThan(200),
        reason: 'nur die sichtbaren Zeilen, nicht alle 3000',
      );
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('eine Meldung der Sicherung gibt dem Raster keine neue Liste', (
    tester,
  ) async {
    final ordner = Directory.systemTemp.createTempSync('pv_liste_637_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.runAsync(
      () => db.insertAsset(
        AssetsCompanion.insert(
          id: 's1',
          originalFileName: 's1.jpg',
          relativePath: 'originals/s1.jpg',
          checksum: 'pruef-s1',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2025, 6, 2, 12),
          importedAt: DateTime(2026),
        ),
      ),
    );
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    final dienst = Sicherungsdienst(
      ordner: Directory('${ordner.path}/sicherung')..createSync(),
      server: Uri.parse('http://localhost:1/'),
      token: 'pv1_test',
    );
    addTearDown(dienst.dispose);
    // Noch nicht gesichert: steht zwischen den Aufnahmen vom Server – die
    // Mischung ergibt eine eigene Liste.
    dienst.ungesichert = [
      LokaleAufnahme(
        id: 'lokal-1',
        aufgenommen: DateTime(2025, 6, 3, 9),
        video: false,
      ),
    ];
    final sitzung = Sitzung()
      ..db = db
      ..paths = pfade
      ..sicherung = dienst;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(body: Zeitleiste(sitzung: sitzung)),
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    List<Rasterzeile> gezeigt() =>
        tester.widget<AufnahmenRaster>(find.byType(AufnahmenRaster)).zeilen;
    final vorher = gezeigt();
    expect([for (final z in vorher) z.id], hasLength(2));

    // Fortschritt beim Hochladen: Die Aufnahmen bleiben dieselben.
    dienst.notifyListeners();
    await tester.pump();
    expect(identical(gezeigt(), vorher), isTrue);

    // Eine neue Zählung der ungesicherten mischt neu.
    dienst.ungesichert = const [];
    dienst.notifyListeners();
    await tester.pump();
    expect([for (final z in gezeigt()) z.id], ['s1']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
