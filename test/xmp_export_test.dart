import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:kern/db/database.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/services/export_service.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/services/xmp_reader.dart';
import 'package:xml/xml.dart';

/// Prüft die drei Schreib-Orte für XMP-Sidecars (siehe xmp_writer.dart):
/// Bulk-Werkzeug (LibraryState.writeXmpSidecars), Export (ExportService)
/// und unverschlüsseltes Backup (BackupService) – insbesondere, dass
/// gesperrte Assets bzw. verschlüsselte Backups korrekt ausgeschlossen
/// werden (siehe AppDatabase.assetsForXmpExport).
void main() {
  late Directory tempRoot;
  late AppDatabase db;
  late StoragePaths paths;
  late ImportService import;
  var nextByte = 0;

  setUp(() async {
    tempRoot = Directory.systemTemp.createTempSync('photo_vault_xmp_test_');
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(
      Directory(p.join(tempRoot.path, 'library')),
    );
    import = ImportService(db, paths);
  });

  tearDown(() async {
    await db.close();
    tempRoot.deleteSync(recursive: true);
  });

  Future<AssetData> importPhoto(String name) async {
    final incoming = Directory(p.join(tempRoot.path, 'incoming'))
      ..createSync(recursive: true);
    final file = File(p.join(incoming.path, name))
      ..writeAsBytesSync([1, 2, 3, nextByte++]);
    final result = await import.importFile(file.path);
    expect(result.outcome, ImportOutcome.imported);
    return (await db.assetById(result.assetId!))!;
  }

  group('LibraryState.writeXmpSidecars (Bulk-Werkzeug)', () {
    late LibraryState library;

    setUp(() {
      library = LibraryState()
        ..db = db
        ..paths = paths;
    });

    group('mit Server (#346)', () {
      setUp(() {
        library.verbindung = Verbindungsdatei(
          server: Uri.parse('http://127.0.0.1:9'),
          konto: 'erika',
          geraet: 'Rechner',
          token: 'probe',
        );
      });

      test(
        'schreibt in den gewählten Ordner, unter dem Namen des Fotos',
        () async {
          await importPhoto('IMG_7.jpg');
          final ziel = Directory(p.join(tempRoot.path, 'ziel'))..createSync();
          await library
              .writeXmpSidecars(
                wieDarktable: true,
                ordnerWaehlen: () async => ziel.path,
              )
              .drain<void>();
          expect(File(p.join(ziel.path, 'IMG_7.jpg.xmp')).existsSync(), isTrue);
        },
      );

      test('ohne Ordner gibt es keinen Platz dafür', () async {
        await expectLater(
          library.writeXmpSidecars().drain<void>(),
          throwsStateError,
        );
      });

      test('abgebrochene Ordnerwahl schreibt nichts', () async {
        await importPhoto('IMG_8.jpg');
        await library
            .writeXmpSidecars(ordnerWaehlen: () async => null)
            .drain<void>();
      });
    });

    test(
      'schreibt eine .xmp-Datei neben jedes (nicht gesperrte) Original',
      () async {
        final a = await importPhoto('a.jpg');
        await db.setRating(a.id, 5);
        await db.tagAsset(a.id, 'urlaub');

        await library.writeXmpSidecars().drain<void>();

        final sidecar = paths.absolute(paths.xmpSidecarPath(a.relativePath));
        expect(await sidecar.exists(), isTrue);
        final doc = XmlDocument.parse(await sidecar.readAsString());
        expect(
          doc
              .findAllElements('rdf:Description')
              .single
              .getAttribute('xmp:Rating'),
          '5',
        );
      },
    );

    group('fremde Beilagen (#532)', () {
      String darktableVorlage() => File(
        p.join('test', 'fixtures', 'xmp', 'darktable_cr3.xmp'),
      ).readAsStringSync();

      test('wie darktable: Bearbeitung bleibt, Sterne kommen hinein', () async {
        final a = await importPhoto('IMG_1234.jpg');
        await db.setRating(a.id, 4);
        final beilage = paths.absolute(
          paths.xmpSidecarPathDarktable(a.relativePath),
        )..writeAsStringSync(darktableVorlage());

        final meldungen = await library
            .writeXmpSidecars(wieDarktable: true)
            .toList();

        final inhalt = beilage.readAsStringSync();
        expect(inhalt, contains('darktable:operation="filmicrgb"'));
        expect(inhalt, contains('darktable:history_end="3"'));
        expect(
          XmlDocument.parse(inhalt)
              .findAllElements('rdf:Description')
              .single
              .getAttribute('xmp:Rating'),
          '4',
        );
        expect(meldungen.last.getan, 1);
      });

      test('unlesbare Beilage bleibt unangetastet und wird gezählt', () async {
        final a = await importPhoto('a.jpg');
        await importPhoto('b.jpg');
        await db.setRating(a.id, 2);
        final kaputt = paths.absolute(paths.xmpSidecarPath(a.relativePath))
          ..writeAsStringSync('<x:xmpmeta><rdf:RDF');

        final meldungen = await library.writeXmpSidecars().toList();

        expect(kaputt.readAsStringSync(), '<x:xmpmeta><rdf:RDF');
        expect(meldungen.last.total, 2);
        expect(meldungen.last.getan, 1);
      });

      test('im Ordner bekommt auch das zweite Foto gleichen Namens seine '
          'Beilage', () async {
        library.verbindung = Verbindungsdatei(
          server: Uri.parse('http://127.0.0.1:9'),
          konto: 'erika',
          geraet: 'Rechner',
          token: 'probe',
        );
        final erstes = await importPhoto('IMG_0001.jpg');
        final zweites = await importPhoto('IMG_0001.JPG');
        await db.setDescription(erstes.id, 'erstes');
        await db.setDescription(zweites.id, 'zweites');
        final ziel = Directory(p.join(tempRoot.path, 'ziel'))..createSync();

        final meldungen = await library
            .writeXmpSidecars(ordnerWaehlen: () async => ziel.path)
            .toList();

        final namen = ziel.listSync().map((f) => p.basename(f.path)).toList()
          ..sort();
        expect(namen, ['IMG_0001 (1).xmp', 'IMG_0001.xmp']);
        final texte = {
          for (final n in namen)
            parseXmpContent(
              File(p.join(ziel.path, n)).readAsStringSync(),
            )!.description,
        };
        expect(texte, {'erstes', 'zweites'});
        expect(meldungen.last.getan, 2);
      });
    });

    test(
      'überspringt gesperrte Assets (kein Klartext-Sidecar neben verschlüsseltem Original)',
      () async {
        final locked = await importPhoto('locked.jpg');
        await db.setAssetsLocked([locked.id], true);

        await library.writeXmpSidecars().drain<void>();

        final sidecar = paths.absolute(
          paths.xmpSidecarPath(locked.relativePath),
        );
        expect(await sidecar.exists(), isFalse);
      },
    );
  });

  group('ExportService.exportAsset', () {
    test('legt eine .xmp-Sidecar-Datei neben die exportierte Datei', () async {
      final a = await importPhoto('urlaub.jpg');
      await db.setDescription(a.id, 'Am Strand');
      await db.tagAsset(a.id, 'strand');

      final exporter = ExportService(
        paths,
        library: LibraryState()
          ..db = db
          ..paths = paths,
      );
      final destination = Directory(p.join(tempRoot.path, 'export'))
        ..createSync();
      final exportedName = await exporter.exportAsset(a, destination.path);

      final sidecar = File(
        p.join(destination.path, p.setExtension(exportedName, '.xmp')),
      );
      expect(await sidecar.exists(), isTrue);
      final doc = XmlDocument.parse(await sidecar.readAsString());
      final tags = doc
          .findAllElements('dc:subject')
          .single
          .findAllElements('rdf:li')
          .map((e) => e.innerText);
      expect(tags, ['strand']);
    });

    test('zwei Fotos, deren Namen nur die Endung trennt, behalten beide '
        'ihre Beilage (#532)', () async {
      final raw = await importPhoto('IMG_0001.CR3');
      final jpg = await importPhoto('IMG_0001.JPG');
      await db.setDescription(raw.id, 'RAW');
      await db.setDescription(jpg.id, 'JPEG');
      final exporter = ExportService(
        paths,
        library: LibraryState()
          ..db = db
          ..paths = paths,
      );
      final ziel = Directory(p.join(tempRoot.path, 'export'))..createSync();

      final erster = await exporter.exportAsset(
        (await db.assetById(raw.id))!,
        ziel.path,
      );
      final zweiter = await exporter.exportAsset(
        (await db.assetById(jpg.id))!,
        ziel.path,
      );

      expect(erster, 'IMG_0001.CR3');
      // Die Datei selbst wäre frei gewesen – ihre Beilage nicht.
      expect(zweiter, 'IMG_0001 (1).JPG');
      String beschreibung(String name) => parseXmpContent(
        File(
          p.join(ziel.path, p.setExtension(name, '.xmp')),
        ).readAsStringSync(),
      )!.description!;
      expect(beschreibung(erster), 'RAW');
      expect(beschreibung(zweiter), 'JPEG');
    });

    test('eine fremde Beilage im Zielordner bleibt, wie sie ist', () async {
      final a = await importPhoto('IMG_0002.jpg');
      final ziel = Directory(p.join(tempRoot.path, 'export'))..createSync();
      final fremd = File(p.join(ziel.path, 'IMG_0002.xmp'))
        ..writeAsStringSync('fremd');

      final name = await ExportService(paths).exportAsset(a, ziel.path);

      expect(name, 'IMG_0002 (1).jpg');
      expect(fremd.readAsStringSync(), 'fremd');
      expect(File(p.join(ziel.path, 'IMG_0002 (1).xmp')).existsSync(), isTrue);
    });

    test(
      'exportiert auch für gesperrte Assets eine Sidecar-Datei (Nutzer hat Export aktiv angestoßen)',
      () async {
        final a = await importPhoto('geheim.jpg');
        await db.setAssetsLocked([a.id], true);
        final locked = (await db.assetById(a.id))!;

        // Ohne `library:` (kein Entschlüsseln nötig, da die Originaldatei im
        // Test-Setup ohnehin nicht tatsächlich verschlüsselt wird) – die
        // Sidecar-Erzeugung selbst hängt nicht am Sperrstatus.
        final exporter = ExportService(paths);
        final destination = Directory(p.join(tempRoot.path, 'export'))
          ..createSync();
        final exportedName = await exporter.exportAsset(
          locked,
          destination.path,
        );

        final sidecar = File(
          p.join(destination.path, p.setExtension(exportedName, '.xmp')),
        );
        expect(await sidecar.exists(), isTrue);
      },
    );
  });

  group('BackupService.performBackup', () {
    test('schreibt Sidecars bei einem unverschlüsselten Backup', () async {
      final a = await importPhoto('a.jpg');
      await db.setRating(a.id, 3);
      final backup = BackupService(db, paths);
      final destination = Directory(p.join(tempRoot.path, 'backup_target'));

      await backup.performBackup(destination.path).drain<void>();

      final backupRoot = p.join(destination.path, 'PhotoVault-Backup');
      final copiedOriginal = File(p.join(backupRoot, a.relativePath));
      expect(await copiedOriginal.exists(), isTrue);
      final sidecar = File(p.setExtension(copiedOriginal.path, '.xmp'));
      expect(await sidecar.exists(), isTrue);
    });

    test('schreibt KEINE Sidecars bei einem verschlüsselten Backup', () async {
      await importPhoto('a.jpg');
      final backup = BackupService(db, paths);
      final destination = Directory(p.join(tempRoot.path, 'backup_target'));

      // Die genaue Herkunft des Schlüssels (Passphrase-Ableitung) spielt
      // hier keine Rolle – ein beliebiger 32-Byte-Schlüssel genügt, um den
      // verschlüsselten Zweig auszulösen.
      final key = SecretKey(List<int>.generate(32, (i) => i));
      await backup
          .performBackup(destination.path, encryptionKey: key)
          .drain<void>();

      // Verschlüsselte Backups liegen flach unter data/ mit abgeleiteten
      // Namen (siehe VerschluesselteNamen) – deshalb nicht mehr über den
      // ursprünglichen relativen Pfad gesucht, sondern über den Ordner.
      final backupRoot = Directory(
        p.join(destination.path, 'PhotoVault-Backup'),
      );
      final alleDateien = backupRoot
          .listSync(recursive: true)
          .whereType<File>()
          .toList();

      expect(
        alleDateien.where((f) => p.dirname(f.path).endsWith('data')),
        hasLength(1),
        reason: 'die verschlüsselte Datei muss vorhanden sein',
      );
      // Der eigentliche Zweck dieses Tests: nirgends ein Klartext-Sidecar,
      // das die Vertraulichkeit der Verschlüsselung unterlaufen würde.
      expect(alleDateien.where((f) => f.path.endsWith('.xmp')), isEmpty);
    });
  });
}
