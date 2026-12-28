import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/farbtabellen.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/develop_render.dart';
import 'package:photo_vault/services/native_image_converter.dart';
import 'package:photo_vault/state/library_state.dart';

/// **Neu rendern und Übertragen ohne Farbtabelle (#739).**
///
/// Fehlte die Tabelle auf diesem Rechner, rechneten beide Läufe ohne sie,
/// schrieben ihren Pfad aber trotzdem und legten das JPEG für alle Geräte
/// ab: Das Bild sah anders aus, als seine Einstellungen sagten. Eine
/// Tabelle von vor 3.90 kam dabei auch nie zum Server.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const kanal = MethodChannel('photo_vault/image_convert');
  const tabelle =
      'LUT_3D_SIZE 2\n'
      '0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n';

  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths paths;
  late LibraryState lib;
  late List<Map<Object?, Object?>> gerendert;
  late List<String> abgelegt;

  setUp(() async {
    // Derselbe Weg auf jedem System: der Kanal, ersetzt durch diesen hier.
    DevelopRender.istMassgeblichFuerTests = false;
    NativeImageConverter.kanalFuerTests = true;
    gerendert = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, (aufruf) async {
          if (aufruf.method != 'developImage') return null;
          gerendert.add(aufruf.arguments as Map<Object?, Object?>);
          return Uint8List.fromList(
            img.encodeJpg(img.Image(width: 8, height: 6)),
          );
        });
    wurzel = Directory.systemTemp.createTempSync('pv_farbtabelle_stapel_');
    db = AppDatabase(NativeDatabase.memory());
    paths = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    abgelegt = [];
    paths.ablege = (pfad) async => abgelegt.add(pfad);
    lib = LibraryState()
      ..db = db
      ..paths = paths;
  });

  tearDown(() async {
    DevelopRender.istMassgeblichFuerTests = null;
    NativeImageConverter.kanalFuerTests = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, null);
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  Future<String> importiere(String name, int fuellung) async {
    final ein = Directory(p.join(wurzel.path, 'ein'))
      ..createSync(recursive: true);
    final f = File(p.join(ein.path, name))
      ..writeAsBytesSync(List.filled(64, fuellung));
    return (await ImportService(db, paths).importFile(f.path)).assetId!;
  }

  Future<void> entwickle(String id, String? lutPfad) => db.saveDevelopResult(
    id,
    settings: DevelopSettingsCompanion.insert(
      assetId: id,
      exposure: const Value(0.5),
      lutPath: Value(lutPfad),
      lutStrength: const Value(0.8),
      updatedAt: DateTime(2026, 12, 1),
    ),
    developedRelativePath: 'developed/$id-alt.jpg',
  );

  void liegt(String pfad) => paths.absolute(pfad)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(tabelle);

  Iterable<String> tabellenAmServer() =>
      abgelegt.where((x) => x.startsWith('luts/'));

  group('Neu rendern', () {
    test('ein Foto ohne seine Tabelle bleibt, wie es ist, und zählt nicht '
        'als gerendert', () async {
      final ohne = await importiere('ohne.jpg', 1);
      final mit = await importiere('mit.jpg', 2);
      final frei = await importiere('frei.jpg', 3);
      await entwickle(ohne, 'luts/Fehlt.cube');
      // Eine Tabelle von vor 3.90, mit altem Namen und vom Windows-Rechner.
      liegt('luts/Film.cube');
      await entwickle(mit, r'luts\Film.cube');
      await entwickle(frei, null);

      final schritte = await lib.redevelopAll().toList();
      expect(schritte.last.getan, 2, reason: 'nur die neu gerenderten');
      expect(gerendert, hasLength(2));
      expect(gerendert.where((a) => a['colorCube'] != null), hasLength(1));

      // Ohne Tabelle: weder neues Bild noch geänderte Einstellungen.
      expect(
        (await db.assetById(ohne))!.developedRelativePath,
        'developed/$ohne-alt.jpg',
      );
      expect(
        (await db.developSettingsForAsset(ohne))!.lutPath,
        'luts/Fehlt.cube',
      );

      // Mit Tabelle: unter ihrem eindeutigen Namen zum Server, und die
      // Einstellungen zeigen darauf.
      final neu = (await db.developSettingsForAsset(mit))!.lutPath!;
      expect(neu, startsWith('luts/Film-'));
      expect(farbtabelleMitAltemNamen(neu), isFalse);
      expect(tabellenAmServer(), [neu]);
      expect(
        (await db.assetById(mit))!.developedRelativePath,
        isNot('developed/$mit-alt.jpg'),
      );
      expect((await db.developSettingsForAsset(frei))!.lutPath, isNull);
    });

    test('eine Tabelle für viele Fotos geht einmal zum Server', () async {
      liegt('luts/Film-0123456789abcdef.cube');
      for (final n in ['a', 'b', 'c']) {
        await entwickle(
          await importiere('$n.jpg', n.codeUnitAt(0)),
          'luts/Film-0123456789abcdef.cube',
        );
      }
      final schritte = await lib.redevelopAll().toList();
      expect(schritte.last.getan, 3);
      expect(tabellenAmServer(), ['luts/Film-0123456789abcdef.cube']);
    });
  });

  group('Übertragen', () {
    test('fehlt die Tabelle, geht keines und jedes wird gemeldet', () async {
      final quelle = await importiere('quelle.jpg', 1);
      await entwickle(quelle, 'luts/Fehlt.cube');
      await lib.kopiereEntwicklungVon(quelle);
      final ziele = [
        await importiere('z1.jpg', 2),
        await importiere('z2.jpg', 3),
      ];

      final schritte = await lib.uebertrageEntwicklung(ziele).toList();
      expect(
        [
          for (final s in schritte)
            if (s.gescheitert) s.currentFile,
        ],
        ['z1.jpg', 'z2.jpg'],
      );
      expect(schritte.last.getan, 0);
      expect(
        schritte.where((s) => s.gescheitert).map((s) => s.grund),
        everyElement(isA<FarbtabelleFehlt>()),
      );
      expect(gerendert, isEmpty);
      for (final z in ziele) {
        expect(await db.developSettingsForAsset(z), isNull);
      }
    });

    test('liegt sie hier, geht sie vorher zum Server – eine alte unter '
        'ihrem eindeutigen Namen', () async {
      final quelle = await importiere('quelle.jpg', 1);
      liegt('luts/Film.cube');
      await entwickle(quelle, 'luts/Film.cube');
      await lib.kopiereEntwicklungVon(quelle);
      final ziel = await importiere('z1.jpg', 2);

      final schritte = await lib.uebertrageEntwicklung([ziel]).toList();
      expect(schritte.last.getan, 1);
      expect(gerendert.single['colorCube'], isNotNull);
      final neu = (await db.developSettingsForAsset(ziel))!.lutPath!;
      expect(farbtabelleMitAltemNamen(neu), isFalse);
      expect(tabellenAmServer(), [neu]);
    });
  });
}
