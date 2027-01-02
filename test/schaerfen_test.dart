import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/model_catalog.dart';
import 'package:kern/services/modell_halter.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations_de.dart';
import 'package:photo_vault/screens/restore_queue_screen.dart';
import 'package:photo_vault/services/hochskalieren.dart';
import 'package:photo_vault/services/hochskalieren_ablegen.dart';
import 'package:photo_vault/services/modelltexte.dart';
import 'package:photo_vault/services/restore_queue_service.dart';
import 'package:photo_vault/services/restore_service.dart';

/// KI-Schärfen (#616): ein eigener Auftrag in der Warteschlange der
/// Restaurierung, mit eigenem Modell, dessen Ergebnis als Variante neben
/// dem Original liegt. Das Modell ist hier ein Ersatz, der die Vorlage
/// unverändert zurückgibt; das echte Netz lief in keinem Test.
void main() {
  test('die Kennung: ein Hochskalieren ohne Faktor für ältere Fassungen', () {
    final id = schaerfAuftragsId();
    expect(istSchaerfauftrag(id), isTrue);
    expect(istHochskalierauftrag(id), isTrue);
    expect(hochskalierfaktor(id), isNull);
    expect(istSchaerfauftrag(hochskalierAuftragsId(2)), isFalse);
    expect(schaerfName('IMG_0042.CR3'), 'IMG_0042 (deblur).jpg');
    expect(schaerfName('a/b.heic'), 'a_b (deblur).jpg');
  });

  test('Ein- und Ausgabe heissen, wie die Sitzung sie meldet', () {
    expect(eingabename(const ['image']), 'image');
    expect(eingabename(const []), 'input');
    expect(ausgabename(const ['output']), 'output');
    expect(ausgabename(const ['a', 'b']), 'output');
  });

  test('jede Kachel hat für das Modell mindestens 384 px je Kante', () {
    // Sonst bricht der Export ab (siehe Schaerfdienst.mindestkante).
    expect(Schaerfdienst.mindestkante, 384);
    final schmal = img.Image(width: 368, height: 480)
      ..clear(img.ColorRgb8(10, 20, 30));
    final aufgefuellt = fuelleAuf(
      schmal,
      16,
      mindestkante: Schaerfdienst.mindestkante,
    );
    expect((aufgefuellt.width, aufgefuellt.height), (384, 480));
    final klein = fuelleAuf(
      img.Image(width: 300, height: 200),
      16,
      mindestkante: 384,
    );
    expect((klein.width, klein.height), (384, 384));
    // Aufgefüllt mit den Randpixeln, nicht mit Schwarz.
    expect(aufgefuellt.getPixel(383, 479).b, 30);
    final gross = img.Image(width: 512, height: 400);
    expect(identical(fuelleAuf(gross, 16, mindestkante: 384), gross), isTrue);
  });

  test('das Modell steht im Katalog, festgelegt auf einen Commit', () {
    final e = ModelCatalog.all.singleWhere(
      (m) => m.id == 'deblur_nafnet_opencv',
    );
    final f = e.files.single;
    expect(f.fileName, Schaerfdienst.datei);
    expect(
      f.url,
      contains('/resolve/f1f255116cdb628a311d2b5749871189a4639d84/'),
    );
    expect(f.sha256, hasLength(64));
    final t = AppTexteDe();
    expect(modellTitel(t, e.id), t.modellSchaerfenTitel);
    expect(modellLizenz(t, e.id), contains('MIT'));
  });

  group('in der Warteschlange', () {
    late Directory temp;
    late AppDatabase db;
    late StoragePaths paths;
    late ImportService importe;
    late _Schaerfer modell;
    late _Warteschlange queue;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('pv_schaerfen_');
      db = AppDatabase(NativeDatabase.memory());
      paths = await StoragePaths.forTesting(
        Directory(p.join(temp.path, 'library')),
      );
      importe = ImportService(
        db,
        paths,
        bildwerkzeuge: const KeineBildwerkzeuge(),
      );
      modell = _Schaerfer();
      queue = _Warteschlange(db, paths)
        ..schaerfHalter = ModellHalter<Schaerfdienst>(
          name: 'Ersatzmodell',
          installiert: true,
          laden: () async => modell,
          entsorgen: (_) async {},
        )
        ..hochskaliertAblegen = (ablage) => legeHochskaliertAb(
          db: db,
          paths: paths,
          importe: importe,
          ablage: ablage,
        );
    });

    tearDown(() async {
      await queue.beende();
      await db.close();
      await temp.delete(recursive: true);
    });

    Future<AssetData> foto() async {
      final bild = img.Image(width: 40, height: 30);
      img.fill(bild, color: img.ColorRgb8(30, 120, 200));
      final f = File(p.join(temp.path, 'IMG_0042.jpg'))
        ..writeAsBytesSync(img.encodeJpg(bild));
      final r = await importe.importFile(f.path);
      return (await db.assetById(r.assetId!))!;
    }

    Future<RestoreJobData> auftrag(String id) async {
      for (var i = 0; i < 500 && queue.isProcessing; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      return (await db.watchRestoreJobs().first).singleWhere((j) => j.id == id);
    }

    test(
      'schärft und legt „(deblur)“ als Variante neben das Original',
      () async {
        final original = await foto();
        queue.vorlage = paths.absolute(original.relativePath).readAsBytesSync();

        final id = await queue.schaerfen(original.id);
        expect(istSchaerfauftrag(id), isTrue);

        final job = await auftrag(id);
        expect(job.status, 'done', reason: '${job.errorMessage}');
        expect(modell.laeufe, 1);
        final jetzt = (await db.assetById(original.id))!;
        final mitglieder = await db.assetsInStack(jetzt.stackId!);
        final neu = mitglieder.singleWhere((m) => m.id != original.id);
        expect(neu.originalFileName, 'IMG_0042 (deblur).jpg');
        expect((neu.widthPx, neu.heightPx), (40, 30));
        expect(jetzt.isStackCover, isTrue, reason: 'das Original bleibt vorn');
        expect((await ergebnisDesAuftrags(db, job))?.id, neu.id);

        final t = AppTexteDe();
        expect(
          restaurierungsbandText(t, [job.copyWith(status: 'running')]),
          startsWith(t.schaerfenAuftrag),
        );
      },
    );

    test('nicht doppelt, abbrechbar; ohne Modell nicht verfügbar', () async {
      final original = await foto();
      queue.vorlage = paths.absolute(original.relativePath).readAsBytesSync();
      modell.halten = true;

      final erst = await queue.schaerfen(original.id);
      await modell.begonnen.future;
      expect(await queue.schaerfen(original.id), erst);
      await queue.cancel(erst);
      expect((await auftrag(erst)).status, 'cancelled');

      queue.schaerfHalter = ModellHalter<Schaerfdienst>(
        name: 'fehlt',
        installiert: false,
        laden: () async => modell,
        entsorgen: (_) async {},
      );
      expect(
        () => queue.schaerfen(original.id),
        throwsA(isA<RestaurierungNichtVerfuegbar>()),
      );
    });
  });
}

class _Warteschlange extends RestoreQueueService {
  _Warteschlange(super.db, super.paths);

  Uint8List? vorlage;

  @override
  Future<Uint8List?> entwickeltesJpeg(AssetData asset) async => vorlage;
}

/// Ein „Modell“, das die Vorlage unverändert zurückgibt – ohne ONNX.
class _Schaerfer implements Schaerfdienst {
  var laeufe = 0;
  final begonnen = Completer<void>();

  /// Hält den Lauf an, bis er abgebrochen wird.
  bool halten = false;

  @override
  Restaurierungslauf starteJpeg(
    Uint8List quelle, {
    int quality = 92,
    void Function(int done, int total)? onProgress,
  }) {
    laeufe++;
    if (!begonnen.isCompleted) begonnen.complete();
    final lauf = _Lauf();
    if (!halten) {
      onProgress?.call(1, 1);
      lauf.fertig.complete(quelle);
    }
    return lauf;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Lauf implements Restaurierungslauf {
  final fertig = Completer<Uint8List?>();

  @override
  Future<Uint8List?> get ergebnis => fertig.future;

  @override
  void abbrechen() {
    if (!fertig.isCompleted) fertig.complete(null);
  }

  @override
  void fortsetzen() {}

  @override
  void pausieren() {}
}
