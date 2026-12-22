import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

import 'serverdatenbank.dart';

/// Ein API-Schlüssel (#542): Zugang für ein Skript, Home Assistant oder
/// einen Bilderrahmen – ohne Passwort, ohne Gerät und nur mit den Rechten,
/// die der Inhaber ihm gibt.
///
/// - [lesen]: Alben, Aufnahmen und ihre Dateien ansehen, wie der Inhaber
///   sie sieht.
/// - [rahmen]: ein Zufallsbild oder ein Rückblick-Bild, ohne Ort – für
///   einen Bilderrahmen oder eine Kamera in Home Assistant.
/// - [kennzahlen]: nur Zahlen zur ganzen Bibliothek (#682) – für eine
///   Startseite oder ein Dashboard. Keine Namen, keine Aufnahmen.
/// - [hochladen]: Dateien hochladen; jede landet im Album mit dieser
///   Kennung.
///
/// [alben] begrenzt [lesen] und [rahmen] auf diese Alben; `null` heisst
/// die ganze Bibliothek. Für [kennzahlen] gilt die Auswahl nicht.
class Apischluessel {
  const Apischluessel({
    required this.id,
    required this.konto,
    required this.name,
    required this.lesen,
    required this.rahmen,
    this.kennzahlen = false,
    required this.hochladen,
    required this.alben,
    required this.angelegt,
    this.ablauf,
    this.zuletzt,
    this.adresse,
  });

  final String id;
  final String konto;
  final String name;
  final bool lesen;
  final bool rahmen;
  final bool kennzahlen;
  final String? hochladen;
  final List<String>? alben;
  final DateTime angelegt;

  /// Danach gilt der Schlüssel nicht mehr; `null`: unbefristet.
  final DateTime? ablauf;
  final DateTime? zuletzt;
  final String? adresse;

  bool abgelaufen(DateTime jetzt) => ablauf != null && !jetzt.isBefore(ablauf!);

  Map<String, Object?> alsJson(DateTime jetzt) => {
    'id': id,
    'name': name,
    'lesen': lesen,
    'rahmen': rahmen,
    'kennzahlen': kennzahlen,
    'hochladen': hochladen,
    'alben': alben,
    'angelegt': angelegt.toUtc().toIso8601String(),
    'ablauf': ablauf?.toUtc().toIso8601String(),
    'zuletzt': zuletzt?.toUtc().toIso8601String(),
    'adresse': adresse,
    if (abgelaufen(jetzt)) 'abgelaufen': true,
  };

  static Apischluessel _aus(Row z) {
    final rechte = (jsonDecode(z['rechte'] as String) as Map)
        .cast<String, Object?>();
    final alben = z['alben'] as String?;
    DateTime? zeit(Object? ms) =>
        ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms as int);
    return Apischluessel(
      id: z['id'] as String,
      konto: z['konto'] as String,
      name: z['name'] as String,
      lesen: rechte['lesen'] == true,
      rahmen: rechte['rahmen'] == true,
      kennzahlen: rechte['kennzahlen'] == true,
      hochladen: rechte['hochladen'] as String?,
      alben: alben == null
          ? null
          : (jsonDecode(alben) as List).cast<String>().toList(),
      angelegt: zeit(z['angelegt'])!,
      ablauf: zeit(z['ablauf']),
      zuletzt: zeit(z['zuletzt']),
      adresse: z['adresse'] as String?,
    );
  }
}

/// Die API-Schlüssel der Konten, in `server.sqlite` (#542).
///
/// Wie bei den Geräte-Tokens steht nur der SHA-256 des Schlüssels in der
/// Datenbank: 256 Bit Zufall brauchen kein langsames Verfahren, und wer
/// die Datenbank liest, kann sich damit nicht anmelden. Den Schlüssel
/// selbst sieht der Inhaber genau einmal, beim Anlegen.
class Apischluesseldienst {
  Apischluesseldienst(this._sdb, {DateTime Function()? uhr})
    : _uhr = uhr ?? DateTime.now;

  final Serverdatenbank _sdb;
  final DateTime Function() _uhr;

  Database get _db => _sdb.db;

  /// Die Uhr, nach der Schlüssel ablaufen.
  DateTime jetzt() => _uhr();

  /// Woran ein API-Schlüssel zu erkennen ist – Geräte-Tokens beginnen mit
  /// `pv1_`.
  static const praefix = 'pvk_';

  /// Höchstens so viele je Konto.
  static const hoechstens = 50;

  static const nameLaenge = 80;

  /// Legt einen Schlüssel an. → der Schlüssel und sein Geheimnis, das
  /// danach niemand mehr erfährt.
  ///
  /// [ArgumentError], wenn [name] leer oder zu lang ist, er kein Recht
  /// bekommt oder [ablauf] schon vorbei ist; [StateError], wenn das Konto
  /// schon [hoechstens] hat.
  ({Apischluessel schluessel, String geheimnis}) lege(
    String kontoId, {
    required String name,
    bool lesen = false,
    bool rahmen = false,
    bool kennzahlen = false,
    String? hochladen,
    List<String>? alben,
    DateTime? ablauf,
  }) {
    final n = name.trim();
    if (n.isEmpty || n.length > nameLaenge) {
      throw ArgumentError('Der Name fehlt oder ist zu lang.');
    }
    if (!lesen && !rahmen && !kennzahlen && hochladen == null) {
      throw ArgumentError('Der Schlüssel braucht mindestens ein Recht.');
    }
    final jetzt = _uhr();
    if (ablauf != null && !ablauf.isAfter(jetzt)) {
      throw ArgumentError('Das Ablaufdatum ist schon vorbei.');
    }
    final anzahl =
        _db
                .select('SELECT count(*) FROM apischluessel WHERE konto = ?', [
                  kontoId,
                ])
                .single
                .columnAt(0)
            as int;
    if (anzahl >= hoechstens) {
      throw StateError('Höchstens $hoechstens Schlüssel je Konto.');
    }
    final geheimnis = '$praefix${_zufallstext(43)}';
    final s = Apischluessel(
      id: const Uuid().v4(),
      konto: kontoId,
      name: n,
      lesen: lesen,
      rahmen: rahmen,
      kennzahlen: kennzahlen,
      hochladen: hochladen,
      alben: alben?.toSet().toList(),
      angelegt: jetzt,
      ablauf: ablauf,
    );
    _db.execute(
      'INSERT INTO apischluessel (id, konto, name, pruefwert, rechte, alben, '
      'angelegt, ablauf) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      [
        s.id,
        kontoId,
        s.name,
        _hash(geheimnis),
        jsonEncode({
          'lesen': lesen,
          'rahmen': rahmen,
          'kennzahlen': kennzahlen,
          'hochladen': hochladen,
        }),
        s.alben == null ? null : jsonEncode(s.alben),
        jetzt.millisecondsSinceEpoch,
        ablauf?.millisecondsSinceEpoch,
      ],
    );
    return (schluessel: s, geheimnis: geheimnis);
  }

  List<Apischluessel> liste(String kontoId) => [
    for (final z in _db.select(
      'SELECT * FROM apischluessel WHERE konto = ? ORDER BY angelegt DESC',
      [kontoId],
    ))
      Apischluessel._aus(z),
  ];

  /// Widerruft einen Schlüssel des Kontos: Er gilt sofort nicht mehr.
  bool widerrufe(String kontoId, String id) {
    _db.execute('DELETE FROM apischluessel WHERE konto = ? AND id = ?', [
      kontoId,
      id,
    ]);
    return _db.updatedRows == 1;
  }

  /// Alle Schlüssel des Kontos – für `konto … abmelden --alle`.
  int widerrufeAlle(String kontoId) {
    _db.execute('DELETE FROM apischluessel WHERE konto = ?', [kontoId]);
    return _db.updatedRows;
  }

  /// Der Schlüssel zu [geheimnis] – auch ein abgelaufener, damit die
  /// Antwort das sagen kann; `null`, wenn es keiner ist. Merkt sich,
  /// wann und von wo er zuletzt benutzt wurde, höchstens einmal in der
  /// Minute (wie bei den Geräten: Ein Rahmen fragt oft).
  Apischluessel? pruefe(String geheimnis, String adresse) {
    if (!geheimnis.startsWith(praefix)) return null;
    final z = _db.select('SELECT * FROM apischluessel WHERE pruefwert = ?', [
      _hash(geheimnis),
    ]);
    if (z.isEmpty) return null;
    final s = Apischluessel._aus(z.first);
    final jetzt = _uhr();
    if (s.abgelaufen(jetzt)) return s;
    final zuletzt = s.zuletzt;
    if (zuletzt == null ||
        jetzt.difference(zuletzt) > const Duration(minutes: 1) ||
        s.adresse != adresse) {
      _db.execute(
        'UPDATE apischluessel SET zuletzt = ?, adresse = ? WHERE id = ?',
        [jetzt.millisecondsSinceEpoch, adresse, s.id],
      );
    }
    return s;
  }

  static String _hash(String s) => sha256.convert(utf8.encode(s)).toString();

  static String _zufallstext(int laenge) {
    final zufall = Random.secure();
    final bytes = List<int>.generate(
      (laenge * 3 + 3) ~/ 4,
      (_) => zufall.nextInt(256),
    );
    return base64Url.encode(bytes).replaceAll('=', '').substring(0, laenge);
  }
}
