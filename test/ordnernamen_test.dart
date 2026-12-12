import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/import_plan.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/ordnernamen.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

String _pfad(List<String> teile) => p.joinAll([p.separator, 'fotos', ...teile]);

void main() {
  group('Ordnernamen (#599)', () {
    test('Jahr im Elternordner, Monat und Anlass im Ordner', () {
      final v = ordnervorschlagAus(_pfad(['2003', '12 Weihnachten bei Oma']));
      expect(v.titel, 'Weihnachten bei Oma');
      expect(v.datierung!.genauigkeit, Datierungsgenauigkeit.monat);
      expect(v.datierung!.von, DateTime.utc(2003, 12));
      expect(v.datierung!.quelle, Datierungsquelle.dateiname);
    });

    test('Schreibweisen von Datum und Monat', () {
      final tag = ordnervorschlagAus(_pfad(['2011-06-18 Hochzeit Anna']));
      expect(tag.titel, 'Hochzeit Anna');
      expect(tag.datierung!.von, DateTime.utc(2011, 6, 18));
      expect(tag.datierung!.genauigkeit, Datierungsgenauigkeit.tag);

      final deutsch = ordnervorschlagAus(_pfad(['24.12.1999 Bescherung']));
      expect(deutsch.datierung!.von, DateTime.utc(1999, 12, 24));

      final wort = ordnervorschlagAus(_pfad(['Gardasee Juli 1998']));
      expect(wort.titel, 'Gardasee');
      expect(wort.datierung!.von, DateTime.utc(1998, 7));

      final jahr = ordnervorschlagAus(_pfad(['Skiurlaub_2005']));
      expect(jahr.titel, 'Skiurlaub');
      expect(jahr.datierung!.genauigkeit, Datierungsgenauigkeit.jahr);
    });

    test('nur Zeit, nur Technik, Vornamen und Unmögliches', () {
      final nurJahr = ordnervorschlagAus(_pfad(['2004']));
      expect(nurJahr.titel, isNull);
      expect(nurJahr.datierung!.von, DateTime.utc(2004));

      expect(ordnervorschlagAus(_pfad(['DCIM', '100APPLE'])).leer, isTrue);
      expect(ordnervorschlagAus(_pfad(['Downloads'])).leer, isTrue);

      final jan = ordnervorschlagAus(_pfad(['Jan Geburtstag']));
      expect(jan.titel, 'Jan Geburtstag');
      expect(jan.datierung, isNull, reason: 'Jan ist hier ein Name');

      // Ein Monat ohne Jahr ist keine Zeitangabe.
      expect(ordnervorschlagAus(_pfad(['Urlaub', '07 Rom'])).datierung, isNull);
      expect(
        ordnervorschlagAus(_pfad(['2001-02-31 Fasching'])).datierung,
        isNull,
      );
    });

    test(
      'der Importplan schlägt je Ordner vor und legt an, was gewählt ist',
      () async {
        final temp = await Directory.systemTemp.createTemp('pv_ordner_');
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(() async {
          await db.close();
          await temp.delete(recursive: true);
        });
        final pfade = await StoragePaths.forTesting(
          Directory(p.join(temp.path, 'bibliothek')),
        );
        final importe = ImportService(db, pfade);
        final ordner = Directory(
          p.join(temp.path, 'quelle', '2003', '12 Weihnachten bei Oma'),
        )..createSync(recursive: true);
        final dateien = [
          for (var i = 0; i < 2; i++)
            (File(
              p.join(ordner.path, 'scan$i.jpg'),
            )..writeAsBytesSync([0xff, 0xd8, i, 9])).path,
        ];
        final dienst = ImportPlanDienst(db, importe);
        final plan = await dienst.erstelle(dateien);
        expect(plan.ordnervorschlaege.map((v) => v.titel), [
          'Weihnachten bei Oma',
        ]);
        final v = plan.ordnervorschlaege.single;
        for (final e in plan.eintraege) {
          final mit = e.mitOrdner(
            album: v.titel,
            schlagwort: v.titel,
            datierung: v.datierung,
          );
          final r = await importe.importFile(
            e.pfad,
            beiEintrag: (id) => dienst.uebernehme(plan, mit, id),
          );
          expect(r.outcome, ImportOutcome.imported);
        }
        final alben = await db.select(db.albums).get();
        expect(alben.map((a) => a.name), ['Weihnachten bei Oma']);
        expect(await db.select(db.albumAssets).get(), hasLength(2));
        expect((await db.alleTags()).map((t) => t.name), [
          'Weihnachten bei Oma',
        ]);
        final aufnahmen = await db.select(db.assets).get();
        expect(
          aufnahmen.map((a) => a.datumVon?.toUtc()),
          everyElement(DateTime.utc(2003, 12)),
        );
      },
    );
  });
}
