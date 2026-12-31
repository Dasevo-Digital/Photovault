import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:kern/protokoll.dart';
import 'package:crypto/crypto.dart';

import '../albumregeln.dart';
import '../albumteilungen.dart';
import '../familiengruppen.dart';
import '../neuigkeiten.dart';
import '../nachlass.dart';
import '../freigaben.dart';
import '../gastbeitraege.dart';
import '../kalender.dart';
import 'package:kern/abgleich/anmeldung.dart' show kontonameGueltig;
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

import 'apischluessel.dart';
import 'bremse.dart';
import 'passkeys.dart';
import 'passwort.dart';
import 'serverdatenbank.dart';
import 'totp.dart';
import 'tresorschluessel.dart';

/// Ein Konto auf dem Server – mit eigener Bibliothek.
class Konto {
  const Konto({
    required this.id,
    required this.name,
    required this.verwalter,
    required this.hatPasswort,
    required this.hatTotp,
    required this.angelegt,
    this.gesperrtBis,
    this.kontingent,
  });

  final String id;
  final String name;
  final bool verwalter;
  final bool hatPasswort;
  final bool hatTotp;
  final DateTime angelegt;

  /// Nach zu vielen Fehlversuchen gesperrt bis dann.
  final DateTime? gesperrtBis;

  /// Wie viel die Bibliothek des Kontos höchstens belegen darf, in Bytes
  /// (#698); `null` ohne Grenze. Der Papierkorb zählt mit, Beiträge
  /// anderer zu seinen Alben auch.
  final int? kontingent;

  static Konto _aus(Row z) => Konto(
    id: z['id'] as String,
    name: z['name'] as String,
    verwalter: z['verwalter'] == 1,
    hatPasswort: z['passwort'] != null,
    hatTotp: z['totp'] != null,
    angelegt: DateTime.fromMillisecondsSinceEpoch(z['angelegt'] as int),
    gesperrtBis: z['gesperrt_bis'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(z['gesperrt_bis'] as int),
    kontingent: z['kontingent'] as int?,
  );
}

/// Ein angemeldetes Gerät: ein Token, einzeln abmeldbar.
class Geraet {
  const Geraet({
    required this.id,
    required this.konto,
    required this.name,
    required this.angelegt,
    required this.zuletzt,
    this.adresse,
    this.clientFassung,
    this.clientSchema,
    this.clientPlattform,
    this.clientOffen,
    this.clientGemeldet,
    this.clientAbgleich,
    this.sicherungGemeldet,
    this.sicherungErfolg,
    this.sicherungOffen,
    this.sicherungFehler,
    this.sicherungGewarnt,
  });

  final String id;
  final String konto;
  final String name;
  final DateTime angelegt;
  final DateTime zuletzt;
  final String? adresse;
  final String? clientFassung, clientPlattform;
  final int? clientSchema, clientOffen;
  final DateTime? clientGemeldet, clientAbgleich;

  /// Wann das Telefon zuletzt einen Lauf seiner Sicherung meldete (#760);
  /// `null`: Es sichert nicht (ein Rechner, ein Browser) oder ist eine
  /// ältere Handy-App.
  final DateTime? sicherungGemeldet;

  /// Wann zuletzt einen Lauf ohne Fehler – „zuletzt gesichert“.
  final DateTime? sicherungErfolg;

  /// Wie viele Aufnahmen nach dem letzten Lauf noch nicht sicher waren.
  final int? sicherungOffen;

  /// Warum der letzte Lauf nicht durchkam (ein Kennwort wie
  /// `serverVoll`); `null`, wenn er es tat.
  final String? sicherungFehler;

  /// Wann der Verwalter über den jetzigen Ausfall benachrichtigt wurde;
  /// ein Lauf ohne Fehler setzt es zurück.
  final DateTime? sicherungGewarnt;

  /// Ob das Telefon seit mehr als [schwelle] nicht gesichert hat (#760).
  /// Hat es noch nie einen Lauf ohne Fehler gemeldet, zählt die Zeit ab
  /// der Anmeldung. Ohne [schwelle] nie.
  bool sicherungUeberfaellig(DateTime jetzt, Duration? schwelle) =>
      schwelle != null &&
      sicherungGemeldet != null &&
      jetzt.difference(sicherungErfolg ?? angelegt) > schwelle;

  /// [ueberfaellig] kommt vom [Kontodienst], der die Schwelle kennt.
  Map<String, Object?> alsJson({bool? ueberfaellig}) => {
    'id': id,
    'name': name,
    'angelegt': angelegt.toUtc().toIso8601String(),
    'zuletzt': zuletzt.toUtc().toIso8601String(),
    'adresse': adresse,
    'clientFassung': clientFassung,
    'clientSchema': clientSchema,
    'clientPlattform': clientPlattform,
    'clientOffen': clientOffen,
    'clientGemeldet': clientGemeldet?.toUtc().toIso8601String(),
    'clientAbgleich': clientAbgleich?.toUtc().toIso8601String(),
    // Nur bei Telefonen, die ihre Sicherung melden (#760).
    if (sicherungGemeldet != null) 'sicherung': sicherungAlsJson(ueberfaellig),
  };

  Map<String, Object?> sicherungAlsJson(bool? ueberfaellig) => {
    'gemeldet': sicherungGemeldet?.toUtc().toIso8601String(),
    'gesichert': sicherungErfolg?.toUtc().toIso8601String(),
    'offen': sicherungOffen,
    'fehler': sicherungFehler,
    'ueberfaellig': ?ueberfaellig,
  };

  static Geraet _aus(Row z) => Geraet(
    id: z['id'] as String,
    konto: z['konto'] as String,
    name: z['name'] as String,
    angelegt: DateTime.fromMillisecondsSinceEpoch(z['angelegt'] as int),
    zuletzt: DateTime.fromMillisecondsSinceEpoch(z['zuletzt'] as int),
    adresse: z['adresse'] as String?,
    clientFassung: z['client_fassung'] as String?,
    clientSchema: z['client_schema'] as int?,
    clientPlattform: z['client_plattform'] as String?,
    clientOffen: z['client_offen'] as int?,
    clientGemeldet: z['client_gemeldet'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(z['client_gemeldet'] as int),
    clientAbgleich: z['client_abgleich'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(z['client_abgleich'] as int),
    sicherungGemeldet: _zeit(z['sicherung_gemeldet']),
    sicherungErfolg: _zeit(z['sicherung_erfolg']),
    sicherungOffen: z['sicherung_offen'] as int?,
    sicherungFehler: z['sicherung_fehler'] as String?,
    sicherungGewarnt: _zeit(z['sicherung_gewarnt']),
  );

  static DateTime? _zeit(Object? ms) =>
      ms is int ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
}

/// Was eine Anmeldung ergab.
sealed class Anmeldeergebnis {
  const Anmeldeergebnis();
}

/// Fertig: Das Gerät ist angemeldet und bekommt sein [token].
final class Angemeldet extends Anmeldeergebnis {
  const Angemeldet(this.token, this.geraet, {this.wiederherstellungscodes});

  /// Nur jetzt im Klartext zu sehen; der Server hält nur den Prüfwert.
  final String token;
  final Geraet geraet;

  /// Gesetzt, wenn TOTP gerade eingerichtet wurde – einmal zu zeigen.
  final List<String>? wiederherstellungscodes;
}

/// Passwort stimmt, jetzt den Code aus der Authenticator-App.
final class TotpNoetig extends Anmeldeergebnis {
  const TotpNoetig(this.vorgang);
  final String vorgang;
}

/// Passwort stimmt, aber TOTP ist Pflicht und noch nicht eingerichtet:
/// [adresse] als QR-Code zeigen, dann den ersten Code schicken.
final class TotpEinrichten extends Anmeldeergebnis {
  const TotpEinrichten(this.vorgang, this.geheimnis, this.adresse);
  final String vorgang;

  /// Base32, zum Abtippen.
  final String geheimnis;

  /// `otpauth://…` für den QR-Code.
  final String adresse;
}

/// Abgewiesen. Mit [warte], wenn gebremst wurde.
final class Abgewiesen extends Anmeldeergebnis {
  const Abgewiesen({this.warte});
  final Duration? warte;
}

/// Wie eine Bestätigung nach der Anmeldung ausging – Passwort oder Code,
/// bevor etwas Endgültiges geschieht (#530).
final class Bestaetigung {
  const Bestaetigung._({this.ok = false, this.warte, this.abgemeldet = false});

  static const gelungen = Bestaetigung._(ok: true);
  static const falsch = Bestaetigung._();

  final bool ok;

  /// Gebremst oder gesperrt: erst nach so langer Zeit wieder.
  final Duration? warte;

  /// Das Gerät, das gefragt hat, ist nach zu vielen Fehlversuchen
  /// abgemeldet.
  final bool abgemeldet;
}

/// Eine angefangene Anmeldung zwischen Passwort und Code.
class _Vorgang {
  _Vorgang(
    this.konto,
    this.geraet,
    this.ablauf,
    this.stand, {
    this.neuesGeheimnis,
  });
  final String konto;
  final String geraet;
  final DateTime ablauf;
  final int stand;
  final List<int>? neuesGeheimnis;
  var fehlversuche = 0;
  var inPruefung = false;
}

/// Konten, Anmeldung und Geräte.
///
/// **Ablauf einer Anmeldung.** Name und Passwort; stimmen sie, folgt der
/// Code aus der Authenticator-App (oder ein Wiederherstellungscode). Erst
/// dann bekommt das Gerät ein Token, das es von da an bei jeder Anfrage
/// mitschickt. Ist TOTP Pflicht ([totpPflicht], die Vorgabe) und noch nicht
/// eingerichtet, richtet die erste Anmeldung es ein.
///
/// **Tokens** sind 256 Bit Zufall. In der Datenbank steht nur ihr SHA-256 –
/// wer die Datenbank liest, kann sich damit nicht anmelden. Ein Gerät, das
/// [geraetAblauf] lang nicht da war, ist abgemeldet.
class Kontodienst {
  Kontodienst(
    this._sdb,
    this._tresor, {
    this.passwort = const Passwort(),
    this.totpPflicht = true,
    this.geraetAblauf = const Duration(days: 180),
    this.sicherungSchwelle = const Duration(days: 7),
    DateTime Function()? uhr,
    Bremse? bremse,
  }) : _uhr = uhr ?? DateTime.now,
       bremse = bremse ?? Bremse(uhr: uhr);

  final Serverdatenbank _sdb;
  final Tresorschluessel _tresor;
  final Passwort passwort;
  final bool totpPflicht;
  final Duration geraetAblauf;

  /// So lange darf ein Telefon, das seine Sicherung meldet, ohne Lauf
  /// ohne Fehler bleiben, bevor es als überfällig gilt (#760,
  /// `PV_GERAETE_WARNUNG`); `null`: nie.
  final Duration? sicherungSchwelle;
  final Bremse bremse;
  final DateTime Function() _uhr;

  /// Wenn ein Konto gesperrt wird – in einem Netz oder überall –, mit
  /// einem Satz für den Verwalter (Benachrichtigung, #535).
  void Function(Konto konto, String text)? beiSperre;

  Database get _db => _sdb.db;

  /// Siehe [Serverdatenbank.pruefeSchreibbar] (#535).
  void pruefeSchreibbar() => _sdb.pruefeSchreibbar();

  /// Die Freigaben nach aussen – in derselben Serverdatenbank, mit
  /// demselben Schlüssel und denselben Passwortprüfwerten.
  late final freigaben = Freigabedienst(
    _sdb,
    _tresor,
    passwort: passwort,
    uhr: _uhr,
    ampel: _ampel,
  );

  /// Was Gäste über Links hochgeladen haben (Issue #106).
  late final beitraege = Gastbeitraege(_sdb, uhr: _uhr);

  /// Die Passkeys der Konten (#277).
  late final passkeys = Passkeys(_db, uhr: _uhr);

  /// Welche Alben die Konten untereinander teilen (#105).
  late final albumteilungen = Albumteilungen(_sdb, uhr: _uhr);

  /// Gruppen von Konten, mit denen ein Konto teilt (#724).
  late final familiengruppen = Familiengruppen(_sdb, uhr: _uhr);

  /// Was jedes Konto schon gesehen hat (#721).
  late final neuigkeiten = Neuigkeiten(_sdb, uhr: _uhr);

  /// Welche Alben sich selbst füllen (#298).
  late final albumregeln = Albumregeln(_sdb, uhr: _uhr);

  /// Wer Zugang zur Bibliothek eines Kontos verlangen darf (#300).
  late final nachlass = Nachlasskontakte(_sdb, uhr: _uhr);

  /// API-Schlüssel mit eingeschränkten Rechten (#542).
  late final apischluessel = Apischluesseldienst(_sdb, uhr: _uhr);

  /// Die Kalender der Konten (#763) – Abo-Adressen mit demselben
  /// Schlüssel verschlüsselt wie die Adressen der Freigabe-Links.
  late final kalender = Kalenderdienst(_sdb, _tresor, uhr: _uhr);

  final _vorgaenge = <String, _Vorgang>{};
  static const _vorgangDauer = Duration(minutes: 5);
  static const _vorgangVersuche = 5;

  /// Höchstens so viele Passwortprüfungen zugleich: Jede belegt 19 MiB.
  /// Die Passwörter der Freigaben rechnen unter derselben Ampel.
  final _ampel = Rechenampel(2);

  // --- Konten ------------------------------------------------------------

  List<Konto> alle() => [
    for (final z in _db.select('SELECT * FROM konten ORDER BY angelegt'))
      Konto._aus(z),
  ];

  Konto? konto(String id) {
    final z = _db.select('SELECT * FROM konten WHERE id = ?', [id]);
    return z.isEmpty ? null : Konto._aus(z.first);
  }

  /// Ob es schon ein Konto gibt – vorher lässt sich das erste über die App
  /// anlegen (siehe `Anmeldungsapi.einrichten`).
  bool get eingerichtet =>
      _db.select('SELECT 1 FROM konten LIMIT 1').isNotEmpty;

  Konto? kontoNamens(String name) {
    final z = _db.select('SELECT * FROM konten WHERE name = ?', [name.trim()]);
    return z.isEmpty ? null : Konto._aus(z.first);
  }

  /// Ein neues Konto. Das erste ist Verwalter, gleich was [verwalter] sagt.
  ///
  /// Mit [nurAlsErstes] nur, solange es noch keines gibt – geprüft
  /// unmittelbar vor dem Eintragen, ohne Pause dazwischen: Zwei, die
  /// zugleich einrichten, bekommen nicht beide ein Verwalterkonto.
  Future<Konto> legeAn(
    String name,
    String passwortKlartext, {
    bool verwalter = false,
    bool nurAlsErstes = false,
  }) async {
    final n = name.trim();
    if (!kontonameGueltig(n)) {
      throw ArgumentError(
        'Der Name braucht 2 bis 40 Buchstaben, Ziffern, Punkt, Strich '
        'oder Unterstrich.',
      );
    }
    pruefeNeuesPasswort(passwortKlartext);
    if (kontoNamens(n) != null) {
      throw StateError('Ein Konto „$n“ gibt es schon.');
    }
    final pruefwert = await _ampel.mit(
      () => passwort.pruefwertFuer(passwortKlartext),
    );
    final id = const Uuid().v4();
    final erstes = !eingerichtet;
    if (nurAlsErstes && !erstes) {
      throw StateError('Der Server ist schon eingerichtet.');
    }
    if (kontoNamens(n) != null) {
      throw StateError('Ein Konto „$n“ gibt es schon.');
    }
    _db.execute(
      'INSERT INTO konten (id, name, passwort, verwalter, angelegt) '
      'VALUES (?, ?, ?, ?, ?)',
      [
        id,
        n,
        pruefwert,
        (verwalter || erstes) ? 1 : 0,
        _uhr().millisecondsSinceEpoch,
      ],
    );
    return konto(id)!;
  }

  /// Wirft, wenn [p] als neues Passwort nicht taugt.
  static void pruefeNeuesPasswort(String p) {
    if (p.length < Passwort.mindestlaenge) {
      throw ArgumentError(
        'Das Passwort braucht mindestens ${Passwort.mindestlaenge} Zeichen.',
      );
    }
  }

  /// Setzt ein neues Passwort und meldet alle Geräte ab: Wer das Passwort
  /// neu setzen muss, weiss oft nicht, wer es noch kennt.
  Future<void> setzePasswort(String kontoId, String neu) async {
    pruefeNeuesPasswort(neu);
    final pruefwert = await _ampel.mit(() => passwort.pruefwertFuer(neu));
    _transaktion(() {
      _db.execute(
        'UPDATE konten SET passwort = ?, fehlversuche = 0, gesperrt_bis = NULL, '
        'anmelde_stand = anmelde_stand + 1 '
        'WHERE id = ?',
        [pruefwert, kontoId],
      );
      alleAbmelden(kontoId);
      _verwirfVorgaenge(kontoId);
    });
  }

  /// Ändert das Passwort auf Wunsch des Nutzers: mit dem alten und, wenn
  /// eingerichtet, einem Code. Die anderen Geräte bleiben angemeldet, wenn
  /// [andereAbmelden] es nicht anders sagt; [geraet] ist das fragende, es
  /// bleibt in jedem Fall. Bremse und Sperre gelten wie beim Anmelden
  /// ([_bestaetige]).
  Future<Bestaetigung> aenderePasswort(
    String kontoId,
    String alt,
    String neu, {
    String? code,
    required String? geraet,
    required String adresse,
    bool andereAbmelden = false,
  }) async {
    pruefeNeuesPasswort(neu);
    String? bisher;
    var stand = 0;
    final b = await _bestaetige(
      kontoId,
      adresse: adresse,
      geraet: geraet,
      anlass: 'Passwort ändern',
      pruefe: (z) async {
        bisher = z['passwort'] as String?;
        stand = z['anmelde_stand'] as int;
        // Ohne Passwort gibt es nichts zu raten – kein Fehlversuch.
        final p = bisher;
        if (p == null) return null;
        if (!await _ampel.mit(() => passwort.stimmt(alt, p))) return false;
        return z['totp'] == null ||
            (code != null && await _pruefeZweitenFaktor(kontoId, code));
      },
    );
    if (!b.ok) return b;
    final pruefwert = await _ampel.mit(() => passwort.pruefwertFuer(neu));
    return _transaktion(() {
      _db.execute(
        'UPDATE konten SET passwort = ?, anmelde_stand = anmelde_stand + 1 '
        'WHERE id = ? AND anmelde_stand = ? AND passwort = ?',
        [pruefwert, kontoId, stand, bisher],
      );
      if (_db.updatedRows != 1) return Bestaetigung.falsch;
      _verwirfVorgaenge(kontoId);
      if (andereAbmelden) {
        _db.execute('DELETE FROM geraete WHERE konto = ? AND id IS NOT ?', [
          kontoId,
          geraet,
        ]);
      }
      return Bestaetigung.gelungen;
    });
  }

  /// Bestätigt, dass wirklich der Inhaber von [kontoId] etwas Endgültiges
  /// will (das eigene Konto löschen, #507): mit dem Passwort und, wenn
  /// eingerichtet, dem zweiten Faktor. Ein Konto ohne Passwort (nur
  /// OpenID Connect oder Passkey) bestätigt mit seinem Namen; ein falscher
  /// Name ist kein Fehlversuch, er ist ja kein Geheimnis. Passwort und Code
  /// zählen wie beim Anmelden ([_bestaetige]).
  Future<Bestaetigung> bestaetigeInhaber(
    String kontoId, {
    String? passwort,
    String? name,
    String? code,
    required String? geraet,
    required String adresse,
  }) => _bestaetige(
    kontoId,
    adresse: adresse,
    geraet: geraet,
    anlass: 'Konto löschen',
    pruefe: (z) async {
      final bisher = z['passwort'] as String?;
      if (bisher == null) {
        final eigener = (z['name'] as String).toLowerCase();
        if (name == null || name.trim().toLowerCase() != eigener) return null;
      } else if (passwort == null ||
          !await _ampel.mit(() => this.passwort.stimmt(passwort, bisher))) {
        return false;
      }
      return z['totp'] == null ||
          (code != null && await _pruefeZweitenFaktor(kontoId, code));
    },
  );

  /// Nach so vielen Fehlversuchen in Folge bei einer Bestätigung meldet
  /// [_bestaetige] das fragende Gerät ab.
  static const abmeldenNach = 3;

  /// Fehlversuche in Folge je Gerät bei [_bestaetige].
  final _geraetFehlversuche = <String, int>{};

  /// Prüft Passwort oder Code eines angemeldeten Geräts, bevor etwas
  /// Endgültiges geschieht – mit denselben Regeln wie die Anmeldung (#530):
  /// Ein gebremstes Netz und ein gesperrtes Konto werden abgewiesen, bevor
  /// gerechnet wird, und jeder Fehlversuch zählt in Bremse und Sperre.
  /// Vorher zählten diese Wege nur für die Sperre, sahen sie aber nie an,
  /// und die Bremse je Netz kannten sie gar nicht.
  ///
  /// Nach [abmeldenNach] Fehlversuchen in Folge ist das Gerät abgemeldet
  /// und braucht eine neue Anmeldung. Jeder Fehlversuch steht im
  /// Protokoll.
  ///
  /// [pruefe] gibt `true` für bestanden, `false` für einen Fehlversuch und
  /// `null` für abgewiesen, ohne dass etwas zu raten war.
  Future<Bestaetigung> _bestaetige(
    String kontoId, {
    required String adresse,
    required String? geraet,
    required String anlass,
    required Future<bool?> Function(Row zeile) pruefe,
  }) async {
    final warte = bremse.wartezeit(adresse);
    if (warte != null) return Bestaetigung._(warte: warte);
    final z = _zeile(kontoId);
    if (z == null) return Bestaetigung.falsch;
    final sperre = _sperreVon(z, adresse);
    if (sperre != null) return Bestaetigung._(warte: sperre);
    final ergebnis = await pruefe(z);
    if (ergebnis == null) return Bestaetigung.falsch;
    if (ergebnis) {
      if (geraet != null) _geraetFehlversuche.remove(geraet);
      _erfolg(kontoId, adresse);
      return Bestaetigung.gelungen;
    }
    _fehlschlag(kontoId, adresse);
    final name = z['name'] as String;
    final geraetName = geraet == null
        ? null
        : _db.select('SELECT name FROM geraete WHERE id = ?', [
                geraet,
              ]).firstOrNull?['name']
              as String?;
    final wer = geraetName == null ? '' : ', Gerät „$geraetName“';
    final n = geraet == null ? 0 : (_geraetFehlversuche[geraet] ?? 0) + 1;
    if (geraet == null || n < abmeldenNach) {
      if (geraet != null) _geraetFehlversuche[geraet] = n;
      protokoll(
        '$anlass für „$name“ abgewiesen: Passwort oder Code falsch$wer, '
        'von $adresse',
      );
      return Bestaetigung.falsch;
    }
    _geraetFehlversuche.remove(geraet);
    abmelden(kontoId, geraet);
    protokoll(
      '$anlass für „$name“ abgewiesen: $n Fehlversuche in Folge$wer, von '
      '$adresse – das Gerät ist abgemeldet',
    );
    return const Bestaetigung._(abgemeldet: true);
  }

  /// Entfernt das Konto samt Geräten, Codes und Verknüpfungen. Seine
  /// Bibliothek legt `Bibliotheken.legeBeiseite` beiseite – die gehört nicht
  /// hierher.
  void entferne(String kontoId) {
    _vorgaenge.removeWhere((_, v) => v.konto == kontoId);
    _db.execute('DELETE FROM konten WHERE id = ?', [kontoId]);
  }

  /// Setzt die Grenze von [kontoId] in Bytes (#698); `null` hebt sie auf.
  void setzeKontingent(String kontoId, int? bytes) {
    if (bytes != null && bytes <= 0) {
      throw ArgumentError('Die Grenze muss grösser als null sein.');
    }
    _db.execute('UPDATE konten SET kontingent = ? WHERE id = ?', [
      bytes,
      kontoId,
    ]);
  }

  /// Hebt jede Sperre von [kontoId] auf, in jedem Netz.
  void entsperre(String kontoId) {
    _db.execute(
      'UPDATE konten SET fehlversuche = 0, gesperrt_bis = NULL WHERE id = ?',
      [kontoId],
    );
    bremse.entsperre(_wer(kontoId));
  }

  /// Ob [k] gerade gesperrt ist – überall oder in einem Netz.
  bool gesperrt(Konto k) =>
      (k.gesperrtBis?.isAfter(_uhr()) ?? false) ||
      bremse.irgendwoGesperrt(_wer(k.id));

  /// Unter diesem Namen zählt die Bremse ein Konto je Netz.
  static String _wer(String kontoId) => 'konto:$kontoId';

  /// … und einen Namen, den es nicht gibt.
  static String _werUnbekannt(String name) =>
      'name:${name.trim().toLowerCase()}';

  /// Löscht TOTP und Wiederherstellungscodes. Die nächste Anmeldung
  /// richtet es neu ein, wenn es Pflicht ist.
  void totpZuruecksetzen(String kontoId) {
    _transaktion(() {
      _db.execute(
        'UPDATE konten SET totp = NULL, totp_letzter_schritt = 0, '
        'anmelde_stand = anmelde_stand + 1 WHERE id = ?',
        [kontoId],
      );
      _db.execute('DELETE FROM wiederherstellung WHERE konto = ?', [kontoId]);
      _verwirfVorgaenge(kontoId);
    });
  }

  /// Richtet TOTP für [kontoId] mit [geheimnis] ein, wenn [code] dazu
  /// passt, und gibt die Wiederherstellungscodes zurück – `null`, wenn
  /// der Code nicht passt.
  Future<List<String>?> richteTotpEin(
    String kontoId,
    List<int> geheimnis,
    String code, {
    int? erwarteterStand,
  }) async {
    final stand = erwarteterStand ?? _zeile(kontoId)?['anmelde_stand'] as int?;
    if (stand == null) return null;
    final schritt = Totp.pruefe(geheimnis, code, _uhr());
    if (schritt == null) return null;
    final verschluesselt = await _tresor.verschluessele(geheimnis);
    return _transaktion(() {
      _db.execute(
        'UPDATE konten SET totp = ?, totp_letzter_schritt = ?, '
        'anmelde_stand = anmelde_stand + 1 '
        'WHERE id = ? AND totp IS NULL AND anmelde_stand = ?',
        [verschluesselt, schritt, kontoId, stand],
      );
      if (_db.updatedRows != 1) return null;
      _verwirfVorgaenge(kontoId);
      return _neueWiederherstellungscodes(kontoId);
    });
  }

  // --- Anmeldung ---------------------------------------------------------

  /// Erster Schritt: Name und Passwort.
  Future<Anmeldeergebnis> anmelden(
    String name,
    String passwortKlartext, {
    required String geraet,
    required String adresse,
  }) async {
    final warte = bremse.wartezeit(adresse);
    if (warte != null) return Abgewiesen(warte: warte);

    final z = _db.select('SELECT * FROM konten WHERE name = ?', [name.trim()]);
    if (z.isEmpty) {
      // Wie ein Konto: je Netz und über alle Netze, sonst verriete die
      // Sperre, dass es den Namen nicht gibt.
      final wer = _werUnbekannt(name);
      final bis = _spaeter(
        bremse.unbekanntGesperrtBis(name.trim()),
        bremse.gesperrtBis(wer, adresse),
      );
      if (bis != null) return Abgewiesen(warte: bis.difference(_uhr()));
      await _ampel.mit(() => passwort.rechneUmsonst(passwortKlartext));
      bremse.unbekanntFehlschlag(name.trim());
      bremse.zaehle(wer, adresse);
      bremse.fehlschlag(adresse);
      return const Abgewiesen();
    }
    final zeile = z.first;
    final kontoId = zeile['id'] as String;
    final stand = zeile['anmelde_stand'] as int;
    final sperre = _sperreVon(zeile, adresse);
    if (sperre != null) return Abgewiesen(warte: sperre);
    final pruefwert = zeile['passwort'] as String?;
    final stimmt = pruefwert == null
        ? await _ampel.mit(() async {
            await passwort.rechneUmsonst(passwortKlartext);
            return false;
          })
        : await _ampel.mit(() => passwort.stimmt(passwortKlartext, pruefwert));
    if (!_standStimmt(kontoId, stand)) return const Abgewiesen();
    if (!stimmt) {
      _fehlschlag(kontoId, adresse);
      return const Abgewiesen();
    }
    if (passwort.veraltet(pruefwert!)) {
      final neu = await _ampel.mit(
        () => passwort.pruefwertFuer(passwortKlartext),
      );
      _db.execute(
        'UPDATE konten SET passwort = ? WHERE id = ? AND anmelde_stand = ?',
        [neu, kontoId, stand],
      );
      if (_db.updatedRows != 1) return const Abgewiesen();
    }

    final aktuell = _zeile(kontoId);
    if (aktuell == null || aktuell['anmelde_stand'] != stand) {
      return const Abgewiesen();
    }

    _raeumeVorgaengeAuf();
    final vorgang = _zufallstext(24);
    if (aktuell['totp'] != null) {
      _vorgaenge[vorgang] = _Vorgang(
        kontoId,
        geraet,
        _uhr().add(_vorgangDauer),
        stand,
      );
      return TotpNoetig(vorgang);
    }
    if (totpPflicht) {
      final geheimnis = Totp.neuesGeheimnis();
      _vorgaenge[vorgang] = _Vorgang(
        kontoId,
        geraet,
        _uhr().add(_vorgangDauer),
        stand,
        neuesGeheimnis: geheimnis,
      );
      return TotpEinrichten(
        vorgang,
        Totp.base32(geheimnis),
        Totp.adresse(geheimnis, zeile['name'] as String),
      );
    }
    return _meldeNachPruefungAn(kontoId, stand, geraet, adresse);
  }

  /// Zweiter Schritt: der Code – oder ein Wiederherstellungscode.
  Future<Anmeldeergebnis> bestaetige(
    String vorgang,
    String code, {
    required String adresse,
  }) async {
    final warte = bremse.wartezeit(adresse);
    if (warte != null) return Abgewiesen(warte: warte);
    _raeumeVorgaengeAuf();
    final v = _vorgaenge[vorgang];
    if (v == null || v.inPruefung || !_standStimmt(v.konto, v.stand)) {
      bremse.fehlschlag(adresse);
      return const Abgewiesen();
    }
    // Eine Sperre, die seit dem Passwort begann – in diesem Netz oder
    // überall –, gilt auch für den Code (#530), wie für jede Prüfung.
    final sperre = _sperreVon(_zeile(v.konto)!, adresse);
    if (sperre != null) return Abgewiesen(warte: sperre);
    // Vor dem ersten await beanspruchen: Auch derselbe Vorgang darf nur
    // eine laufende Prüfung haben. Nach einem falschen Code bleibt er nutzbar.
    v.inPruefung = true;
    try {
      final neu = v.neuesGeheimnis;
      if (neu != null) {
        final codes = await richteTotpEin(
          v.konto,
          neu,
          code,
          erwarteterStand: v.stand,
        );
        if (codes == null) return _codeFalsch(vorgang, v, adresse);
        return _meldeNachPruefungAn(
          v.konto,
          v.stand + 1,
          v.geraet,
          adresse,
          codes: codes,
        );
      }
      if (!await _pruefeZweitenFaktor(v.konto, code)) {
        return _codeFalsch(vorgang, v, adresse);
      }
      _vorgaenge.remove(vorgang);
      return _meldeNachPruefungAn(v.konto, v.stand, v.geraet, adresse);
    } finally {
      v.inPruefung = false;
    }
  }

  Abgewiesen _codeFalsch(String vorgang, _Vorgang v, String adresse) {
    if (!_standStimmt(v.konto, v.stand)) return const Abgewiesen();
    _fehlschlag(v.konto, adresse);
    if (++v.fehlversuche >= _vorgangVersuche) _vorgaenge.remove(vorgang);
    return const Abgewiesen();
  }

  /// Prüft einen TOTP-Code oder verbraucht einen Wiederherstellungscode.
  Future<bool> _pruefeZweitenFaktor(String kontoId, String code) async {
    final z = _zeile(kontoId);
    final verschluesselt = z?['totp'] as String?;
    if (z == null || verschluesselt == null) return false;
    if (RegExp(r'^\s*\d{3}\s*\d{3}\s*$').hasMatch(code)) {
      final List<int> geheimnis;
      try {
        geheimnis = await _tresor.entschluessele(verschluesselt);
      } on SchluesselPasstNicht catch (e) {
        // Ein Code, den niemand mehr prüfen kann, ist ein falscher Code –
        // keine 500 (#404). Die Wiederherstellungscodes gelten weiter.
        protokoll('TOTP von ${z['name']} nicht prüfbar: $e');
        return false;
      }
      final schritt = Totp.pruefe(
        geheimnis,
        code,
        _uhr(),
        letzterSchritt: z['totp_letzter_schritt'] as int,
      );
      if (schritt == null) return false;
      _db.execute(
        'UPDATE konten SET totp_letzter_schritt = ? '
        'WHERE id = ? AND totp = ? AND anmelde_stand = ? '
        'AND totp_letzter_schritt < ?',
        [schritt, kontoId, verschluesselt, z['anmelde_stand'], schritt],
      );
      return _db.updatedRows == 1;
    }
    _db.execute(
      'DELETE FROM wiederherstellung WHERE konto = ? AND pruefwert = ?',
      [kontoId, _hash(_normalisiereCode(code))],
    );
    return _db.updatedRows == 1;
  }

  /// Meldet mit einem Passkey an (#277): [pruefe] liefert das Konto oder
  /// wirft. Ein Passkey mit geprüftem Menschen zählt als beide Faktoren –
  /// danach folgt kein TOTP-Code. Wer an der Adresse zu oft scheitert,
  /// wird gebremst wie beim Passwort.
  ///
  /// **Die Sperre nach falschen Passwörtern gilt hier nicht (#530).** Sie
  /// gehört zu Passwort und Code; ein Passkey hängt an keinem von beiden,
  /// und falsche Passwörter sollen den Weg ohne Passwort nicht versperren.
  Future<Anmeldeergebnis> meldeMitPasskeyAn(
    Future<String> Function() pruefe, {
    required String geraet,
    required String adresse,
  }) async {
    final warte = bremse.wartezeit(adresse);
    if (warte != null) return Abgewiesen(warte: warte);
    final String kontoId;
    try {
      kontoId = await pruefe();
    } on PasskeyFehler {
      bremse.fehlschlag(adresse);
      rethrow;
    }
    final z = _zeile(kontoId);
    if (z == null) return const Abgewiesen();
    return _meldeNachPruefungAn(
      kontoId,
      z['anmelde_stand'] as int,
      geraet,
      adresse,
    );
  }

  /// Meldet nach einer Anmeldung beim OIDC-Anbieter an.
  ///
  /// Wer es ist, hat der Anbieter geprüft. Gesperrt bleibt ein Konto nach
  /// zu vielen Fehlversuchen trotzdem: Die Sperre gilt dem Konto, nicht
  /// einem Weg hinein. Vorher bekam ein gesperrtes Konto über OIDC sofort
  /// ein Token, während Passwort und Passkey abgewiesen wurden (#402).
  Anmeldeergebnis meldeMitOidcAn(
    String kontoId, {
    required String geraet,
    required String adresse,
  }) {
    final z = _zeile(kontoId);
    if (z == null) return const Abgewiesen();
    final sperre = _sperreVon(z, adresse);
    if (sperre != null) return Abgewiesen(warte: sperre);
    return meldeAn(kontoId, geraet, adresse);
  }

  /// Wie lange das Konto in [zeile] für das Netz von [adresse] noch
  /// gesperrt ist, oder `null`: die Sperre dort ([Bremse.gesperrtBis]) oder
  /// die über alle Netze (`gesperrt_bis`), was länger dauert. Dieselbe
  /// Regel für Passwort, Code und OIDC und für die Bestätigungen danach.
  Duration? _sperreVon(Row zeile, String adresse) {
    final ueberall = zeile['gesperrt_bis'] as int?;
    final bis = _spaeter(
      ueberall == null ? null : DateTime.fromMillisecondsSinceEpoch(ueberall),
      bremse.gesperrtBis(_wer(zeile['id'] as String), adresse),
    );
    final jetzt = _uhr();
    return bis == null || !bis.isAfter(jetzt) ? null : bis.difference(jetzt);
  }

  static DateTime? _spaeter(DateTime? a, DateTime? b) =>
      a == null || (b != null && b.isAfter(a)) ? b : a;

  /// Ein Gerät für [kontoId] anmelden – nach bestandener Prüfung. Prüft
  /// selbst keine Sperre; von aussen über [meldeMitOidcAn].
  Angemeldet meldeAn(String kontoId, String name, String adresse) {
    final token = 'pv1_${_zufallstext(43)}';
    final id = const Uuid().v4();
    final jetzt = _uhr().millisecondsSinceEpoch;
    final geraetName = name.trim().isEmpty
        ? 'Gerät'
        : name.trim().substring(0, min(80, name.trim().length));
    _db.execute(
      'INSERT INTO geraete (id, konto, name, pruefwert, angelegt, zuletzt, '
      'adresse) VALUES (?, ?, ?, ?, ?, ?, ?)',
      [id, kontoId, geraetName, _hash(token), jetzt, jetzt, adresse],
    );
    final z = _db.select('SELECT * FROM geraete WHERE id = ?', [id]).first;
    return Angemeldet(token, Geraet._aus(z));
  }

  /// Bestanden aus dem Netz von [adresse]: Die Fehlversuche in Folge
  /// beginnen dort und über alle Netze von vorn. Andere Netze bleiben, wie
  /// sie sind.
  void _erfolg(String kontoId, String adresse) {
    _db.execute(
      'UPDATE konten SET fehlversuche = 0, gesperrt_bis = NULL WHERE id = ?',
      [kontoId],
    );
    bremse.erfolg(_wer(kontoId), adresse);
  }

  /// Ein Fehlversuch für [kontoId] aus dem Netz von [adresse]: in der
  /// Bremse dieses Netzes, in der Sperre des Kontos dort und im Zähler über
  /// alle Netze in der Serverdatenbank.
  void _fehlschlag(String kontoId, String adresse) {
    bremse.fehlschlag(adresse);
    final imNetz = bremse.zaehle(_wer(kontoId), adresse);
    _db.execute(
      'UPDATE konten SET fehlversuche = fehlversuche + 1 WHERE id = ?',
      [kontoId],
    );
    final n =
        _db.select('SELECT fehlversuche FROM konten WHERE id = ?', [
              kontoId,
            ]).first['fehlversuche']
            as int;
    final ueberall = Bremse.sperrdauerUeberall(n);
    if (ueberall != null) {
      _db.execute('UPDATE konten SET gesperrt_bis = ? WHERE id = ?', [
        _uhr().add(ueberall).millisecondsSinceEpoch,
        kontoId,
      ]);
    }
    final dauer = ueberall ?? imNetz;
    final k = konto(kontoId);
    if (dauer == null || k == null) return;
    final text = ueberall != null
        ? 'Konto „${k.name}“ nach $n Fehlversuchen in Folge überall für '
              '${_minuten(dauer)} gesperrt'
        : 'Konto „${k.name}“ nach Fehlversuchen für das Netz '
              '${Bremse.netzVon(adresse)} ${_minuten(dauer)} gesperrt';
    protokoll(text);
    beiSperre?.call(k, text);
  }

  static String _minuten(Duration d) =>
      d.inMinutes == 1 ? 'eine Minute' : '${d.inMinutes} Minuten';

  void _raeumeVorgaengeAuf() {
    final jetzt = _uhr();
    _vorgaenge.removeWhere((_, v) => v.ablauf.isBefore(jetzt));
  }

  // --- Geräte ------------------------------------------------------------

  /// Konto und Gerät zu einem Token – `null`, wenn es keins (mehr) ist.
  ({Konto konto, Geraet geraet})? pruefeToken(String token, String adresse) {
    if (!token.startsWith('pv1_')) return null;
    // Ein Gerät gibt es nur mit Konto: Wird das Konto gelöscht, gehen
    // seine Geräte mit (ON DELETE CASCADE).
    final z = _db.select('SELECT * FROM geraete WHERE pruefwert = ?', [
      _hash(token),
    ]);
    if (z.isEmpty) return null;
    final geraet = Geraet._aus(z.first);
    final jetzt = _uhr();
    if (jetzt.difference(geraet.zuletzt) > geraetAblauf) {
      _db.execute('DELETE FROM geraete WHERE id = ?', [geraet.id]);
      return null;
    }
    // Nicht bei jeder Anfrage schreiben: Die Zeitleiste fragt dutzendfach
    // in der Sekunde nach Miniaturen.
    if (jetzt.difference(geraet.zuletzt) > const Duration(minutes: 1) ||
        geraet.adresse != adresse) {
      _db.execute('UPDATE geraete SET zuletzt = ?, adresse = ? WHERE id = ?', [
        jetzt.millisecondsSinceEpoch,
        adresse,
        geraet.id,
      ]);
    }
    return (konto: konto(geraet.konto)!, geraet: geraet);
  }

  bool meldeGeraetestand(
    String kontoId,
    String geraetId, {
    required String? fassung,
    required int schema,
    required String plattform,
    required int offen,
    required bool erfolgreich,
  }) {
    if (schema < 1 ||
        schema > 10000 ||
        offen < 0 ||
        offen > 1000000 ||
        !{'macos', 'linux', 'windows', 'android', 'ios'}.contains(plattform) ||
        (fassung != null &&
            !RegExp(
              r'^(Entwicklung|[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}(?:[+-][a-zA-Z0-9.-]{1,40})?)$',
            ).hasMatch(fassung))) {
      throw const FormatException('pv_geraetestand');
    }
    final jetzt = _uhr().millisecondsSinceEpoch;
    _db.execute(
      '''
      UPDATE geraete SET client_fassung = ?, client_schema = ?,
        client_plattform = ?, client_offen = ?, client_gemeldet = ?,
        client_abgleich = CASE WHEN ? THEN ? ELSE client_abgleich END
      WHERE konto = ? AND id = ?
    ''',
      [
        fassung,
        schema,
        plattform,
        offen,
        jetzt,
        erfolgreich ? 1 : 0,
        jetzt,
        kontoId,
        geraetId,
      ],
    );
    return _db.updatedRows == 1;
  }

  /// Ein Lauf der Sicherung eines Telefons ist zu Ende (#760): wie viele
  /// Aufnahmen [offen] blieben und, wenn er nicht durchkam, warum
  /// ([fehler], ein Kennwort wie `serverVoll`). Die Zeit nimmt der Server
  /// selbst: Die Meldung geht gleich nach dem Lauf, und die Uhr eines
  /// Telefons kann falsch gehen – verglichen wird mit der des Servers.
  /// Ein Lauf ohne Fehler zählt als „zuletzt gesichert“ und beendet einen
  /// Ausfall: Die nächste Überfälligkeit wird wieder gemeldet.
  bool meldeSicherung(
    String kontoId,
    String geraetId, {
    required int offen,
    String? fehler,
  }) {
    pruefeSicherung(offen: offen, fehler: fehler);
    final jetzt = _uhr().millisecondsSinceEpoch;
    final ok = fehler == null ? 1 : 0;
    _db.execute(
      '''
      UPDATE geraete SET sicherung_gemeldet = ?, sicherung_offen = ?,
        sicherung_fehler = ?,
        sicherung_erfolg = CASE WHEN ? THEN ? ELSE sicherung_erfolg END,
        sicherung_gewarnt = CASE WHEN ? THEN NULL ELSE sicherung_gewarnt END
      WHERE konto = ? AND id = ?
    ''',
      [jetzt, offen, fehler, ok, jetzt, ok, kontoId, geraetId],
    );
    return _db.updatedRows == 1;
  }

  /// Wirft [FormatException], wenn die Angaben zum Lauf nicht passen.
  static void pruefeSicherung({required int offen, String? fehler}) {
    if (offen < 0 ||
        offen > 10000000 ||
        (fehler != null && !RegExp(r'^[a-zA-Z]{1,40}$').hasMatch(fehler))) {
      throw const FormatException('pv_sicherungsstand');
    }
  }

  /// Ob [g] laut [sicherungSchwelle] überfällig ist (#760).
  bool sicherungUeberfaellig(Geraet g) =>
      g.sicherungUeberfaellig(_uhr(), sicherungSchwelle);

  /// Alle Geräte aller Konten, die ihre Sicherung melden (#760) – für die
  /// Gesundheit und die Übersicht des Verwalters.
  List<Geraet> sicherndeGeraete() => [
    for (final z in _db.select(
      'SELECT * FROM geraete WHERE sicherung_gemeldet IS NOT NULL '
      'ORDER BY konto, name',
    ))
      Geraet._aus(z),
  ];

  /// Der Verwalter weiss vom jetzigen Ausfall von [geraetId] (#760): Bis
  /// zum nächsten Lauf ohne Fehler kommt keine weitere Meldung. In der
  /// Datenbank, nicht im Speicher – sonst käme sie nach jedem Neustart des
  /// Servers noch einmal.
  void merkeSicherungGewarnt(String geraetId) => _db.execute(
    'UPDATE geraete SET sicherung_gewarnt = ? WHERE id = ? '
    'AND sicherung_gewarnt IS NULL',
    [_uhr().millisecondsSinceEpoch, geraetId],
  );

  List<Geraet> geraete(String kontoId) => [
    for (final z in _db.select(
      'SELECT * FROM geraete WHERE konto = ? ORDER BY zuletzt DESC',
      [kontoId],
    ))
      Geraet._aus(z),
  ];

  /// Meldet ein Gerät ab – nur eines des eigenen Kontos.
  bool abmelden(String kontoId, String geraetId) {
    _db.execute('DELETE FROM geraete WHERE konto = ? AND id = ?', [
      kontoId,
      geraetId,
    ]);
    return _db.updatedRows == 1;
  }

  int alleAbmelden(String kontoId) {
    _db.execute('DELETE FROM geraete WHERE konto = ?', [kontoId]);
    return _db.updatedRows;
  }

  // --- Wiederherstellungscodes -------------------------------------------

  /// Zehn neue Codes; die alten gelten nicht mehr.
  List<String> neueWiederherstellungscodes(String kontoId) =>
      _transaktion(() => _neueWiederherstellungscodes(kontoId));

  List<String> _neueWiederherstellungscodes(String kontoId) {
    const zeichen = '23456789abcdefghjkmnpqrstuvwxyz';
    final zufall = Random.secure();
    final codes = [
      for (var i = 0; i < 10; i++)
        [
          for (var g = 0; g < 3; g++)
            String.fromCharCodes([
              for (var j = 0; j < 4; j++)
                zeichen.codeUnitAt(zufall.nextInt(zeichen.length)),
            ]),
        ].join('-'),
    ];
    _db.execute('DELETE FROM wiederherstellung WHERE konto = ?', [kontoId]);
    for (final c in codes) {
      _db.execute(
        'INSERT INTO wiederherstellung (konto, pruefwert) VALUES (?, ?)',
        [kontoId, _hash(_normalisiereCode(c))],
      );
    }
    return codes;
  }

  /// Neue Codes auf Wunsch des Nutzers – nur mit dem Passwort, wenn das
  /// Konto eins hat, und einem gültigen TOTP-Code (#530), wie beim Ändern
  /// des Passworts: Neue Codes entwerten die alten. Bremse und Sperre gelten
  /// wie beim Anmelden ([_bestaetige]).
  Future<(Bestaetigung, List<String>?)> erneuereWiederherstellungscodes(
    String kontoId, {
    String? passwort,
    required String code,
    required String? geraet,
    required String adresse,
  }) async {
    final b = await _bestaetige(
      kontoId,
      adresse: adresse,
      geraet: geraet,
      anlass: 'Neue Wiederherstellungscodes',
      pruefe: (z) async {
        final bisher = z['passwort'] as String?;
        if (bisher != null &&
            (passwort == null ||
                !await _ampel.mit(
                  () => this.passwort.stimmt(passwort, bisher),
                ))) {
          return false;
        }
        return RegExp(r'^\s*\d{3}\s*\d{3}\s*$').hasMatch(code) &&
            await _pruefeZweitenFaktor(kontoId, code);
      },
    );
    return (b, b.ok ? neueWiederherstellungscodes(kontoId) : null);
  }

  int uebrigeCodes(String kontoId) =>
      _db.select(
            'SELECT count(*) AS n FROM wiederherstellung WHERE konto = ?',
            [kontoId],
          ).first['n']
          as int;

  // --- OIDC --------------------------------------------------------------

  Konto? kontoFuerOidc(String aussteller, String subjekt) {
    final z = _db.select(
      'SELECT konto FROM oidc WHERE aussteller = ? AND subjekt = ?',
      [aussteller, subjekt],
    );
    return z.isEmpty ? null : konto(z.first['konto'] as String);
  }

  /// Verknüpft eine Kennung beim Anbieter mit [kontoId]. Wirft, wenn sie
  /// schon zu einem anderen Konto gehört.
  void verknuepfe(String kontoId, String aussteller, String subjekt) {
    final bisher = kontoFuerOidc(aussteller, subjekt);
    if (bisher != null && bisher.id != kontoId) {
      throw StateError('Diese Anmeldung gehört schon zu einem anderen Konto.');
    }
    _db.execute(
      'INSERT OR IGNORE INTO oidc (aussteller, subjekt, konto, angelegt) '
      'VALUES (?, ?, ?, ?)',
      [aussteller, subjekt, kontoId, _uhr().millisecondsSinceEpoch],
    );
  }

  List<String> oidcAussteller(String kontoId) => [
    for (final z in _db.select('SELECT aussteller FROM oidc WHERE konto = ?', [
      kontoId,
    ]))
      z['aussteller'] as String,
  ];

  int loeseOidc(String kontoId) {
    _db.execute('DELETE FROM oidc WHERE konto = ?', [kontoId]);
    return _db.updatedRows;
  }

  // -----------------------------------------------------------------------

  Row? _zeile(String kontoId) {
    final z = _db.select('SELECT * FROM konten WHERE id = ?', [kontoId]);
    return z.isEmpty ? null : z.first;
  }

  bool _standStimmt(String kontoId, int stand) =>
      _zeile(kontoId)?['anmelde_stand'] == stand;

  Anmeldeergebnis _meldeNachPruefungAn(
    String kontoId,
    int stand,
    String geraet,
    String adresse, {
    List<String>? codes,
  }) => _transaktion(() {
    if (!_standStimmt(kontoId, stand)) return const Abgewiesen();
    _erfolg(kontoId, adresse);
    final a = meldeAn(kontoId, geraet, adresse);
    return Angemeldet(a.token, a.geraet, wiederherstellungscodes: codes);
  });

  void _verwirfVorgaenge(String kontoId) =>
      _vorgaenge.removeWhere((_, v) => v.konto == kontoId);

  T _transaktion<T>(T Function() arbeit) {
    _db.execute('BEGIN IMMEDIATE');
    try {
      final ergebnis = arbeit();
      _db.execute('COMMIT');
      return ergebnis;
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  static String _hash(String s) => sha256.convert(utf8.encode(s)).toString();

  static String _normalisiereCode(String c) =>
      c.toLowerCase().replaceAll(RegExp(r'[\s-]'), '');

  static String _zufallstext(int laenge) {
    final zufall = Random.secure();
    final bytes = List<int>.generate(
      (laenge * 3 + 3) ~/ 4,
      (_) => zufall.nextInt(256),
    );
    return base64Url.encode(bytes).replaceAll('=', '').substring(0, laenge);
  }
}
