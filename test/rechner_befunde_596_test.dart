import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/backup_service.dart';
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/kachelvorrat.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test(
    'ein Werkzeug, das hängt, wird nach der Grenze beendet (#596)',
    () async {
      if (Platform.isWindows) return;
      final uhr = Stopwatch()..start();
      final r = await DesktopImageTools.laufeBegrenzt('sleep', [
        '5',
      ], grenze: const Duration(milliseconds: 300));
      expect(r, isNull);
      expect(uhr.elapsed, lessThan(const Duration(seconds: 3)));
      final ok = await DesktopImageTools.laufeBegrenzt(
        'printf',
        ['abc'],
        grenze: const Duration(seconds: 10),
        binaer: true,
      );
      expect(ok!.exitCode, 0);
      expect(ok.stdout, [97, 98, 99]);
    },
  );

  test('der Kachelvorrat bleibt unter der Grenze (#596)', () {
    const land = (sued: 47.0, west: 6.0, nord: 55.0, ost: 15.0);
    const dorf = (sued: 50.0, west: 8.0, nord: 50.01, ost: 8.01);
    final bis = vorratBisBegrenzt([land], von: 3, bis: 16);
    expect(bis, lessThan(16));
    expect(
      kachelListe([land], von: 3, bis: bis).length,
      lessThanOrEqualTo(vorratHoechstensKacheln),
    );
    expect(vorratBisBegrenzt([dorf], von: 3, bis: 16), 16);
    expect(vorratBisBegrenzt([land], von: 3, bis: 16, hoechstens: 1), 3);
  });

  test(
    'verwaiste Schnappschüsse der Datenbank gehen, frische bleiben (#596)',
    () async {
      final ordner = await Directory.systemTemp.createTemp('pv_schnapp_');
      addTearDown(() => ordner.delete(recursive: true));
      final alt = File(p.join(ordner.path, '${schnappschussVorsatz}alt.sqlite'))
        ..writeAsStringSync('x');
      alt.setLastModifiedSync(DateTime.now().subtract(const Duration(days: 1)));
      final frisch = File(
        p.join(ordner.path, '${schnappschussVorsatz}frisch.sqlite'),
      )..writeAsStringSync('x');
      final fremd = File(p.join(ordner.path, 'andere.sqlite'))
        ..writeAsStringSync('x');
      fremd.setLastModifiedSync(DateTime(2020));
      await raeumeVerwaisteSchnappschuesseAuf(ordner: ordner);
      expect(alt.existsSync(), isFalse);
      expect(frisch.existsSync(), isTrue);
      expect(fremd.existsSync(), isTrue);
    },
  );

  test('mehr gesperrte Fotos, als SQLite Platzhalter nimmt (#596)', () async {
    final ordner = await Directory.systemTemp.createTemp('pv_gesperrt_');
    addTearDown(() => ordner.delete(recursive: true));
    final pfad = p.join(ordner.path, 'schnappschuss.sqlite');
    final db = sqlite3.open(pfad)
      ..execute('CREATE TABLE assets (id TEXT PRIMARY KEY, is_locked INT)')
      ..execute('CREATE TABLE faces (id TEXT, asset_id TEXT)')
      ..execute('BEGIN');
    final a = db.prepare('INSERT INTO assets VALUES (?, ?)');
    final f = db.prepare('INSERT INTO faces VALUES (?, ?)');
    for (var i = 0; i < 33000; i++) {
      a.execute(['g$i', 1]);
      f.execute(['f$i', 'g$i']);
    }
    a.execute(['frei', 0]);
    f.execute(['ff', 'frei']);
    db
      ..execute('COMMIT')
      ..close();
    entferneGesperrteAus(pfad);
    final nachher = sqlite3.open(pfad);
    addTearDown(nachher.close);
    expect(nachher.select('SELECT id FROM assets').map((z) => z['id']), [
      'frei',
    ]);
    expect(
      nachher.select('SELECT asset_id FROM faces').map((z) => z['asset_id']),
      ['frei'],
    );
  });

  test('Pfade je Kennung und die Kennungen der Tiersuche (#596)', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    for (var i = 0; i < 5; i++) {
      await db.insertAsset(
        AssetsCompanion.insert(
          id: 'a$i',
          originalFileName: 'a$i.jpg',
          relativePath: 'originals/a$i.jpg',
          checksum: 'c$i',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2025, 1, 1 + i),
          importedAt: DateTime(2026),
        ),
      );
    }
    expect(await db.pfadeJeKennung(), {
      for (var i = 0; i < 5; i++) 'a$i': 'originals/a$i.jpg',
    });
    final alle = await db.aufnahmenFuerTiersuche();
    final kennungen = await db.kennungenFuerTiersuche();
    expect(kennungen, [for (final k in alle) k.asset.id]);
    expect(kennungen, ['a4', 'a3', 'a2', 'a1', 'a0'], reason: 'jüngste zuerst');
    final seite = await db.aufnahmenFuerTiersuche(nur: kennungen.sublist(1));
    expect([for (final k in seite) k.asset.id], kennungen.sublist(1));
  });
}
