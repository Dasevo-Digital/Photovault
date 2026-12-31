import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kern/protokoll.dart';
import 'package:kern/services/kalender_ics.dart';
import 'package:kern/services/kalenderquellen.dart';
import 'package:kern/services/kalendertermine.dart';
import 'package:sqlite3/sqlite3.dart';

import 'konten/serverdatenbank.dart';
import 'konten/tresorschluessel.dart';

/// Die Kalender der Konten (#763) in server.sqlite: ICS-Dateien und
/// Abo-Adressen, je Konto.
///
/// **Die Abo-Adresse ist ein Geheimnis.** Wer sie kennt, liest den ganzen
/// Familienkalender – bei den gängigen Anbietern ohne Anmeldung. Sie steht
/// deshalb nur mit dem Schlüssel des Servers verschlüsselt in der
/// Datenbank ([Tresorschluessel]), geht nie zurück an ein Gerät, steht in
/// keinem Protokoll und nicht in einer Fehlermeldung: Gemeldet wird eine
/// Kennung wie `pv_kalender_nicht_erreichbar`, nie die Adresse und nie der
/// Text einer Ausnahme, die sie enthalten könnte.
///
/// **Nur der Besitzer.** Jeder Weg sucht den Kalender zusammen mit seinem
/// Konto; Partner bekommen die Termine nur, wenn der Besitzer es erlaubt
/// ([Kalendereinstellung.anPartner]), und dann nur die Titel samt
/// Zeitfenster – nie die Kalender selbst.
class Kalenderdienst {
  Kalenderdienst(this._sdb, this._tresor, {DateTime Function()? uhr})
    : _uhr = uhr ?? DateTime.now;

  final Serverdatenbank _sdb;
  final Tresorschluessel _tresor;
  final DateTime Function() _uhr;
  http.Client? _netz;

  /// Der Weg nach draussen – in Prüfständen ersetzt.
  http.Client get netz => _netz ??= http.Client();
  set netz(http.Client c) => _netz = c;

  /// Wie lange ein Abruf höchstens dauern darf.
  static const abrufFrist = Duration(seconds: 30);

  Database get _db => _sdb.db;

  /// Zählt jede Änderung je Konto – für den Vorrat der Termine.
  final _staende = <String, int>{};

  /// Der Stand der Kalender von [konto]; ändert sich mit jedem Eintrag,
  /// Abruf und jeder Einstellung.
  int standVon(String konto) => _staende[konto] ?? 0;

  void _geaendert(String konto) => _staende[konto] = standVon(konto) + 1;

  // --- Lesen ----------------------------------------------------------------

  static Kalenderquelle _quelleAus(Row z, {bool mitEintraegen = false}) {
    final eintraege = mitEintraegen
        ? _eintraegeAus(z['eintraege'] as String)
        : const <Kalendereintrag>[];
    final abgerufen = z['abgerufen'] as int?;
    return Kalenderquelle(
      id: z['id'] as String,
      name: z['name'] as String,
      art: Kalenderart.aus(z['art']),
      aktiv: (z['aktiv'] as int) != 0,
      angelegt: DateTime.fromMillisecondsSinceEpoch(z['angelegt'] as int),
      abgerufen: abgerufen == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(abgerufen),
      fehler: z['fehler'] as String?,
      anzahl: mitEintraegen ? eintraege.length : (z['anzahl'] as int? ?? 0),
      eintraege: eintraege,
    );
  }

  static List<Kalendereintrag> _eintraegeAus(Object? text) {
    if (text is! String) return const [];
    try {
      final j = jsonDecode(text);
      return [
        if (j is List)
          for (final e in j) ?Kalendereintrag.ausJson(e),
      ];
    } on FormatException {
      return const [];
    }
  }

  static const _uebersicht =
      'SELECT id, name, art, aktiv, angelegt, abgerufen, fehler, '
      'json_array_length(eintraege) AS anzahl FROM kalenderquellen';

  /// Die Kalender von [konto] – ohne Einträge und ohne Adresse.
  List<Kalenderquelle> quellen(String konto) => [
    for (final z in _db.select(
      '$_uebersicht WHERE konto = ? ORDER BY angelegt, id',
      [konto],
    ))
      _quelleAus(z),
  ];

  Kalenderquelle? quelle(String konto, String id) {
    final z = _db.select('$_uebersicht WHERE konto = ? AND id = ?', [
      konto,
      id,
    ]);
    return z.isEmpty ? null : _quelleAus(z.single);
  }

  Kalendereinstellung einstellung(String konto) {
    final z = _db.select(
      'SELECT ausschluss, an_partner FROM kalendereinstellungen '
      'WHERE konto = ?',
      [konto],
    );
    if (z.isEmpty) return const Kalendereinstellung();
    List<String> woerter = const [];
    try {
      final j = jsonDecode(z.single['ausschluss'] as String);
      woerter = [
        if (j is List)
          for (final w in j)
            if (w is String && w.trim().isNotEmpty) w,
      ];
    } on FormatException {
      // Unlesbar heisst: keine.
    }
    return Kalendereinstellung(
      ausschluss: woerter,
      anPartner: (z.single['an_partner'] as int) != 0,
    );
  }

  Kalenderstand stand(String konto) {
    final e = einstellung(konto);
    return Kalenderstand(
      quellen: quellen(konto),
      ausschluss: e.ausschluss,
      anPartner: e.anPartner,
    );
  }

  /// Die Einträge der eingeschalteten Kalender von [konto].
  List<Kalendereintrag> eintraege(String konto) => [
    for (final z in _db.select(
      'SELECT eintraege FROM kalenderquellen WHERE konto = ? AND aktiv = 1 '
      'ORDER BY angelegt, id',
      [konto],
    ))
      ..._eintraegeAus(z['eintraege']),
  ];

  /// Ob [konto] überhaupt einen eingeschalteten Kalender hat.
  bool hatKalender(String konto) => _db.select(
    'SELECT 1 FROM kalenderquellen WHERE konto = ? AND aktiv = 1 LIMIT 1',
    [konto],
  ).isNotEmpty;

  // --- Schreiben ------------------------------------------------------------

  void _pruefePlatz(String konto) {
    final n =
        _db.select(
              'SELECT COUNT(*) AS n FROM kalenderquellen WHERE konto = ?',
              [konto],
            ).single['n']
            as int;
    if (n >= kalenderHoechstensQuellen) {
      throw const Kalenderfehler('pv_kalender_zu_viele');
    }
  }

  Kalenderquelle _lege(
    String konto, {
    required String name,
    required Kalenderart art,
    required List<Kalendereintrag> eintraege,
    String? adresse,
  }) {
    final id = neueKalenderkennung();
    final jetzt = _uhr().millisecondsSinceEpoch;
    _db.execute(
      'INSERT INTO kalenderquellen (id, konto, name, art, adresse, aktiv, '
      'eintraege, abgerufen, angelegt) VALUES (?, ?, ?, ?, ?, 1, ?, ?, ?)',
      [
        id,
        konto,
        name,
        art.name,
        adresse,
        jsonEncode([for (final e in eintraege) e.alsJson()]),
        jetzt,
        jetzt,
      ],
    );
    _geaendert(konto);
    return quelle(konto, id)!;
  }

  /// Liest [inhalt] als ICS-Datei und legt sie als Kalender an. Wirft
  /// [Kalenderfehler].
  Kalenderquelle legeDateiAn(String konto, String name, String inhalt) {
    _pruefePlatz(konto);
    final datei = kalenderAusText(inhalt);
    return _lege(
      konto,
      name: kalendername(name, datei.name, 'Kalender'),
      art: Kalenderart.datei,
      eintraege: datei.eintraege,
    );
  }

  /// Prüft [adresse], ruft sie einmal ab und legt sie erst dann an – eine
  /// falsch abgeschriebene Adresse soll nicht als leerer Kalender stehen
  /// bleiben. Wirft [Kalenderfehler].
  Future<Kalenderquelle> legeAboAn(
    String konto,
    String adresse, {
    String? name,
  }) async {
    _pruefePlatz(konto);
    final ziel = aboAdresse(adresse);
    final datei = await _rufe(ziel);
    final verschluesselt = await _tresor.verschluessele(
      utf8.encode(ziel.toString()),
    );
    _pruefePlatz(konto);
    return _lege(
      konto,
      name: kalendername(name, datei.name, ziel.host),
      art: Kalenderart.abo,
      eintraege: datei.eintraege,
      adresse: verschluesselt,
    );
  }

  /// Schaltet einen Kalender an oder ab, benennt ihn um; `null`, wenn
  /// [konto] keinen mit [id] hat.
  Kalenderquelle? aendere(
    String konto,
    String id, {
    bool? aktiv,
    String? name,
  }) {
    if (quelle(konto, id) == null) return null;
    if (aktiv != null) {
      _db.execute(
        'UPDATE kalenderquellen SET aktiv = ? WHERE konto = ? AND id = ?',
        [aktiv ? 1 : 0, konto, id],
      );
    }
    if (name != null) {
      _db.execute(
        'UPDATE kalenderquellen SET name = ? WHERE konto = ? AND id = ?',
        [kalendername(name, null, quelle(konto, id)!.name), konto, id],
      );
    }
    _geaendert(konto);
    return quelle(konto, id);
  }

  /// Entfernt den Kalender samt Einträgen und Adresse – mit ihm gehen
  /// seine Titel überall. `false`, wenn es ihn nicht gibt.
  bool entferne(String konto, String id) {
    _db.execute('DELETE FROM kalenderquellen WHERE konto = ? AND id = ?', [
      konto,
      id,
    ]);
    final weg = _db.updatedRows > 0;
    if (weg) _geaendert(konto);
    return weg;
  }

  void setzeEinstellung(
    String konto, {
    List<String>? ausschluss,
    bool? anPartner,
  }) {
    final bisher = einstellung(konto);
    final woerter = ausschluss == null
        ? bisher.ausschluss
        : ausschlusswoerterAus(ausschluss.join('\n'));
    _db.execute(
      'INSERT INTO kalendereinstellungen (konto, ausschluss, an_partner) '
      'VALUES (?, ?, ?) ON CONFLICT(konto) DO UPDATE SET '
      'ausschluss = excluded.ausschluss, an_partner = excluded.an_partner',
      [konto, jsonEncode(woerter), (anPartner ?? bisher.anPartner) ? 1 : 0],
    );
    _geaendert(konto);
  }

  // --- Abrufen --------------------------------------------------------------

  /// [text] als Abo-Adresse: `https://`, oder `webcal://`, wie Kalender sie
  /// zum Abonnieren ausgeben (das ist HTTPS). Wirft [Kalenderfehler].
  static Uri aboAdresse(String text) {
    final u = Uri.tryParse(text.trim());
    if (u == null || u.host.isEmpty) {
      throw const Kalenderfehler('pv_kalender_adresse');
    }
    final schema = u.scheme.toLowerCase();
    if (schema == 'webcal' || schema == 'webcals') {
      return u.replace(scheme: 'https');
    }
    if (schema != 'https') {
      throw const Kalenderfehler('pv_kalender_nur_https');
    }
    return u;
  }

  /// Ruft [ziel] ab und liest es. Wirft [Kalenderfehler] – mit einer
  /// Kennung, nie mit der Adresse.
  Future<Kalenderdatei> _rufe(Uri ziel) async {
    final List<int> bytes;
    try {
      final anfrage = http.Request('GET', ziel)
        ..followRedirects = true
        ..maxRedirects = 5
        ..headers['accept'] = 'text/calendar, text/plain;q=0.5, */*;q=0.1';
      final antwort = await netz.send(anfrage).timeout(abrufFrist);
      if (antwort.statusCode != 200) {
        unawaited(antwort.stream.drain<void>().catchError((_) {}));
        throw Kalenderfehler(
          antwort.statusCode == 401 || antwort.statusCode == 403
              ? 'pv_kalender_verweigert'
              : antwort.statusCode == 404 || antwort.statusCode == 410
              ? 'pv_kalender_nicht_gefunden'
              : 'pv_kalender_antwort',
        );
      }
      final gesammelt = <int>[];
      await for (final stueck in antwort.stream.timeout(abrufFrist)) {
        gesammelt.addAll(stueck);
        if (gesammelt.length > kalenderHoechstensBytes) {
          throw const Kalenderfehler('pv_kalender_zu_gross');
        }
      }
      bytes = gesammelt;
    } on Kalenderfehler {
      rethrow;
    } on Object {
      // Kein Text der Ausnahme: Eine ClientException trägt die Adresse.
      throw const Kalenderfehler('pv_kalender_nicht_erreichbar');
    }
    return kalenderAusText(utf8.decode(bytes, allowMalformed: true));
  }

  /// Ruft den Kalender [id] von [konto] ab, wenn es eine Abo-Adresse ist.
  /// Scheitert der Abruf, bleiben die bisherigen Einträge, und der Fehler
  /// steht dabei. `null`, wenn es ihn nicht gibt.
  Future<Kalenderquelle?> rufeAb(String konto, String id) async {
    final z = _db.select(
      'SELECT art, adresse FROM kalenderquellen WHERE konto = ? AND id = ?',
      [konto, id],
    );
    if (z.isEmpty) return null;
    final verschluesselt = z.single['adresse'] as String?;
    if (z.single['art'] != Kalenderart.abo.name || verschluesselt == null) {
      return quelle(konto, id);
    }
    String? fehler;
    Kalenderdatei? datei;
    try {
      final Uri ziel;
      try {
        ziel = Uri.parse(
          utf8.decode(await _tresor.entschluessele(verschluesselt)),
        );
      } on SchluesselPasstNicht {
        throw const Kalenderfehler('pv_kalender_schluessel');
      }
      datei = await _rufe(ziel);
    } on Kalenderfehler catch (f) {
      fehler = f.kennung;
    }
    final jetzt = _uhr().millisecondsSinceEpoch;
    if (datei != null) {
      _db.execute(
        'UPDATE kalenderquellen SET eintraege = ?, abgerufen = ?, '
        'fehler = NULL WHERE konto = ? AND id = ?',
        [
          jsonEncode([for (final e in datei.eintraege) e.alsJson()]),
          jetzt,
          konto,
          id,
        ],
      );
    } else {
      _db.execute(
        'UPDATE kalenderquellen SET fehler = ? WHERE konto = ? AND id = ?',
        [fehler, konto, id],
      );
    }
    _geaendert(konto);
    return quelle(konto, id);
  }

  /// Ruft alle Abo-Adressen ab, die eingeschaltet sind – der Takt des
  /// [Kalenderablauf]. Gibt zurück, wie viele scheiterten.
  Future<int> rufeAlleAb() async {
    var gescheitert = 0;
    for (final z in _db.select(
      "SELECT konto, id FROM kalenderquellen WHERE art = 'abo' AND aktiv = 1 "
      'ORDER BY konto, angelegt',
    )) {
      final q = await rufeAb(z['konto'] as String, z['id'] as String);
      if (q?.fehler != null) gescheitert++;
    }
    return gescheitert;
  }
}

/// Wie ein Konto mit seinen Terminen umgeht.
class Kalendereinstellung {
  const Kalendereinstellung({
    this.ausschluss = const [],
    this.anPartner = false,
  });

  final List<String> ausschluss;

  /// Ob Partner, die die Bibliothek sehen, die Termine mitbekommen.
  final bool anPartner;
}

/// Ruft die Abo-Adressen regelmässig ab (#763) – zuerst kurz nach dem
/// Start, dann alle [takt].
class Kalenderablauf {
  Kalenderablauf(
    this.kalender, {
    this.takt = const Duration(hours: 6),
    this.erstesMal = const Duration(minutes: 2),
  });

  final Kalenderdienst kalender;
  final Duration takt;
  final Duration erstesMal;
  Timer? _wecker;
  Future<void>? _lauf;

  /// Ein Durchgang; läuft schon einer, derselbe.
  Future<void> rufeAb() => _lauf ??= _rufeAb().whenComplete(() => _lauf = null);

  Future<void> _rufeAb() async {
    try {
      final n = await kalender.rufeAlleAb();
      if (n > 0) {
        protokoll(
          n == 1
              ? 'Ein Kalender liess sich nicht abrufen'
              : '$n Kalender liessen sich nicht abrufen',
        );
      }
    } catch (e) {
      // Im Takt liefe ein Fehler in keine Anfrage, sondern beendete den
      // ganzen Server. Die Ausnahme kommt aus der Datenbank, nicht aus
      // einem Abruf – die Adressen stehen nicht darin.
      protokoll('Kalender nicht abgerufen: ${e.runtimeType}');
    }
  }

  void starte() {
    _wecker?.cancel();
    _wecker = Timer(erstesMal, () {
      unawaited(rufeAb());
      _wecker = Timer.periodic(takt, (_) => unawaited(rufeAb()));
    });
  }

  void beende() {
    _wecker?.cancel();
    _wecker = null;
  }
}
