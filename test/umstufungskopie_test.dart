import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Vor dem Umstufen eine geprüfte Kopie der Bibliothek (#789).
///
/// Die alte Stufe entsteht aus einer heutigen Datei, wie im Test zu
/// Schritt 109: Spalte weg, Nummer zurück.
void main() {
  late Directory dir;
  late File datei;
  final aktuell = AppDatabase.aktuelleSchemaVersion;

  int nummer(File f) {
    final roh = sqlite.sqlite3.open(f.path, mode: sqlite.OpenMode.readOnly);
    try {
      return roh.select('PRAGMA user_version').single.values.single as int;
    } finally {
      roh.close();
    }
  }

  String befund(File f) {
    final roh = sqlite.sqlite3.open(f.path, mode: sqlite.OpenMode.readOnly);
    try {
      return roh.select('PRAGMA integrity_check').single.values.single
          as String;
    } finally {
      roh.close();
    }
  }

  List<String> alben(File f) {
    final roh = sqlite.sqlite3.open(f.path, mode: sqlite.OpenMode.readOnly);
    try {
      return [
        for (final z in roh.select('SELECT name FROM albums ORDER BY name'))
          z['name'] as String,
      ];
    } finally {
      roh.close();
    }
  }

  void roh(String sql) {
    final db = sqlite.sqlite3.open(datei.path);
    db.execute(sql);
    db.close();
  }

  Future<void> legeAn() async {
    final db = AppDatabase(NativeDatabase(datei));
    await db.fuehreAus(AlbumAnlegen('al1', 'Garten', DateTime(2026, 7, 1)));
    await db.close();
  }

  /// Eine echte Datei auf Schema 108 (vor Schritt 109, #725).
  Future<void> auf108() async {
    await legeAn();
    roh('ALTER TABLE albums DROP COLUMN ritual');
    roh('PRAGMA user_version = 108');
  }

  List<String> namen() => [
    for (final k in Umstufungskopie.vorhandene(datei))
      k.datei.uri.pathSegments.last,
  ];

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pv_umstufungskopie_');
    datei = File('${dir.path}/library.sqlite');
  });
  tearDown(() => dir.delete(recursive: true));

  test('Öffnen einer Bibliothek auf 108 legt library.vor-108.sqlite an, '
      'geprüft und mit ihren Daten', () async {
    await auf108();
    final gemeldet = <int>[];

    final db = await AppDatabase.open(
      dir,
      kopieVorUmstufung: true,
      beiKopie: gemeldet.add,
    );
    addTearDown(db.close);

    final kopie = File('${dir.path}/library.vor-108.sqlite');
    expect(kopie.existsSync(), isTrue);
    expect(nummer(kopie), 108);
    expect(befund(kopie), 'ok');
    expect(alben(kopie), ['Garten']);
    expect(gemeldet, [108]);
    // Die Bibliothek selbst ist umgestuft, der Merker weg, kein Rest.
    expect(nummer(datei), aktuell);
    expect(Umstufungskopie.merker(datei).existsSync(), isFalse);
    expect(
      dir.listSync().map((e) => e.uri.pathSegments.last),
      isNot(contains(endsWith('.pv-teil'))),
    );
  });

  test('auf aktuellem Schema entsteht keine Kopie', () async {
    await legeAn();
    final gemeldet = <int>[];

    final db = await AppDatabase.open(
      dir,
      kopieVorUmstufung: true,
      beiKopie: gemeldet.add,
    );
    await db.close();

    expect(namen(), isEmpty);
    expect(gemeldet, isEmpty);
  });

  test('eine neue Bibliothek bekommt keine Kopie', () async {
    final db = await AppDatabase.open(dir, kopieVorUmstufung: true);
    await db.close();
    expect(namen(), isEmpty);
  });

  test('ohne kopieVorUmstufung (Handy-App) stuft es ohne Kopie um', () async {
    await auf108();
    final db = await AppDatabase.open(dir);
    await db.close();
    expect(namen(), isEmpty);
    expect(nummer(datei), aktuell);
  });

  test('die dritte Umstufung räumt die älteste Kopie weg', () async {
    await legeAn();
    for (final stufe in [106, 107, 108]) {
      roh('PRAGMA user_version = $stufe');
      final k = await Umstufungskopie.sichere(datei, ziel: aktuell);
      expect(k!.path, endsWith('library.vor-$stufe.sqlite'));
      await Umstufungskopie.abgeschlossen(datei);
    }
    expect(namen(), ['library.vor-108.sqlite', 'library.vor-107.sqlite']);
  });

  test(
    'nach einer abgebrochenen Umstufung bleibt die Kopie von davor',
    () async {
      await auf108();
      await Umstufungskopie.sichere(datei, ziel: aktuell);
      // Die App endet mitten im Umbau: halb umgeschrieben, Nummer noch 108.
      roh("UPDATE albums SET name = 'halb umgebaut'");

      final gemeldet = <int>[];
      await Umstufungskopie.sichere(
        datei,
        ziel: aktuell,
        beiKopie: gemeldet.add,
      );
      final kopie = File('${dir.path}/library.vor-108.sqlite');
      expect(alben(kopie), ['Garten'], reason: 'nicht der Zwischenstand');
      expect(gemeldet, isEmpty);

      // Ist die Umstufung einmal durch, gilt eine spätere wieder neu.
      await Umstufungskopie.abgeschlossen(datei);
      await Umstufungskopie.sichere(datei, ziel: aktuell);
      expect(alben(kopie), ['halb umgebaut']);
    },
  );

  test(
    'scheitert die Kopie, bleibt die Bibliothek zu und unverändert',
    () async {
      await auf108();
      // Wo der Zwischenstand hin soll, steht ein Ordner: VACUUM INTO scheitert.
      Directory('${dir.path}/library.vor-108.sqlite.pv-teil').createSync();

      Object? fehler;
      try {
        await AppDatabase.open(dir, kopieVorUmstufung: true);
      } catch (e) {
        fehler = e;
      }
      expect(
        fehler,
        isA<UmstufungOhneKopie>()
            .having((e) => e.stufe, 'stufe', 108)
            .having((e) => e.ziel, 'ziel', aktuell),
      );
      expect('$fehler', startsWith(UmstufungOhneKopie.kennung));
      expect(nummer(datei), 108, reason: 'nicht umgestuft');
      expect(alben(datei), ['Garten']);
      expect(Umstufungskopie.merker(datei).existsSync(), isFalse);
      expect(File('${dir.path}/library.vor-108.sqlite').existsSync(), isFalse);

      // Auf ausdrücklichen Wunsch geht es ohne Kopie weiter.
      final db = await AppDatabase.open(dir);
      await db.close();
      expect(nummer(datei), aktuell);
    },
  );

  test(
    'eine neuere Bibliothek bekommt keine Kopie und bleibt abgewiesen',
    () async {
      await legeAn();
      roh('PRAGMA user_version = ${aktuell + 1}');
      await expectLater(
        AppDatabase.open(dir, kopieVorUmstufung: true),
        throwsA(predicate((e) => '$e'.contains(NeuereBibliothek.kennung))),
      );
      expect(namen(), isEmpty);
    },
  );

  group('vorige Fassung wiederherstellen', () {
    Future<void> umgestuftMitNeuem() async {
      await auf108();
      final db = await AppDatabase.open(dir, kopieVorUmstufung: true);
      await db.fuehreAus(AlbumAnlegen('al2', 'Neu', DateTime(2027, 1, 1)));
      await db.close();
    }

    test('holt den Stand vor dem Umstufen zurück und legt den jetzigen '
        'beiseite', () async {
      await umgestuftMitNeuem();

      expect(await Umstufungskopie.stelleWiederHer(datei), 108);

      expect(nummer(datei), 108);
      expect(befund(datei), 'ok');
      expect(alben(datei), ['Garten']);
      final beiseite = Umstufungskopie.beiseite(datei);
      expect(
        beiseite.uri.pathSegments.last,
        'library.vor-wiederherstellung.sqlite',
      );
      expect(nummer(beiseite), aktuell);
      expect(alben(beiseite), ['Garten', 'Neu']);
      // Die Kopie bleibt, Zwischenstände und Nebendateien nicht.
      expect(namen(), ['library.vor-108.sqlite']);
      final reste = dir.listSync().map((e) => e.uri.pathSegments.last);
      expect(reste, isNot(contains(endsWith('.pv-teil'))));
      for (final endung in ['-wal', '-shm', '-journal']) {
        expect(File('${datei.path}$endung').existsSync(), isFalse);
      }

      // Der nächste Start stuft wieder um.
      final db = await AppDatabase.open(dir, kopieVorUmstufung: true);
      await db.close();
      expect(nummer(datei), aktuell);
      expect(alben(datei), ['Garten']);

      // Vollständiges Löschen nimmt alles davon mit.
      await Umstufungskopie.loescheAlle(datei);
      expect(namen(), isEmpty);
      expect(beiseite.existsSync(), isFalse);
    });

    test('nach einer abgebrochenen Umstufung: zurückholen, Merker weg, '
        'neu umstufen', () async {
      await auf108();
      await Umstufungskopie.sichere(datei, ziel: aktuell);
      roh("UPDATE albums SET name = 'halb umgebaut'");
      expect(Umstufungskopie.merker(datei).existsSync(), isTrue);

      await Umstufungskopie.stelleWiederHer(datei);
      expect(Umstufungskopie.merker(datei).existsSync(), isFalse);
      expect(alben(datei), ['Garten']);
      expect(alben(Umstufungskopie.beiseite(datei)), ['halb umgebaut']);

      final db = await AppDatabase.open(dir, kopieVorUmstufung: true);
      await db.close();
      expect(nummer(datei), aktuell);
      expect(alben(datei), ['Garten']);
    });

    test('eine beschädigte Kopie wird nicht zurückgeholt', () async {
      await umgestuftMitNeuem();
      final kopie = File('${dir.path}/library.vor-108.sqlite');
      final bytes = kopie.readAsBytesSync();
      // Kopf bleibt, der Rest ist Müll.
      for (var i = 4096; i < bytes.length; i++) {
        bytes[i] = 0x5a;
      }
      kopie.writeAsBytesSync(bytes);

      await expectLater(
        Umstufungskopie.stelleWiederHer(datei),
        throwsA(isA<VorigeFassungNichtWiederhergestellt>()),
      );
      expect(nummer(datei), aktuell);
      expect(alben(datei), ['Garten', 'Neu']);
      expect(Umstufungskopie.beiseite(datei).existsSync(), isFalse);
    });

    test('ohne Kopie gibt es nichts wiederherzustellen', () async {
      await legeAn();
      await expectLater(
        Umstufungskopie.stelleWiederHer(datei),
        throwsA(isA<VorigeFassungNichtWiederhergestellt>()),
      );
      expect(alben(datei), ['Garten']);
    });
  });
}
