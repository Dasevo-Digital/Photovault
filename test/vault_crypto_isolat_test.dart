import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/vault_crypto.dart';

/// **Ver- und Entschlüsseln ganzer Dateien lief im Isolat der Oberfläche
/// (#649).**
///
/// `AesGcm` aus `cryptography` rechnet in reinem Dart, rund 20 MiB/s – etwa
/// 50 ms am Stück je Block von 1 MiB. Verschlüsselte Sicherung, Sperren,
/// das Ansehen gesperrter Videos und die Prüfung der Sicherung liefen
/// damit im selben Faden, in dem gezeichnet wird: ein Bild je 50 ms, ein
/// gesperrtes Video von 1 GB zu öffnen fast eine Minute zäh.
///
/// Jetzt rechnet ein eigenes Isolat. Geprüft wird, dass es wirklich
/// woanders rechnet, dass Format und Fehler gleich bleiben und dass alte
/// Dateien lesbar sind.
void main() {
  late Directory tmp;
  late SecretKey key;
  const blockGroesse = 1 << 20;
  const rahmen = 4 + 12 + 16;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('pv_crypto_isolat_');
    key = await AesGcm.with256bits().newSecretKey();
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  File datei(String name, [List<int>? inhalt]) {
    final f = File(p.join(tmp.path, name));
    if (inhalt != null) f.writeAsBytesSync(inhalt);
    return f;
  }

  test('die Datei wächst, während das aufrufende Isolat steht', () async {
    // Das aufrufende Isolat rechnet gleich nichts anderes als Warten – im
    // Kreis, ohne die Ereignisschleife zu bedienen. Rechnete die
    // Verschlüsselung hier, käme sie in dieser Zeit keinen Block weiter.
    final inhalt = Uint8List(12 << 20);
    for (var i = 0; i < inhalt.length; i += 4096) {
      inhalt[i] = i ~/ 4096 % 251;
    }
    final klar = datei('gross.bin', inhalt);
    final ver = datei('gross.pve');
    final fertig = VaultCrypto.encryptFile(klar, ver, key);

    // Bis die Zieldatei angelegt ist, darf die Schleife laufen.
    while (!ver.existsSync()) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    final vorher = ver.lengthSync();
    final uhr = Stopwatch()..start();
    var jetzt = vorher;
    while (jetzt < vorher + 4 * (blockGroesse + rahmen) &&
        uhr.elapsed < const Duration(seconds: 60)) {
      jetzt = ver.lengthSync();
    }
    expect(
      jetzt - vorher,
      greaterThanOrEqualTo(4 * (blockGroesse + rahmen)),
      reason: 'im aufrufenden Isolat käme in dieser Zeit kein Block dazu',
    );

    await fertig;
    final zurueck = datei('gross_zurueck.bin');
    await VaultCrypto.decryptFile(ver, zurueck, key);
    expect(zurueck.readAsBytesSync(), inhalt);
  });

  test('das Format bleibt: von Hand gelesen wie vorher', () async {
    // PVE3, wie es vor dem Umzug ins Isolat geschrieben wurde: Kopf,
    // Dateikennung, Blöcke mit Format, Kennung und Nummer als
    // Zusatzdaten, ein leerer Abschluss.
    final inhalt = List<int>.generate(blockGroesse + 5, (i) => i % 241);
    final ver = datei('format.pve');
    await VaultCrypto.encryptFile(datei('format.bin', inhalt), ver, key);

    final roh = ver.readAsBytesSync();
    expect(roh.sublist(0, 4), [0x50, 0x56, 0x45, 0x33]);
    final kennung = roh.sublist(4, 36);
    final cipher = AesGcm.with256bits();
    final klar = <int>[];
    var pos = 36;
    for (var nummer = 0; ; nummer++) {
      final laenge = ByteData.sublistView(
        roh,
        pos,
        pos + 4,
      ).getUint32(0, Endian.big);
      final nonce = roh.sublist(pos + 4, pos + 16);
      final text = roh.sublist(pos + 16, pos + 16 + laenge);
      final mac = roh.sublist(pos + 16 + laenge, pos + 32 + laenge);
      pos += 32 + laenge;
      final aad = [
        0x50, 0x56, 0x45, 0x33, ...kennung, //
        ...(ByteData(8)..setUint64(0, nummer)).buffer.asUint8List(),
      ];
      klar.addAll(
        await cipher.decrypt(
          SecretBox(text, nonce: nonce, mac: Mac(mac)),
          secretKey: key,
          aad: aad,
        ),
      );
      if (laenge == 0) break;
    }
    expect(pos, roh.length, reason: 'nichts hinter dem Abschluss');
    expect(klar, inhalt);
  });

  test('von Hand geschriebenes PVE3 bleibt lesbar', () async {
    // Die Gegenrichtung: eine Datei, die nicht aus dem Isolat stammt.
    final cipher = AesGcm.with256bits();
    final kennung = List<int>.generate(32, (i) => 200 - i);
    final inhalt = List<int>.generate(blockGroesse + 9, (i) => i % 239);
    final aus = <int>[0x50, 0x56, 0x45, 0x33, ...kennung];
    var nummer = 0;
    Future<void> block(List<int> teil) async {
      final n = cipher.newNonce();
      final box = await cipher.encrypt(
        teil,
        secretKey: key,
        nonce: n,
        aad: [
          0x50, 0x56, 0x45, 0x33, ...kennung, //
          ...(ByteData(8)..setUint64(0, nummer++)).buffer.asUint8List(),
        ],
      );
      aus
        ..addAll((ByteData(4)..setUint32(0, teil.length)).buffer.asUint8List())
        ..addAll(n)
        ..addAll(box.cipherText)
        ..addAll(box.mac.bytes);
    }

    await block(inhalt.sublist(0, blockGroesse));
    await block(inhalt.sublist(blockGroesse));
    await block(const []);
    final ver = datei('hand.pve', aus);

    final zurueck = datei('hand_zurueck.bin');
    await VaultCrypto.decryptFile(ver, zurueck, key);
    expect(zurueck.readAsBytesSync(), inhalt);
    expect(
      await VaultCrypto.decryptFileToBytes(ver, key, hoechstens: 2 << 20),
      inhalt,
    );
    await VaultCrypto.pruefeDatei(ver, key);
  });

  test('Fehler kommen mit ihrem Typ aus dem Isolat', () async {
    final ver = datei('fehler.pve');
    final inhalt = List<int>.generate(3000, (i) => i % 7);
    await VaultCrypto.encryptFile(datei('fehler.bin', inhalt), ver, key);
    final anderer = await AesGcm.with256bits().newSecretKey();

    // Ein falscher Schlüssel: dieselbe Ausnahme wie vorher, und keine
    // Teilkopie im Klartext bleibt liegen.
    final ziel = datei('fehler_zurueck.bin');
    await expectLater(
      VaultCrypto.decryptFile(ver, ziel, anderer),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
    expect(ziel.existsSync(), isFalse);
    await expectLater(
      VaultCrypto.pruefeDatei(ver, anderer),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );

    // Die Prüfsumme der Quelle und die Grenze beim Lesen in den Speicher.
    await expectLater(
      VaultCrypto.encryptFile(
        datei('fehler.bin'),
        datei('fehler2.pve'),
        key,
        erwartetePruefsumme: 'falsch',
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          'pv_vault_quellpruefsumme',
        ),
      ),
    );
    await expectLater(
      VaultCrypto.decryptFileToBytes(ver, key, hoechstens: 100),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          'pv_vault_zu_gross',
        ),
      ),
    );

    // Eine fehlende Datei: der Fehler des Dateisystems.
    await expectLater(
      VaultCrypto.decryptFile(datei('gibtsnicht.pve'), datei('x'), key),
      throwsA(isA<FileSystemException>()),
    );
  });
}
