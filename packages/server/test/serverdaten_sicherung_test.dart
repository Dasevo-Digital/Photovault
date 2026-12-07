import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart' show SecretKey;
import 'package:kern/services/vault_crypto.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

/// Die Serverdaten in der Sicherung (#533): `server.sqlite` und
/// `server.schluessel` verschlüsselt mitsichern, prüfen und mit der
/// Passphrase zurückspielen.
void main() {
  const passphrase = 'eine lange passphrase';
  late Directory ordner;
  late Directory daten;
  late Directory nas;
  late Serverdatenbank sdb;
  late Tresorschluessel tresor;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Serversicherung sicherung;
  late List<int> tresorBytes;
  var jetzt = DateTime(2026, 12, 1, 3, 30);

  File serverDb() => File('${daten.path}/server.sqlite');
  File tresorDatei() => File('${daten.path}/server.schluessel');
  Directory serverdaten() =>
      Directory('${nas.path}/${Serverdatensicherung.ordnerName}');

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_serverdaten_');
    daten = Directory('${ordner.path}/daten')..createSync();
    nas = Directory('${ordner.path}/nas')..createSync();
    sdb = Serverdatenbank.oeffne(serverDb());
    tresor = Tresorschluessel.ladeOderLegeAn(tresorDatei());
    tresorBytes = tresorDatei().readAsBytesSync();
    konten = Kontodienst(
      sdb,
      tresor,
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
    );
    bibliotheken = Bibliotheken(
      wurzel: Directory('${ordner.path}/bibliotheken'),
      eingang: Directory('${ordner.path}/eingang'),
      ruhe: const Duration(hours: 1),
    );
    await konten.legeAn('erika', 'ein langes passwort');
    jetzt = DateTime(2026, 12, 1, 3, 30);
    sicherung = Serversicherung(
      daten: daten,
      ziel: nas,
      tresor: tresor,
      konten: konten,
      bibliotheken: bibliotheken,
      serverdatenbank: sdb.db,
      tresorDatei: tresorDatei(),
      uhr: () => jetzt,
    );
    await sicherung.einrichten(passphrase);
  });

  tearDown(() async {
    sicherung.beende();
    await bibliotheken.schliesseAlle();
    try {
      sdb.schliesse();
    } catch (_) {
      // In manchen Tests schon geschlossen.
    }
    await ordner.delete(recursive: true);
  });

  Future<SecretKey> hauptschluessel() async {
    final v =
        jsonDecode(File('${serverdaten().path}/vault.key').readAsStringSync())
            as Map;
    return VaultCrypto.unwrapMitPassphrase(
      passphrase,
      kdfSalt: base64.decode('${v['kdfSalt']}'),
      nonce: base64.decode('${v['nonce']}'),
      wrapped: base64.decode('${v['wrapped']}'),
    );
  }

  test('der nächtliche Lauf sichert server.sqlite und den Schlüssel '
      'verschlüsselt', () async {
    await sicherung.jetzt();
    final stand = await sicherung.stand();
    expect(stand['ok'], isTrue, reason: '${stand['fehler']}');
    expect(stand['serverdaten'], containsPair('konten', 1));
    final alle = await Serverdatensicherung.generationen(serverdaten());
    expect(alle, hasLength(1));
    final g = alle.single;
    final db = File('${g.ordner.path}/${Serverdatensicherung.datenbankName}');
    final schluessel = File(
      '${g.ordner.path}/${Serverdatensicherung.schluesselName}',
    );
    // Nichts im Klartext: weder der Name noch die Bytes des Schlüssels.
    expect(latin1.decode(db.readAsBytesSync()), isNot(contains('erika')));
    expect(
      base64.encode(schluessel.readAsBytesSync()),
      isNot(contains(base64.encode(tresorBytes))),
    );
    // Mit der Passphrase allein lesbar.
    final klar = File('${ordner.path}/klar.sqlite');
    await VaultCrypto.decryptFile(db, klar, await hauptschluessel());
    final kopie = sqlite3.open(klar.path);
    expect(kopie.select('SELECT name FROM konten').map((r) => r['name']), [
      'erika',
    ]);
    kopie.close();
    expect(
      await VaultCrypto.decryptFileToBytes(schluessel, await hauptschluessel()),
      tresorBytes,
    );
  });

  test('auch, was erst im WAL steht', () async {
    // Ohne Checkpoint steht die neue Zeile nur im WAL. Eine Kopie der
    // Datei allein hätte das Konto nicht.
    sdb.db.execute('PRAGMA wal_autocheckpoint = 0');
    await konten.legeAn('max', 'ein langes passwort');
    final roh = File('${ordner.path}/roh.sqlite');
    serverDb().copySync(roh.path);
    final rohDb = sqlite3.open(roh.path, mode: OpenMode.readOnly);
    List<Object?> namen() {
      try {
        return [
          for (final r in rohDb.select('SELECT name FROM konten')) r['name'],
        ];
      } on SqliteException {
        return const []; // Selbst die Tabelle steht erst im WAL.
      }
    }

    expect(namen(), isNot(contains('max')), reason: 'sonst prüfte er nichts');
    rohDb.close();

    await sicherung.jetzt();
    expect((await sicherung.stand())['serverdaten'], containsPair('konten', 2));
  });

  test('sieben Stände bleiben, Reste abgebrochener Läufe gehen', () async {
    for (var i = 0; i < 9; i++) {
      jetzt = jetzt.add(const Duration(days: 1));
      await sicherung.jetzt();
    }
    final g = Directory('${serverdaten().path}/generations');
    Directory('${g.path}/.abgebrochen').createSync();
    jetzt = jetzt.add(const Duration(days: 1));
    await sicherung.jetzt();
    final alle = await Serverdatensicherung.generationen(serverdaten());
    expect(alle, hasLength(Serverdatensicherung.behalten));
    expect(alle.first.angelegt, jetzt.toUtc());
    expect(g.listSync().length, Serverdatensicherung.behalten);
  });

  test('ein Fehler bei den Serverdaten macht den Lauf zum Fehler, die '
      'Bibliotheken laufen weiter', () async {
    tresorDatei().writeAsBytesSync([1, 2, 3]);
    await sicherung.jetzt();
    final stand = await sicherung.stand();
    expect(stand['ok'], isFalse);
    expect('${stand['fehler']}', contains('Serverdaten nicht gesichert'));
    expect((stand['konten']! as List).single, containsPair('konto', 'erika'));
  });

  group('zurückspielen', () {
    setUp(() async {
      await sicherung.jetzt();
      // Danach ändert sich alles: ein Konto mehr, ein anderer Schlüssel.
      await konten.legeAn('max', 'ein langes passwort');
      sdb.schliesse();
      tresorDatei().writeAsBytesSync(List.filled(32, 7));
      File('${daten.path}/aussensicherung.json').writeAsStringSync('{}');
    });

    test('erst nur prüfen, dann ausführen – der alte Stand bleibt '
        'beiseite', () async {
      final probe = await Serverdatensicherung.zurueckspielen(
        ordner: serverdaten(),
        passphrase: passphrase,
        daten: daten,
        jetzt: jetzt,
      );
      expect(probe.vorher, isNull);
      expect(tresorDatei().readAsBytesSync(), List.filled(32, 7));

      final r = await Serverdatensicherung.zurueckspielen(
        ordner: serverdaten(),
        passphrase: passphrase,
        daten: daten,
        jetzt: jetzt,
        ausfuehren: true,
      );
      expect(r.generation.konten, 1);
      expect(tresorDatei().readAsBytesSync(), tresorBytes);
      final zurueck = Serverdatenbank.oeffne(serverDb());
      final k = Kontodienst(zurueck, Tresorschluessel(tresorBytes));
      expect(k.alle().map((k) => k.name), ['erika']);
      zurueck.schliesse();

      // Der bisherige Stand, vollständig und mit den alten Namen.
      final vorher = r.vorher!;
      expect(File('${vorher.path}/server.schluessel').readAsBytesSync(), [
        for (var i = 0; i < 32; i++) 7,
      ]);
      final alt = Serverdatenbank.oeffne(File('${vorher.path}/server.sqlite'));
      expect(
        alt.db
            .select('SELECT name FROM konten ORDER BY name')
            .map((r) => r['name']),
        ['erika', 'max'],
      );
      alt.schliesse();
      // Mit einem anderen Schlüssel ist die Aussensicherung nicht lesbar.
      expect(r.aussensicherungNeu, isTrue);
      expect(File('${daten.path}/aussensicherung.json').existsSync(), isFalse);
      expect(File('${vorher.path}/aussensicherung.json').existsSync(), isTrue);

      // Die nächtliche Sicherung läuft ohne neues Einrichten weiter.
      final weiter = Serversicherung(
        daten: daten,
        ziel: nas,
        tresor: Tresorschluessel(tresorBytes),
        konten: k,
        bibliotheken: bibliotheken,
        uhr: () => jetzt,
      );
      expect(weiter.eingerichtet, isTrue);
      expect(await weiter.stufe(), Sicherungsstufe.ok);
      final s =
          jsonDecode(
                File(
                  '${daten.path}/sicherung-schluessel.json',
                ).readAsStringSync(),
              )
              as Map;
      expect(
        await Tresorschluessel(tresorBytes).entschluessele('${s['server']}'),
        await (await hauptschluessel()).extractBytes(),
      );
    });

    test('mit falscher Passphrase ändert sich nichts', () async {
      await expectLater(
        Serverdatensicherung.zurueckspielen(
          ordner: serverdaten(),
          passphrase: 'eine andere passphrase',
          daten: daten,
          jetzt: jetzt,
          ausfuehren: true,
        ),
        throwsA(isA<PassphraseFalsch>()),
      );
      expect(tresorDatei().readAsBytesSync(), List.filled(32, 7));
      expect(
        daten.listSync().where((e) => e.path.contains('vor-wiederherstellung')),
        isEmpty,
      );
    });

    test('ein beschädigter Stand wird nicht zurückgespielt', () async {
      final g = (await Serverdatensicherung.generationen(serverdaten())).single;
      final f = File('${g.ordner.path}/${Serverdatensicherung.datenbankName}');
      final b = f.readAsBytesSync();
      for (var i = b.length ~/ 2; i < b.length ~/ 2 + 8; i++) {
        b[i] ^= 0xff;
      }
      f.writeAsBytesSync(b);
      await expectLater(
        Serverdatensicherung.zurueckspielen(
          ordner: serverdaten(),
          passphrase: passphrase,
          daten: daten,
          jetzt: jetzt,
          ausfuehren: true,
        ),
        throwsStateError,
      );
      expect(tresorDatei().readAsBytesSync(), List.filled(32, 7));
      expect(Directory('${daten.path}/tmp').listSync(), isEmpty);
    });

    test('ein Stand eines neueren Servers wird abgewiesen', () async {
      final g = (await Serverdatensicherung.generationen(serverdaten())).single;
      final j = File('${g.ordner.path}/generation.json');
      final m = jsonDecode(j.readAsStringSync()) as Map;
      j.writeAsStringSync(
        jsonEncode({...m, 'schema': Serverdatenbank.schema + 1}),
      );
      await expectLater(
        Serverdatensicherung.zurueckspielen(
          ordner: serverdaten(),
          passphrase: passphrase,
          daten: daten,
          jetzt: jetzt,
          ausfuehren: true,
        ),
        throwsStateError,
      );
    });

    test('ein bestimmter Stand, und der Ordner wird auch vom Ziel aus '
        'gefunden', () async {
      expect(Serverdatensicherung.finde(nas)?.path, serverdaten().path);
      expect(
        Serverdatensicherung.finde(serverdaten())?.path,
        serverdaten().path,
      );
      expect(Serverdatensicherung.finde(daten), isNull);
      await expectLater(
        Serverdatensicherung.zurueckspielen(
          ordner: serverdaten(),
          passphrase: passphrase,
          daten: daten,
          jetzt: jetzt,
          generation: 'gibt-es-nicht',
        ),
        throwsArgumentError,
      );
    });
  });

  test('die Laufsperre sieht einen anderen Prozess', () async {
    final skript = File('${ordner.path}/halte.dart')
      ..writeAsStringSync('''
import 'dart:io';
Future<void> main(List<String> a) async {
  final f = await File(a.first).open(mode: FileMode.append);
  await f.lock(FileLock.exclusive);
  stdout.writeln('gesperrt');
  await stdin.first;
}
''');
    expect(await Laufsperre.gehalten(daten), isFalse);
    File('${daten.path}/server.lauf').createSync();
    final halter = await Process.start(Platform.resolvedExecutable, [
      skript.path,
      '${daten.path}/server.lauf',
    ]);
    try {
      await halter.stdout
          .transform(utf8.decoder)
          .firstWhere((z) => z.contains('gesperrt'));
      expect(await Laufsperre.gehalten(daten), isTrue);
    } finally {
      halter.kill();
      await halter.exitCode;
    }
    expect(await Laufsperre.gehalten(daten), isFalse);
  });
}
