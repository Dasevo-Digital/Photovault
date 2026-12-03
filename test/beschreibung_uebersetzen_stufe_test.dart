import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/auswertung/auswertungen.dart';
import 'package:kern/auswertung/fortschritt.dart';
import 'package:kern/auswertung/modelle.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

/// Die Stufe „Bildbeschreibung“ holt die deutsche Fassung der schon
/// vorhandenen Sätze nach, wenn die Übersetzung eingeschaltet ist (#520).
/// Vorher ging das nur von Hand am Rechner; eine Bibliothek, die nur
/// Telefon und Browser sehen, blieb in deutscher Oberfläche englisch.
void main() {
  late Directory temp;
  late AppDatabase db;
  late _Zaehlend auswertungen;

  setUp(() async {
    temp = Directory.systemTemp.createTempSync('pv_uebersetzen_');
    db = AppDatabase(NativeDatabase.memory());
    final pfade = await StoragePaths.forTesting(
      Directory(p.join(temp.path, 'lib')),
    );
    auswertungen = _Zaehlend(db, pfade);
  });

  tearDown(() async {
    await db.close();
    temp.deleteSync(recursive: true);
  });

  test('ausgeschaltet: nur die Beschreibung, keine Übersetzung', () async {
    await auswertungen.stufe(Analysestufe.bildbeschreibung).drain<void>();
    expect(auswertungen.laeufe, ['beschreiben']);
  });

  test('eingeschaltet: danach die Übersetzung der vorhandenen', () async {
    await db.fuehreAus(const BeschreibungenUebersetzenSetzen(true));
    await auswertungen.stufe(Analysestufe.bildbeschreibung).drain<void>();
    expect(auswertungen.laeufe, ['beschreiben', 'übersetzen']);
  });

  test('der Befehl schaltet auch wieder aus', () async {
    await db.fuehreAus(const BeschreibungenUebersetzenSetzen(true));
    await db.fuehreAus(const BeschreibungenUebersetzenSetzen(false));
    expect(await db.uebersetzeBeschreibungen(), isFalse);
  });
}

class _Zaehlend extends Auswertungen {
  _Zaehlend(AppDatabase db, StoragePaths pfade)
    : super(db: db, paths: pfade, modelle: Modelle());

  final laeufe = <String>[];

  @override
  Stream<ImportProgress> backfillCaptions({bool alle = false}) async* {
    laeufe.add('beschreiben');
    yield ImportProgress(0, 0);
  }

  @override
  Stream<ImportProgress> uebersetzeBildbeschreibungen({
    bool alle = false,
  }) async* {
    laeufe.add('übersetzen');
    yield ImportProgress(0, 0);
  }
}
