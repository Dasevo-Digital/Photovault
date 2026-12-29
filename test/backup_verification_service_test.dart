import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/services/backup_verification_service.dart';
import 'package:photo_vault/services/vault_crypto.dart';

void main() {
  late Directory temp;

  setUp(
    () => temp = Directory.systemTemp.createTempSync('pv_backup_pruefung_'),
  );
  tearDown(() => temp.deleteSync(recursive: true));

  Future<File> schreibeManifest(Directory backup, List<int> bytes) async {
    final checksum = sha256.convert(bytes).toString();
    final datei = File(p.join(backup.path, 'originals', '2026', '01', 'a.jpg'));
    await datei.parent.create(recursive: true);
    await datei.writeAsBytes(bytes);
    await File(p.join(backup.path, 'metadata.json')).writeAsString(
      jsonEncode({
        'assets': [
          {
            'checksum': checksum,
            'originalFileName': 'a.jpg',
            'backupRelativePath': 'originals/2026/01/a.jpg',
          },
        ],
      }),
    );
    return datei;
  }

  test(
    'prueft ein vollständiges Klartext-Backup auch vom Zielordner aus',
    () async {
      final ziel = Directory(p.join(temp.path, 'ziel'))..createSync();
      final backup = Directory(p.join(ziel.path, 'PhotoVault-Backup'))
        ..createSync();
      await schreibeManifest(backup, [1, 2, 3, 4]);

      final fortschritt = await BackupPruefdienst().pruefe(ziel.path).toList();
      final ende = fortschritt.last;
      expect(ende.erfolgreich, isTrue);
      expect(ende.gueltig, 1);
    },
  );

  test('meldet eine manipulierte Originaldatei als beschädigt', () async {
    final backup = Directory(p.join(temp.path, 'PhotoVault-Backup'))
      ..createSync();
    final datei = await schreibeManifest(backup, [1, 2, 3, 4]);
    await datei.writeAsBytes([9, 9, 9, 9]);

    final ende = (await BackupPruefdienst().pruefe(backup.path).toList()).last;
    expect(ende.erfolgreich, isFalse);
    expect(ende.beschaedigt, 1);
  });

  group('#751: Manifestpfade aus der Sicherung heraus', () {
    // Draussen liegt eine Datei mit genau der Prüfsumme aus dem Manifest;
    // in der Sicherung fehlt sie. Gültig darf das nie heissen.
    Future<Directory> sicherungMit(String Function(String) ort) async {
      final draussen = File(p.join(temp.path, 'original.jpg'))
        ..writeAsBytesSync([1, 2, 3, 4]);
      final backup = Directory(p.join(temp.path, 'a', 'PhotoVault-Backup'))
        ..createSync(recursive: true);
      Directory(p.join(backup.path, 'originals')).createSync();
      await File(p.join(backup.path, 'metadata.json')).writeAsString(
        jsonEncode({
          'assets': [
            {
              'checksum': sha256.convert([1, 2, 3, 4]).toString(),
              'originalFileName': 'a.jpg',
              'backupRelativePath': ort(draussen.path),
            },
          ],
        }),
      );
      return backup;
    }

    Future<void> erwarteBeschaedigt(Directory backup) async {
      final ende =
          (await BackupPruefdienst().pruefe(backup.path).toList()).last;
      expect(ende.erfolgreich, isFalse);
      expect(ende.gueltig, 0);
      expect(ende.beschaedigt, 1);
    }

    test('mit ..', () async {
      await erwarteBeschaedigt(
        await sicherungMit((_) => 'originals/../../../original.jpg'),
      );
    });

    test('mit Rückwärtsschrägstrichen', () async {
      await erwarteBeschaedigt(
        await sicherungMit((_) => r'originals\..\..\..\original.jpg'),
      );
    });

    test('mit absolutem Pfad', () async {
      await erwarteBeschaedigt(await sicherungMit((pfad) => pfad));
    });

    test('über eine Verknüpfung', () async {
      final backup = await sicherungMit((_) => 'originals/a.jpg');
      Link(
        p.join(backup.path, 'originals', 'a.jpg'),
      ).createSync(p.join(temp.path, 'original.jpg'));
      await erwarteBeschaedigt(backup);
    }, skip: Platform.isWindows ? 'Verknüpfungen brauchen Rechte' : false);
  });

  test('entschlüsselt verschlüsselte Backups nur für die Prüfung', () async {
    final backup = Directory(p.join(temp.path, 'PhotoVault-Backup'))
      ..createSync();
    const passphrase = 'korrektes-passwort';
    final schluessel = await VaultCrypto.createMasterKey(passphrase);
    final bytes = [7, 8, 9, 10];
    final checksum = sha256.convert(bytes).toString();
    final klartext = File(p.join(temp.path, 'klar.jpg'))
      ..writeAsBytesSync(bytes);
    final daten = Directory(p.join(backup.path, VerschluesselteNamen.ordner))
      ..createSync();
    final verschluesselt = File(
      p.join(
        daten.path,
        await VerschluesselteNamen.fuerPruefsumme(
          checksum,
          schluessel.masterKey,
        ),
      ),
    );
    await VaultCrypto.encryptFile(
      klartext,
      verschluesselt,
      schluessel.masterKey,
    );

    final metaKlar = File(p.join(temp.path, 'metadata.json'))
      ..writeAsStringSync(
        jsonEncode({
          'assets': [
            {'checksum': checksum, 'originalFileName': 'a.jpg'},
          ],
        }),
      );
    await VaultCrypto.encryptFile(
      metaKlar,
      File(p.join(backup.path, 'metadata.json')),
      schluessel.masterKey,
    );
    await File(p.join(backup.path, 'vault.key')).writeAsString(
      jsonEncode({
        'kdfSalt': base64Encode(schluessel.kdfSalt),
        'nonce': base64Encode(schluessel.nonce),
        'wrapped': base64Encode(schluessel.wrapped),
      }),
    );

    final ende =
        (await BackupPruefdienst()
                .pruefe(backup.path, passphrase: passphrase)
                .toList())
            .last;
    expect(ende.erfolgreich, isTrue);
    expect(ende.gueltig, 1);
  });
  // SIC-061: Die Gründe standen als feste deutsche Sätze in einer
  // FormatException und gingen so in die Oberfläche, auch in die englische.
  group('ein Ordner ohne taugliches Dateiverzeichnis', () {
    Future<Object?> fehlerFuer(Directory ordner) async {
      try {
        await BackupPruefdienst().pruefe(ordner.path).drain<void>();
      } catch (e) {
        return e;
      }
      return null;
    }

    Directory ordner(String name, [String? metadaten]) {
      final o = Directory(p.join(temp.path, name))..createSync();
      if (metadaten != null) {
        File(p.join(o.path, 'metadata.json')).writeAsStringSync(metadaten);
      }
      return o;
    }

    test('fehlt', () async {
      expect(
        await fehlerFuer(ordner('leer')),
        isA<BackupManifestFehler>().having(
          (f) => f.problem,
          'problem',
          Manifestproblem.fehlt,
        ),
      );
    });

    test('kein Objekt oder kein JSON', () async {
      for (final (name, inhalt) in [('liste', '[]'), ('kaputt', '{nicht')]) {
        expect(
          await fehlerFuer(ordner(name, inhalt)),
          isA<BackupManifestFehler>().having(
            (f) => f.problem,
            'problem',
            Manifestproblem.unlesbar,
          ),
          reason: name,
        );
      }
    });

    test('ohne Dateien', () async {
      expect(
        await fehlerFuer(ordner('ohne', '{"assets": []}')),
        isA<BackupManifestFehler>().having(
          (f) => f.problem,
          'problem',
          Manifestproblem.leer,
        ),
      );
    });
  });

  // SIC-065: Eine falsche Passphrase kam als roher
  // SecretBoxAuthenticationError in der Oberfläche an.
  test('eine falsche Passphrase meldet sich als PassphraseFalsch', () async {
    final backup = Directory(p.join(temp.path, 'PhotoVault-Backup'))
      ..createSync();
    final schluessel = await VaultCrypto.createMasterKey('richtig-genug');
    await File(p.join(backup.path, 'vault.key')).writeAsString(
      jsonEncode({
        'kdfSalt': base64Encode(schluessel.kdfSalt),
        'nonce': base64Encode(schluessel.nonce),
        'wrapped': base64Encode(schluessel.wrapped),
      }),
    );
    await expectLater(
      BackupPruefdienst()
          .pruefe(backup.path, passphrase: 'falsch-genug')
          .drain<void>(),
      throwsA(isA<PassphraseFalsch>()),
    );
  });
}
