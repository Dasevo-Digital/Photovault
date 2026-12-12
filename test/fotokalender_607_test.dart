import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/familientage.dart';
import 'package:kern/services/fotokalender.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/services/fotobuch.dart';
import 'package:photo_vault/services/fotokalender_pdf.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/widgets/fotokalender_export.dart';

Uint8List jpeg(int b, int h) =>
    Uint8List.fromList(img.encodeJpg(img.Image(width: b, height: h)));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Monatsbilder (#607)', () {
    test('ein Foto kommt in seinen Monat, ein Favorit gewinnt', () {
      final z = kalenderbilder([
        (datum: DateTime(2020, 7, 1), favorit: false), // 0
        (datum: DateTime(2021, 1, 5), favorit: false), // 1
        (datum: DateTime(2022, 7, 9), favorit: true), // 2
      ]);
      expect(z, hasLength(12));
      expect(z[0], 1); // Januar
      expect(z[6], 2); // Juli: der Favorit
      // Der Rest füllt sich mit dem übrigen und dann reihum.
      expect(z[1], 0);
      expect(z.toSet(), {0, 1, 2});
      expect(kalenderbilder(const []), isEmpty);
    });
  });

  group('Familientage im Jahr', () {
    test('Geburtstag, Gedenktag und Hochzeit an ihrem Tag', () {
      final feste = familientageImJahr(
        personen: [
          (id: 'anna', geburtsdatum: DateTime(1987, 3, 4), sterbedatum: null),
          (
            id: 'opa',
            geburtsdatum: DateTime(1930, 12, 31),
            sterbedatum: DateTime(2017, 1, 1),
          ),
        ],
        hochzeiten: [
          (datum: DateTime(2002, 6, 15), personId: 'anna', partnerId: 'ben'),
        ],
        jahr: 2027,
      );
      final tage = {
        for (final f in feste) (f.tag.month, f.tag.day, f.fest.art): f.fest,
      };
      expect(tage[(3, 4, Familientagart.geburtstag)]!.jahre, 40);
      expect(tage[(6, 15, Familientagart.hochzeitstag)]!.jahre, 25);
      expect(tage[(1, 1, Familientagart.todestag)]!.jahre, 10);
      final opa = tage[(12, 31, Familientagart.geburtstag)]!;
      expect((opa.jahre, opa.verstorben), (97, true));
    });

    test('der 29. Februar steht im Gemeinjahr am 28.', () {
      final feste = familientageImJahr(
        personen: [
          (id: 'x', geburtsdatum: DateTime(2000, 2, 29), sterbedatum: null),
        ],
        hochzeiten: const [],
        jahr: 2027,
      );
      expect(feste.single.tag, DateTime(2027, 2, 28));
    });

    test('über die Sommerzeit hinweg kein Tag zu früh', () {
      final feste = familientage(
        personen: [
          (id: 'x', geburtsdatum: DateTime(1990, 3, 30), sterbedatum: null),
        ],
        hochzeiten: const [],
        heute: DateTime(2027, 3, 27),
      );
      // Die Uhr wird in der Nacht zum 28. März 2027 umgestellt.
      expect(feste.single.inTagen, 3);
    });
  });

  test('Kalendarium: Spalte und Zeilen', () {
    // 1. März 2027 ist ein Montag.
    expect(kalenderSpalte(DateTime(2027, 3, 1), DateTime.monday), 0);
    expect(kalenderSpalte(DateTime(2027, 3, 1), DateTime.sunday), 1);
    // Februar 2027 beginnt montags und hat 28 Tage: genau vier Wochen.
    expect(kalenderZeilen(2027, 2, DateTime.monday), 4);
    // Mai 2027 beginnt samstags: sechs Wochen.
    expect(kalenderZeilen(2027, 5, DateTime.monday), 6);
  });

  group('aus der Bibliothek', () {
    late Directory wurzel;
    late AppDatabase db;
    late LibraryState library;

    setUp(() async {
      wurzel = Directory.systemTemp.createTempSync('pv_kalender_');
      db = AppDatabase(NativeDatabase.memory());
      final paths = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'lib')),
      );
      library = LibraryState()
        ..db = db
        ..paths = paths
        ..backupService = BackupService(db, paths);
    });

    tearDown(() async {
      await db.close();
      wurzel.deleteSync(recursive: true);
    });

    test('zwölf Monatsseiten, Familientage im Kalendarium', () async {
      for (final (id, monat) in [('a', 1), ('b', 7)]) {
        final datei = library.paths.absolute('originals/$id.jpg');
        await datei.parent.create(recursive: true);
        await datei.writeAsBytes(jpeg(90, 60));
        await db
            .into(db.assets)
            .insert(
              AssetsCompanion.insert(
                id: id,
                originalFileName: '$id.jpg',
                relativePath: 'originals/$id.jpg',
                checksum: 'pruef-$id',
                type: 'IMAGE',
                fileCreatedAt: DateTime(2025, monat, 12),
                importedAt: DateTime(2026),
              ),
            );
      }
      await db.createPerson(
        PeopleCompanion.insert(
          id: 'anna',
          name: 'Anna',
          geburtsdatum: Value(DateTime(1987, 3, 4)),
        ),
      );
      final fotos = await db.select(db.assets).get()
        ..sort((x, y) => x.id.compareTo(y.id));
      final eintraege = <String>[];
      final ziel = File(p.join(wurzel.path, 'kalender.pdf'));
      final seiten = await erstelleFotokalender(
        library,
        fotos,
        (jahr: 2027, format: Fotobuchformat.a4Hoch, titel: '2027'),
        ziel: ziel,
        monatsname: (j, m) => '$m/$j',
        wochentage: const ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'],
        wochenbeginn: DateTime.monday,
        eintrag: (f, namen) {
          final text = '${namen.join()} ${f.jahre}';
          eintraege.add(text);
          return text;
        },
        wandle: (datei, {maxDimension}) async => datei.readAsBytes(),
      );
      expect(seiten, 12);
      expect(eintraege, ['Anna 40']);
      final pdf = await ziel.readAsBytes();
      expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      // Deckblatt und zwölf Monate.
      expect(
        RegExp(r'/Type\s*/Page[^s]').allMatches(String.fromCharCodes(pdf)),
        hasLength(13),
      );
    });
  });
}
