import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

/// Was der Server über seine Nutzer weiss: Konten, angemeldete Geräte,
/// Wiederherstellungscodes, Verknüpfungen mit einem OIDC-Anbieter, die
/// Freigaben nach aussen und die Alben, die Konten untereinander teilen.
///
/// Getrennt von den Bibliotheken (eine je Konto, Schema der App), weil es
/// keine Bibliothek gibt, zu der diese Daten gehören – und weil eine
/// Bibliothek sich so ohne Zugangsdaten sichern und weitergeben lässt.
///
/// SQLite ohne drift: wenige Tabellen, einfache Abfragen. Synchron, weil
/// jede Abfrage hier Mikrosekunden dauert; das Rechnen (Argon2id) liegt
/// nicht hier.
class Serverdatenbank {
  Serverdatenbank._(this.db);

  /// Öffnet `server.sqlite` in [datei] oder legt sie an und bringt das
  /// Schema auf den neuesten Stand.
  factory Serverdatenbank.oeffne(File datei) {
    datei.parent.createSync(recursive: true);
    // Nur für den Besitzer: Hier stehen die Prüfwerte der Passwörter und
    // Tokens. SQLite legt WAL und Sperrdatei mit denselben Rechten an.
    if (!datei.existsSync()) {
      datei.createSync();
      if (!Platform.isWindows) Process.runSync('chmod', ['600', datei.path]);
    }
    return Serverdatenbank._(sqlite3.open(datei.path)).._bereite();
  }

  /// Nur im Speicher – für Prüfstände.
  factory Serverdatenbank.imSpeicher() =>
      Serverdatenbank._(sqlite3.openInMemory()).._bereite();

  final Database db;

  /// Wirft, wenn die Datenbank kein Schreiben annimmt (#535): nur lesend
  /// geöffnet, die Datei gesperrt. Schreibt selbst nichts.
  void pruefeSchreibbar() {
    // Mitten in einer Transaktion schreibt die Datenbank gerade.
    if (!db.autocommit) return;
    db.execute('BEGIN IMMEDIATE');
    db.execute('ROLLBACK');
  }

  static const schema = 22;

  void _bereite() {
    db.execute('PRAGMA journal_mode = WAL');
    db.execute('PRAGMA foreign_keys = ON');
    // Die Verwaltung auf der Kommandozeile schreibt, während der Server
    // läuft: Wer gerade nicht darf, wartet kurz statt zu scheitern.
    db.execute('PRAGMA busy_timeout = 5000');
    final stand = db.select('PRAGMA user_version').single.columnAt(0) as int;
    if (stand > schema) {
      throw StateError(
        'server.sqlite hat Schema $stand, dieser Server kennt nur $schema – '
        'ein neuerer Server hat sie schon umgestellt.',
      );
    }
    if (stand < 1) {
      db.execute('''
        BEGIN;
        CREATE TABLE konten (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL UNIQUE COLLATE NOCASE,
          passwort TEXT,
          totp TEXT,
          totp_letzter_schritt INTEGER NOT NULL DEFAULT 0,
          verwalter INTEGER NOT NULL DEFAULT 0,
          fehlversuche INTEGER NOT NULL DEFAULT 0,
          gesperrt_bis INTEGER,
          angelegt INTEGER NOT NULL
        );
        CREATE TABLE wiederherstellung (
          konto TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          pruefwert TEXT NOT NULL,
          PRIMARY KEY (konto, pruefwert)
        );
        CREATE TABLE geraete (
          id TEXT PRIMARY KEY,
          konto TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          name TEXT NOT NULL,
          pruefwert TEXT NOT NULL UNIQUE,
          angelegt INTEGER NOT NULL,
          zuletzt INTEGER NOT NULL,
          adresse TEXT
        );
        CREATE INDEX geraete_konto ON geraete(konto);
        CREATE TABLE oidc (
          aussteller TEXT NOT NULL,
          subjekt TEXT NOT NULL,
          konto TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          angelegt INTEGER NOT NULL,
          PRIMARY KEY (aussteller, subjekt)
        );
        PRAGMA user_version = 1;
        COMMIT;
      ''');
    }
    if (stand < 2) {
      // Freigaben nach aussen (Issue #106): Der Link selbst steht nur
      // verschlüsselt da (zum erneuten Anzeigen); gesucht wird über seinen
      // SHA-256. Eine Kopie von server.sqlite allein öffnet keine Freigabe.
      db.execute('''
        BEGIN;
        CREATE TABLE freigaben (
          id TEXT PRIMARY KEY,
          konto TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          pruefwert TEXT NOT NULL UNIQUE,
          link TEXT NOT NULL,
          geheimnis TEXT NOT NULL,
          titel TEXT NOT NULL,
          album TEXT,
          aufnahmen TEXT,
          passwort TEXT,
          herunterladen INTEGER NOT NULL DEFAULT 0,
          angelegt INTEGER NOT NULL,
          ablauf INTEGER,
          aufrufe INTEGER NOT NULL DEFAULT 0,
          zuletzt INTEGER
        );
        CREATE INDEX freigaben_konto ON freigaben(konto);
        PRAGMA user_version = 2;
        COMMIT;
      ''');
    }
    if (stand < 3) {
      // Gäste laden über einen Link hoch (Issue #106). Was sie schicken,
      // ist erst ein Beitrag: geprüft in einem eigenen Prozess, gezeigt
      // dem Besitzer, und erst nach seinem Ja in der Bibliothek.
      db.execute('''
        BEGIN;
        ALTER TABLE freigaben ADD COLUMN hochladen INTEGER NOT NULL DEFAULT 0;
        CREATE TABLE gastbeitraege (
          id TEXT PRIMARY KEY,
          freigabe TEXT NOT NULL REFERENCES freigaben(id) ON DELETE CASCADE,
          konto TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          name TEXT NOT NULL,
          von TEXT,
          groesse INTEGER NOT NULL,
          absender TEXT,
          zustand TEXT NOT NULL,
          befund TEXT,
          angelegt INTEGER NOT NULL
        );
        CREATE INDEX gastbeitraege_konto ON gastbeitraege(konto);
        CREATE INDEX gastbeitraege_freigabe ON gastbeitraege(freigabe);
        PRAGMA user_version = 3;
        COMMIT;
      ''');
    }
    if (stand < 4) {
      db.execute('''
        BEGIN;
        ALTER TABLE konten ADD COLUMN anmelde_stand INTEGER NOT NULL DEFAULT 0;
        PRAGMA user_version = 4;
        COMMIT;
      ''');
    }
    if (stand < 5) {
      // Passkeys (#277): nur der öffentliche Schlüssel als COSE, an den
      // Hostnamen gebunden, unter dem er angelegt wurde.
      db.execute('''
        BEGIN;
        CREATE TABLE IF NOT EXISTS passkeys (
          id TEXT PRIMARY KEY,
          konto TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          name TEXT NOT NULL,
          rp TEXT NOT NULL,
          schluessel BLOB NOT NULL,
          zaehler INTEGER NOT NULL DEFAULT 0,
          angelegt INTEGER NOT NULL,
          zuletzt INTEGER
        );
        CREATE INDEX IF NOT EXISTS passkeys_konto ON passkeys(konto);
        PRAGMA user_version = 5;
        COMMIT;
      ''');
    }
    if (stand < 6) {
      // Alben zwischen Konten teilen (#105): wer welches Album mit wem
      // teilt, und was ein anderes Konto in ein geteiltes Album gelegt hat.
      db.execute('''
        BEGIN;
        CREATE TABLE IF NOT EXISTS albumteilungen (
          id TEXT PRIMARY KEY,
          besitzer TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          album TEXT NOT NULL,
          empfaenger TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          beitragen INTEGER NOT NULL DEFAULT 0,
          angelegt INTEGER NOT NULL,
          UNIQUE (besitzer, album, empfaenger)
        );
        CREATE INDEX IF NOT EXISTS albumteilungen_empfaenger
          ON albumteilungen(empfaenger);
        CREATE TABLE IF NOT EXISTS kontobeitraege (
          besitzer TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          aufnahme TEXT NOT NULL,
          von TEXT REFERENCES konten(id) ON DELETE SET NULL,
          name TEXT NOT NULL,
          angelegt INTEGER NOT NULL,
          PRIMARY KEY (besitzer, aufnahme)
        );
        PRAGMA user_version = 6;
        COMMIT;
      ''');
    }
    if (stand < 7) {
      // Neue Beiträge für den Besitzer (#295): in welches Album, und ob er
      // sie schon gesehen hat. Was vorher kam, gilt als gesehen. Nur, was
      // fehlt – wie die anderen Schritte lässt sich dieser wiederholen.
      final spalten = {
        for (final z in db.select('PRAGMA table_info(kontobeitraege)'))
          z['name'] as String,
      };
      db.execute('''
        BEGIN;
        ${spalten.contains('album') ? '' : 'ALTER TABLE kontobeitraege ADD COLUMN album TEXT;'}
        ${spalten.contains('gesehen') ? '' : 'ALTER TABLE kontobeitraege ADD COLUMN gesehen INTEGER NOT NULL DEFAULT 1;'}
        CREATE INDEX IF NOT EXISTS kontobeitraege_neu
          ON kontobeitraege(besitzer, album) WHERE gesehen = 0;
        PRAGMA user_version = 7;
        COMMIT;
      ''');
    }
    if (stand < 8) {
      // Partnerfreigabe (#293): Ein Konto lässt ein anderes seine ganze
      // Bibliothek sehen.
      db.execute('''
        BEGIN;
        CREATE TABLE IF NOT EXISTS partnerfreigaben (
          besitzer TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          partner TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          angelegt INTEGER NOT NULL,
          PRIMARY KEY (besitzer, partner)
        );
        CREATE INDEX IF NOT EXISTS partnerfreigaben_partner
          ON partnerfreigaben(partner);
        PRAGMA user_version = 8;
        COMMIT;
      ''');
    }
    if (stand < 9) {
      // Kommentare und „Gefällt mir“ in geteilten Alben (#297). Wie die
      // Teilungen neben den Konten, nicht in der Bibliothek des Besitzers:
      // Sie stammen von anderen Konten. `aufnahme` leer heisst: zum Album.
      db.execute('''
        BEGIN;
        CREATE TABLE IF NOT EXISTS albumkommentare (
          id TEXT PRIMARY KEY,
          besitzer TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          album TEXT NOT NULL,
          aufnahme TEXT,
          von TEXT REFERENCES konten(id) ON DELETE SET NULL,
          name TEXT NOT NULL,
          text TEXT NOT NULL,
          angelegt INTEGER NOT NULL
        );
        CREATE INDEX IF NOT EXISTS albumkommentare_album
          ON albumkommentare(besitzer, album, angelegt);
        CREATE TABLE IF NOT EXISTS albumgefaellt (
          besitzer TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          album TEXT NOT NULL,
          aufnahme TEXT NOT NULL,
          von TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          angelegt INTEGER NOT NULL,
          PRIMARY KEY (besitzer, album, aufnahme, von)
        );
        PRAGMA user_version = 9;
        COMMIT;
      ''');
    }
    if (stand < 10) {
      // Alben, die sich selbst füllen (#298): mit den Fotos bestimmter
      // Personen, wahlweise erst ab einem Datum. `aufgenommen` hält fest,
      // was die Regel schon einmal hineingelegt hat – nimmt der Besitzer
      // ein Foto wieder heraus, kommt es nicht zurück.
      //
      // Partnerfreigabe eingeschränkt und in der Zeitleiste (#299): `ab`
      // und `personen` setzt der Besitzer, `in_zeitleiste` der Partner.
      final spalten = {
        for (final z in db.select('PRAGMA table_info(partnerfreigaben)'))
          z['name'] as String,
      };
      db.execute('''
        BEGIN;
        CREATE TABLE IF NOT EXISTS albumregeln (
          besitzer TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          album TEXT NOT NULL,
          personen TEXT NOT NULL,
          alle INTEGER NOT NULL DEFAULT 0,
          ab INTEGER,
          angelegt INTEGER NOT NULL,
          PRIMARY KEY (besitzer, album)
        );
        CREATE TABLE IF NOT EXISTS albumregel_aufgenommen (
          besitzer TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          album TEXT NOT NULL,
          aufnahme TEXT NOT NULL,
          PRIMARY KEY (besitzer, album, aufnahme)
        );
        ${spalten.contains('ab') ? '' : 'ALTER TABLE partnerfreigaben ADD COLUMN ab INTEGER;'}
        ${spalten.contains('personen') ? '' : 'ALTER TABLE partnerfreigaben ADD COLUMN personen TEXT;'}
        ${spalten.contains('in_zeitleiste') ? '' : 'ALTER TABLE partnerfreigaben ADD COLUMN in_zeitleiste INTEGER NOT NULL DEFAULT 0;'}
        PRAGMA user_version = 10;
        COMMIT;
      ''');
    }
    if (stand < 11) {
      // Nachlasskontakte (#300): wer Zugang zur Bibliothek eines Kontos
      // verlangen darf, ob er es getan hat, und seit wann er gilt.
      // `partnerfreigaben.nachlass` markiert eine Freigabe, die erst mit
      // dem Zugang entstand – sie geht mit ihm.
      final spalten = {
        for (final z in db.select('PRAGMA table_info(partnerfreigaben)'))
          z['name'] as String,
      };
      db.execute('''
        BEGIN;
        CREATE TABLE IF NOT EXISTS nachlass (
          besitzer TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          kontakt TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          frist_tage INTEGER NOT NULL,
          angelegt INTEGER NOT NULL,
          angefordert INTEGER,
          abgelehnt INTEGER,
          freigegeben INTEGER,
          PRIMARY KEY (besitzer, kontakt)
        );
        CREATE INDEX IF NOT EXISTS nachlass_kontakt ON nachlass(kontakt);
        ${spalten.contains('nachlass') ? '' : 'ALTER TABLE partnerfreigaben ADD COLUMN nachlass INTEGER NOT NULL DEFAULT 0;'}
        PRAGMA user_version = 11;
        COMMIT;
      ''');
    }
    if (stand < 12) {
      final spalten = db
          .select('PRAGMA table_info(geraete)')
          .map((r) => r['name'])
          .toSet();
      db.execute('BEGIN');
      try {
        for (final feld in const {
          'client_fassung': 'TEXT',
          'client_schema': 'INTEGER',
          'client_plattform': 'TEXT',
          'client_offen': 'INTEGER',
          'client_gemeldet': 'INTEGER',
          'client_abgleich': 'INTEGER',
        }.entries) {
          if (!spalten.contains(feld.key)) {
            db.execute(
              'ALTER TABLE geraete ADD COLUMN ${feld.key} ${feld.value}',
            );
          }
        }
        db.execute('PRAGMA user_version = 12');
        db.execute('COMMIT');
      } on Object {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
    if (stand < 13) {
      // Falsche Passwörter je Freigabe (#426), wie bei den Konten: Nach
      // fünf in Folge ist der Link eine Weile gesperrt, gleich von welcher
      // Adresse geraten wird. Nur, was fehlt – wie Schritt 12.
      final spalten = db
          .select('PRAGMA table_info(freigaben)')
          .map((r) => r['name'])
          .toSet();
      db.execute('BEGIN');
      try {
        if (spalten.isNotEmpty) {
          for (final feld in const {
            'fehlversuche': 'INTEGER NOT NULL DEFAULT 0',
            'gesperrt_bis': 'INTEGER',
          }.entries) {
            if (!spalten.contains(feld.key)) {
              db.execute(
                'ALTER TABLE freigaben ADD COLUMN ${feld.key} ${feld.value}',
              );
            }
          }
        }
        db.execute('PRAGMA user_version = 13');
        db.execute('COMMIT');
      } on Object {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
    if (stand < 14) {
      // Den Ort an andere Konten weitergeben (#463): je Albumteilung und je
      // Partnerfreigabe. Ohne diese Erlaubnis bekommt der Empfänger Fotos
      // ohne Ort; was schon geteilt ist, bleibt so – Vorgabe 0. Nur, was
      // fehlt – wie Schritt 12.
      db.execute('BEGIN');
      try {
        for (final tabelle in const ['albumteilungen', 'partnerfreigaben']) {
          final spalten = db
              .select('PRAGMA table_info($tabelle)')
              .map((r) => r['name'])
              .toSet();
          if (spalten.isNotEmpty && !spalten.contains('mit_ort')) {
            db.execute(
              'ALTER TABLE $tabelle ADD COLUMN mit_ort INTEGER NOT NULL '
              'DEFAULT 0',
            );
          }
        }
        db.execute('PRAGMA user_version = 14');
        db.execute('COMMIT');
      } on Object {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
    if (stand < 15) {
      // Ein Wasserzeichen je Freigabe (#497): die Einstellungen samt dem
      // PNG, das in die Bilder der Gäste eingerechnet wird, als JSON
      // (`Wasserzeichen.kodiert`). Bestehende Links bleiben ohne – NULL.
      // Daneben seine Kennung (`Wasserzeichen.kennung`, beim Anlegen
      // gerechnet): Jeder Abruf eines Gastes sucht die Freigabe, und
      // dafür das ganze PNG zu lesen und zu hashen, kostete mehr als die
      // fertige Datei auszuliefern. Gelesen wird das Zeichen nur noch, wenn
      // ein Bild neu zu rechnen ist. Nur, was fehlt – wie Schritt 12.
      final spalten = db
          .select('PRAGMA table_info(freigaben)')
          .map((r) => r['name'])
          .toSet();
      db.execute('BEGIN');
      try {
        if (spalten.isNotEmpty && !spalten.contains('wasserzeichen')) {
          db.execute('ALTER TABLE freigaben ADD COLUMN wasserzeichen TEXT');
        }
        if (spalten.isNotEmpty && !spalten.contains('wasserzeichen_kennung')) {
          db.execute(
            'ALTER TABLE freigaben ADD COLUMN wasserzeichen_kennung TEXT',
          );
        }
        db.execute('PRAGMA user_version = 15');
        db.execute('COMMIT');
      } on Object {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
    if (stand < 16) {
      // API-Schlüssel mit eingeschränkten Rechten (#542): für Skripte,
      // Home Assistant und Bilderrahmen, je Konto. Wie bei den Geräten
      // steht nur der SHA-256 des Schlüssels hier. `rechte` und `alben`
      // als JSON (siehe `Apischluessel`); `alben` NULL heisst die ganze
      // Bibliothek.
      db.execute('''
        BEGIN;
        CREATE TABLE IF NOT EXISTS apischluessel (
          id TEXT PRIMARY KEY,
          konto TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
          name TEXT NOT NULL,
          pruefwert TEXT NOT NULL UNIQUE,
          rechte TEXT NOT NULL,
          alben TEXT,
          angelegt INTEGER NOT NULL,
          ablauf INTEGER,
          zuletzt INTEGER,
          adresse TEXT
        );
        CREATE INDEX IF NOT EXISTS apischluessel_konto ON apischluessel(konto);
        PRAGMA user_version = 16;
        COMMIT;
      ''');
    }
    if (stand < 17) {
      // Zeitkapseln (#612): Eine Albumteilung kann erst ab einem Tag
      // aufgehen. NULL heisst sofort – so bleibt alles Geteilte, wie es
      // war. Nur, was fehlt – wie Schritt 12.
      final spalten = db
          .select('PRAGMA table_info(albumteilungen)')
          .map((r) => r['name'])
          .toSet();
      db.execute('BEGIN');
      try {
        if (spalten.isNotEmpty && !spalten.contains('frei_ab')) {
          db.execute('ALTER TABLE albumteilungen ADD COLUMN frei_ab INTEGER');
        }
        db.execute('PRAGMA user_version = 17');
        db.execute('COMMIT');
      } on Object {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
    if (stand < 18) {
      // Eine Grenze je Konto (#698), in Bytes. NULL heisst keine – so
      // bleibt jedes bestehende Konto, wie es war. Nur, was fehlt – wie
      // Schritt 12.
      final spalten = db
          .select('PRAGMA table_info(konten)')
          .map((r) => r['name'])
          .toSet();
      db.execute('BEGIN');
      try {
        if (!spalten.contains('kontingent')) {
          db.execute('ALTER TABLE konten ADD COLUMN kontingent INTEGER');
        }
        db.execute('PRAGMA user_version = 18');
        db.execute('COMMIT');
      } on Object {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
    if (stand < 19) {
      // Familiengruppen (#724): Ein Konto fasst andere zu Gruppen
      // zusammen und teilt Alben und seine Bibliothek mit der ganzen
      // Gruppe. Die Rechte bleiben je Mitglied eine Zeile in
      // `albumteilungen` bzw. `partnerfreigaben` – jetzt mit `gruppe`, damit
      // jede Zugriffsprüfung bleibt, wie sie ist. Geht die Gruppe, gehen
      // ihre Zeilen mit. Nur, was fehlt – wie Schritt 12.
      db.execute('BEGIN');
      try {
        db.execute('''
          CREATE TABLE IF NOT EXISTS familiengruppen (
            id TEXT PRIMARY KEY,
            besitzer TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
            name TEXT NOT NULL,
            partner INTEGER NOT NULL DEFAULT 0,
            partner_mit_ort INTEGER NOT NULL DEFAULT 0,
            angelegt INTEGER NOT NULL
          )
        ''');
        db.execute(
          'CREATE UNIQUE INDEX IF NOT EXISTS familiengruppen_name '
          'ON familiengruppen(besitzer, name COLLATE NOCASE)',
        );
        db.execute('''
          CREATE TABLE IF NOT EXISTS familiengruppen_mitglieder (
            gruppe TEXT NOT NULL REFERENCES familiengruppen(id)
              ON DELETE CASCADE,
            konto TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
            angelegt INTEGER NOT NULL,
            PRIMARY KEY (gruppe, konto)
          )
        ''');
        db.execute(
          'CREATE INDEX IF NOT EXISTS familiengruppen_mitglieder_konto '
          'ON familiengruppen_mitglieder(konto)',
        );
        db.execute('''
          CREATE TABLE IF NOT EXISTS gruppenteilungen (
            gruppe TEXT NOT NULL REFERENCES familiengruppen(id)
              ON DELETE CASCADE,
            album TEXT NOT NULL,
            beitragen INTEGER NOT NULL DEFAULT 0,
            mit_ort INTEGER NOT NULL DEFAULT 0,
            frei_ab INTEGER,
            angelegt INTEGER NOT NULL,
            PRIMARY KEY (gruppe, album)
          )
        ''');
        for (final tabelle in const ['albumteilungen', 'partnerfreigaben']) {
          final spalten = db
              .select('PRAGMA table_info($tabelle)')
              .map((r) => r['name'])
              .toSet();
          if (spalten.isNotEmpty && !spalten.contains('gruppe')) {
            db.execute(
              'ALTER TABLE $tabelle ADD COLUMN gruppe TEXT '
              'REFERENCES familiengruppen(id) ON DELETE CASCADE',
            );
          }
        }
        db.execute('PRAGMA user_version = 19');
        db.execute('COMMIT');
      } on Object {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
    if (stand < 20) {
      // Neues von der Familie (#721): bis wann ein Konto einen Ort
      // gesehen hat – `geteilt:<Teilung>`, `partner:<Konto>`,
      // `album:<Album>` oder `*` für alles, was keinen eigenen Stand hat.
      // Wer schon da ist, hat bis jetzt alles gesehen: Sonst stünde nach
      // dem Update jedes geteilte Foto als neu da.
      //
      // `albumeingang` hält fest, seit wann eine Aufnahme in einem
      // geteilten Album liegt – album_assets in der Bibliothek kennt
      // keine Zeit. Die Zeile mit leerer Aufnahme sagt, wann das Album
      // zuletzt angesehen wurde.
      db.execute('BEGIN');
      try {
        db.execute('''
          CREATE TABLE IF NOT EXISTS neuigkeiten_gesehen (
            konto TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
            ort TEXT NOT NULL,
            bis INTEGER NOT NULL,
            PRIMARY KEY (konto, ort)
          )
        ''');
        db.execute('''
          CREATE TABLE IF NOT EXISTS albumeingang (
            besitzer TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
            album TEXT NOT NULL,
            aufnahme TEXT NOT NULL,
            seit INTEGER NOT NULL,
            PRIMARY KEY (besitzer, album, aufnahme)
          )
        ''');
        db.execute(
          'INSERT OR IGNORE INTO neuigkeiten_gesehen (konto, ort, bis) '
          "SELECT id, '*', ? FROM konten",
          [DateTime.now().millisecondsSinceEpoch],
        );
        db.execute('PRAGMA user_version = 20');
        db.execute('COMMIT');
      } on Object {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
    if (stand < 21) {
      // Wie es um die Sicherung eines Telefons steht (#760): wann es
      // zuletzt einen Lauf meldete, wann zuletzt einen ohne Fehler
      // („zuletzt gesichert“), wie viele Aufnahmen offen blieben, der
      // Fehler des letzten Laufs und wann der Verwalter über den jetzigen
      // Ausfall benachrichtigt wurde – nur Zähler und Zeitpunkte. Bestehende
      // Geräte beginnen ohne Meldung. Nur, was fehlt – wie Schritt 12.
      final spalten = db
          .select('PRAGMA table_info(geraete)')
          .map((r) => r['name'])
          .toSet();
      db.execute('BEGIN');
      try {
        for (final feld in const {
          'sicherung_gemeldet': 'INTEGER',
          'sicherung_erfolg': 'INTEGER',
          'sicherung_offen': 'INTEGER',
          'sicherung_fehler': 'TEXT',
          'sicherung_gewarnt': 'INTEGER',
        }.entries) {
          if (!spalten.contains(feld.key)) {
            db.execute(
              'ALTER TABLE geraete ADD COLUMN ${feld.key} ${feld.value}',
            );
          }
        }
        db.execute('PRAGMA user_version = 21');
        db.execute('COMMIT');
      } on Object {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
    // Schritt 22 hängt nicht von Schritt 21 ab: Beide entstanden zur
    // gleichen Zeit, und ein Stand von 20 wie einer von 21 kommt zu den
    // Kalendertabellen.
    if (stand < 22) {
      // Termine aus dem Familienkalender (#763), je Konto: eine Zeile je
      // Kalender, seine Einträge als JSON (`Kalendereintrag.alsJson`). Die
      // Abo-Adresse steht nur verschlüsselt da, wie die Adresse eines
      // Freigabe-Links – wer sie hat, liest den ganzen Kalender. Nicht in
      // der Bibliothek: Termine gehören dem Konto, nicht der Sammlung, und
      // eine eigene Tabelle dort hätte das Bibliotheksformat erhöht. Nur,
      // was fehlt – wie Schritt 12.
      db.execute('BEGIN');
      try {
        db.execute('''
          CREATE TABLE IF NOT EXISTS kalenderquellen (
            id TEXT PRIMARY KEY,
            konto TEXT NOT NULL REFERENCES konten(id) ON DELETE CASCADE,
            name TEXT NOT NULL,
            art TEXT NOT NULL,
            adresse TEXT,
            aktiv INTEGER NOT NULL DEFAULT 1,
            eintraege TEXT NOT NULL DEFAULT '[]',
            abgerufen INTEGER,
            fehler TEXT,
            angelegt INTEGER NOT NULL
          )
        ''');
        db.execute(
          'CREATE INDEX IF NOT EXISTS kalenderquellen_konto '
          'ON kalenderquellen(konto)',
        );
        db.execute('''
          CREATE TABLE IF NOT EXISTS kalendereinstellungen (
            konto TEXT PRIMARY KEY REFERENCES konten(id) ON DELETE CASCADE,
            ausschluss TEXT NOT NULL DEFAULT '[]',
            an_partner INTEGER NOT NULL DEFAULT 0
          )
        ''');
        db.execute('PRAGMA user_version = 22');
        db.execute('COMMIT');
      } on Object {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
  }

  void schliesse() => db.close();
}
