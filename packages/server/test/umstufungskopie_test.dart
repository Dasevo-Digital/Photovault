import 'dart:io';

import 'package:kern/db/database.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

/// Die Bibliotheken des Servers bekommen vor dem Umstufen dieselbe geprüfte
/// Kopie wie die App (#789), obwohl sie ihre Verbindung anders einrichten
/// (WAL, Lesepool).
void main() {
  late Directory ordner;
  late File datei;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_server_kopie_');
    datei = File('${ordner.path}/library.sqlite');
  });
  tearDown(() => ordner.delete(recursive: true));

  void roh(String sql) {
    final db = sqlite3.open(datei.path);
    db.execute(sql);
    db.close();
  }

  int nummer(File f) {
    final db = sqlite3.open(f.path, mode: OpenMode.readOnly);
    try {
      return db.select('PRAGMA user_version').single.values.single as int;
    } finally {
      db.close();
    }
  }

  test('eine Bibliothek auf 108 wird erst kopiert, dann umgestuft', () async {
    final b = await Bibliothek.oeffne(ordner);
    await b.db.fuehreAus(AlbumAnlegen('al1', 'Garten', DateTime(2026, 7, 1)));
    await b.schliesse();
    // Eine echte Datei auf 108 (vor Schritt 109, #725).
    roh('ALTER TABLE albums DROP COLUMN ritual');
    roh('PRAGMA user_version = 108');

    final wieder = await Bibliothek.oeffne(ordner);
    addTearDown(wieder.schliesse);

    final kopie = File('${ordner.path}/library.vor-108.sqlite');
    expect(kopie.existsSync(), isTrue);
    expect(nummer(kopie), 108);
    final k = sqlite3.open(kopie.path, mode: OpenMode.readOnly);
    addTearDown(k.close);
    expect(k.select('PRAGMA integrity_check').single.values.single, 'ok');
    expect(k.select('SELECT name FROM albums').single['name'], 'Garten');
    expect(nummer(datei), AppDatabase.aktuelleSchemaVersion);
    expect(Umstufungskopie.merker(datei).existsSync(), isFalse);
  });

  test('scheitert die Kopie, öffnet der Server die Bibliothek nicht', () async {
    final b = await Bibliothek.oeffne(ordner);
    await b.schliesse();
    roh('ALTER TABLE albums DROP COLUMN ritual');
    roh('PRAGMA user_version = 108');
    Directory('${ordner.path}/library.vor-108.sqlite.pv-teil').createSync();

    await expectLater(
      Bibliothek.oeffne(ordner),
      throwsA(isA<UmstufungOhneKopie>()),
    );
    expect(nummer(datei), 108);
  });
}
