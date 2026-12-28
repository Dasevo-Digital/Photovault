import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/fotoritual.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Schritt 109 (#725): Ein Album kann ein Fotoritual tragen. Bestehende
/// Alben bekommen keines – sie bleiben gewöhnliche Alben –, und ein
/// zweiter Lauf des Schritts stört nicht.
void main() {
  late Directory temp;
  late File datei;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pv_schema109_');
    datei = File('${temp.path}/library.sqlite');
  });
  tearDown(() => temp.delete(recursive: true));

  Future<void> zurueckVor109() async {
    final roh = sqlite.sqlite3.open(datei.path);
    roh.execute('ALTER TABLE albums DROP COLUMN ritual');
    roh.execute('PRAGMA user_version = 108');
    roh.close();
  }

  test('auf 109: die Spalte kommt dazu, bestehende Alben bleiben, '
      'wie sie waren', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    await vorher.fuehreAus(AlbumAnlegen('al1', 'Garten', DateTime(2026, 7, 1)));
    await vorher.fuehreAus(const AlbumBeschreibungSetzen('al1', 'Jede Woche'));
    await vorher.close();

    await zurueckVor109();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    final album = (await db.albumMitKennung('al1'))!;
    expect(album.ritual, isNull);
    expect((album.name, album.beschreibung), ('Garten', 'Jede Woche'));
    expect(
      (await db.customSelect('PRAGMA user_version').getSingle())
          .data
          .values
          .single,
      db.schemaVersion,
    );

    // Die Spalte lässt sich beschreiben und wiederfinden.
    final r = Fotoritual.jaehrlich(9, 1, stunde: 8, minute: 0);
    await db.fuehreAus(AlbumRitualSetzen('al1', r));
    expect(Fotoritual.aus((await db.albumMitKennung('al1'))!.ritual), r);
  });

  test('ist die Spalte schon da, läuft der Schritt trotzdem durch', () async {
    final vorher = AppDatabase(NativeDatabase(datei));
    await vorher.fuehreAus(AlbumAnlegen('al1', 'Garten', DateTime(2026, 7, 1)));
    await vorher.fuehreAus(
      AlbumRitualSetzen(
        'al1',
        Fotoritual.woechentlich([7], stunde: 10, minute: 0),
      ),
    );
    await vorher.close();

    // Auf 108 gestempelt, die Spalte aber noch da (ein abgebrochener
    // Lauf, eine Bibliothek aus einem Zweig mit anderer Zählung).
    final roh = sqlite.sqlite3.open(datei.path);
    roh.execute('PRAGMA user_version = 108');
    roh.close();

    final db = AppDatabase(NativeDatabase(datei));
    addTearDown(db.close);
    expect(
      Fotoritual.aus((await db.albumMitKennung('al1'))!.ritual),
      Fotoritual.woechentlich([7], stunde: 10, minute: 0),
    );
  });
}
