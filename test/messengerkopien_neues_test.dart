import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/auswertung/kopienstapeln.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

/// Schreibt jede Abfrage mit.
class _Mitschnitt extends QueryInterceptor {
  final abfragen = <String>[];

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    abfragen.add(statement);
    return executor.runSelect(statement, args);
  }
}

/// Messenger-Kopien (#513) beim Öffnen: Seit #536 prüft der Lauf nur, was
/// seit dem Beginn des letzten Laufs dazukam oder eine neue Bildeinbettung
/// bekam. Die ganze Bibliothek nur beim ersten Mal und nach dem Umlegen
/// des Schalters. Vorher lief bei jedem Öffnen der volle Vergleich.
void main() {
  late Directory temp;
  late _Mitschnitt mitschnitt;
  late AppDatabase db;
  late StoragePaths pfade;

  setUp(() async {
    temp = Directory.systemTemp.createTempSync('pv_kopien_neu_');
    mitschnitt = _Mitschnitt();
    db = AppDatabase(NativeDatabase.memory().interceptWith(mitschnitt));
    pfade = await StoragePaths.forTesting(Directory(p.join(temp.path, 'lib')));
    await db.setzeFormateStapeln(true);
  });

  tearDown(() async {
    await db.close();
    temp.deleteSync(recursive: true);
  });

  img.Image muster(int n) {
    final bild = img.Image(width: 120, height: 160);
    for (var y = 0; y < 160; y++) {
      for (var x = 0; x < 120; x++) {
        final w =
            (0.5 * x / 120 +
                    0.3 * y / 160 +
                    0.2 * math.sin(x / (5 + n)) * math.cos(y / (7 + n)))
                .clamp(0.0, 1.0);
        bild.setPixelRgb(x, y, (w * 255).round(), 90, ((1 - w) * 200).round());
      }
    }
    return bild;
  }

  /// Paar [n] liegt auf eigenen Achsen: Seine Kopie ist nur ihrem Original
  /// ähnlich (0,96), allen anderen gar nicht.
  Float32List vektor(int n, {required bool kopie}) {
    final v = Float32List(32);
    v[2 * n] = kopie ? 0.96 : 1;
    if (kopie) v[2 * n + 1] = 0.28;
    return v;
  }

  final vorGestern = DateTime.now().subtract(const Duration(days: 2));

  /// Original oder Kopie von Paar [n], mit Miniatur und Einbettung. Ohne
  /// [neu] mit Import und Einbettung von vorgestern, mit [neu] von jetzt.
  Future<void> lege(int n, {required bool kopie, bool neu = false}) async {
    final id = kopie ? 'k$n' : 'o$n';
    final bild = kopie
        ? img.copyResize(muster(n), width: 60, height: 80)
        : muster(n);
    final datei = pfade.absolute('thumbnails/$id.jpg');
    await datei.parent.create(recursive: true);
    await datei.writeAsBytes(img.encodeJpg(bild, quality: 90));
    await db.insertAsset(
      AssetsCompanion.insert(
        id: id,
        originalFileName: '$id.jpg',
        relativePath: 'originals/$id.jpg',
        checksum: id,
        type: 'IMAGE',
        fileCreatedAt: vorGestern,
        importedAt: neu ? DateTime.now() : vorGestern,
        cameraModel: Value(kopie ? null : 'iPhone 14'),
        widthPx: Value(kopie ? 1536 : 3024),
        heightPx: Value(kopie ? 2048 : 4032),
        thumbnailRelativePath: Value('thumbnails/$id.jpg'),
      ),
    );
    await db.saveEmbedding(id, vektor(n, kopie: kopie));
    await db.vermerkeHerkunft(
      id,
      'clip',
      modell: 'clip_image_encoder.onnx@test',
      geraet: 'Test',
      beschleuniger: 'CPU',
    );
    if (!neu) {
      await (db.update(db.ergebnisherkunft)..where((h) => h.assetId.equals(id)))
          .write(ErgebnisherkunftCompanion(zeit: Value(vorGestern)));
    }
  }

  Future<void> legePaar(int n, {bool neu = false}) async {
    await lege(n, kopie: false, neu: neu);
    await lege(n, kopie: true, neu: neu);
  }

  Future<int> staple() => stapleMessengerKopien(db, pfade);

  Future<String?> stapel(String id) async => (await db.assetById(id))!.stackId;

  Future<void> unterIhremOriginal(List<int> paare) async {
    for (final n in paare) {
      final s = await stapel('k$n');
      expect(istKopienstapel(s), isTrue, reason: 'k$n');
      expect(await stapel('o$n'), s, reason: 'k$n');
    }
  }

  test('ohne Stand die ganze Bibliothek, danach nur, was neu ist', () async {
    await legePaar(1);
    expect(await db.kopienlaufStand(), isNull);
    expect(await staple(), 1, reason: 'kein Stand: alles');
    expect(await db.kopienlaufStand(), isNotNull);

    // Ein Paar, das der nächste Lauf nicht als neu sieht: Import und
    // Einbettung von vorgestern.
    await legePaar(2);
    mitschnitt.abfragen.clear();
    expect(await staple(), 0, reason: 'nichts Neues');
    expect(await stapel('k2'), isNull);
    expect(
      mitschnitt.abfragen.where((a) => a.contains('vector')),
      isEmpty,
      reason: 'ohne Neues lädt er keine Einbettung',
    );
    expect(
      mitschnitt.abfragen.where((a) => a.contains('camera_model')),
      isEmpty,
      reason: 'und sucht weder Kopien noch Originale',
    );

    // Eine neue Kopie findet ihr altes Original, ein neues Original seine
    // alte Kopie.
    await lege(3, kopie: false);
    await lege(3, kopie: true, neu: true);
    await lege(4, kopie: true);
    await lege(4, kopie: false, neu: true);
    expect(await staple(), 2);
    await unterIhremOriginal([3, 4]);
    expect(await stapel('k2'), isNull, reason: 'altes Paar bleibt aussen vor');

    // Neu heisst auch: eine neue Einbettung für eine alte Aufnahme.
    await db.saveEmbedding('k2', vektor(2, kopie: true));
    await db.vermerkeHerkunft(
      'k2',
      'clip',
      modell: 'clip_image_encoder.onnx@test',
      geraet: 'Test',
      beschleuniger: 'CPU',
    );
    expect(await staple(), 1);
    await unterIhremOriginal([2]);
  });

  test(
    'Aus- und wieder Einschalten prüft wieder die ganze Bibliothek',
    () async {
      await legePaar(1);
      expect(await staple(), 1);
      await legePaar(2);
      expect(await staple(), 0);

      await db.fuehreAus(const FormateStapelnSetzen(false));
      expect(await db.kopienlaufStand(), isNull);
      expect(await stapel('k1'), isNull);
      expect(await staple(), 0, reason: 'ausgeschaltet');
      expect(await db.kopienlaufStand(), isNull);

      await db.fuehreAus(const FormateStapelnSetzen(true));
      expect(await staple(), 2);
      await unterIhremOriginal([1, 2]);
      expect(await db.kopienlaufStand(), isNotNull);

      // Noch einmal einschalten legt nichts um.
      await db.fuehreAus(const FormateStapelnSetzen(true));
      expect(await db.kopienlaufStand(), isNotNull);
    },
  );

  test('ein Lauf, der vor dem Umlegen begann, setzt keinen Stand', () async {
    final beginn = DateTime.now();
    final vorher = await db.beginneKopienlauf();
    await db.fuehreAus(const FormateStapelnSetzen(false));
    await db.fuehreAus(const FormateStapelnSetzen(true));
    // In derselben Sekunde begonnen, aber nach dem Umlegen.
    final nachher = await db.beginneKopienlauf();

    await db.beendeKopienlauf(vorher.marke, beginn);
    expect(await db.kopienlaufStand(), isNull);
    await db.beendeKopienlauf(nachher.marke, beginn);
    final stand = await db.kopienlaufStand();
    expect(stand, isNotNull);
    expect(
      stand!.isBefore(beginn),
      isTrue,
      reason: 'etwas vor dem Beginn, nicht das Ende',
    );
  });

  test('eine liegengebliebene Marke räumt ein späterer Lauf weg', () async {
    Future<int> marken() async =>
        (await db
                .customSelect(
                  "SELECT 1 FROM aufgabenlaeufe WHERE schluessel LIKE 'kopienstapel-lauf:%'",
                )
                .get())
            .length;
    await db
        .into(db.aufgabenlaeufe)
        .insert(
          AufgabenlaeufeCompanion.insert(
            schluessel: 'kopienstapel-lauf:abgebrochen',
            fertigAm: vorGestern,
          ),
        );
    expect(await staple(), 0);
    expect(await marken(), 0);
    expect(await db.kopienlaufStand(), isNotNull);
  });

  test('steht der Stand in der Zukunft, ging die Uhr zurück: alles', () async {
    await legePaar(1);
    await db
        .into(db.aufgabenlaeufe)
        .insertOnConflictUpdate(
          AufgabenlaeufeCompanion.insert(
            schluessel: kopienlaufSchluessel,
            fertigAm: DateTime.now().add(const Duration(days: 1)),
          ),
        );
    expect(await staple(), 1);
  });

  test(
    'sind alle Aufnahmen neu, findet es dasselbe wie der volle Lauf',
    () async {
      await legePaar(1);
      await legePaar(2);
      expect(
        await stapleMessengerKopien(db, pfade, nur: {'o1', 'k1', 'o2', 'k2'}),
        2,
      );
      await unterIhremOriginal([1, 2]);
      expect(
        await db.kopienlaufStand(),
        isNull,
        reason: 'ein Lauf mit [nur] setzt keinen Stand',
      );
    },
  );
}
