/// **Woher die Termine kommen** (#763): eine ICS-Datei oder eine
/// Abo-Adresse, je Bibliothek beliebig viele, jede für sich an- und
/// abschaltbar.
///
/// Eine Bibliothek **auf dem Server** hält ihre Kalender dort, je Konto
/// (server.sqlite, siehe `Kalenderdienst` im Server): Die Abo-Adresse ruft
/// der Server selbst ab, und Rechner, Telefon und Browser bekommen
/// dieselben Termine. Eine Bibliothek **ohne Server** legt sie neben ihre
/// `library.sqlite` ([Kalenderablage]); dort gibt es nur Dateien – eine
/// Abo-Adresse braucht jemanden, der sie regelmässig abruft.
///
/// **Nicht in der Bibliothek selbst.** Eine eigene Tabelle hätte das
/// Bibliotheksformat erhöht und Rechner, Telefon und Server gezwungen,
/// gleichzeitig zu aktualisieren. Termine sind ausserdem kein Teil der
/// Fotos: Sie gehören dem Konto, nicht der Sammlung, und eine Bibliothek,
/// die jemand sichert oder weitergibt, soll den Familienkalender nicht
/// mitnehmen.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../db/database.dart';
import 'kalender_bibliothek.dart';
import 'kalender_ics.dart';
import 'kalendertermine.dart';

/// Woher eine [Kalenderquelle] ihre Einträge hat.
enum Kalenderart {
  /// Eine eingelesene ICS-Datei – bleibt, wie sie war, bis sie jemand neu
  /// einliest.
  datei,

  /// Eine Abo-Adresse (ICS über HTTPS) – der Server ruft sie regelmässig
  /// ab. Die Adresse selbst verlässt ihn nie.
  abo;

  static Kalenderart aus(Object? w) =>
      w == 'abo' ? Kalenderart.abo : Kalenderart.datei;
}

/// Ein Kalender: sein Name, ob er zählt, und – nur, wo er liegt – seine
/// Einträge.
class Kalenderquelle {
  const Kalenderquelle({
    required this.id,
    required this.name,
    required this.art,
    required this.angelegt,
    this.aktiv = true,
    this.abgerufen,
    this.fehler,
    this.anzahl = 0,
    this.eintraege = const [],
  });

  final String id;
  final String name;
  final Kalenderart art;

  /// Ob seine Termine zählen – „Kalender auswählbar“.
  final bool aktiv;
  final DateTime angelegt;

  /// Wann die Einträge zuletzt gelesen wurden.
  final DateTime? abgerufen;

  /// Warum der letzte Abruf scheiterte – eine Kennung wie
  /// `pv_kalender_nicht_erreichbar`, nie die Adresse.
  final String? fehler;

  /// Wie viele Einträge er hat.
  final int anzahl;

  /// Die Einträge – leer, wo nur die Übersicht ankommt (über den Server).
  final List<Kalendereintrag> eintraege;

  Kalenderquelle mit({
    String? name,
    bool? aktiv,
    DateTime? abgerufen,
    String? fehler,
    bool ohneFehler = false,
    List<Kalendereintrag>? eintraege,
  }) => Kalenderquelle(
    id: id,
    name: name ?? this.name,
    art: art,
    angelegt: angelegt,
    aktiv: aktiv ?? this.aktiv,
    abgerufen: abgerufen ?? this.abgerufen,
    fehler: ohneFehler ? null : (fehler ?? this.fehler),
    anzahl: eintraege?.length ?? anzahl,
    eintraege: eintraege ?? this.eintraege,
  );

  /// Die Übersicht; [mitEintraegen] für die Ablage.
  Map<String, Object?> alsJson({bool mitEintraegen = false}) => {
    'id': id,
    'name': name,
    'art': art.name,
    'aktiv': aktiv,
    'angelegt': angelegt.toUtc().toIso8601String(),
    if (abgerufen case final a?) 'abgerufen': a.toUtc().toIso8601String(),
    'fehler': ?fehler,
    'anzahl': mitEintraegen ? eintraege.length : anzahl,
    if (mitEintraegen) 'eintraege': [for (final e in eintraege) e.alsJson()],
  };

  static Kalenderquelle? ausJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    final name = j['name'];
    final angelegt = DateTime.tryParse('${j['angelegt']}');
    if (id is! String || name is! String || angelegt == null) return null;
    final roh = j['eintraege'];
    final eintraege = [
      if (roh is List)
        for (final e in roh) ?Kalendereintrag.ausJson(e),
    ];
    final anzahl = j['anzahl'];
    final fehler = j['fehler'];
    return Kalenderquelle(
      id: id,
      name: name,
      art: Kalenderart.aus(j['art']),
      aktiv: j['aktiv'] != false,
      angelegt: angelegt.toLocal(),
      abgerufen: DateTime.tryParse('${j['abgerufen']}')?.toLocal(),
      fehler: fehler is String ? fehler : null,
      anzahl: roh is List ? eintraege.length : (anzahl is int ? anzahl : 0),
      eintraege: eintraege,
    );
  }
}

/// Die Kalender einer Bibliothek und wie mit ihnen umgegangen wird.
class Kalenderstand {
  const Kalenderstand({
    this.quellen = const [],
    this.ausschluss = const [],
    this.anPartner = false,
  });

  final List<Kalenderquelle> quellen;

  /// Termine mit einem dieser Wörter im Titel zählen nicht.
  final List<String> ausschluss;

  /// Ob Partner, die die Bibliothek sehen (#293), auch die Termine
  /// bekommen. Vorgabe nein: Termine sieht nur, wem das Konto gehört.
  final bool anPartner;

  Map<String, Object?> alsJson({bool mitEintraegen = false}) => {
    'quellen': [
      for (final q in quellen) q.alsJson(mitEintraegen: mitEintraegen),
    ],
    'ausschluss': ausschluss,
    'anPartner': anPartner,
  };

  static Kalenderstand ausJson(Object? j) {
    if (j is! Map) return const Kalenderstand();
    final q = j['quellen'];
    final a = j['ausschluss'];
    return Kalenderstand(
      quellen: [
        if (q is List)
          for (final x in q) ?Kalenderquelle.ausJson(x),
      ],
      ausschluss: [
        if (a is List)
          for (final w in a)
            if (w is String && w.trim().isNotEmpty) w.trim(),
      ],
      anPartner: j['anPartner'] == true,
    );
  }
}

/// So viele Kalender je Bibliothek.
const kalenderHoechstensQuellen = 20;

/// So gross darf eine ICS-Datei oder die Antwort einer Abo-Adresse sein.
const kalenderHoechstensBytes = 4 * 1024 * 1024;

/// Ein Fehler beim Einrichten oder Abrufen eines Kalenders. [kennung] ist
/// eine Kennung wie `pv_kalender_kein_kalender`; die Oberfläche macht
/// daraus einen Satz in ihrer Sprache.
class Kalenderfehler implements Exception {
  const Kalenderfehler(this.kennung);

  final String kennung;

  @override
  String toString() => kennung;
}

/// Was die Oberfläche mit den Kalendern tun kann – gleich, ob sie neben der
/// Bibliothek liegen ([LokalerKalender]) oder auf dem Server.
abstract interface class Kalenderverwaltung {
  /// Ob sich Abo-Adressen eintragen lassen (nur über den Server).
  bool get mitAbo;

  /// Ob es Partner gibt, an die Termine gehen können (nur über den Server).
  bool get mitPartnern;

  Future<Kalenderstand> stand();

  /// Liest eine ICS-Datei ein. Wirft [Kalenderfehler].
  Future<Kalenderquelle> dateiHinzufuegen(String name, String inhalt);

  /// Trägt eine Abo-Adresse ein und ruft sie gleich ab. Wirft
  /// [Kalenderfehler].
  Future<Kalenderquelle> aboHinzufuegen(String adresse, {String? name});

  Future<void> schalte(String id, {required bool aktiv});

  /// Entfernt den Kalender – mit ihm gehen seine Titel überall.
  Future<void> entferne(String id);

  /// Ruft eine Abo-Adresse sofort ab.
  Future<Kalenderquelle> rufeAb(String id);

  Future<void> setzeAusschluss(List<String> woerter);

  Future<void> setzeAnPartner(bool an);

  /// Die Termine mit Fotos – die eigenen und die, die Partner mitgeben.
  Future<List<Termin>> termine();
}

final _zufall = Random.secure();

/// Eine neue Kennung für einen Kalender.
String neueKalenderkennung() => List<int>.generate(
  12,
  (_) => _zufall.nextInt(256),
).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

/// Ein Name für einen Kalender: was der Nutzer sagt, sonst was der
/// Kalender über sich sagt, sonst [ersatz] – bereinigt und gekürzt.
String kalendername(String? gewaehlt, String? eigener, String ersatz) {
  for (final n in [gewaehlt, eigener, ersatz]) {
    final rein = (n ?? '').replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ').trim();
    if (rein.isNotEmpty) {
      return rein.length > 80 ? rein.substring(0, 80).trim() : rein;
    }
  }
  return ersatz;
}

/// Liest [inhalt] als ICS-Datei; wirft [Kalenderfehler].
Kalenderdatei kalenderAusText(String inhalt) {
  if (utf8.encode(inhalt).length > kalenderHoechstensBytes) {
    throw const Kalenderfehler('pv_kalender_zu_gross');
  }
  try {
    return leseKalender(inhalt);
  } on KeinKalender {
    throw const Kalenderfehler('pv_kalender_kein_kalender');
  }
}

/// `kalender.json` neben der `library.sqlite` einer Bibliothek ohne Server.
///
/// Nur für den Besitzer lesbar wie `verbindung.json`: Ein Familienkalender
/// erzählt viel über eine Familie.
class Kalenderablage {
  Kalenderablage(this.datei);

  /// Die Ablage der Bibliothek in [wurzel].
  factory Kalenderablage.neben(Directory wurzel) =>
      Kalenderablage(File(p.join(wurzel.path, dateiname)));

  static const dateiname = 'kalender.json';

  final File datei;

  Future<Kalenderstand> lies() async {
    if (!await datei.exists()) return const Kalenderstand();
    try {
      return Kalenderstand.ausJson(jsonDecode(await datei.readAsString()));
    } on FormatException {
      return const Kalenderstand();
    }
  }

  /// Schreibt [stand] – erst daneben, dann an die Stelle: Ein Absturz
  /// mitten im Schreiben lässt die vorige Fassung stehen.
  Future<void> schreibe(Kalenderstand stand) async {
    await datei.parent.create(recursive: true);
    final neu = File('${datei.path}.neu');
    if (!await neu.exists()) await neu.create();
    if (!Platform.isWindows) {
      await Process.run('chmod', ['600', neu.path]);
    }
    await neu.writeAsString(
      jsonEncode({'fassung': 1, ...stand.alsJson(mitEintraegen: true)}),
      flush: true,
    );
    await neu.rename(datei.path);
  }
}

/// Die Kalender einer Bibliothek ohne Server, in ihrer [Kalenderablage].
class LokalerKalender implements Kalenderverwaltung {
  LokalerKalender(this.ablage, this.db, {DateTime Function()? uhr})
    : _uhr = uhr ?? DateTime.now;

  final Kalenderablage ablage;
  final AppDatabase db;
  final DateTime Function() _uhr;

  @override
  bool get mitAbo => false;

  @override
  bool get mitPartnern => false;

  @override
  Future<Kalenderstand> stand() => ablage.lies();

  @override
  Future<Kalenderquelle> dateiHinzufuegen(String name, String inhalt) async {
    final datei = kalenderAusText(inhalt);
    final s = await ablage.lies();
    if (s.quellen.length >= kalenderHoechstensQuellen) {
      throw const Kalenderfehler('pv_kalender_zu_viele');
    }
    final jetzt = _uhr();
    final q = Kalenderquelle(
      id: neueKalenderkennung(),
      name: kalendername(name, datei.name, 'Kalender'),
      art: Kalenderart.datei,
      angelegt: jetzt,
      abgerufen: jetzt,
      anzahl: datei.eintraege.length,
      eintraege: datei.eintraege,
    );
    await ablage.schreibe(
      Kalenderstand(
        quellen: [...s.quellen, q],
        ausschluss: s.ausschluss,
        anPartner: s.anPartner,
      ),
    );
    return q;
  }

  @override
  Future<Kalenderquelle> aboHinzufuegen(String adresse, {String? name}) async =>
      throw const Kalenderfehler('pv_kalender_abo_nur_server');

  Future<void> _aendere(Kalenderquelle? Function(Kalenderquelle q) wie) async {
    final s = await ablage.lies();
    await ablage.schreibe(
      Kalenderstand(
        quellen: [for (final q in s.quellen) ?wie(q)],
        ausschluss: s.ausschluss,
        anPartner: s.anPartner,
      ),
    );
  }

  @override
  Future<void> schalte(String id, {required bool aktiv}) =>
      _aendere((q) => q.id == id ? q.mit(aktiv: aktiv) : q);

  @override
  Future<void> entferne(String id) => _aendere((q) => q.id == id ? null : q);

  @override
  Future<Kalenderquelle> rufeAb(String id) async {
    final q = (await ablage.lies()).quellen.where((q) => q.id == id);
    if (q.isEmpty) throw const Kalenderfehler('pv_kalender_unbekannt');
    return q.single;
  }

  @override
  Future<void> setzeAusschluss(List<String> woerter) async {
    final s = await ablage.lies();
    await ablage.schreibe(
      Kalenderstand(
        quellen: s.quellen,
        ausschluss: ausschlusswoerterAus(woerter.join('\n')),
        anPartner: s.anPartner,
      ),
    );
  }

  @override
  Future<void> setzeAnPartner(bool an) async {}

  @override
  Future<List<Termin>> termine() async {
    final s = await ablage.lies();
    return termineDerBibliothek(
      db,
      [
        for (final q in s.quellen)
          if (q.aktiv) ...q.eintraege,
      ],
      ausschluss: s.ausschluss,
      jetzt: _uhr(),
    );
  }
}
