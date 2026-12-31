import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Was die Sicherung der Kamerarolle sich merkt – in einer eigenen kleinen
/// Datei neben der Kopie der Bibliothek (`sicherung.sqlite`).
///
/// **Warum nicht nur fragen, was der Server hat.** Der Server kennt seine
/// Dateien nach Prüfsumme; wer etwas endgültig löscht, löscht auch die.
/// Ohne eigenes Gedächtnis lüde das Telefon jedes gelöschte Foto beim
/// nächsten Lauf wieder hoch. Was hier als erledigt steht, geht nie mehr
/// zum Server – es sei denn, es wurde am Telefon bearbeitet.
///
/// Liegt im Ordner der Kopie. Beim Abmelden hebt die Sitzung ihn je Server
/// und Konto auf und legt ihn bei der nächsten Anmeldung dort zurück
/// (`Sicherungsgedaechtnis`, #431); ein anderer Server oder ein anderes
/// Konto beginnt von vorn (und der Server sagt dann, was er schon hat).
///
/// Die App und die Hintergrundaufgabe öffnen dieselbe Datei, unter Android
/// womöglich gleichzeitig: WAL, eine Wartezeit für Sperren und eine
/// [sperre] mit Ablauf, damit nie zwei Läufe dieselben Dateien hochladen.
class Sicherungsstand {
  Sicherungsstand._(this._db);

  /// Wie die Datei im Ordner heisst.
  static const dateiname = 'sicherung.sqlite';

  /// Öffnet (oder legt an) den Stand in [ordner].
  factory Sicherungsstand.oeffne(Directory ordner) {
    ordner.createSync(recursive: true);
    final db = sqlite3.open(p.join(ordner.path, dateiname));
    db
      ..execute('PRAGMA journal_mode = WAL')
      ..execute('PRAGMA busy_timeout = 10000')
      ..execute('''
        CREATE TABLE IF NOT EXISTS erledigt (
          lokal TEXT PRIMARY KEY,
          geaendert INTEGER NOT NULL,
          ausgang TEXT NOT NULL,
          aufnahme TEXT,
          zeit INTEGER NOT NULL
        )''')
      ..execute('''
        CREATE TABLE IF NOT EXISTS laufend (
          lokal TEXT NOT NULL,
          teil TEXT NOT NULL,
          pruefsumme TEXT NOT NULL,
          ort TEXT NOT NULL,
          PRIMARY KEY (lokal, teil)
        )''')
      ..execute('''
        CREATE TABLE IF NOT EXISTS fehler (
          lokal TEXT PRIMARY KEY,
          text TEXT NOT NULL,
          versuche INTEGER NOT NULL,
          zeit INTEGER NOT NULL
        )''')
      ..execute('''
        CREATE TABLE IF NOT EXISTS einstellung (
          schluessel TEXT PRIMARY KEY,
          wert TEXT NOT NULL
        )''')
      ..execute('''
        CREATE TABLE IF NOT EXISTS sperre (
          id INTEGER PRIMARY KEY CHECK (id = 0),
          wer TEXT NOT NULL,
          bis INTEGER NOT NULL
        )''')
      ..execute('''
        CREATE TABLE IF NOT EXISTS lauf (
          id INTEGER PRIMARY KEY CHECK (id = 0),
          wert TEXT NOT NULL
        )''')
      ..execute('CREATE TABLE IF NOT EXISTS serie (kennung TEXT PRIMARY KEY)')
      // Seit #542: was die Übernahme von Favoriten und Alben des Telefons
      // schon erledigt hat (`album` leer für Favoriten), und welches Album
      // der Bibliothek zu welchem Album des Telefons gehört.
      ..execute('''
        CREATE TABLE IF NOT EXISTS uebernommen (
          lokal TEXT NOT NULL,
          album TEXT NOT NULL,
          PRIMARY KEY (lokal, album)
        )''')
      ..execute('''
        CREATE TABLE IF NOT EXISTS albenzuordnung (
          telefon TEXT PRIMARY KEY,
          album TEXT NOT NULL
        )''')
      // Seit #725: Fotos, die die Kamera eines Rituals aufgenommen hat und
      // die nach der Sicherung in dessen Album gehören.
      ..execute('''
        CREATE TABLE IF NOT EXISTS ritualfoto (
          lokal TEXT PRIMARY KEY,
          album TEXT NOT NULL,
          zeit INTEGER NOT NULL
        )''');
    // Seit 3.33: warum der Server etwas abgelehnt hat. Ein Stand von davor
    // hat die Spalte noch nicht.
    if (!db
        .select('PRAGMA table_info(erledigt)')
        .any((z) => z['name'] == 'grund')) {
      db.execute('ALTER TABLE erledigt ADD COLUMN grund TEXT');
    }
    // Seit 0.18: zu welcher Serie ein gesichertes Bild gehört (#364). Wird
    // eine Serie am Telefon gelichtet, bevor sie gestapelt ist, kennt nur
    // noch dieser Stand ihre Bilder.
    final spalten = {
      for (final z in db.select('PRAGMA table_info(erledigt)')) z['name'],
    };
    if (!spalten.contains('serie')) {
      db
        ..execute('ALTER TABLE erledigt ADD COLUMN serie TEXT')
        ..execute(
          'ALTER TABLE erledigt ADD COLUMN serientitel INTEGER NOT NULL DEFAULT 0',
        );
    }
    // Seit 0.20: die Prüfsumme des Teils, der die Aufnahme auf dem Server
    // nennt (#437). Am Rechner bearbeitet, behält die Aufnahme ihre Kennung
    // und bekommt eine neue Datei; nur so merkt der Betrachter, dass das
    // Foto des Telefons nicht mehr dasselbe zeigt.
    if (!spalten.contains('pruefsumme')) {
      db.execute('ALTER TABLE erledigt ADD COLUMN pruefsumme TEXT');
    }
    // Seit #772: das Kennzeichen der Bearbeitung eines Fotos, siehe
    // [kennzeichen]. Ein Stand von davor hat keins; seine bearbeiteten
    // Fotos werden beim nächsten neuen Änderungsstand wie bisher neu
    // angesehen und bekommen es dann.
    if (!spalten.contains('kennzeichen')) {
      db.execute('ALTER TABLE erledigt ADD COLUMN kennzeichen TEXT');
    }
    // Seit #779: die Prüfsumme des Originals, siehe [original]. Ein Stand
    // von davor hat keine; eine in Fotos zurückgesetzte Bearbeitung lädt
    // dann das Original einmal, um sie zu rechnen.
    if (!spalten.contains('original')) {
      db.execute('ALTER TABLE erledigt ADD COLUMN original TEXT');
    }
    // Der Betrachter fragt je Foto, das er zeigt (siehe [gesichertAls]).
    db.execute(
      'CREATE INDEX IF NOT EXISTS erledigt_aufnahme ON erledigt (aufnahme)',
    );
    // Seit #750: welche Fassung eines Videos (einer Zeitlupe, einer
    // Bearbeitung) schon zum Server ging, siehe [videofassung].
    db.execute('''
      CREATE TABLE IF NOT EXISTS videofassung (
        lokal TEXT PRIMARY KEY,
        kennzeichen TEXT,
        versuche INTEGER NOT NULL DEFAULT 0
      )''');
    // Seit #752: wann die Fassung zuletzt scheiterte. Ein Stand von davor
    // hat 0 – seine gescheiterten Zeitlupen kommen gleich wieder dran.
    if (!db
        .select('PRAGMA table_info(videofassung)')
        .any((z) => z['name'] == 'zeit')) {
      db.execute(
        'ALTER TABLE videofassung ADD COLUMN zeit INTEGER NOT NULL DEFAULT 0',
      );
    }
    return Sicherungsstand._(db);
  }

  final Database _db;

  /// Nach so vielen Fehlschlägen wartet ein Eintrag bis [fehlerPause]
  /// vorbei ist – ein kaputtes Video soll nicht jeden Lauf aufhalten.
  static const fehlerGrenze = 3;
  static const fehlerPause = Duration(hours: 12);

  static int _ms(DateTime t) => t.millisecondsSinceEpoch;
  static int get _jetzt => _ms(uhr());

  /// Die Uhr für Pausen und Fristen; in Tests vorzustellen.
  @visibleForTesting
  static DateTime Function() uhr = DateTime.now;

  void schliesse() => _db.close();

  // --- Einstellungen -------------------------------------------------------

  Sicherungseinstellungen get einstellungen {
    final z = _db.select(
      "SELECT wert FROM einstellung WHERE schluessel = 'sicherung'",
    );
    if (z.isEmpty) return const Sicherungseinstellungen();
    return Sicherungseinstellungen.ausJson(
      (jsonDecode(z.first['wert'] as String) as Map).cast<String, Object?>(),
    );
  }

  set einstellungen(Sicherungseinstellungen e) => _db.execute(
    "INSERT OR REPLACE INTO einstellung VALUES ('sicherung', ?)",
    [jsonEncode(e.alsJson())],
  );

  /// Was „Speicher freigeben“ zuletzt behalten sollte (#697, siehe
  /// `Freigabewahl`); `null`, solange nie gewählt.
  Map<String, Object?>? get freigabewahl {
    final z = _db.select(
      "SELECT wert FROM einstellung WHERE schluessel = 'freigabe'",
    );
    if (z.isEmpty) return null;
    return (jsonDecode(z.first['wert'] as String) as Map)
        .cast<String, Object?>();
  }

  set freigabewahl(Map<String, Object?>? w) => w == null
      ? _db.execute("DELETE FROM einstellung WHERE schluessel = 'freigabe'")
      : _db.execute(
          "INSERT OR REPLACE INTO einstellung VALUES ('freigabe', ?)",
          [jsonEncode(w)],
        );

  // --- Was erledigt ist ----------------------------------------------------

  /// Die Kennungen, die mit diesem Änderungsstand schon sicher sind (mit
  /// ihrem Änderungsstand), die der Server abgelehnt hat, und die, die
  /// nach [fehlerGrenze] Fehlschlägen gerade pausieren.
  ({
    Map<String, int> erledigt,
    Map<String, int> abgelehnt,
    Set<String> pausiert,
  })
  bekannt() {
    final erledigt = <String, int>{};
    final abgelehnt = <String, int>{};
    for (final z in _db.select(
      'SELECT lokal, geaendert, ausgang FROM erledigt',
    )) {
      (z['ausgang'] == 'abgelehnt' ? abgelehnt : erledigt)[z['lokal']
              as String] =
          z['geaendert'] as int;
    }
    final grenze = _jetzt - fehlerPause.inMilliseconds;
    final pausiert = {
      for (final z in _db.select(
        'SELECT lokal FROM fehler WHERE versuche >= ? AND zeit > ?',
        [fehlerGrenze, grenze],
      ))
        z['lokal'] as String,
    };
    return (erledigt: erledigt, abgelehnt: abgelehnt, pausiert: pausiert);
  }

  void erledige(
    String lokal,
    DateTime geaendert, {
    required String ausgang,
    String? aufnahme,
    String? grund,
    String? serie,
    bool serientitel = false,
    String? pruefsumme,
    String? kennzeichen,
    String? original,
  }) {
    _db
      ..execute(
        'INSERT OR REPLACE INTO erledigt '
        '(lokal, geaendert, ausgang, aufnahme, zeit, grund, serie, serientitel, '
        'pruefsumme, kennzeichen, original) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          lokal,
          _ms(geaendert),
          ausgang,
          aufnahme,
          _jetzt,
          grund,
          serie,
          if (serientitel) 1 else 0,
          pruefsumme,
          kennzeichen,
          original,
        ],
      )
      ..execute('DELETE FROM laufend WHERE lokal = ?', [lokal])
      ..execute('DELETE FROM fehler WHERE lokal = ?', [lokal]);
  }

  /// Die Prüfsumme des Originals, mit dem [lokal] gesichert ist (#779):
  /// beim Live Photo die des Bildes, sonst die der Datei bzw. des Clips –
  /// auch, wenn am Server eine Bearbeitung darüber liegt. `null` bei
  /// Einträgen von davor.
  String? original(String lokal) =>
      _db.select(
            'SELECT original FROM erledigt WHERE lokal = ? '
            "AND ausgang IN ('hochgeladen', 'vorhanden')",
            [lokal],
          ).firstOrNull?['original']
          as String?;

  /// Nach einer in Fotos zurückgesetzten Bearbeitung (#779): der neue
  /// Änderungsstand und kein Kennzeichen mehr, auch nicht das der Fassung
  /// eines Videos ([videofassung]). Hat der Server das Original wieder zur
  /// Hauptversion gemacht, dazu dessen [aufnahme] und [pruefsumme].
  void bearbeitungZurueckgesetzt(
    String lokal,
    DateTime geaendert, {
    String? aufnahme,
    String? pruefsumme,
  }) => _db
    ..execute(
      'UPDATE erledigt SET geaendert = ?, kennzeichen = NULL, '
      'aufnahme = coalesce(?, aufnahme), pruefsumme = coalesce(?, pruefsumme) '
      "WHERE lokal = ? AND ausgang != 'abgelehnt'",
      [_ms(geaendert), aufnahme, pruefsumme, lokal],
    )
    ..execute('DELETE FROM videofassung WHERE lokal = ?', [lokal]);

  /// Trägt für einen gesicherten Eintrag nur den neuen Änderungsstand ein
  /// (#595, siehe `Rolleneintrag.bearbeitetAmTelefon`). Abgelehntes bleibt,
  /// wie es ist.
  void nurStandNachtragen(String lokal, DateTime geaendert) => _db.execute(
    "UPDATE erledigt SET geaendert = ? WHERE lokal = ? AND ausgang != 'abgelehnt'",
    [_ms(geaendert), lokal],
  );

  /// Das Kennzeichen der Bearbeitung, mit der [lokal] gesichert ist
  /// (#772): bei einem Video das seiner Fassung ([videofassung]), bei einem
  /// Foto das beim Sichern gemerkte; `null`, wenn keins bekannt ist.
  String? kennzeichen(String lokal) {
    final z = _db.select(
      'SELECT kennzeichen FROM erledigt WHERE lokal = ? '
      "AND ausgang IN ('hochgeladen', 'vorhanden')",
      [lokal],
    );
    return videofassung(lokal) ??
        (z.isEmpty ? null : z.first['kennzeichen'] as String?);
  }

  int get anzahlErledigt =>
      _db.select('SELECT count(*) AS n FROM erledigt').first['n'] as int;

  // --- Angefangene Uploads -------------------------------------------------

  /// Wo der Upload dieser Datei weitergeht – nur, wenn es dieselbe Datei
  /// ist (gleiche Prüfsumme).
  String? ort(String lokal, String teil, String pruefsumme) {
    final z = _db.select(
      'SELECT ort FROM laufend WHERE lokal = ? AND teil = ? AND pruefsumme = ?',
      [lokal, teil, pruefsumme],
    );
    return z.isEmpty ? null : z.first['ort'] as String;
  }

  /// Die angefangenen Uploads von [lokal], je Teil (#768).
  Map<String, ({String pruefsumme, String ort})> orte(String lokal) => {
    for (final z in _db.select(
      'SELECT teil, pruefsumme, ort FROM laufend WHERE lokal = ?',
      [lokal],
    ))
      z['teil'] as String: (
        pruefsumme: z['pruefsumme'] as String,
        ort: z['ort'] as String,
      ),
  };

  void merkeOrt(String lokal, String teil, String pruefsumme, String ort) =>
      _db.execute('INSERT OR REPLACE INTO laufend VALUES (?, ?, ?, ?)', [
        lokal,
        teil,
        pruefsumme,
        ort,
      ]);

  // --- Fehler --------------------------------------------------------------

  void fehlschlag(String lokal, String text) => _db.execute(
    '''INSERT INTO fehler VALUES (?, ?, 1, ?)
       ON CONFLICT (lokal) DO UPDATE SET
         text = excluded.text, versuche = versuche + 1, zeit = excluded.zeit''',
    [lokal, text, _jetzt],
  );

  /// Die Aufnahme auf dem Server, als die [lokal] gesichert ist, und die
  /// Prüfsumme der Datei, die sie wurde; `null`, wenn es nicht gesichert
  /// ist.
  ({String? aufnahme, String? pruefsumme})? gesichert(String lokal) {
    final z = _db.select(
      "SELECT aufnahme, pruefsumme FROM erledigt WHERE lokal = ? AND ausgang IN ('hochgeladen', 'vorhanden')",
      [lokal],
    );
    if (z.isEmpty) return null;
    return (
      aufnahme: z.first['aufnahme'] as String?,
      pruefsumme: z.first['pruefsumme'] as String?,
    );
  }

  // --- Fassungen von Videos (#750) -----------------------------------------

  /// So oft versucht der Lauf, die Fassung einer schon gesicherten
  /// Zeitlupe nachzuholen. Danach erst wieder nach [videofassungPause],
  /// wenn sie sich am Telefon ändert oder wenn man es auf der
  /// Sicherungsseite verlangt: Jeder Versuch rendert das Video neu und
  /// liest das Original.
  static const videofassungVersuche = 3;

  /// Bis #752 versuchte der Lauf es nach [videofassungVersuche] nie wieder.
  /// Ein vorübergehender Grund – ein volles Telefon, ein Original, das
  /// noch in iCloud lag, ein Abbruch durch iOS – liess die Zeitlupe dann
  /// für immer in Echtzeit im Archiv. Nach dieser Pause kommt sie wieder
  /// dran, je Pause einmal.
  static const videofassungPause = Duration(days: 7);

  /// Das Kennzeichen der Fassung von [lokal], die zuletzt zum Server ging
  /// (siehe `Bereitstellung.videofassung`); `null`, wenn noch keine ging.
  String? videofassung(String lokal) =>
      _db.select('SELECT kennzeichen FROM videofassung WHERE lokal = ?', [
            lokal,
          ]).firstOrNull?['kennzeichen']
          as String?;

  /// Die Einträge, deren Fassung schon ging oder die nach
  /// [videofassungVersuche] Fehlschlägen gerade pausieren – der Lauf holt
  /// bei ihnen nichts nach.
  Set<String> videofassungErledigt() => {
    for (final z in _db.select(
      'SELECT lokal FROM videofassung WHERE kennzeichen IS NOT NULL '
      'OR (versuche >= ? AND zeit > ?)',
      [videofassungVersuche, _jetzt - videofassungPause.inMilliseconds],
    ))
      z['lokal'] as String,
  };

  /// Wie viele schon gesicherte Zeitlupen nach [videofassungVersuche]
  /// Fehlschlägen noch ohne ihre Fassung sind – im Archiv laufen sie in
  /// Echtzeit.
  int get zeitlupenOhneFassung =>
      _db.select(
            'SELECT COUNT(*) AS n FROM videofassung '
            'WHERE kennzeichen IS NULL AND versuche >= ?',
            [videofassungVersuche],
          ).first['n']
          as int;

  /// Die gescheiterten Fassungen gleich wieder versuchen.
  void vergissVideofassungFehler() =>
      _db.execute('DELETE FROM videofassung WHERE kennzeichen IS NULL');

  /// Vergisst die gescheiterten Fassungen der Einträge, die nicht mehr in
  /// der Rolle stehen ([rolle]: die Kennungen aller ihrer Einträge) – in
  /// Fotos gelöscht, aus den gewählten Alben genommen, Videos nicht mehr
  /// gesichert (#776). Bis dahin zählte [zeitlupenOhneFassung] sie für
  /// immer mit, und der Lauf kam nie wieder an ihnen vorbei.
  ///
  /// Was schon ging, bleibt: Kommt der Eintrag wieder in die Rolle, ginge
  /// sonst seine Fassung ein zweites Mal zum Server, mit anderen Bytes.
  void vergissVideofassungFehlerAusser(Set<String> rolle) {
    final weg = [
      for (final z in _db.select(
        'SELECT lokal FROM videofassung WHERE kennzeichen IS NULL',
      ))
        if (!rolle.contains(z['lokal'])) z['lokal'] as String,
    ];
    for (final l in weg) {
      _db.execute(
        'DELETE FROM videofassung WHERE lokal = ? AND kennzeichen IS NULL',
        [l],
      );
    }
  }

  void merkeVideofassung(String lokal, String kennzeichen) => _db.execute(
    'INSERT OR REPLACE INTO videofassung (lokal, kennzeichen, versuche) '
    'VALUES (?, ?, 0)',
    [lokal, kennzeichen],
  );

  void videofassungGescheitert(String lokal) => _db.execute(
    'INSERT INTO videofassung (lokal, versuche, zeit) VALUES (?, 1, ?) '
    'ON CONFLICT (lokal) DO UPDATE SET versuche = versuche + 1, '
    'zeit = excluded.zeit',
    [lokal, _jetzt],
  );

  /// Die Einträge, die zuletzt scheiterten, mit Grund.
  /// Was hochgeladen oder als vorhanden erkannt wurde, mit dem
  /// Änderungsstand von damals und der Kennung der Aufnahme auf dem Server.
  Map<String, ({int geaendert, String aufnahme})> gesichertMitAufnahme() => {
    for (final z in _db.select(
      "SELECT lokal, geaendert, aufnahme FROM erledigt WHERE ausgang IN ('hochgeladen', 'vorhanden') AND aufnahme IS NOT NULL",
    ))
      z['lokal'] as String: (
        geaendert: z['geaendert'] as int,
        aufnahme: z['aufnahme'] as String,
      ),
  };

  /// Die gesicherten Bilder der Serien, die noch nicht gestapelt sind –
  /// je Serie mit der Kennung auf dem Telefon und auf dem Server.
  Map<String, List<({String lokal, String aufnahme, bool titel})>>
  offeneSerien() {
    final aus = <String, List<({String lokal, String aufnahme, bool titel})>>{};
    for (final z in _db.select(
      "SELECT lokal, aufnahme, serie, serientitel FROM erledigt WHERE serie IS NOT NULL AND aufnahme IS NOT NULL AND ausgang IN ('hochgeladen', 'vorhanden') AND serie NOT IN (SELECT kennung FROM serie)",
    )) {
      (aus[z['serie'] as String] ??= []).add((
        lokal: z['lokal'] as String,
        aufnahme: z['aufnahme'] as String,
        titel: z['serientitel'] == 1,
      ));
    }
    return aus;
  }

  /// Die Serien, die schon einmal gestapelt wurden (#314).
  Set<String> gestapelteSerien() => {
    for (final z in _db.select('SELECT kennung FROM serie'))
      z['kennung'] as String,
  };

  void merkeSerie(String kennung) => _db.execute(
    'INSERT OR IGNORE INTO serie (kennung) VALUES (?)',
    [kennung],
  );

  /// Das Foto auf dem Telefon, das als [aufnahme] gesichert ist, wann es
  /// zuletzt geändert war und die Prüfsumme der Datei, die damals die
  /// Aufnahme wurde (`null` bei Einträgen von vor 0.20); `null`, wenn es
  /// keins gibt.
  ({String lokal, int geaendert, String? pruefsumme})? gesichertAls(
    String aufnahme,
  ) {
    final z = _db.select(
      "SELECT lokal, geaendert, pruefsumme FROM erledigt WHERE ausgang IN ('hochgeladen', 'vorhanden') "
      'AND aufnahme = ? LIMIT 1',
      [aufnahme],
    );
    if (z.isEmpty) return null;
    return (
      lokal: z.first['lokal'] as String,
      geaendert: z.first['geaendert'] as int,
      pruefsumme: z.first['pruefsumme'] as String?,
    );
  }

  /// Die Kennungen auf dem Telefon, die als [aufnahmen] (Kennungen auf dem
  /// Server) gesichert sind – hochgeladen oder dort schon vorhanden.
  List<String> lokaleZu(Iterable<String> aufnahmen) =>
      lokaleJeAufnahme(aufnahmen).keys.toList();

  /// Wie [lokaleZu], je Kennung auf dem Telefon mit ihrer Aufnahme.
  Map<String, String> lokaleJeAufnahme(Iterable<String> aufnahmen) {
    final liste = aufnahmen.toSet().toList();
    final lokal = <String, String>{};
    for (var i = 0; i < liste.length; i += 500) {
      final teil = liste.sublist(
        i,
        i + 500 > liste.length ? liste.length : i + 500,
      );
      for (final z in _db.select(
        "SELECT lokal, aufnahme FROM erledigt WHERE ausgang IN ('hochgeladen', 'vorhanden') "
        'AND aufnahme IN (${List.filled(teil.length, '?').join(', ')})',
        teil,
      )) {
        lokal[z['lokal'] as String] = z['aufnahme'] as String;
      }
    }
    return lokal;
  }

  Map<String, String> get fehler => {
    for (final z in _db.select('SELECT lokal, text FROM fehler'))
      z['lokal'] as String: z['text'] as String,
  };

  /// Was der Server beim Import abgelehnt hat (`ausgang = abgelehnt`).
  int get anzahlAbgelehnt =>
      _db
              .select(
                "SELECT count(*) AS n FROM erledigt WHERE ausgang = 'abgelehnt'",
              )
              .first['n']
          as int;

  /// Warum der Server etwas abgelehnt hat, je Kennung – soweit er es sagte.
  Map<String, String> get abgelehnteGruende => {
    for (final z in _db.select(
      "SELECT lokal, grund FROM erledigt WHERE ausgang = 'abgelehnt' AND grund IS NOT NULL",
    ))
      z['lokal'] as String: z['grund'] as String,
  };

  /// Alles noch einmal versuchen – auch, was der Server abgelehnt hat, und
  /// die Fassungen von Zeitlupen.
  void vergissFehler() {
    _db
      ..execute('DELETE FROM fehler')
      ..execute("DELETE FROM erledigt WHERE ausgang = 'abgelehnt'");
    vergissVideofassungFehler();
  }

  /// Nur, was aus vorübergehendem Grund scheiterte (kein Netz, Server
  /// nicht bereit, Datei kam nicht), sofort wieder versuchen – auch, was
  /// gerade nach [fehlerGrenze] Fehlschlägen pausiert. Was der Server
  /// abgelehnt hat, bleibt: Es noch einmal hochzuladen, brächte dasselbe
  /// Ergebnis für dieselbe Datenmenge (siehe [vergissFehler]).
  void vergissVoruebergehendeFehler() => _db.execute('DELETE FROM fehler');

  // --- Übernahme von Favoriten und Alben (#542) ---------------------------

  /// Die Einträge, deren Favorit schon übernommen ist.
  Set<String> uebernommeneFavoriten() => _uebernommen('');

  void merkeFavoriten(Iterable<String> lokal) => _merke('', lokal);

  /// Die Einträge, die schon im Album zu [telefonalbum] liegen.
  Set<String> uebernommenIn(String telefonalbum) => _uebernommen(telefonalbum);

  void merkeIn(String telefonalbum, Iterable<String> lokal) =>
      _merke(telefonalbum, lokal);

  Set<String> _uebernommen(String album) => {
    for (final z in _db.select(
      'SELECT lokal FROM uebernommen WHERE album = ?',
      [album],
    ))
      z['lokal'] as String,
  };

  void _merke(String album, Iterable<String> lokal) {
    final liste = lokal.toList();
    if (liste.isEmpty) return;
    final stmt = _db.prepare(
      'INSERT OR IGNORE INTO uebernommen (lokal, album) VALUES (?, ?)',
    );
    _db.execute('BEGIN');
    try {
      for (final l in liste) {
        stmt.execute([l, album]);
      }
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    } finally {
      stmt.close();
    }
  }

  /// Das Album der Bibliothek zum Album [telefonalbum] des Telefons.
  String? albumZu(String telefonalbum) {
    final z = _db.select('SELECT album FROM albenzuordnung WHERE telefon = ?', [
      telefonalbum,
    ]);
    return z.isEmpty ? null : z.first['album'] as String;
  }

  void ordneZu(String telefonalbum, String album) => _db.execute(
    'INSERT OR REPLACE INTO albenzuordnung (telefon, album) VALUES (?, ?)',
    [telefonalbum, album],
  );

  /// Vergisst Zuordnung und Übernommenes von [telefonalbum] – wer es
  /// abwählt und später wieder wählt, bekommt ein frisches Album.
  void vergissAlbum(String telefonalbum) => _db
    ..execute('DELETE FROM albenzuordnung WHERE telefon = ?', [telefonalbum])
    ..execute('DELETE FROM uebernommen WHERE album = ?', [telefonalbum]);

  // --- Fotorituale (#725) --------------------------------------------------

  /// Merkt sich, dass [lokal] für das Ritual-Album [album] aufgenommen
  /// wurde – um [zeit], für die Erinnerung, die es dann nicht mehr braucht.
  void merkeRitualfoto(String lokal, String album, DateTime zeit) =>
      _db.execute(
        'INSERT OR REPLACE INTO ritualfoto (lokal, album, zeit) '
        'VALUES (?, ?, ?)',
        [lokal, album, _ms(zeit)],
      );

  /// Die Ritualfotos, die noch nicht im Album liegen. Was nach
  /// [ritualfotoFrist] noch nicht gesichert ist – am Telefon gelöscht, nie
  /// hochgeladen –, fällt weg.
  List<({String lokal, String album, DateTime zeit})> ritualfotos() {
    _db.execute('DELETE FROM ritualfoto WHERE zeit < ?', [
      _jetzt - ritualfotoFrist.inMilliseconds,
    ]);
    return [
      for (final z in _db.select(
        'SELECT lokal, album, zeit FROM ritualfoto ORDER BY zeit',
      ))
        (
          lokal: z['lokal'] as String,
          album: z['album'] as String,
          zeit: DateTime.fromMillisecondsSinceEpoch(z['zeit'] as int),
        ),
    ];
  }

  static const ritualfotoFrist = Duration(days: 60);

  void vergissRitualfotos(Iterable<String> lokal) {
    for (final l in lokal) {
      _db.execute('DELETE FROM ritualfoto WHERE lokal = ?', [l]);
    }
  }

  // --- Sperre --------------------------------------------------------------

  /// Nimmt die Sperre für [wer] bis [dauer] von jetzt – wenn sie frei,
  /// abgelaufen oder schon die eigene ist. Ein Lauf verlängert sie
  /// unterwegs; stirbt er, läuft sie von selbst ab.
  bool sperre(String wer, {Duration dauer = const Duration(minutes: 2)}) {
    final bis = _jetzt + dauer.inMilliseconds;
    _db.execute(
      '''INSERT INTO sperre VALUES (0, ?, ?)
         ON CONFLICT (id) DO UPDATE SET wer = excluded.wer, bis = excluded.bis
         WHERE sperre.bis < ? OR sperre.wer = excluded.wer''',
      [wer, bis, _jetzt],
    );
    return _db.updatedRows == 1;
  }

  void gibFrei(String wer) =>
      _db.execute('DELETE FROM sperre WHERE wer = ?', [wer]);

  // --- Letzter Lauf --------------------------------------------------------

  Laufbericht? get letzterLauf {
    final z = _db.select('SELECT wert FROM lauf WHERE id = 0');
    if (z.isEmpty) return null;
    return Laufbericht.ausJson(
      (jsonDecode(z.first['wert'] as String) as Map).cast<String, Object?>(),
    );
  }

  set letzterLauf(Laufbericht? b) => b == null
      ? _db.execute('DELETE FROM lauf')
      : _db.execute('INSERT OR REPLACE INTO lauf VALUES (0, ?)', [
          jsonEncode(b.alsJson()),
        ]);
}

/// Was der Nutzer eingestellt hat.
class Sicherungseinstellungen {
  const Sicherungseinstellungen({
    this.an = false,
    this.videos = true,
    this.nurWlan = true,
    this.nurBeimLaden = false,
    this.alben = const [],
    this.vomTelefon = true,
    this.favoritenUebernehmen = false,
    this.albenUebernehmen = const [],
  });

  factory Sicherungseinstellungen.ausJson(Map<String, Object?> j) =>
      Sicherungseinstellungen(
        an: j['an'] == true,
        videos: j['videos'] != false,
        nurWlan: j['nurWlan'] != false,
        nurBeimLaden: j['nurBeimLaden'] == true,
        alben: [...?(j['alben'] as List?)?.cast<String>()],
        vomTelefon: j['vomTelefon'] != false,
        favoritenUebernehmen: j['favoritenUebernehmen'] == true,
        albenUebernehmen: [
          ...?(j['albenUebernehmen'] as List?)?.cast<String>(),
        ],
      );

  final bool an;
  final bool videos;
  final bool nurWlan;

  /// Gilt im Hintergrund; in der offenen App sichert sie auch ohne Kabel.
  final bool nurBeimLaden;

  /// Die Kennungen der Alben; leer heisst alle Fotos.
  final List<String> alben;

  /// Ob „In den Papierkorb“ das Häkchen „Auch vom Telefon löschen“ schon
  /// gesetzt hat (#205) – die zuletzt getroffene Wahl.
  final bool vomTelefon;

  /// Ob Favoriten des Telefons in der Bibliothek Favorit werden (#542).
  final bool favoritenUebernehmen;

  /// Die Alben des Telefons, die zu Alben der Bibliothek werden (#542).
  final List<String> albenUebernehmen;

  Map<String, Object?> alsJson() => {
    'an': an,
    'videos': videos,
    'nurWlan': nurWlan,
    'nurBeimLaden': nurBeimLaden,
    'alben': alben,
    'vomTelefon': vomTelefon,
    'favoritenUebernehmen': favoritenUebernehmen,
    'albenUebernehmen': albenUebernehmen,
  };

  Sicherungseinstellungen mit({
    bool? an,
    bool? videos,
    bool? nurWlan,
    bool? nurBeimLaden,
    List<String>? alben,
    bool? vomTelefon,
    bool? favoritenUebernehmen,
    List<String>? albenUebernehmen,
  }) => Sicherungseinstellungen(
    an: an ?? this.an,
    videos: videos ?? this.videos,
    nurWlan: nurWlan ?? this.nurWlan,
    nurBeimLaden: nurBeimLaden ?? this.nurBeimLaden,
    alben: alben ?? this.alben,
    vomTelefon: vomTelefon ?? this.vomTelefon,
    favoritenUebernehmen: favoritenUebernehmen ?? this.favoritenUebernehmen,
    albenUebernehmen: albenUebernehmen ?? this.albenUebernehmen,
  );
}

/// Wie der letzte Lauf ausging – für die Anzeige, auch nach einem Lauf im
/// Hintergrund.
class Laufbericht {
  const Laufbericht({
    required this.ende,
    required this.gesamt,
    required this.offen,
    required this.hochgeladen,
    required this.vorhanden,
    required this.fehlgeschlagen,
    required this.vollstaendig,
    this.abgelehnt = 0,
    this.abbruch,
  });

  factory Laufbericht.ausJson(Map<String, Object?> j) => Laufbericht(
    ende: DateTime.fromMillisecondsSinceEpoch(j['ende']! as int),
    gesamt: j['gesamt']! as int,
    offen: j['offen']! as int,
    hochgeladen: j['hochgeladen']! as int,
    vorhanden: j['vorhanden']! as int,
    fehlgeschlagen: j['fehlgeschlagen']! as int,
    vollstaendig: j['vollstaendig'] == true,
    abgelehnt: j['abgelehnt'] as int? ?? 0,
    abbruch: Laufabbruch.values.asNameMap()[j['abbruch']],
  );

  final DateTime ende;

  /// Einträge in den gewählten Alben.
  final int gesamt;

  /// Davon nach dem Lauf noch zu tun (ohne die fehlgeschlagenen).
  final int offen;

  /// In diesem Lauf hochgeladen.
  final int hochgeladen;

  /// In diesem Lauf als schon vorhanden erkannt (Prüfsumme bekannt).
  final int vorhanden;

  /// Wegen eines Fehlers nicht sicher (siehe `Fortschritt`).
  final int fehlgeschlagen;

  /// Ob der Lauf bis zum Ende kam (und nicht abgebrochen wurde).
  final bool vollstaendig;

  /// Davon vom Server endgültig abgelehnt (etwa ein Format, das er nicht
  /// liest). Ein weiterer Lauf ändert daran nichts.
  final int abgelehnt;

  /// Warum der Lauf vorzeitig aufhörte, wenn es am Server lag (#531).
  final Laufabbruch? abbruch;

  /// Ob alles sicher ist, was sich sichern lässt (#531): Der Lauf kam zu
  /// Ende, nichts ist offen, und was fehlschlug, lehnte der Server
  /// endgültig ab. Erst dann darf die Sofortsicherung von iOS hören, dass
  /// sie ältere Fotos nicht mehr nachreichen muss – ein Foto, das nur
  /// gerade scheiterte (oder für zwölf Stunden pausiert), wäre sonst
  /// verloren, bis es sich ändert.
  bool get geschafft =>
      vollstaendig &&
      abbruch == null &&
      offen == 0 &&
      fehlgeschlagen <= abgelehnt;

  Map<String, Object?> alsJson() => {
    'ende': ende.millisecondsSinceEpoch,
    'gesamt': gesamt,
    'offen': offen,
    'hochgeladen': hochgeladen,
    'vorhanden': vorhanden,
    'fehlgeschlagen': fehlgeschlagen,
    'vollstaendig': vollstaendig,
    'abgelehnt': abgelehnt,
    if (abbruch != null) 'abbruch': abbruch!.name,
  };
}

/// Warum ein Lauf vorzeitig aufhörte, ohne dass eine Datei schuld war.
enum Laufabbruch {
  /// Der Server hat keinen Platz mehr (507, oder `api/v1/speicher` sagt
  /// „voll“).
  serverVoll,

  /// Der Server antwortet nicht oder ist nicht bereit (keine Verbindung,
  /// 429, 502–504) – auch nach den Wiederholungen.
  serverWeg,

  /// Das Konto hat seine Speichergrenze erreicht (507 mit
  /// `pv_kontingent_voll`, #698) – der Server hätte noch Platz.
  kontingentVoll,
}
