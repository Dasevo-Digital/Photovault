import 'dart:io';

import 'package:drift/native.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/gleiche_aufnahme.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

/// `konto sicherungsdoppel NAME [--seit=JJJJ-MM-TT] [--ausfuehren]` (#516):
/// räumt die Doppel auf, die eine neu eingerichtete Handy-App vor 3.73
/// hochgeladen hat – dieselbe Aufnahme ein zweites Mal, weil iOS sie mit
/// anders geschriebenen Metadaten lieferte (siehe
/// [findeSicherungsdoppel]).
///
/// Ohne `--ausfuehren` zeigt der Befehl nur, was er täte. Mit legt er jedes
/// Doppel in den Papierkorb und gibt Favorit, Sterne, Farbe, Alben und
/// Schlagwörter an die Aufnahme ab, die bleibt – wie „Duplikate
/// zusammenführen“ in der App, und wie dort erfahren die verbundenen
/// Geräte es über den Abgleich. Im Papierkorb bleibt alles bis zu seiner
/// Frist zurückholbar.
///
/// Am besten bei angehaltenem Server: Er hielte sonst seine eigene
/// Verbindung zur selben Bibliothek offen.
Future<int> raeumeSicherungsdoppelAuf(
  Directory ordner, {
  DateTime? seit,
  bool ausfuehren = false,
  StringSink? aus,
}) async {
  final ausgabe = aus ?? stdout;
  final datei = File(p.join(ordner.path, 'library.sqlite'));
  if (!await datei.exists()) {
    stderr.writeln('Zu diesem Konto gibt es noch keine Bibliothek.');
    return 1;
  }
  final db = AppDatabase(
    AppDatabase.mitSperrwartezeit(
      NativeDatabase(
        datei,
        setup: (verbindung) {
          AppDatabase.bereiteVerbindungVor(verbindung);
          verbindung.execute('PRAGMA journal_mode = WAL');
        },
      ),
    ),
  );
  try {
    final pfade = await StoragePaths.oeffne(
      Directory(p.join(ordner.path, 'library')),
    );
    final fund = await findeSicherungsdoppel(db, pfade, seit: seit);
    String zeile(Sicherungsdoppel d) {
      final tag = d.doppel.fileCreatedAt.toIso8601String().substring(0, 10);
      final weg = d.behalten.isTrashed ? ' (im Papierkorb)' : '';
      return '${d.doppel.originalFileName}  $tag  '
          'bleibt ${_kurz(d.behalten.id)}$weg  Doppel ${_kurz(d.doppel.id)}';
    }

    for (final d in fund.doppel) {
      ausgabe.writeln(zeile(d));
    }
    for (final d in fund.uebersprungen) {
      ausgabe.writeln('${zeile(d)}  – bleibt, es führt einen Stapel an');
    }
    final n = fund.doppel.length;
    if (!ausfuehren) {
      ausgabe.writeln(
        '$n Doppel gefunden. Mit --ausfuehren kommen sie in den Papierkorb; '
        'Favorit, Sterne, Farbe, Alben und Schlagwörter gehen auf die '
        'Aufnahme über, die bleibt.',
      );
      return 0;
    }
    for (final d in fund.doppel) {
      await db.fuehreAus(
        DuplikateZusammenfuehren(
          behaltenId: d.behalten.id,
          duplikatIds: [d.doppel.id],
        ),
      );
    }
    ausgabe.writeln('$n Doppel in den Papierkorb gelegt.');
    return 0;
  } finally {
    await db.close();
  }
}

String _kurz(String id) => id.length > 8 ? id.substring(0, 8) : id;
