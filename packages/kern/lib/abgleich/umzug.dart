import 'dart:io';

import 'package:path/path.dart' as p;

import '../db/database.dart';
import 'tus.dart';
import 'verbindung.dart';
import '../services/pruefsumme.dart';

/// Wie weit der Umzug ist.
class Umzugsstand {
  const Umzugsstand(
    this.erledigt,
    this.gesamt, {
    this.datei,
    this.fertig = false,
    this.dateienErledigt = 0,
    this.dateienGesamt = 0,
  });

  /// Bytes.
  final int erledigt;
  final int gesamt;
  final String? datei;
  final bool fertig;

  /// Dateien – erledigt zählt auch die, die der Server von einem
  /// unterbrochenen Umzug schon hatte. Die Datenbank kommt danach und
  /// zählt nicht mit.
  final int dateienErledigt;
  final int dateienGesamt;
}

/// Zieht die Bibliothek dieses Rechners auf den Server (siehe dort
/// `Umzugsdienst`): erst alle Dateien mit Pfad und Prüfsumme, zuletzt die
/// Datenbank. Was der Server schon hat (ein unterbrochener Umzug), lädt er
/// nicht noch einmal.
///
/// Während des Umzugs soll sich an der Bibliothek nichts ändern: Die
/// Datenbank wird erst am Ende abgezogen, eine Datei, die danach noch
/// dazukäme, fehlte auf dem Server.
class Umzug {
  Umzug(this.verbindung, this.db, this.wurzel, {TusHochladen? tus})
    : tus = tus ?? TusHochladen(verbindung);

  /// Verwirft einen begonnenen Umzug des Kontos auf dem Server (#702) –
  /// etwa, wenn statt des Umzugs die Bibliothek des Servers geholt wird.
  /// Sonst läge die halbe Kopie dort, bis der Server sie selbst verwirft.
  /// Gibt zurück, ob es einen gab; ein älterer Server ohne diesen Weg oder
  /// keine Verbindung zählt als keiner.
  static Future<bool> verwerfe(Serververbindung verbindung) async {
    try {
      final r = await verbindung.anfrage(
        'DELETE',
        'api/v1/umzug',
        zeitlimit: const Duration(minutes: 1),
      );
      if (r.statusCode != 200) return false;
      final j = jsonOderNull(r.body);
      return j is Map && j['verworfen'] == true;
    } on KeineVerbindung {
      return false;
    }
  }

  final Serververbindung verbindung;
  final AppDatabase db;

  /// Der Bibliotheksordner (`StoragePaths.root`).
  final Directory wurzel;
  final TusHochladen tus;

  Stream<Umzugsstand> laufe() async* {
    final referenzen = await db
        .customSelect(
          "SELECT 1 FROM assets WHERE relative_path LIKE 'referenzen/%' LIMIT 1",
        )
        .get();
    if (referenzen.isNotEmpty) {
      throw StateError('pv_referenzen_vor_umzug_uebernehmen');
    }
    await verbindung.schicke('api/v1/umzug/beginnen', const {});
    final stand = await verbindung.hole('api/v1/umzug/stand');
    final vorhanden = (stand['dateien']! as Map).cast<String, int>();

    final dateien = <(File, String, int)>[];
    await for (final e in wurzel.list(recursive: true, followLinks: false)) {
      if (e is! File) continue;
      final rel = p.posix.joinAll(
        p.split(p.relative(e.path, from: wurzel.path)),
      );
      if (rel.startsWith('arbeitsvorschauen/')) continue;
      // Versteckte Dateien (Sperren, Systemdateien) und halbe Downloads
      // gehören nicht zur Bibliothek.
      if (p.split(rel).any((t) => t.startsWith('.')) || rel.endsWith('.teil')) {
        continue;
      }
      dateien.add((e, rel, await e.length()));
    }
    final gesamt = dateien.fold<int>(0, (s, d) => s + d.$3);
    final anzahl = dateien.length;
    var erledigt = 0;
    var fertige = 0;
    yield Umzugsstand(0, gesamt, dateienGesamt: anzahl);
    for (final (datei, rel, groesse) in dateien) {
      if (vorhanden[rel] == groesse) {
        erledigt += groesse;
        fertige++;
        continue;
      }
      final summe = await pruefsummeDerDatei(datei.path);
      final kopf = await tus.lade(datei, 'api/v1/umzug/hochladen', {
        'pfad': rel,
        'sha256': summe,
      });
      if (kopf['pv-ausgang'] != 'imported') {
        throw StateError('Umzug von $rel: ${kopf['pv-ausgang']}');
      }
      erledigt += groesse;
      fertige++;
      yield Umzugsstand(
        erledigt,
        gesamt,
        datei: rel,
        dateienErledigt: fertige,
        dateienGesamt: anzahl,
      );
    }

    // Zuletzt die Datenbank, als Abzug in einem Zug.
    final tmp = await Directory.systemTemp.createTemp('pv_umzug_');
    try {
      final abzug = File(p.join(tmp.path, 'library.sqlite'));
      await db.customStatement('VACUUM INTO ?', [abzug.path]);
      final summe = await pruefsummeDerDatei(abzug.path);
      final kopf = await tus.lade(abzug, 'api/v1/umzug/hochladen', {
        'pfad': 'library.sqlite',
        'art': 'datenbank',
        'sha256': summe,
      });
      if (kopf['pv-ausgang'] != 'imported') {
        throw StateError('Umzug der Datenbank: ${kopf['pv-ausgang']}');
      }
    } finally {
      await tmp.delete(recursive: true);
    }
    await verbindung.schicke('api/v1/umzug/abschliessen', const {});
    yield Umzugsstand(
      gesamt,
      gesamt,
      fertig: true,
      dateienErledigt: anzahl,
      dateienGesamt: anzahl,
    );
  }
}
