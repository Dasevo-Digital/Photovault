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
/// Liegt ein Doppel in einem Stapel, nimmt die Aufnahme, die bleibt, dort
/// seinen Platz ein; führt es einen gewöhnlichen Variantenstapel an (meist
/// als Bearbeitung vom Telefon), bleibt es, und sie legt sich dahinter
/// (#517, siehe [Doppelweg]).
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
      final kopf = '${d.doppel.originalFileName}  $tag  ';
      final bleibt = '${_kurz(d.behalten.id)}$weg';
      final zweit = _kurz(d.doppel.id);
      return switch (d.weg) {
        Doppelweg.papierkorb => '${kopf}bleibt $bleibt  Doppel $zweit',
        Doppelweg.platzImStapel =>
          '${kopf}bleibt $bleibt  Doppel $zweit  '
              '– $bleibt nimmt seinen Platz im Stapel ein',
        Doppelweg.hinterDasDoppel =>
          '$kopf$bleibt kommt hinter $zweit  '
              '– $zweit führt einen Stapel an, etwa als Bearbeitung',
      };
    }

    for (final d in fund.doppel) {
      ausgabe.writeln(zeile(d));
    }
    for (final d in fund.uebersprungen) {
      ausgabe.writeln(
        d.behalten.isTrashed
            ? '${zeile(d)}  – bleibt, es führt einen Stapel an'
            : '${zeile(d)}  – bleibt, ${_kurz(d.behalten.id)} liegt in '
                  'einem anderen Stapel',
      );
    }
    final n = fund.doppel.where((d) => d.weg != Doppelweg.hinterDasDoppel);
    final hinter = fund.doppel.length - n.length;
    final aufnahmen = hinter == 1 ? '1 Aufnahme' : '$hinter Aufnahmen';
    if (!ausfuehren) {
      final kommt = hinter == 1 ? 'kommt' : 'kommen';
      ausgabe.writeln(
        '${n.length} Doppel gefunden.'
        '${hinter == 0 ? '' : ' $aufnahmen $kommt hinter ihr Doppel.'} '
        'Mit --ausfuehren kommen die Doppel in den Papierkorb; Favorit, '
        'Sterne, Farbe, Alben und Schlagwörter gehen auf die Aufnahme über, '
        'die bleibt.',
      );
      return 0;
    }
    // In der gefundenen Reihenfolge: Was in einen Stapel wandert, ändert
    // die Lage der späteren.
    for (final d in fund.doppel) {
      await raeumeDoppelAuf(db, d);
    }
    ausgabe.writeln(
      '${n.length} Doppel in den Papierkorb gelegt.'
      '${hinter == 0 ? '' : ' $aufnahmen hinter ihr Doppel gelegt.'}',
    );
    return 0;
  } finally {
    await db.close();
  }
}

String _kurz(String id) => id.length > 8 ? id.substring(0, 8) : id;
