import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/pruefsumme.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

/// Bytes ohne Ordnung, schnell erzeugt (kein JPEG-Kopf, kein Muster, das
/// ein Leser für etwas halten könnte).
Uint8List _bytes(int laenge, {int saat = 1}) {
  final woerter = Uint32List((laenge + 3) ~/ 4);
  var x = saat * 2654435761 + 1;
  for (var i = 0; i < woerter.length; i++) {
    x = (x * 1664525 + 1013904223) & 0xffffffff;
    woerter[i] = x;
  }
  return Uint8List.sublistView(woerter.buffer.asUint8List(), 0, laenge);
}

String _sha(List<int> bytes) => sha256.convert(bytes).toString();

/// Wie viel Zeit [arbeit] **diesem** Isolat abverlangt.
///
/// Ein Zähler füllt daneben jede freie Lücke in Scheiben von einer
/// Millisekunde; was davon an der Wanduhr fehlt, hat die Arbeit hier
/// gerechnet. Auf dieses Mass kommt es an: `sha256.bind` gibt zwischen
/// zwei Lesehäppchen ab, eine einzelne lange Pause entsteht nie – aber die
/// Rechenzeit fehlt der Oberfläche trotzdem, Häppchen für Häppchen.
Future<(T, Duration)> _belegung<T>(Future<T> Function() arbeit) async {
  var fertig = false;
  var frei = Duration.zero;
  final wand = Stopwatch()..start();
  final ergebnis = arbeit().whenComplete(() => fertig = true);
  while (!fertig) {
    final scheibe = Stopwatch()..start();
    while (scheibe.elapsedMicroseconds < 1000) {}
    frei += scheibe.elapsed;
    await Future<void>.delayed(Duration.zero);
  }
  wand.stop();
  return (await ergebnis, wand.elapsed - frei);
}

/// #536: SHA-256 stand an über vierzig Stellen als
/// `sha256.bind(datei.openRead())` – gerechnet in dem Isolat, das fragte,
/// am Rechner meist dem der Oberfläche. Der Import las dazu jede Datei
/// zweimal ganz: vor dem Kopieren die Quelle, danach die Kopie.
void main() {
  late Directory ordner;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_pruefsumme_');
  });
  tearDown(() {
    // Ein Test macht `originals/` schreibgeschützt.
    if (Platform.isMacOS || Platform.isLinux) {
      Process.runSync('chmod', ['-R', 'u+w', ordner.path]);
    }
    ordner.deleteSync(recursive: true);
  });

  group('der Helfer', () {
    test('rechnet dasselbe wie sha256 – Datei, Bytes, Kopie', () async {
      for (final laenge in [
        0,
        1,
        4095,
        pruefsummeImIsolatAb,
        (1 << 20) * 2 + 17,
      ]) {
        final bytes = _bytes(laenge, saat: laenge);
        final quelle = File(p.join(ordner.path, 'q$laenge'))
          ..writeAsBytesSync(bytes);
        final erwartet = _sha(bytes);
        expect(
          await pruefsummeDerDatei(quelle.path),
          erwartet,
          reason: '$laenge',
        );
        expect(await pruefsummeHier(quelle.path), erwartet, reason: '$laenge');
        expect(await pruefsummeDerBytes(bytes), erwartet, reason: '$laenge');

        // Ein längeres Ziel wird ersetzt, nicht nur überschrieben.
        final ziel = File(p.join(ordner.path, 'z$laenge'))
          ..writeAsBytesSync(_bytes(laenge + 5000, saat: 99));
        expect(
          await kopiereMitPruefsumme(
            quelle.path,
            ziel.path,
            festschreiben: laenge.isOdd,
          ),
          erwartet,
          reason: '$laenge',
        );
        expect(ziel.readAsBytesSync(), orderedEquals(bytes), reason: '$laenge');
      }
    });

    test('ein Schreibfehler kommt beim Aufrufer an', () async {
      final quelle = File(p.join(ordner.path, 'q'))
        ..writeAsBytesSync(_bytes(1000));
      await expectLater(
        kopiereMitPruefsumme(
          quelle.path,
          p.join(ordner.path, 'gibt', 'es', 'nicht'),
        ),
        throwsA(isA<FileSystemException>()),
      );
      await expectLater(
        pruefsummeDerDatei(p.join(ordner.path, 'fehlt')),
        throwsA(isA<FileSystemException>()),
      );
    });
  });

  group('der Import', () {
    late AppDatabase db;
    late StoragePaths pfade;
    late ImportService importe;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      pfade = await StoragePaths.forTesting(
        Directory(p.join(ordner.path, 'bibliothek')),
      );
      importe = ImportService(db, pfade);
    });
    tearDown(() => db.close());

    File quelle(String name, List<int> bytes) =>
        File(p.join(ordner.path, name))..writeAsBytesSync(bytes);

    Future<void> vorhanden(String id, String summe, int groesse) =>
        db.insertAsset(
          AssetsCompanion.insert(
            id: id,
            relativePath: 'originals/$id.jpg',
            originalFileName: '$id.jpg',
            type: 'IMAGE',
            checksum: summe,
            fileCreatedAt: DateTime(2020),
            importedAt: DateTime(2020),
            fileSizeBytes: Value(groesse),
          ),
        );

    List<FileSystemEntity> originale() => pfade.originalsDir.existsSync()
        ? pfade.originalsDir
              .listSync(recursive: true)
              .whereType<File>()
              .toList()
        : const [];

    /// Ab hier scheitert jeder Versuch, ein Original abzulegen. Ein Import,
    /// der dann noch als Dublette endet, hat vor dem Kopieren entschieden.
    void originaleSperren() {
      pfade.originalsDir.createSync(recursive: true);
      Process.runSync('chmod', ['a-w', pfade.originalsDir.path]);
    }

    test(
      'eine neue Datei: richtige Prüfsumme, gleiche Bytes, gleiche Zeit',
      () async {
        final bytes = _bytes(300000);
        final q = quelle('neu.jpg', bytes);
        final zeit = DateTime(2021, 4, 5, 6, 7, 8);
        q.setLastModifiedSync(zeit);
        final r = await importe.importFile(q.path);
        expect(r.outcome, ImportOutcome.imported, reason: '${r.error}');
        final a = (await db.assetById(r.assetId!))!;
        expect(a.checksum, _sha(bytes));
        expect(a.fileSizeBytes, bytes.length);
        final ziel = pfade.absolute(a.relativePath);
        expect(ziel.readAsBytesSync(), orderedEquals(bytes));
        expect(ziel.lastModifiedSync(), zeit);
      },
    );

    test('die Angaben kommen aus der Kopie, das Datum auch aus dem Namen und '
        'der Dateizeit', () async {
      // Ohne angesagte Angaben liest der Import aus einer Kopie unter einem
      // Zwischennamen; Name und Dateizeit müssen trotzdem die der Quelle
      // sein.
      final mitNamen = quelle('IMG_20190312_081502.jpg', _bytes(1000));
      final r1 = await importe.importFile(mitNamen.path);
      final a1 = (await db.assetById(r1.assetId!))!;
      expect(a1.fileCreatedAt, DateTime(2019, 3, 12, 8, 15, 2));
      expect(a1.datumGeschaetzt, isFalse);
      expect(a1.relativePath, startsWith('originals/2019/03/'));

      final ohne = quelle('ohne.jpg', _bytes(1001));
      ohne.setLastModifiedSync(DateTime(2017, 6, 5, 4, 3, 2));
      final r2 = await importe.importFile(ohne.path);
      final a2 = (await db.assetById(r2.assetId!))!;
      expect(a2.fileCreatedAt, DateTime(2017, 6, 5, 4, 3, 2));
      expect(a2.datumGeschaetzt, isTrue);
      expect(a2.relativePath, startsWith('originals/2017/06/'));
      // Vom Zwischennamen bleibt nichts.
      expect([
        for (final f in originale()) p.basename(f.path),
      ], unorderedEquals(['${a1.id}.jpg', '${a2.id}.jpg']));
    });

    test('eine Dublette fällt vor dem Kopieren auf', () async {
      final bytes = _bytes(200000);
      await vorhanden('alt', _sha(bytes), bytes.length);
      originaleSperren();
      final r = await importe.importFile(quelle('doppelt.jpg', bytes).path);
      expect(r.outcome, ImportOutcome.duplicateSkipped, reason: '${r.error}');
    }, skip: Platform.isWindows ? 'chmod' : null);

    test('auch, wenn die Grösse der vorhandenen unbekannt ist', () async {
      final bytes = _bytes(200000);
      await vorhanden('alt', _sha(bytes), 0);
      originaleSperren();
      final r = await importe.importFile(quelle('doppelt.jpg', bytes).path);
      expect(r.outcome, ImportOutcome.duplicateSkipped, reason: '${r.error}');
    }, skip: Platform.isWindows ? 'chmod' : null);

    test('auch mit angesagter Prüfsumme', () async {
      final bytes = _bytes(200000);
      await vorhanden('alt', _sha(bytes), bytes.length);
      originaleSperren();
      final q = quelle('doppelt.jpg', bytes);
      final r = await importe.importFile(
        q.path,
        erwartetePruefsumme: _sha(bytes),
      );
      expect(r.outcome, ImportOutcome.duplicateSkipped, reason: '${r.error}');
      // Angesagt war eine Dublette, die Datei ist aber eine andere.
      q.writeAsBytesSync(_bytes(200000, saat: 7));
      final anders = await importe.importFile(
        q.path,
        erwartetePruefsumme: _sha(bytes),
      );
      expect(anders.outcome, ImportOutcome.failed);
      expect(anders.error, 'pv_import_quelle_geaendert');
    }, skip: Platform.isWindows ? 'chmod' : null);

    test('gleich gross, anderer Inhalt: wird eingelesen', () async {
      final bytes = _bytes(200000);
      await vorhanden('alt', _sha(_bytes(200000, saat: 5)), bytes.length);
      final r = await importe.importFile(quelle('neu.jpg', bytes).path);
      expect(r.outcome, ImportOutcome.imported, reason: '${r.error}');
      expect((await db.assetById(r.assetId!))!.checksum, _sha(bytes));
    });

    test('eine Dublette mit falscher Grösse in der Datenbank fällt nach dem '
        'Kopieren auf und hinterlässt nichts', () async {
      final bytes = _bytes(200000);
      await vorhanden('alt', _sha(bytes), 12345);
      final r = await importe.importFile(quelle('doppelt.jpg', bytes).path);
      expect(r.outcome, ImportOutcome.duplicateSkipped, reason: '${r.error}');
      expect(originale(), isEmpty);
      expect(await db.select(db.assets).get(), hasLength(1));
    });

    test('was kopiert wurde, muss die angesagte Prüfsumme tragen', () async {
      final bytes = _bytes(200000);
      final r = await importe.importFile(
        quelle('neu.jpg', bytes).path,
        erwartetePruefsumme: _sha(_bytes(200000, saat: 3)),
      );
      expect(r.outcome, ImportOutcome.failed);
      expect(r.error, 'pv_import_quelle_geaendert');
      expect(originale(), isEmpty);
      expect(await db.select(db.assets).get(), isEmpty);
    });

    test('hasht nicht auf dem Isolat, das ihn aufruft', () async {
      final bytes = _bytes(48 << 20);
      final q = quelle('gross.jpg', bytes);
      // Was EIN Durchgang durch die Datei hier kostet – sonst bewiese eine
      // kleine Belegung nichts.
      final (_, einmal) = await _belegung(
        () async => (await sha256.bind(q.openRead()).first).toString(),
      );
      final (r, belegt) = await _belegung(() => importe.importFile(q.path));
      expect(r.outcome, ImportOutcome.imported, reason: '${r.error}');
      // Bis #536 zwei Durchgänge hier: Quelle und Kopie, also gut das
      // Doppelte. Unter einem Durchgang heisst: Hier wird nicht gehasht.
      // Die Grenze lag bei der Hälfte; der Linux-Rechner der CI brauchte
      // für den Rest des Imports (Datenbank, Angaben) aber 64 %.
      expect(
        belegt,
        lessThan(einmal * 0.9),
        reason:
            'ein Durchgang ${einmal.inMilliseconds} ms, der Import belegte '
            '${belegt.inMilliseconds} ms',
      );
      // ignore: avoid_print
      print(
        'Import 48 MB: belegt ${belegt.inMilliseconds} ms auf dem Aufrufer '
        '(ein Hash-Durchgang dort: ${einmal.inMilliseconds} ms)',
      );
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}
