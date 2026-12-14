import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/backup_service.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/vault_crypto.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/einstellungen/sicherung.dart';
import 'package:photo_vault/services/backup_koordinator.dart';

/// Was das automatische Backup gerade tut (#615): Vorher sah man nur, wie
/// viel aussteht – der Lauf nach Zeitplan hatte gar keine Anzeige.
void main() {
  final de = lookupAppTexte(const Locale('de'));
  const passphrase = 'synthetische-passphrase';

  late Directory temp, ziel;
  late AppDatabase db;
  late BackupService dienst;
  late SecretKey key;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_sicherung_schritte_');
    ziel = Directory(p.join(temp.path, 'ziel'));
    db = AppDatabase(NativeDatabase.memory());
    final pfade = await StoragePaths.forTesting(
      Directory(p.join(temp.path, 'library')),
    );
    dienst = BackupService(db, pfade);
    final w = await VaultCrypto.createMasterKey(passphrase);
    key = w.masterKey;
    await db.saveBackupKey(
      kdfSalt: w.kdfSalt,
      nonce: w.nonce,
      wrapped: w.wrapped,
    );
    final importe = ImportService(db, pfade);
    for (final (i, name) in ['strand.jpg', 'berg.jpg'].indexed) {
      final f = File(p.join(temp.path, name))..writeAsBytesSync([1, 2, 3, i]);
      await importe.importFile(f.path);
    }
  });
  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  /// Die Schritte ohne direkte Wiederholungen.
  List<Sicherungsschritt> folge(List<BackupProgress> verlauf) {
    final folge = <Sicherungsschritt>[];
    for (final s in verlauf.map((v) => v.schritt).nonNulls) {
      if (folge.isEmpty || folge.last != s) folge.add(s);
    }
    return folge;
  }

  test('meldet jeden Schritt, bei neuen Dateien mit Name und Grösse', () async {
    final verlauf = await dienst.performAutoBackup(ziel.path, key).toList();

    expect(folge(verlauf), [
      Sicherungsschritt.datenbank,
      Sicherungsschritt.abgleichen,
      Sicherungsschritt.speichern,
      Sicherungsschritt.abgleichen,
      Sicherungsschritt.speichern,
      Sicherungsschritt.abgleichen,
      Sicherungsschritt.dateiliste,
      Sicherungsschritt.probe,
    ]);
    final gespeichert = verlauf
        .where((v) => v.schritt == Sicherungsschritt.speichern)
        .toList();
    // Die Reihenfolge folgt der Datenbank und ist nicht festgelegt.
    expect(
      gespeichert.map((v) => v.currentFile),
      unorderedEquals(['strand.jpg', 'berg.jpg']),
    );
    expect(gespeichert.map((v) => v.dateiBytes), [4, 4]);
    // Das Ergebnis bleibt die letzte Meldung – darauf bauen Koordinator,
    // Server und Fortschrittsfenster.
    expect(verlauf.last.schritt, isNull);
    expect(verlauf.last.wiederherstellungsprobe?.erfolgreich, isTrue);
  });

  test('liegt schon alles im Ziel, wird nichts gespeichert', () async {
    await dienst.performAutoBackup(ziel.path, key).drain<void>();

    final verlauf = await dienst.performAutoBackup(ziel.path, key).toList();

    expect(folge(verlauf), [
      Sicherungsschritt.datenbank,
      Sicherungsschritt.abgleichen,
      Sicherungsschritt.dateiliste,
      Sicherungsschritt.probe,
    ]);
  });

  test('der Lauf nach Zeitplan meldet sich und am Ende null', () async {
    final meldungen = <BackupProgress?>[];
    final koordinator = BackupKoordinator(
      db: db,
      backupService: dienst,
      istVerbunden: () => false,
      meldeWarnung: (_) {},
      meldeProbe: (_) {},
      meldeLauf: meldungen.add,
      oeffneZiel: (pfad) async => pfad,
    );
    await koordinator.unlockBackupKeyWithPassphrase(passphrase);
    await db.setAutoBackupConfig(
      enabled: true,
      destination: ziel.path,
      intervalHours: 24,
    );

    await koordinator.runAutoBackupIfDue();

    expect(meldungen.first?.schritt, Sicherungsschritt.datenbank);
    expect(
      meldungen.map((m) => m?.schritt),
      contains(Sicherungsschritt.speichern),
    );
    expect(meldungen.last, isNull);
  });

  group('Zeilen', () {
    test('ohne Dateien nur der Schritt', () {
      expect(
        backupZeile(
          de,
          BackupProgress(0, 0, schritt: Sicherungsschritt.datenbank),
        ),
        de.backupSchrittDatenbank,
      );
    });

    test('beim Speichern Datei, Zähler und Menge', () {
      final zeile = backupZeile(
        de,
        BackupProgress(
          1,
          3,
          currentFile: 'urlaub.mp4',
          dateiBytes: 5 * 1024 * 1024,
          gesichertBytes: 1024 * 1024,
          gesamtBytes: 8 * 1024 * 1024,
          schritt: Sicherungsschritt.speichern,
        ),
      ).split('\n');
      expect(zeile, hasLength(3));
      expect(zeile[0], startsWith('Verschlüsselt und speichert urlaub.mp4 ('));
      expect(zeile[1], '1 / 3');
      expect(zeile[2], contains('ausstehend'));
    });

    test('beim Abgleich die zuletzt geprüfte Datei', () {
      final zeile = backupZeile(
        de,
        BackupProgress(
          2,
          3,
          currentFile: 'berg.jpg',
          schritt: Sicherungsschritt.abgleichen,
        ),
      ).split('\n');
      expect(zeile, [de.backupSchrittAbgleichen, '2 / 3 — berg.jpg']);
    });

    test('ohne Schritt wie bisher (Sicherung von Hand)', () {
      expect(
        backupZeile(de, BackupProgress(1, 2, currentFile: 'strand.jpg')),
        '1 / 2 — strand.jpg',
      );
    });
  });

  testWidgets('die Anzeige erscheint mit dem Lauf und meldet sein Ende', (
    tester,
  ) async {
    final lauf = ValueNotifier<BackupProgress?>(null);
    addTearDown(lauf.dispose);
    var beendet = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: BackupLaufAnzeige(lauf: lauf, beendet: () => beendet++),
        ),
      ),
    );
    expect(find.text(de.backupLaufTitel), findsNothing);

    lauf.value = BackupProgress(0, 0, schritt: Sicherungsschritt.datenbank);
    await tester.pump();
    expect(find.text(de.backupLaufTitel), findsOneWidget);
    expect(find.text(de.backupSchrittDatenbank), findsOneWidget);
    expect(beendet, 0);

    lauf.value = null;
    await tester.pump();
    expect(find.text(de.backupLaufTitel), findsNothing);
    expect(beendet, 1);
  });
}
