import 'dart:io';

import 'package:abgleich_ui/l10n/sync_texte.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/erinnerungen.dart';
import 'package:photo_vault_mobil/sitzung.dart';

/// **„Vor x Jahren" über der Zeitleiste fragte bei jeder neuen Aufnahme
/// neu und blieb über Nacht auf dem alten Tag (#642).**
///
/// Der Streifen lud, sobald sich die Zahl der Aufnahmen änderte – während
/// einer Sicherung also bei jedem hochgeladenen Foto. Und den Tag
/// bestimmte nur dieses Laden: Blieb die App über Nacht im Speicher, zeigte
/// er am Morgen die Erinnerungen von gestern.
void main() {
  late Directory ordner;
  late AppDatabase db;
  late _Zaehler zaehler;
  late Sitzung sitzung;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_streifen_');
    zaehler = _Zaehler();
    db = AppDatabase(NativeDatabase.memory().interceptWith(zaehler));
  });

  tearDown(() async {
    await db.close();
    ordner.deleteSync(recursive: true);
  });

  Future<void> aufnahme(String id, DateTime wann) => db.insertAsset(
    AssetsCompanion.insert(
      id: id,
      originalFileName: '$id.jpg',
      relativePath: 'originals/$id.jpg',
      checksum: 'pruef-$id',
      type: 'IMAGE',
      fileCreatedAt: wann,
      importedAt: DateTime(2026),
    ),
  );

  Future<void> zeige(
    WidgetTester tester, {
    DateTime? heute,
    DateTime Function() uhr = DateTime.now,
    int stand = 0,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: const [
          ...AppTexte.localizationsDelegates,
          SyncTexte.delegate,
        ],
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: ListView(
            children: [
              Erinnerungsstreifen(
                sitzung: sitzung,
                heute: heute,
                stand: stand,
                uhr: uhr,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> einrichten(WidgetTester tester) async {
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    sitzung = Sitzung()
      ..db = db
      ..paths = pfade;
  }

  testWidgets('eine Sicherung mit vielen Fotos fragt nicht je Foto neu', (
    tester,
  ) async {
    await einrichten(tester);
    final heute = DateTime(2026, 10, 15, 9);
    await aufnahme('vor2', DateTime(2024, 10, 15, 10, 17));
    await zeige(tester, heute: heute);
    await tester.pumpAndSettle();
    expect(zaehler.rueckblicke, 1);

    // Zwanzig Fotos kommen an, eins je Sekunde.
    for (var i = 1; i <= 20; i++) {
      await zeige(tester, heute: heute, stand: i);
      await tester.pump(const Duration(seconds: 1));
    }
    // Das erste Foto nach dem Öffnen lädt sofort (das Laden beim Öffnen
    // sperrt kein Fenster), die übrigen 19 warten zusammen.
    expect(
      zaehler.rueckblicke,
      2,
      reason: 'vorher 21 Abfragen über die ganze Bibliothek',
    );

    // Eine Minute nach dem zweiten Laden kommt der eine Nachlauf.
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(zaehler.rueckblicke, 3);
  });

  testWidgets('über Nacht offen: um Mitternacht kommt der neue Tag', (
    tester,
  ) async {
    await einrichten(tester);
    await aufnahme('gestern-vor-2', DateTime(2024, 10, 15, 10, 17));
    await aufnahme('heute-vor-4', DateTime(2022, 10, 16, 8, 3));
    var jetzt = DateTime(2026, 10, 15, 23, 59, 30);

    await zeige(tester, uhr: () => jetzt);
    await tester.pumpAndSettle();
    final t = AppTexte.of(tester.element(find.byType(Erinnerungsstreifen)));
    expect(find.text(t.erinnerungenVorJahren(2)), findsOneWidget);

    // Keine neue Aufnahme, nur die Uhr läuft weiter.
    jetzt = DateTime(2026, 10, 16, 0, 0, 30);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text(t.erinnerungenVorJahren(4)), findsOneWidget);
    expect(find.text(t.erinnerungenVorJahren(2)), findsNothing);
  });

  testWidgets('am Morgen aus dem Hintergrund geholt: sofort der neue Tag', (
    tester,
  ) async {
    await einrichten(tester);
    await aufnahme('gestern-vor-2', DateTime(2024, 10, 15, 10, 17));
    await aufnahme('heute-vor-4', DateTime(2022, 10, 16, 8, 3));
    var jetzt = DateTime(2026, 10, 15, 22);

    await zeige(tester, uhr: () => jetzt);
    await tester.pumpAndSettle();
    final t = AppTexte.of(tester.element(find.byType(Erinnerungsstreifen)));
    expect(find.text(t.erinnerungenVorJahren(2)), findsOneWidget);

    // In den Hintergrund; dort laufen keine Zeitgeber. Am Morgen zurück –
    // für die Uhr des Programms sind kaum Sekunden vergangen.
    for (final zustand in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(zustand);
    }
    jetzt = DateTime(2026, 10, 16, 7);
    for (final zustand in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(zustand);
    }
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text(t.erinnerungenVorJahren(4)), findsOneWidget);
    expect(find.text(t.erinnerungenVorJahren(2)), findsNothing);
  });
}

/// Zählt, wie oft nach den Erinnerungen eines Tages gefragt wird.
class _Zaehler extends QueryInterceptor {
  var rueckblicke = 0;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (statement.contains('json_each(?) AS b CROSS JOIN assets')) {
      rueckblicke++;
    }
    return super.runSelect(executor, statement, args);
  }
}
