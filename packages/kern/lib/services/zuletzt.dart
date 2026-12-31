/// „Zuletzt angesehen“, „Zuletzt bearbeitet“ und „Zuletzt geteilt“ (#764)
/// – was Rechner, Telefon und Server daran gemeinsam rechnen.
///
/// **Woher die Listen kommen.**
///
/// - *Angesehen* merkt sich jedes Gerät selbst, in einer kleinen Datei
///   ([Zuletztablage]): Was jemand am Telefon zeigt, geht den Rechner
///   nichts an, und es gehört nicht in die Bibliothek, die abgeglichen und
///   gesichert wird. Gezählt wird ein Foto erst, wenn es
///   [zuletztAngesehenAb] im Betrachter stand – wer durchwischt, hat die
///   Fotos dazwischen nicht angesehen.
/// - *Bearbeitet* steht in der Bibliothek ([Zuletztabfragen.zuletztBearbeitet]):
///   die Zeitpunkte, die Entwicklung, Videobearbeitung, Varianten, Masken
///   und KI-Restaurierung ohnehin mitschreiben. Die Zeilen werden
///   abgeglichen, also steht dort auch, was ein anderes Gerät bearbeitet
///   hat.
/// - *Geteilt* setzt sich zusammen aus dem, was dieses Gerät weitergegeben
///   hat (Teilen, Export – in der [Zuletztablage]), und dem, was der
///   Server weiss: eigene Links und Albumteilungen
///   (`GET /api/v1/zuletzt/geteilt`, [Serverteilungen]).
///
/// **Was nie darin steht.** Gesperrte Fotos und solche im Papierkorb –
/// auch nicht, wenn sie es erst später wurden: Gefiltert wird beim
/// Anzeigen ([Zuletztabfragen.aufnahmenDesVerlaufs]), nicht nur beim
/// Merken.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';

import '../db/database.dart';

/// Wie viele Aufnahmen jede der drei Listen höchstens hält.
const zuletztGrenze = 200;

/// Wie lange ein Foto im Betrachter stehen muss, bis es als angesehen
/// gilt.
const zuletztAngesehenAb = Duration(seconds: 2);

/// Die drei Listen.
enum Zuletztart { angesehen, bearbeitet, geteilt }

/// Eine Aufnahme in einer der Listen und wann sie dorthin kam.
class Verlaufseintrag {
  const Verlaufseintrag(this.id, this.wann);

  final String id;
  final DateTime wann;

  Map<String, Object?> alsJson() => {
    'id': id,
    'wann': wann.toUtc().toIso8601String(),
  };

  /// `null`, wenn [j] kein Eintrag ist – eine beschädigte Datei kostet
  /// so einzelne Einträge, nicht den ganzen Verlauf.
  static Verlaufseintrag? ausJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    final wann = DateTime.tryParse('${j['wann']}');
    if (id is! String || id.isEmpty || wann == null) return null;
    return Verlaufseintrag(id, wann);
  }

  @override
  bool operator ==(Object other) =>
      other is Verlaufseintrag && other.id == id && other.wann == wann;

  @override
  int get hashCode => Object.hash(id, wann);

  @override
  String toString() => 'Verlaufseintrag($id, $wann)';
}

/// [ids] vorn auf [liste], zum Zeitpunkt [wann]: in ihrer Reihenfolge,
/// jede nur einmal – was schon darin stand, rückt nach vorn –, und
/// höchstens [grenze] Einträge.
List<Verlaufseintrag> vorneAnfuegen(
  List<Verlaufseintrag> liste,
  Iterable<String> ids,
  DateTime wann, {
  int grenze = zuletztGrenze,
}) {
  final neu = <String>{...ids};
  return [
    for (final id in neu) Verlaufseintrag(id, wann),
    for (final e in liste)
      if (!neu.contains(e.id)) e,
  ].take(grenze).toList();
}

/// Mehrere Listen zu einer: die neuesten zuerst, jede Aufnahme einmal mit
/// ihrem jüngsten Zeitpunkt, höchstens [grenze].
///
/// Bei gleichem Zeitpunkt bleibt die Reihenfolge der Quellen: Eine
/// Auswahl, die in einem Zug geteilt wurde, steht so da, wie sie gewählt
/// war.
List<Verlaufseintrag> mischeVerlaeufe(
  Iterable<Iterable<Verlaufseintrag>> quellen, {
  int grenze = zuletztGrenze,
}) {
  final juengster = <String, Verlaufseintrag>{};
  final stelle = <String, int>{};
  var i = 0;
  for (final q in quellen) {
    for (final e in q) {
      final da = juengster[e.id];
      if (da == null || e.wann.isAfter(da.wann)) juengster[e.id] = e;
      stelle.putIfAbsent(e.id, () => i++);
    }
  }
  final alle = juengster.values.toList()
    ..sort((a, b) {
      final z = b.wann.compareTo(a.wann);
      return z != 0 ? z : stelle[a.id]!.compareTo(stelle[b.id]!);
    });
  return alle.take(grenze).toList();
}

/// Was ein Gerät selbst mitschreibt: angesehen und weitergegeben – in
/// einer kleinen JSON-Datei neben seinen anderen lokalen Einstellungen,
/// nicht in der Bibliothek.
///
/// **Ausschalten löscht.** Mit [setzeAn] `false` merkt sich das Gerät
/// nichts mehr, und was es bisher wusste, ist fort – wer das abschaltet,
/// will keinen Verlauf, auch keinen alten.
///
/// **Leeren gilt auch für den Server.** Eigene Links und Albumteilungen
/// lassen sich hier nicht vergessen; sie bestehen ja weiter. [leere]
/// merkt sich deshalb den Zeitpunkt ([geleertAm]), und [geteiltMit] lässt
/// weg, was der Server von davor meldet.
class Zuletztablage {
  Zuletztablage(this.datei);

  final File datei;

  var _an = true;
  var _angesehen = <Verlaufseintrag>[];
  var _geteilt = <Verlaufseintrag>[];
  DateTime? _geleertAm;
  Future<void>? _laden;
  Future<void> _schreiben = Future.value();
  final _aenderungen = StreamController<void>.broadcast(sync: true);

  /// Ob das Gerät Angesehenes und Geteiltes mitschreibt und zeigt.
  bool get an => _an;

  /// Neueste zuerst.
  List<Verlaufseintrag> get angesehen => List.unmodifiable(_angesehen);
  List<Verlaufseintrag> get geteilt => List.unmodifiable(_geteilt);

  /// Wann der Verlauf zuletzt geleert (oder abgeschaltet) wurde.
  DateTime? get geleertAm => _geleertAm;

  /// Meldet jede Änderung, nachdem sie im Speicher steht – geschrieben
  /// wird danach.
  Stream<void> get aenderungen => _aenderungen.stream;

  /// Liest die Datei, einmal. Fehlt sie oder ist sie nicht zu lesen,
  /// beginnt der Verlauf leer und eingeschaltet.
  Future<void> lade() => _laden ??= _ladeEinmal();

  Future<void> _ladeEinmal() async {
    try {
      if (!await datei.exists()) return;
      final j = jsonDecode(await datei.readAsString());
      if (j is! Map) return;
      _an = j['an'] != false;
      _geleertAm = DateTime.tryParse('${j['geleertAm']}');
      List<Verlaufseintrag> liste(Object? l) => [
        if (l is List)
          for (final e in l) ?Verlaufseintrag.ausJson(e),
      ].take(zuletztGrenze).toList();
      _angesehen = liste(j['angesehen']);
      _geteilt = liste(j['geteilt']);
    } catch (_) {
      // Eine kaputte Datei ist ein leerer Verlauf, kein Grund zum Abbruch.
    }
  }

  /// [id] wurde gerade angesehen.
  Future<void> merkeAngesehen(String id, {DateTime? jetzt}) async {
    await lade();
    if (!_an) return;
    _angesehen = vorneAnfuegen(_angesehen, [id], jetzt ?? DateTime.now());
    await _geaendert();
  }

  /// [ids] wurden gerade weitergegeben (geteilt, exportiert).
  Future<void> merkeGeteilt(Iterable<String> ids, {DateTime? jetzt}) async {
    await lade();
    if (!_an || ids.isEmpty) return;
    _geteilt = vorneAnfuegen(_geteilt, ids, jetzt ?? DateTime.now());
    await _geaendert();
  }

  /// „Verlauf leeren“: beide Listen, und was der Server bis jetzt als
  /// geteilt meldet.
  Future<void> leere({DateTime? jetzt}) async {
    await lade();
    _angesehen = [];
    _geteilt = [];
    _geleertAm = jetzt ?? DateTime.now();
    await _geaendert();
  }

  /// Schaltet das Mitschreiben ein oder aus; aus leert zugleich.
  Future<void> setzeAn(bool an, {DateTime? jetzt}) async {
    await lade();
    if (an == _an) return;
    _an = an;
    if (!an) {
      _angesehen = [];
      _geteilt = [];
      _geleertAm = jetzt ?? DateTime.now();
    }
    await _geaendert();
  }

  /// Das Geteilte dieses Geräts zusammen mit dem, was der Server meldet
  /// ([vomServer]) – ohne das, was vor dem letzten Leeren lag.
  List<Verlaufseintrag> geteiltMit(Iterable<Verlaufseintrag> vomServer) {
    final seit = _geleertAm;
    return mischeVerlaeufe([
      _geteilt,
      [
        for (final e in vomServer)
          if (seit == null || e.wann.isAfter(seit)) e,
      ],
    ]);
  }

  Future<void> _geaendert() {
    _aenderungen.add(null);
    final stand = jsonEncode({
      'an': _an,
      'geleertAm': _geleertAm?.toUtc().toIso8601String(),
      'angesehen': [for (final e in _angesehen) e.alsJson()],
      'geteilt': [for (final e in _geteilt) e.alsJson()],
    });
    // Nacheinander: Zwei Änderungen kurz hintereinander schrieben sonst
    // gleichzeitig in dieselbe Zwischendatei.
    return _schreiben = _schreiben.then((_) => _schreibe(stand));
  }

  Future<void> _schreibe(String stand) async {
    try {
      await datei.parent.create(recursive: true);
      // Über eine Zwischendatei: Bricht das Schreiben ab, bliebe sonst eine
      // halbe Datei – und der ganze Verlauf wäre fort.
      final teil = File('${datei.path}.neu');
      await teil.writeAsString(stand, flush: true);
      await teil.rename(datei.path);
    } catch (_) {
      // Ein Verlauf, der sich nicht schreiben lässt, gilt bis zum Beenden.
    }
  }

  /// Für Tests: wartet, bis alles geschrieben ist.
  Future<void> geschrieben() => _schreiben;
}

/// Was der Server als geteilt meldet (`GET /api/v1/zuletzt/geteilt`) –
/// eine Minute lang vorgehalten.
///
/// Die Listen laden bei jeder Änderung an der Bibliothek neu, während
/// eines Imports alle paar Sekunden; eine Anfrage beim Server je Laden
/// wäre zu viel für eine Liste, die sich selten ändert. Scheitert die
/// Anfrage (kein Netz, ein Server vor #764), bleibt der letzte Stand –
/// beim ersten Mal keiner.
class Serverteilungen {
  Serverteilungen(
    this._hole, {
    this.gueltig = const Duration(minutes: 1),
    DateTime Function()? uhr,
  }) : _uhr = uhr ?? DateTime.now;

  final Future<Map<String, Object?>> Function() _hole;
  final Duration gueltig;
  final DateTime Function() _uhr;

  var _stand = const <Verlaufseintrag>[];
  DateTime? _geholt;
  Future<List<Verlaufseintrag>>? _laeuft;

  /// Die Einträge, neueste zuerst; [frisch] holt sie jedenfalls neu.
  Future<List<Verlaufseintrag>> eintraege({bool frisch = false}) {
    final geholt = _geholt;
    if (!frisch && geholt != null && _uhr().difference(geholt) < gueltig) {
      return Future.value(_stand);
    }
    return _laeuft ??= _frage().whenComplete(() => _laeuft = null);
  }

  Future<List<Verlaufseintrag>> _frage() async {
    try {
      final d = await _hole();
      _stand = auswerten(d);
    } catch (_) {
      // Bleibt beim letzten Stand.
    }
    _geholt = _uhr();
    return _stand;
  }

  /// Die Antwort des Servers als Einträge.
  static List<Verlaufseintrag> auswerten(Map<String, Object?> d) => [
    if (d['aufnahmen'] case final List l)
      for (final a in l) ?Verlaufseintrag.ausJson(a),
  ];
}

/// Die Abfragen zu den drei Listen.
extension Zuletztabfragen on AppDatabase {
  /// Die Aufnahmen zu [verlauf], in seiner Reihenfolge – ohne gesperrte,
  /// ohne solche im Papierkorb und ohne die, die es nicht mehr gibt.
  Future<List<AssetData>> aufnahmenDesVerlaufs(
    Iterable<Verlaufseintrag> verlauf,
  ) async => [
    for (final a in await assetsByIds([for (final e in verlauf) e.id]))
      if (!a.isLocked && !a.isTrashed) a,
  ];

  /// Was zuletzt bearbeitet wurde, neueste zuerst, höchstens [grenze].
  ///
  /// Gezählt wird, was einen Zeitpunkt mitschreibt: Entwicklung (am
  /// Rechner und am Telefon), Videobearbeitung, Varianten, Masken und
  /// KI-Restaurierung (deren Ergebnis den Zeitpunkt im Dateinamen trägt).
  /// Eine Bearbeitung, die zurückgesetzt wurde, zählt nicht mehr – ihre
  /// Zeile ist fort. Ohne gesperrte Aufnahmen, ohne Papierkorb und ohne
  /// die Videohälfte eines Live Photos, die nicht für sich steht.
  Future<List<Verlaufseintrag>> zuletztBearbeitet({
    int grenze = zuletztGrenze,
  }) async {
    const sichtbar =
        'a.is_trashed = 0 AND a.is_locked = 0 '
        "AND (a.type = 'IMAGE' OR a.linked_asset_id IS NULL)";
    final zeilen = await customSelect(
      'SELECT k.asset_id AS id, MAX(k.wann) AS wann FROM ('
      '  SELECT asset_id, updated_at AS wann FROM develop_settings'
      '  UNION ALL SELECT asset_id, updated_at FROM video_trims'
      '  UNION ALL SELECT asset_id, updated_at FROM develop_variants'
      '  UNION ALL SELECT asset_id, created_at FROM develop_masks'
      ') k JOIN assets a ON a.id = k.asset_id WHERE $sichtbar '
      'GROUP BY k.asset_id ORDER BY wann DESC, k.asset_id LIMIT ?',
      variables: [Variable<int>(grenze)],
      readsFrom: {
        assets,
        developSettings,
        videoTrims,
        developVariants,
        developMasks,
      },
    ).get();
    final restauriert = await customSelect(
      'SELECT a.id AS id, a.restored_relative_path AS pfad FROM assets a '
      'WHERE a.restored_relative_path IS NOT NULL AND $sichtbar',
      readsFrom: {assets},
    ).get();
    return mischeVerlaeufe([
      for (final z in zeilen)
        [Verlaufseintrag(z.read<String>('id'), z.read<DateTime>('wann'))],
      [
        for (final z in restauriert)
          if (restaurierungszeit(z.read<String>('pfad')) case final wann?)
            Verlaufseintrag(z.read<String>('id'), wann),
      ],
    ], grenze: grenze);
  }

  /// Meldet, wann sich eine der Listen geändert haben kann: an den
  /// Aufnahmen (gesperrt, Papierkorb), an den Bearbeitungen oder in
  /// [ablage]. Die erste Meldung kommt gleich beim Abonnieren – für
  /// `neuesterStand`, das erst bei einer Meldung lädt.
  Stream<void> zuletztAenderungen([Zuletztablage? ablage]) {
    late final StreamController<void> regler;
    final abos = <StreamSubscription<Object?>>[];
    void melde(Object? _) {
      if (!regler.isClosed) regler.add(null);
    }

    regler = StreamController<void>(
      onListen: () {
        melde(null);
        abos.add(
          tableUpdates(
            TableUpdateQuery.onAllTables([
              assets,
              developSettings,
              videoTrims,
              developVariants,
              developMasks,
            ]),
          ).listen(melde, onError: (Object _, StackTrace _) {}),
        );
        if (ablage != null) abos.add(ablage.aenderungen.listen(melde));
      },
      onCancel: () => Future.wait([for (final a in abos) a.cancel()]),
    );
    return regler.stream;
  }
}

/// Der Zeitpunkt einer KI-Restaurierung aus ihrem Pfad
/// (`restored/<id>-<Mikrosekunden>.jpg`, siehe
/// `StoragePaths.neuerRestaurierungspfad`); `null` für die Pfade bis 3.52
/// (`restored/<id>.jpg`), die keinen tragen.
DateTime? restaurierungszeit(String pfad) {
  final m = RegExp(r'-(\d{15,17})\.[A-Za-z0-9]+$').firstMatch(pfad);
  if (m == null) return null;
  return DateTime.fromMicrosecondsSinceEpoch(int.parse(m[1]!), isUtc: true);
}

/// Die Liste [art], wie Rechner und Telefon sie zeigen.
///
/// [ablage] ist der Verlauf des Geräts – ausgeschaltet bleiben
/// „Angesehen“ und „Geteilt“ leer. [vomServer] liefert die eigenen Links
/// und Albumteilungen ([Serverteilungen.eintraege]); ohne Server fehlt es.
Future<List<AssetData>> ladeZuletzt(
  AppDatabase db,
  Zuletztart art, {
  Zuletztablage? ablage,
  Future<List<Verlaufseintrag>> Function()? vomServer,
  int grenze = zuletztGrenze,
}) async {
  switch (art) {
    case Zuletztart.bearbeitet:
      return db.aufnahmenDesVerlaufs(
        await db.zuletztBearbeitet(grenze: grenze),
      );
    case Zuletztart.angesehen:
      if (ablage == null) return const [];
      await ablage.lade();
      if (!ablage.an) return const [];
      return db.aufnahmenDesVerlaufs(ablage.angesehen.take(grenze));
    case Zuletztart.geteilt:
      if (ablage != null) {
        await ablage.lade();
        if (!ablage.an) return const [];
      }
      final server = vomServer == null
          ? const <Verlaufseintrag>[]
          : await vomServer();
      final alle = ablage == null
          ? mischeVerlaeufe([server], grenze: grenze)
          : ablage.geteiltMit(server);
      return db.aufnahmenDesVerlaufs(alle.take(grenze));
  }
}
