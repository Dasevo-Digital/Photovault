import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Schritt 107 (#722, #723): Regeln können archivieren, die Zeitleiste
/// kann Empfangenes ausblenden, und was beim Aufräumen behalten wurde, hat
/// eine eigene Tabelle. Bestehende Regeln archivieren nicht, die Zeitleiste
/// zeigt weiter alles, behalten ist noch nichts.
void main() {
  late Directory temp;
  late File datei;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_schema107_');
    datei = File('${temp.path}/library.sqlite');
  });
  tearDown(() => temp.delete(recursive: true));

  test('106 auf 107: die Spalten kommen dazu, bestehende Regeln bleiben, '
      'wie sie waren', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    await vorher.upsertAutomationRule(
      AutomationRulesCompanion.insert(
        id: 'r1',
        name: 'Italien',
        triggerType: 'dateiname',
        aiTagTerm: const Value('rom'),
        autoFavorite: const Value(true),
      ),
    );
    await vorher.setzeZeitleisteMitTagen(true);
    await vorher.close();

    // Zurück auf 106: ohne die neuen Spalten.
    final roh = sqlite.sqlite3.open(datei.path);
    roh.execute('ALTER TABLE automation_rules DROP COLUMN auto_archive');
    roh.execute(
      'ALTER TABLE app_settings DROP COLUMN zeitleiste_ohne_empfangene',
    );
    roh.execute('DROP TABLE aufraeum_behalten');
    roh.execute('PRAGMA user_version = 106');
    roh.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    expect(await db.select(db.aufraeumBehalten).get(), isEmpty);
    final r1 = (await db.allAutomationRules()).single;
    expect(r1.autoArchive, isNull);
    expect((r1.name, r1.aiTagTerm, r1.autoFavorite), ('Italien', 'rom', true));
    expect(await db.zeitleisteOhneEmpfangeneWert(), isFalse);
    expect(await db.zeitleisteMitTagenWert(), isTrue);
    expect(
      (await db.customSelect('PRAGMA user_version').getSingle())
          .data
          .values
          .single,
      db.schemaVersion,
    );

    // Beides lässt sich setzen und wiederfinden.
    await db.fuehreAus(
      RegelSpeichern(
        AutomationRulesCompanion.insert(
          id: 'r1',
          name: 'Italien',
          triggerType: 'dateiname',
          aiTagTerm: const Value('rom'),
          autoArchive: const Value(true),
        ),
      ),
    );
    expect((await db.allAutomationRules()).single.autoArchive, isTrue);
    await db.setzeZeitleisteOhneEmpfangene(true);
    expect(await db.zeitleisteOhneEmpfangeneWert(), isTrue);
    await db.fuehreAus(AufraeumenBehalten(['a1'], 'unscharf'));
    expect(
      (await db.select(db.aufraeumBehalten).getSingle()).liste,
      'unscharf',
    );
  });

  test('der Schritt ist wiederholbar', () async {
    final db = AppDatabase(NativeDatabase(datei));
    await db.allAutomationRules();
    await db.close();
    final roh = sqlite.sqlite3.open(datei.path);
    roh.execute('PRAGMA user_version = 106');
    roh.close();
    final wieder = AppDatabase(NativeDatabase(datei));
    addTearDown(wieder.close);
    expect(await wieder.allAutomationRules(), isEmpty);
  });
}
