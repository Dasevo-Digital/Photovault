import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/foundation.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/fotoritual.dart';

import 'ritualkanal.dart';

/// Ein Album mit Ritual, wie die Planung es braucht.
@immutable
class Ritualstand {
  const Ritualstand({
    required this.albumId,
    required this.name,
    required this.ritual,
    required this.fotoTage,
  });

  final String albumId;
  final String name;
  final Fotoritual ritual;

  /// Die Kalendertage ([tagesschluessel]) mit einem Foto im Album – samt
  /// denen, die die Ritualkamera aufgenommen hat und die noch auf die
  /// Sicherung warten.
  final Set<int> fotoTage;

  /// Ob vom Tag [jetzt] schon ein Foto da ist.
  bool heuteErledigt(DateTime jetzt) =>
      fotoTage.contains(tagesschluessel(jetzt));

  int serie(DateTime jetzt) => ritual.serie(fotoTage, jetzt);
}

/// Eine geplante Mitteilung: am Termin eines Rituals ans Foto erinnern.
@immutable
class Ritualerinnerung {
  const Ritualerinnerung({
    required this.albumId,
    required this.tag,
    required this.zeit,
    required this.titel,
    required this.text,
  });

  final String albumId;

  /// Der Kalendertag des Termins ([tagesschluessel]).
  final int tag;
  final DateTime zeit;
  final String titel;
  final String text;

  /// Unter dieser Kennung kennt das System die Mitteilung (iOS) …
  String get kennung => 'ritual-$albumId-$tag';

  /// … und unter dieser Nummer (Android, für Wecker und Mitteilung).
  /// Fest aus der Kennung: Dieselbe Erinnerung behält beim nächsten Planen
  /// ihre Nummer, und eine gezeigte lässt sich zurücknehmen.
  int get nummer {
    // FNV-1a, 31 Bit: String.hashCode ist zwischen zwei Starts nicht
    // zugesagt.
    var h = 0x811c9dc5;
    for (final b in utf8.encode(kennung)) {
      h = ((h ^ b) * 0x01000193) & 0xffffffff;
    }
    return h & 0x7fffffff;
  }

  /// Tag und Uhrzeit des Termins in der Ortszeit, ohne Zone
  /// („2026-12-06T10:00“). Die Erinnerung gilt dort, wo das Telefon gerade
  /// ist: Nach einem Wechsel der Zeitzone rechnet Android den Wecker daraus
  /// neu (iOS plant ohnehin ohne Zone).
  String get ortszeit {
    final z = zeit.toLocal();
    String zwei(int n) => n.toString().padLeft(2, '0');
    return '${z.year.toString().padLeft(4, '0')}-${zwei(z.month)}-'
        '${zwei(z.day)}T${zwei(z.hour)}:${zwei(z.minute)}';
  }

  Map<String, Object?> alsKarte() => {
    'kennung': kennung,
    'nummer': nummer,
    'zeit': zeit.millisecondsSinceEpoch,
    'ortszeit': ortszeit,
    'album': albumId,
    'titel': titel,
    'text': text,
  };

  @override
  bool operator ==(Object other) =>
      other is Ritualerinnerung &&
      other.kennung == kennung &&
      other.zeit == zeit &&
      other.titel == titel &&
      other.text == text;

  @override
  int get hashCode => Object.hash(kennung, zeit, titel, text);

  @override
  String toString() => 'Ritualerinnerung($kennung, $zeit)';
}

/// Die Mitteilungen für die nächsten [voraus] ab [jetzt], die früheste
/// zuerst, höchstens [hoechstens].
///
/// **Einzelne Termine statt einer Wiederholung.** Ein wiederholter
/// Auslöser des Systems liesse sich nicht für einen Tag aussetzen; liegt
/// vom Tag schon ein Foto im Album, soll die Erinnerung aber entfallen.
/// Darum plant die App jeden Termin einzeln, und jede Änderung (ein Foto
/// im Album, ein anderes Gerät, ein geändertes Ritual) plant neu.
///
/// iOS hält höchstens 64 ausstehende Mitteilungen je App; [hoechstens]
/// bleibt darunter. Wer die App wochenlang nicht öffnet, bekommt danach
/// keine Erinnerung mehr, bis sie wieder läuft.
///
/// Die Mitteilung trägt den Namen des Albums – mit [titel] stattdessen
/// diesen (bei eingeschalteter App-Sperre und in der Gastansicht: Auch ein
/// Albumname gehört zur Bibliothek).
List<Ritualerinnerung> planeErinnerungen(
  List<Ritualstand> rituale,
  DateTime jetzt, {
  required String text,
  String? titel,
  Duration voraus = const Duration(days: 35),
  int hoechstens = 48,
}) {
  final bis = jetzt.add(voraus);
  final aus = <Ritualerinnerung>[];
  for (final r in rituale) {
    for (final tag in r.ritual.termintageAb(jetzt)) {
      final zeit = r.ritual.zeitAm(tag);
      if (zeit.isAfter(bis)) break;
      if (!zeit.isAfter(jetzt)) continue;
      final schluessel = tagesschluessel(tag);
      if (r.fotoTage.contains(schluessel)) continue;
      aus.add(
        Ritualerinnerung(
          albumId: r.albumId,
          tag: schluessel,
          zeit: zeit,
          titel: titel ?? r.name,
          text: text,
        ),
      );
    }
  }
  aus.sort((a, b) => a.zeit.compareTo(b.zeit));
  return aus.length > hoechstens ? aus.sublist(0, hoechstens) : aus;
}

/// Die Mitteilungen von heute, die schon gezeigt sein können und deren
/// Foto inzwischen da ist – sie verschwinden aus der Mitteilungszentrale.
List<Ritualerinnerung> erledigteVonHeute(
  List<Ritualstand> rituale,
  DateTime jetzt,
) => [
  for (final r in rituale)
    if (r.ritual.istTermintag(jetzt) && r.heuteErledigt(jetzt))
      Ritualerinnerung(
        albumId: r.albumId,
        tag: tagesschluessel(jetzt),
        zeit: r.ritual.zeitAm(jetzt),
        titel: r.name,
        text: '',
      ),
];

/// Liest die Rituale aus der Bibliothek, samt den Tagen ihrer Fotos.
/// [offen] sind die Ritualfotos, die noch auf die Sicherung warten.
Future<List<Ritualstand>> ladeRituale(
  AppDatabase db, {
  List<({String lokal, String album, DateTime zeit})> offen = const [],
}) async {
  final alben = await db.ritualalben();
  final zeiten = await db.ritualAufnahmezeiten([for (final a in alben) a.id]);
  return [
    for (final a in alben)
      if (Fotoritual.aus(a.ritual) case final r?)
        Ritualstand(
          albumId: a.id,
          name: a.name,
          ritual: r,
          fotoTage: {
            for (final z in zeiten[a.id] ?? const <DateTime>[])
              tagesschluessel(z.toLocal()),
            for (final o in offen)
              if (o.album == a.id) tagesschluessel(o.zeit),
          },
        ),
  ];
}

/// Hält die Mitteilungen der Rituale aktuell, solange die App läuft.
///
/// Plant neu, wenn sich Alben oder ihre Fotos ändern – auch durch ein
/// anderes Gerät über den Abgleich –, beim Zurückkommen in die App
/// ([jetzt]) und wenn die Ritualkamera ein Foto gemacht hat. Wartende
/// Ritualfotos legt er bei jeder Änderung der Bibliothek in ihr Album
/// ([uebernimm]): Das gesicherte Foto kommt meist erst nach dem Lauf mit
/// dem Abgleich in die Kopie.
///
/// **Ohne Erlaubnis für Mitteilungen** nimmt iOS keine Erinnerung an –
/// auch nicht, solange die Frage danach noch offen ist, und die kommt erst
/// beim Speichern des ersten Rituals. Lehnt das System ab, wirft [plane],
/// und der nächste Anlass plant neu. Ändert sich die Erlaubnis
/// ([erlaubt]: nach der Frage, in den Einstellungen), plant er neu, auch
/// wenn die Termine gleich geblieben sind.
class Ritualplaner {
  Ritualplaner({
    required this.db,
    required this.text,
    this.offen,
    this.uebernimm,
    Future<void> Function(
      List<Ritualerinnerung> erinnerungen,
      List<Ritualerinnerung> zurueck,
    )?
    plane,
    Future<bool?> Function()? erlaubt,
    DateTime Function()? uhr,
    this.ruhe = const Duration(seconds: 2),
  }) : _plane = plane ?? _systemPlane,
       _erlaubt = erlaubt ?? Ritualkanal.erlaubt,
       _uhr = uhr ?? DateTime.now;

  /// Der Planer der laufenden Oberfläche (siehe `Start`) – damit die
  /// Ritualkamera nach einem Foto gleich neu planen lassen kann.
  static Ritualplaner? aktiv;

  /// Die Kopie der Bibliothek – als Abfrage, denn die Sitzung öffnet sie
  /// nach einem Neuladen neu.
  final AppDatabase Function() db;

  /// Der Text der Mitteilung, in der Sprache der Oberfläche. Ändert er sich,
  /// plant der nächste Durchgang mit dem neuen.
  String text;

  /// Statt des Albumnamens, solange die App-Sperre an oder eine
  /// Gastansicht offen ist.
  String? titel;

  /// Die Ritualfotos, die noch auf die Sicherung warten.
  final List<({String lokal, String album, DateTime zeit})> Function()? offen;

  /// Legt gesicherte Ritualfotos in ihr Album.
  final Future<void> Function()? uebernimm;
  final Future<void> Function(List<Ritualerinnerung>, List<Ritualerinnerung>)
  _plane;
  final Future<bool?> Function() _erlaubt;
  final DateTime Function() _uhr;

  /// So lange nach der letzten Änderung, ehe neu geplant wird: Der Abgleich
  /// schreibt in Seiten zu 500 Zeilen.
  final Duration ruhe;

  StreamSubscription<Object?>? _abo;
  AppDatabase? _abonniert;
  var _laeuft = false;
  Timer? _wecker;
  Future<void>? _lauf;
  var _nochmal = false;

  /// Zuletzt geplant – gleich geblieben, fragt er das System nicht noch
  /// einmal. Nur gesetzt, wenn das System die Erinnerungen angenommen hat.
  List<Ritualerinnerung>? _zuletzt;
  List<Ritualerinnerung>? _zuletztZurueck;
  bool? _zuletztErlaubt;

  static Future<void> _systemPlane(
    List<Ritualerinnerung> e,
    List<Ritualerinnerung> z,
  ) => Ritualkanal.plane(e, zurueck: z);

  void starte() {
    _laeuft = true;
    _abonniere();
    unawaited(jetzt());
  }

  /// Hört auf die Tabellen der Kopie, die gerade offen ist.
  void _abonniere() {
    final d = db();
    if (identical(d, _abonniert) && _abo != null) return;
    unawaited(_abo?.cancel());
    _abonniert = d;
    _abo = d
        .tableUpdates(
          TableUpdateQuery.onAllTables([d.albums, d.albumAssets, d.assets]),
        )
        .listen((_) => _spaeter());
  }

  void _spaeter() {
    _wecker?.cancel();
    _wecker = Timer(ruhe, () => unawaited(jetzt()));
  }

  /// Plant gleich neu. Läuft schon ein Durchgang, folgt genau einer.
  Future<void> jetzt({bool erzwingen = false}) {
    if (erzwingen) _zuletzt = null;
    if (_lauf case final l?) {
      _nochmal = true;
      return l;
    }
    return _lauf = _durchgaenge().whenComplete(() => _lauf = null);
  }

  Future<void> _durchgaenge() async {
    do {
      _nochmal = false;
      try {
        await _einmal();
      } on Object catch (f) {
        // Eine geschlossene Datenbank nach dem Abmelden, ein Kanal, der
        // fehlt: Beim nächsten Anlass von vorn.
        debugPrint('Rituale planen: $f');
      }
    } while (_nochmal && _laeuft);
  }

  Future<void> _einmal() async {
    if (!_laeuft) return;
    _abonniere();
    final warten = offen?.call() ?? const [];
    if (warten.isNotEmpty) await uebernimm?.call();
    final rituale = await ladeRituale(db(), offen: offen?.call() ?? const []);
    if (!_laeuft) return;
    final t = _uhr();
    final neu = planeErinnerungen(rituale, t, text: text, titel: titel);
    final zurueck = erledigteVonHeute(rituale, t);
    final erlaubt = await _erlaubt();
    if (!_laeuft) return;
    if (listEquals(neu, _zuletzt) &&
        listEquals(zurueck, _zuletztZurueck) &&
        erlaubt == _zuletztErlaubt) {
      return;
    }
    // Wirft, wenn das System ablehnt: Dann bleibt der alte Stand, und der
    // nächste Durchgang versucht es wieder.
    await _plane(neu, zurueck);
    _zuletzt = neu;
    _zuletztZurueck = zurueck;
    _zuletztErlaubt = erlaubt;
  }

  Future<void> beende() async {
    _laeuft = false;
    _wecker?.cancel();
    await _abo?.cancel();
    _abo = null;
    _abonniert = null;
    if (identical(aktiv, this)) aktiv = null;
  }
}
