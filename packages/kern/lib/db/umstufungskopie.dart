/// Eine geprüfte Kopie der Bibliothek, bevor eine neue Fassung ihr Schema
/// umstuft (#789).
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as roh;

import '../berechne.dart';

/// Die Kopie vor dem Umstufen ließ sich nicht anlegen oder nicht prüfen.
///
/// Die Bibliothek ist dann unverändert: Ohne Kopie wird nicht umgestuft.
/// Der Text beginnt mit [kennung], damit die Oberfläche den Fall erkennt,
/// auch wenn nur der Text bei ihr ankommt (wie bei `NeuereBibliothek`).
class UmstufungOhneKopie implements Exception {
  const UmstufungOhneKopie({
    required this.stufe,
    required this.ziel,
    required this.grund,
    this.platzFehlt = false,
  });

  static const kennung = 'pv_umstufung_ohne_kopie';

  /// Schema der Bibliothek.
  final int stufe;

  /// Schema, auf das diese Fassung umstufen wollte.
  final int ziel;

  /// Was SQLite oder das Dateisystem meldete.
  final String grund;

  /// Ob das Laufwerk voll war (`SQLITE_FULL`).
  final bool platzFehlt;

  @override
  String toString() =>
      '$kennung: schema $stufe -> $ziel'
      '${platzFehlt ? ' (disk full)' : ''}: $grund';
}

/// Die vorige Fassung ließ sich nicht wiederherstellen; die Bibliothek
/// ist dann unverändert.
class VorigeFassungNichtWiederhergestellt implements Exception {
  const VorigeFassungNichtWiederhergestellt(this.grund);

  final String grund;

  @override
  String toString() => grund;
}

/// Kopien von `library.sqlite` vor dem Umstufen.
///
/// **Warum.** drift führt die Schritte einer Umstufung ohne gemeinsame
/// Transaktion aus und schreibt die neue Nummer erst am Ende. Bricht die
/// App mittendrin ab, bleibt die Datei halb umgebaut; schreibt ein Schritt
/// Daten falsch um, lässt sich das nicht zurücknehmen. Ohne Kopie blieb
/// dann nur die Sicherung, falls eingerichtet und aktuell.
///
/// **Wie.** Steht die Datei unter dem Schema dieser Fassung, schreibt
/// [sichere] zuerst `library.vor-<alt>.sqlite` daneben: mit `VACUUM INTO`
/// (samt dem, was erst im WAL steht), geprüft mit `PRAGMA integrity_check`
/// und der Nummer, und erst danach unter ihrem Namen. Die letzten
/// [behalten] Kopien bleiben liegen.
///
/// **Abgebrochene Umstufung.** Neben der Datei liegt während der
/// Umstufung ein Merker (`library.sqlite.umstufung`), den erst das
/// gelungene Öffnen wegnimmt ([abgeschlossen]). Findet der nächste Start
/// ihn noch vor, steht in der Datei womöglich ein halber Umbau unter der
/// alten Nummer – die Kopie von vorher bleibt dann, wie sie ist, statt
/// von diesem Zwischenstand überschrieben zu werden.
abstract final class Umstufungskopie {
  /// Wie viele Kopien neben der Bibliothek bleiben.
  static const behalten = 2;

  /// Die Kopie von [datei] vor der Umstufung von [stufe].
  static File kopie(File datei, int stufe) =>
      File(p.join(p.dirname(datei.path), '${_stamm(datei)}.vor-$stufe.sqlite'));

  /// Liegt neben [datei], solange eine Umstufung läuft oder abbrach.
  static File merker(File datei) => File('${datei.path}.umstufung');

  /// Wohin [stelleWiederHer] den Stand von [datei] vorher legt.
  static File beiseite(File datei) => File(
    p.join(
      p.dirname(datei.path),
      '${_stamm(datei)}.vor-wiederherstellung.sqlite',
    ),
  );

  static String _stamm(File datei) => p.basenameWithoutExtension(datei.path);

  /// Ob [name] – ein Dateiname im Ordner von [datei] – eine dieser Kopien
  /// ist: eine vor dem Umstufen ([kopie]) oder der beiseitegelegte Stand
  /// vor einem Wiederherstellen ([beiseite]). Der Server zählt sie nicht
  /// zum Speicher eines Kontos (#789).
  static bool istKopie(File datei, String name) => RegExp(
    '^${RegExp.escape(_stamm(datei))}'
    r'\.vor-(\d+|wiederherstellung)\.sqlite$',
  ).hasMatch(name);

  /// Die Kopien neben [datei], die der höchsten Stufe zuerst.
  static List<({int stufe, File datei})> vorhandene(File datei) {
    final ordner = Directory(p.dirname(datei.path));
    if (!ordner.existsSync()) return const [];
    final muster = RegExp(
      '^${RegExp.escape(_stamm(datei))}\\.vor-(\\d+)\\.sqlite\$',
    );
    final aus = <({int stufe, File datei})>[];
    for (final e in ordner.listSync(followLinks: false)) {
      if (e is! File) continue;
      final m = muster.firstMatch(p.basename(e.path));
      if (m == null) continue;
      aus.add((stufe: int.parse(m.group(1)!), datei: e));
    }
    aus.sort((a, b) => b.stufe.compareTo(a.stufe));
    return aus;
  }

  /// Legt die Kopie an, wenn [datei] auf einem älteren Schema als [ziel]
  /// steht, und gibt sie zurück; sonst `null`.
  ///
  /// Vor dem ersten Zugriff über drift aufrufen. [beiKopie] erfährt die
  /// alte Stufe, bevor die Kopie beginnt – bei einer grossen Bibliothek
  /// dauert sie. Die Arbeit läuft in einem eigenen Isolate.
  ///
  /// Wirft [UmstufungOhneKopie], wenn die Kopie scheitert; die Bibliothek
  /// ist dann unverändert.
  static Future<File?> sichere(
    File datei, {
    required int ziel,
    void Function(int stufe)? beiKopie,
  }) async {
    if (!await datei.exists()) return null;
    final stufe = await berechne(_stufeVon, datei.path);
    // 0: leer oder nie von drift angelegt – dann gibt es nichts zu retten.
    if (stufe <= 0 || stufe >= ziel) return null;

    final ablage = kopie(datei, stufe);
    final merk = merker(datei);
    if (await merk.exists() && await ablage.exists()) {
      // Die Umstufung von eben brach ab; die Kopie ist die von davor.
      return ablage;
    }
    beiKopie?.call(stufe);
    final fehler = await berechne(_kopiere, (datei.path, ablage.path, stufe));
    if (fehler != null) {
      throw UmstufungOhneKopie(
        stufe: stufe,
        ziel: ziel,
        grund: fehler.grund,
        platzFehlt: fehler.platzFehlt,
      );
    }
    await merk.writeAsString('$stufe -> $ziel\n', flush: true);
    await _raeumeAuf(datei);
    return ablage;
  }

  /// Nach gelungenem Öffnen: Die Umstufung ist durch, der Merker geht.
  static Future<void> abgeschlossen(File datei) async {
    final merk = merker(datei);
    if (await merk.exists()) await merk.delete();
  }

  /// Alle Dateien dieser Art neben [datei]: die Kopien und, falls es ihn
  /// gibt, der beiseitegelegte Stand ([beiseite]).
  static List<File> alle(File datei) => [
    for (final k in vorhandene(datei)) k.datei,
    for (final f in [beiseite(datei), File('${beiseite(datei).path}-wal')])
      if (f.existsSync()) f,
  ];

  /// Nimmt alle Kopien ([alle]) und den Merker neben [datei] weg – für das
  /// vollständige Löschen einer Bibliothek.
  static Future<void> loescheAlle(File datei) async {
    for (final k in alle(datei)) {
      await k.delete();
    }
    await abgeschlossen(datei);
  }

  /// Setzt [datei] auf die neueste Kopie ([vorhandene]) zurück und gibt
  /// deren Stufe zurück. Nur bei geschlossener Datenbank aufrufen.
  ///
  /// Der Reihe nach, und erst der letzte Schritt ändert die Bibliothek:
  /// Die Kopie muss `integrity_check` bestehen; ihre Abschrift neben der
  /// Bibliothek ebenfalls. Der jetzige Stand geht mit `VACUUM INTO` nach
  /// [beiseite] (samt WAL). Dann gehen WAL, SHM und Journal der jetzigen
  /// Datei – SQLite spielte ein altes WAL sonst in die zurückgeholte Datei
  /// ein –, und die Abschrift tritt per Umbenennen an ihre Stelle. Die
  /// Kopie selbst bleibt liegen.
  ///
  /// Wirft [VorigeFassungNichtWiederhergestellt], wenn etwas davon
  /// scheitert.
  static Future<int> stelleWiederHer(File datei) async {
    final k = vorhandene(datei).firstOrNull;
    if (k == null) {
      throw const VorigeFassungNichtWiederhergestellt('pv_keine_kopie');
    }
    final fehler = await berechne(_stelleWiederHer, (
      datei.path,
      k.datei.path,
      beiseite(datei).path,
      k.stufe,
    ));
    if (fehler != null) throw VorigeFassungNichtWiederhergestellt(fehler);
    await abgeschlossen(datei);
    return k.stufe;
  }

  static Future<void> _raeumeAuf(File datei) async {
    final alle = vorhandene(datei);
    for (final k in alle.skip(behalten)) {
      try {
        await k.datei.delete();
      } on FileSystemException {
        // Bleibt sie liegen, kostet das Platz, aber nichts sonst.
      }
    }
  }
}

roh.Database _oeffne(String pfad) {
  final db = roh.sqlite3.open(pfad);
  // Hält gerade ein anderer Prozess die Datei (ein Sicherungsdienst, ein
  // Blick mit dem sqlite3-Werkzeug), wie drift warten statt scheitern.
  db.execute('PRAGMA busy_timeout = 5000');
  return db;
}

int _stufeVon(String pfad) {
  final db = _oeffne(pfad);
  try {
    return db.select('PRAGMA user_version').single.values.single as int;
  } finally {
    db.close();
  }
}

/// Schreibt die Kopie erst unter einem Zwischennamen, prüft sie und gibt
/// ihr dann ihren Namen. Der Fehler als Text: Eine [roh.SqliteException]
/// käme aus dem Isolate nicht in jedem Fall heil heraus.
({String grund, bool platzFehlt})? _kopiere((String, String, int) angaben) {
  final (quelle, ziel, stufe) = angaben;
  // Wie bei den übrigen Zwischenständen: Die Aussensicherung des Servers
  // lässt `.pv-teil` liegen.
  final teil = File('$ziel.pv-teil');
  try {
    if (teil.existsSync()) teil.deleteSync();
    final db = _oeffne(quelle);
    try {
      db.execute('VACUUM INTO ?', [teil.path]);
    } finally {
      db.close();
    }
    final kopie = roh.sqlite3.open(teil.path, mode: roh.OpenMode.readOnly);
    try {
      final befund = kopie.select('PRAGMA integrity_check').first.values.first;
      if (befund != 'ok') {
        return (grund: 'integrity_check: $befund', platzFehlt: false);
      }
      final nummer = kopie.select('PRAGMA user_version').single.values.single;
      if (nummer != stufe) {
        return (grund: 'user_version $nummer != $stufe', platzFehlt: false);
      }
    } finally {
      kopie.close();
    }
    teil.renameSync(ziel);
    return null;
  } on roh.SqliteException catch (e) {
    return (grund: '$e', platzFehlt: e.resultCode == 13 /* SQLITE_FULL */);
  } on FileSystemException catch (e) {
    // ENOSPC (28 unter Linux und macOS) oder ERROR_DISK_FULL (112).
    final code = e.osError?.errorCode;
    return (grund: '$e', platzFehlt: code == 28 || code == 112);
  } finally {
    try {
      if (teil.existsSync()) teil.deleteSync();
    } on FileSystemException {
      // Der Zwischenstand stört nicht; der nächste Versuch nimmt ihn weg.
    }
  }
}

/// Was an [pfad] nicht stimmt, oder `null`: heil (gründlich mit
/// `integrity_check`, sonst `quick_check`) und auf [stufe].
String? _pruefe(String pfad, int stufe, {required bool gruendlich}) {
  final db = roh.sqlite3.open(pfad, mode: roh.OpenMode.readOnly);
  try {
    final befund = db
        .select(gruendlich ? 'PRAGMA integrity_check' : 'PRAGMA quick_check')
        .first
        .values
        .first;
    if (befund != 'ok') return '$pfad: $befund';
    final nummer = db.select('PRAGMA user_version').single.values.single;
    if (nummer != stufe) return '$pfad: user_version $nummer != $stufe';
    return null;
  } finally {
    db.close();
  }
}

String? _stelleWiederHer((String, String, String, int) angaben) {
  final (ziel, quelle, beiseite, stufe) = angaben;
  final abschrift = File('$ziel.wiederherstellen.pv-teil');
  final beiseiteTeil = File('$beiseite.pv-teil');
  try {
    final q = _pruefe(quelle, stufe, gruendlich: true);
    if (q != null) return q;
    if (abschrift.existsSync()) abschrift.deleteSync();
    File(quelle).copySync(abschrift.path);
    final a = _pruefe(abschrift.path, stufe, gruendlich: false);
    if (a != null) return a;

    if (File(ziel).existsSync()) {
      // Nebendateien eines früher beiseitegelegten Stands: SQLite spielte
      // sie sonst in den neuen ein.
      for (final f in [
        beiseiteTeil,
        File('$beiseite-wal'),
        File('$beiseite-shm'),
      ]) {
        if (f.existsSync()) f.deleteSync();
      }
      try {
        final db = _oeffne(ziel);
        try {
          db.execute('VACUUM INTO ?', [beiseiteTeil.path]);
        } finally {
          db.close();
        }
      } on roh.SqliteException {
        // Eine beschädigte Datei lässt sich nicht umschreiben – gerade sie
        // soll aber nicht verloren gehen: Byte für Byte, samt WAL.
        if (beiseiteTeil.existsSync()) beiseiteTeil.deleteSync();
        File(ziel).copySync(beiseiteTeil.path);
        final wal = File('$ziel-wal');
        if (wal.existsSync()) wal.copySync('$beiseite-wal');
      }
      beiseiteTeil.renameSync(beiseite);
    }
    for (final endung in ['-wal', '-shm', '-journal']) {
      final f = File('$ziel$endung');
      if (f.existsSync()) f.deleteSync();
    }
    abschrift.renameSync(ziel);
    return null;
  } on roh.SqliteException catch (e) {
    return '$e';
  } on FileSystemException catch (e) {
    return '$e';
  } finally {
    for (final f in [abschrift, beiseiteTeil]) {
      try {
        if (f.existsSync()) f.deleteSync();
      } on FileSystemException {
        // Ein Zwischenstand stört nicht; der nächste Versuch nimmt ihn weg.
      }
    }
  }
}
