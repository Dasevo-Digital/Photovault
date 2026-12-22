import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:kern/auswertung/auswertungen.dart' show Analysestufe;
import 'package:kern/auswertung/modelle.dart';
import 'package:kern/db/database.dart';
import 'package:kern/protokoll.dart';
import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/reverse_geocoder.dart';
import 'package:path/path.dart' as p;

import 'auswertungsdienst.dart';
import 'bibliothek.dart';
import 'fassungen_aufraeumen.dart';
import 'rechnen.dart';
import 'fotokammer.dart';
import 'hochladen.dart';
import 'speicher.dart';
import 'videofassung.dart';

/// Was zu einem Konto gehört: seine Bibliothek, sein Eingang für Uploads
/// und seine Auswertung.
class Kontobereich {
  Kontobereich(
    this.bibliothek,
    this.hochladen,
    this.auswertung,
    this.vergabe, {
    Set<String>? Function()? lebendeZeichen,
  }) : lebendeZeichen = lebendeZeichen ?? _unbekannt;

  static Set<String>? _unbekannt() => null;

  /// Die Kennungen der Wasserzeichen, die Links des Kontos tragen (#497) –
  /// `null`, wenn der Server sie nicht nennt (siehe
  /// [Bibliotheken.lebendeZeichen]).
  final Set<String>? Function() lebendeZeichen;

  final Bibliothek bibliothek;
  final Hochladen hochladen;
  final Auswertungsdienst auswertung;

  /// Wer an welcher Aufnahme rechnet – Rechner und Server (Issue #104).
  final Rechenvergabe vergabe;

  /// Fotos, die noch auf ihre Freigabe warten (#336).
  Fotokammer get kammer => hochladen.kammer!;
}

/// Die Bibliotheken des Servers, eine je Konto, unter
/// `<PV_DATEN>/bibliotheken/<Kontokennung>`.
///
/// **Getrennt, nicht nur gefiltert.** Jede Bibliothek ist eine eigene
/// Datenbank mit eigenem Ordner – dasselbe Schema wie in der App. Eine
/// Anfrage kommt nur an die Bibliothek ihres Kontos heran, weil es keinen
/// Weg von einer zur anderen gibt, nicht weil eine Abfrage richtig
/// filtert. Teilen zwischen Konten folgt später (Stufe 6) als eigener,
/// ausdrücklicher Weg.
///
/// Geöffnet wird bei Bedarf und dann offen gehalten; die Modelle teilen
/// sich alle, und gerechnet wird immer nur in einer ([Rechenreihe]).
class Bibliotheken {
  Bibliotheken({
    required this.wurzel,
    required this.eingang,
    Modelle? modelle,
    this.ortsverzeichnis,
    this.bildwerkzeuge = const WerkzeugBildwerkzeuge(),
    this.ruhe = const Duration(seconds: 10),
    this.selbst = const {...Analysestufe.values},
    Videofassungen? videofassungen,
    this.lebendeZeichen,
    this.speicher,
  }) : modelle = modelle ?? Modelle(),
       videofassungen = videofassungen ?? Videofassungen() {
    // drift warnt, sobald es AppDatabase zweimal gibt – für den Fall, dass
    // zwei Instanzen auf dieselbe Datei schreiben. Hier hat jedes Konto
    // seine eigene Datei, und genau das ist gewollt.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }

  final Directory wurzel;
  final Directory eingang;
  final Modelle modelle;
  final ReverseGeocoder? ortsverzeichnis;
  final Bildwerkzeuge bildwerkzeuge;

  /// Welche Stufen der Server selbst rechnet (`PV_SELBST_RECHNEN`); die
  /// übrigen bleiben verbundenen Rechnern (siehe Rechenapi).
  final Set<Analysestufe> selbst;

  final Duration ruhe;
  final reihe = Rechenreihe();

  /// Die Videofassungen aller Konten – dieselben, die die Schnittstelle
  /// ausliefert, damit Vorrat und Abruf eine Reihe teilen (#394).
  final Videofassungen videofassungen;

  /// Die Kennungen der Wasserzeichen, die die Links eines Kontos tragen
  /// (`Freigabedienst.zeichenVon`, #497): Damit räumt das Aufräumen der
  /// Fassungen auch die Bilder für Gäste weg, deren Link es nicht mehr gibt.
  /// `baueApi` setzt es, wenn es fehlt.
  Set<String> Function(String kontoId)? lebendeZeichen;

  /// Sagt den Uploads der Konten Platz zu (#534); `baueApi` setzt ihn,
  /// wenn er fehlt. Gilt für Bereiche, die danach geöffnet werden.
  Speicherwaechter? speicher;

  final _offen = <String, Future<Kontobereich>>{};

  /// Konten, deren Bibliothek sich beim letzten Versuch nicht öffnen liess,
  /// mit dem Grund (#535).
  final _nichtGeoeffnet = <String, String>{};
  Map<String, String> get nichtGeoeffnet => Map.unmodifiable(_nichtGeoeffnet);

  /// Wie viele Bereiche offen sind oder gerade geöffnet werden.
  int get anzahlOffen => _offen.length;

  /// Die offenen Bereiche; was noch geöffnet wird oder scheiterte, nicht.
  Future<List<Kontobereich>> geoeffnete() async => [
    for (final f in _offen.values.toList())
      ?await f.then<Kontobereich?>((b) => b, onError: (Object _) => null),
  ];

  static final _kennung = RegExp(r'^[0-9a-f-]{36}$');

  /// Merkt die leichte Fassung von [id] vor, wenn es ein frisches, schweres
  /// Video ist ([Videofassungen.lohntVorrat]) – unter demselben Namen wie
  /// der Abruf in der Schnittstelle.
  Future<void> _videoVorrat(Bibliothek b, String id) async {
    try {
      final a = await b.db.assetById(id);
      if (a == null || !Videofassungen.lohntVorrat(a, jetzt: DateTime.now())) {
        return;
      }
      final gekuerzt = a.trimmedRelativePath != null;
      videofassungen.vormerken(
        Directory(p.join(b.ordner.path, 'abspielbar')),
        gekuerzt ? '${a.id}-gekuerzt' : a.id,
        b.pfade.absolute(a.trimmedRelativePath ?? a.relativePath),
      );
    } catch (e) {
      protokoll('Leichte Fassung von $id nicht vorgemerkt: $e');
    }
  }

  /// Der Bereich von [kontoId]; beim ersten Mal wird er geöffnet und eine
  /// Auswertung angestossen, die nachholt, was offen ist.
  Future<Kontobereich> fuer(String kontoId) {
    if (!_kennung.hasMatch(kontoId)) {
      throw ArgumentError('keine Kontokennung: $kontoId');
    }
    return _offen.putIfAbsent(kontoId, () {
      final bereich = _oeffne(kontoId);
      // Scheitert das Öffnen einmal (Platte voll), gälte das sonst bis zum
      // nächsten Neustart für jede Anfrage dieses Kontos.
      //
      // Mit Blockkörper: Ein Pfeil gäbe die entfernte, gescheiterte Future
      // zurück. Die hier abgeleitete scheiterte dann ein zweites Mal, ohne
      // dass jemand zuhört – und eine einzige unlesbare Bibliothek beendete
      // den ganzen Server (#404).
      bereich.then<void>(
        (_) {
          _nichtGeoeffnet.remove(kontoId);
        },
        onError: (Object e) {
          _offen.remove(kontoId);
          _nichtGeoeffnet[kontoId] = '$e';
        },
      );
      return bereich;
    });
  }

  Future<Kontobereich> _oeffne(String kontoId) async {
    final vergabe = Rechenvergabe();
    final b = await Bibliothek.oeffne(
      Directory(p.join(wurzel.path, kontoId)),
      bildwerkzeuge: bildwerkzeuge,
      modelle: modelle,
      ortsverzeichnis: ortsverzeichnis,
      vergabe: vergabe,
    );
    final auswertung = Auswertungsdienst(
      b,
      ruhe: ruhe,
      reihe: reihe,
      vergabe: vergabe,
      selbst: selbst,
    );
    final kammer = Fotokammer(b);
    final hochladen = Hochladen(
      Directory(p.join(eingang.path, kontoId)),
      b,
      nachImport: auswertung.anstossen,
      neueAufnahme: (id) => unawaited(_videoVorrat(b, id)),
      kammer: kammer,
      speicher: speicher,
    );
    kammer.importiere = hochladen.importiereDatei;
    await hochladen.raeumeAuf();
    try {
      await kammer.raeumeAuf();
    } catch (e) {
      protokoll('Reste der Fotokammer nicht aufgeräumt: $e');
    }
    await _raeumeUmzugsresteAuf(kontoId);
    // Was bis 3.49.8 hinter einer Hauptversion im Papierkorb oder neben
    // einem gelöschten Live-Photo-Foto unsichtbar zurückblieb (#254).
    // Am Server, damit es auch verbundene Geräte erreicht.
    try {
      final n = await b.db.repariereVerdeckteZugehoerige();
      if (n > 0) protokoll('$n verdeckte Aufnahmen in Ordnung gebracht');
    } catch (e) {
      protokoll('Verdeckte Aufnahmen nicht geprüft: $e');
    }
    // Beiträge anderer Konten, die beim letzten Lauf mitten im Hochladen
    // waren (#105) – jetzt schreibt keiner hinein.
    final beitraege = Directory(p.join(b.ordner.path, 'kontobeitraege'));
    if (await beitraege.exists()) await beitraege.delete(recursive: true);
    try {
      final n = await raeumeFassungenAuf(
        b,
        beimOeffnen: true,
        zeichen: lebendeZeichen?.call(kontoId),
      );
      if (n > 0) protokoll('$n gewandelte Fassungen aufgeräumt');
    } catch (e) {
      protokoll('Gewandelte Fassungen nicht aufgeräumt: $e');
    }
    auswertung.anstossen();
    return Kontobereich(
      b,
      hochladen,
      auswertung,
      vergabe,
      lebendeZeichen: () => lebendeZeichen?.call(kontoId),
    );
  }

  /// Der Eingang eines Umzugs (`eingang/<Konto>.umzug`) – die Notizen zu
  /// jeder hochgeladenen Datei. Nach dem Abschluss braucht ihn niemand
  /// mehr, und bis 3.50.2 blieb er für immer liegen (#269): am Server
  /// 44 802 Dateien mit 179 MB, in jeder Sicherung des Containers mit.
  /// Gelöscht wird nur, wenn kein Umzug läuft, also kein Zwischenordner
  /// `bibliotheken/<Konto>.umzug` besteht. `abschliessen` öffnet die
  /// Bibliothek danach neu – damit räumt es sich selbst auf.
  Future<void> _raeumeUmzugsresteAuf(String kontoId) async {
    final rest = Directory(p.join(eingang.path, '$kontoId.umzug'));
    if (!await rest.exists()) return;
    if (await Directory(p.join(wurzel.path, '$kontoId.umzug')).exists()) {
      return;
    }
    try {
      await rest.delete(recursive: true);
      protokoll('Eingang eines abgeschlossenen Umzugs aufgeräumt');
    } on FileSystemException catch (e) {
      protokoll('Eingang eines Umzugs nicht aufgeräumt: $e');
    }
  }

  /// Übernimmt die Bibliothek aus der Zeit vor den Konten
  /// (`bibliotheken/standard`) für [kontoId] – beim ersten Konto. Gibt
  /// zurück, ob es eine gab.
  static bool uebernimmStandard(Directory wurzel, String kontoId) {
    final alt = Directory(p.join(wurzel.path, 'standard'));
    final neu = Directory(p.join(wurzel.path, kontoId));
    if (!alt.existsSync() || neu.existsSync()) return false;
    alt.renameSync(neu.path);
    return true;
  }

  /// Schliesst die Bibliothek von [kontoId], falls sie offen ist – vor
  /// dem Umzug, der sie austauscht.
  Future<void> schliesse(String kontoId) async {
    final f = _offen.remove(kontoId);
    if (f == null) return;
    final b = await f;
    await b.auswertung.beende();
    await b.bibliothek.schliesse();
  }

  /// So lange liegt die Bibliothek eines Kontos, das sich selbst gelöscht
  /// hat, noch beiseite. Der Verwalter kann sie in dieser Zeit sichern;
  /// danach löscht [raeumeGeloeschteAuf] sie endgültig (#507).
  static const geloeschtFrist = Duration(days: 30);

  static final _geloescht = RegExp(r'\.geloescht-(\d{14})$');

  /// Legt die Bibliothek von [kontoId] beiseite, wenn das Konto entfernt
  /// wird: `bibliotheken/<Konto>.entfernt-<Zeit>`, nicht gelöscht – wie beim
  /// Umzug. Wer sie wirklich los sein will, löscht den Ordner von Hand.
  /// Hat sich das Konto selbst gelöscht ([selbstGeloescht]), heisst der
  /// Ordner `<Konto>.geloescht-<Zeit>` und verschwindet nach
  /// [geloeschtFrist] von allein.
  /// Halb hochgeladene Dateien im Eingang gehen weg, auch die eines Umzugs.
  Future<Directory?> legeBeiseite(
    String kontoId, {
    bool selbstGeloescht = false,
  }) async {
    await schliesse(kontoId);
    for (final name in [kontoId, '$kontoId.umzug']) {
      final eingangKonto = Directory(p.join(eingang.path, name));
      if (await eingangKonto.exists()) {
        await eingangKonto.delete(recursive: true);
      }
    }
    final ordner = Directory(p.join(wurzel.path, kontoId));
    if (!await ordner.exists()) return null;
    final stempel = DateTime.now()
        .toUtc()
        .toIso8601String()
        .replaceAll(RegExp(r'[^0-9]'), '')
        .substring(0, 14);
    final art = selbstGeloescht ? 'geloescht' : 'entfernt';
    return ordner.rename(p.join(wurzel.path, '$kontoId.$art-$stempel'));
  }

  /// Löscht die Bibliotheken selbst gelöschter Konten, deren Frist
  /// ([geloeschtFrist]) um ist. Gibt zurück, wie viele es waren.
  Future<int> raeumeGeloeschteAuf({DateTime? jetzt}) async {
    if (!await wurzel.exists()) return 0;
    final grenze = (jetzt ?? DateTime.now()).toUtc().subtract(geloeschtFrist);
    var weg = 0;
    await for (final e in wurzel.list(followLinks: false)) {
      if (e is! Directory) continue;
      final m = _geloescht.firstMatch(p.basename(e.path));
      if (m == null) continue;
      final s = m[1]!;
      int teil(int von, int bis) => int.parse(s.substring(von, bis));
      final zeit = DateTime.utc(
        teil(0, 4),
        teil(4, 6),
        teil(6, 8),
        teil(8, 10),
        teil(10, 12),
        teil(12, 14),
      );
      if (zeit.isAfter(grenze)) continue;
      try {
        await e.delete(recursive: true);
        weg++;
        protokoll(
          'Bibliothek eines gelöschten Kontos nach '
          '${geloeschtFrist.inDays} Tagen endgültig entfernt',
        );
      } on FileSystemException catch (f) {
        protokoll('Bibliothek eines gelöschten Kontos nicht entfernt: $f');
      }
    }
    return weg;
  }

  /// Der Server wird beendet (#534): Wer auf eine Änderung wartet
  /// (`warten` im Abgleich und in der Weboberfläche), bekommt sofort 503,
  /// statt das Beenden bis zu 30 Sekunden aufzuhalten. Alles andere läuft
  /// zu Ende; geschlossen wird erst mit [schliesseAlle].
  Future<void> kuendigeEndeAn() async {
    for (final f in _offen.values.toList()) {
      try {
        (await f).bibliothek.wirdGeschlossen = true;
      } catch (_) {
        // Was sich nicht öffnen liess, wartet auf nichts.
      }
    }
  }

  /// Schliesst alle Bereiche beim Beenden – auch die, die sich erst
  /// währenddessen öffnen, und die übrigen, wenn einer sich nicht öffnen
  /// oder schliessen lässt (#688). Die Schleife lief über die Map selbst
  /// und wartete darin: Wurde der Server kurz nach dem Start beendet,
  /// während er noch Bibliotheken öffnete, brach das Beenden mit einer
  /// unbehandelten Ausnahme ab, und Serverdatenbank und Laufsperre blieben
  /// offen.
  Future<void> schliesseAlle() async {
    final erledigt = <Future<Kontobereich>>{};
    while (true) {
      final runde = [
        for (final e in _offen.entries)
          if (!erledigt.contains(e.value)) e,
      ];
      if (runde.isEmpty) break;
      for (final MapEntry(key: kontoId, value: f) in runde) {
        erledigt.add(f);
        final b = await f.then<Kontobereich?>(
          (b) => b,
          onError: (Object _) => null,
        );
        // Was sich nicht öffnen liess, ist nicht zu schliessen.
        if (b == null) continue;
        try {
          await b.auswertung.beende();
        } catch (e) {
          protokoll('Auswertung von $kontoId beim Beenden: $e');
        }
        try {
          await b.bibliothek.schliesse();
        } catch (e) {
          protokoll('Bibliothek $kontoId beim Beenden nicht geschlossen: $e');
        }
      }
    }
    _offen.clear();
  }
}
