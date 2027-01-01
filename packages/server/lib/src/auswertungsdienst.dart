import 'dart:async';

import 'package:kern/auswertung/auswertungen.dart';
import 'package:kern/auswertung/nachbearbeitung.dart';
import 'package:kern/auswertung/ortsnamen.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/bildnachlauf.dart';
import 'package:kern/services/gesichtsausschnitte.dart';
import 'package:kern/protokoll.dart';
import 'package:kern/services/speicher_rueckgabe.dart';
import 'package:kern/services/gain_map.dart';
import 'package:kern/services/urheberangaben.dart';

import 'bibliothek.dart';
import 'rechnen.dart';

/// Wo die Auswertung gerade steht.
class Auswertungsstand {
  const Auswertungsstand({
    required this.stufe,
    required this.stufeNummer,
    required this.stufenGesamt,
    required this.erledigt,
    required this.gesamt,
  });

  final Analysestufe stufe;
  final int stufeNummer;
  final int stufenGesamt;
  final int erledigt;
  final int gesamt;

  Map<String, Object> alsJson() => {
    'stufe': stufe.name,
    'stufeNummer': stufeNummer,
    'stufenGesamt': stufenGesamt,
    'erledigt': erledigt,
    'gesamt': gesamt,
  };
}

/// Wertet die Bibliothek nach dem Hochladen aus – dieselben Stufen in
/// derselben Reihenfolge wie die Hintergrundanalyse der App (siehe
/// [Analysestufe]).
///
/// **Gesammelt, nicht je Datei.** Ein Handy lädt hundert Fotos hoch; nach
/// jedem einzelnen eine Analyse über die ganze Bibliothek zu beginnen, hiesse
/// hundertmal die Modelle laden. [anstossen] wartet deshalb [ruhe] ab, bis
/// nichts mehr hereinkommt. Kommt während eines Laufs etwas dazu, folgt ein
/// zweiter: Jede Stufe sucht ihre offenen Aufnahmen beim Beginn.
///
/// **Modelle bleiben nicht liegen.** Nach jeder Stufe und alle
/// [freigabeTakt] gibt der Dienst frei, was gerade niemand benutzt. Ein Server mit der
/// Bildbeschreibung im Speicher hielte sonst Tag und Nacht ein Gigabyte.
class Auswertungsdienst {
  Auswertungsdienst(
    this.bibliothek, {
    this.ruhe = const Duration(seconds: 10),
    Duration freigabeTakt = const Duration(minutes: 1),
    Rechenreihe? reihe,
    this.vergabe,
    this.selbst = const {...Analysestufe.values},
  }) : reihe = reihe ?? Rechenreihe() {
    _freigabe = Timer.periodic(freigabeTakt, (_) => _gibFrei());
  }

  final Bibliothek bibliothek;

  /// Teilen sich alle Bibliotheken eines Servers: Es rechnet immer nur
  /// eine, sonst lägen die Modelle doppelt im Speicher und die Kerne wären
  /// doppelt belegt, ohne dass irgendetwas früher fertig würde.
  final Rechenreihe reihe;

  /// Wie lange nach dem letzten Anstoss gewartet wird.
  final Duration ruhe;

  /// Wer an welcher Aufnahme rechnet (siehe Rechenvergabe).
  final Rechenvergabe? vergabe;

  /// Welche Stufen der Server selbst rechnet. Die übrigen rechnen
  /// verbundene Rechner – oder niemand, wenn keiner hilft.
  final Set<Analysestufe> selbst;

  Timer? _warte;
  late final Timer _freigabe;

  /// Wo die nächste Etappe eines Nachlaufs beginnt, nach seinem Schlüssel
  /// (siehe [_etappe]); nach einem Neustart wieder von vorn.
  final _etappeAb = <String, String?>{};
  Future<void>? _lauf;
  bool _nochmal = false;
  bool _beendet = false;

  /// Der aktuelle Stand, `null`, solange nichts läuft.
  Auswertungsstand? get stand => _stand;
  Auswertungsstand? _stand;

  bool get laeuft => _lauf != null;

  /// Ein Lauf ist fällig. Beginnt nach [ruhe], wenn bis dahin nichts
  /// weiteres kommt; läuft gerade einer, folgt danach ein weiterer.
  void anstossen() {
    if (_beendet) return;
    if (_lauf != null) {
      _nochmal = true;
      return;
    }
    _warte?.cancel();
    _warte = Timer(ruhe, _beginne);
  }

  /// Sofort und ohne Wartezeit – für den Start des Servers und einen
  /// Anstoss von Hand. Gibt den Lauf zurück.
  Future<void> jetzt() {
    _warte?.cancel();
    _beginne();
    return _lauf ?? Future.value();
  }

  void _beginne() {
    if (_beendet || _lauf != null) return;
    _lauf = () async {
      try {
        await reihe.nacheinander(_laufe);
      } catch (e) {
        protokoll('Auswertung gescheitert: $e');
      } finally {
        _lauf = null;
        _stand = null;
      }
      if (_nochmal && !_beendet) {
        _nochmal = false;
        _beginne();
      }
    }();
  }

  Future<void> _laufe() async {
    // Kann in der Reihe gewartet haben, während der Server beendet wurde.
    if (_beendet) return;
    await _ortsnamen();
    await _nachlaeufe();
    if (!await bibliothek.db.autoAnalyzeAfterImportEnabled()) return;
    bibliothek.auswertungAbbrechen = false;
    vergabe?.neuerDurchgang();
    final stufen = [
      for (final s in Analysestufe.values)
        if (selbst.contains(s)) s,
    ];
    final uhr = Stopwatch()..start();
    for (var i = 0; i < stufen.length; i++) {
      if (bibliothek.auswertungAbbrechen) break;
      final stufe = stufen[i];
      var zuletzt = 0;
      // Jede Stufe für sich abgesichert: Scheitert eine, laufen die
      // folgenden trotzdem.
      try {
        await for (final f in bibliothek.auswertungen.stufe(stufe)) {
          zuletzt = f.total;
          _stand = Auswertungsstand(
            stufe: stufe,
            stufeNummer: i + 1,
            stufenGesamt: stufen.length,
            erledigt: f.done,
            gesamt: f.total,
          );
          if (bibliothek.auswertungAbbrechen) break;
        }
        if (zuletzt > 0) {
          protokoll('Auswertung ${stufe.name}: $zuletzt Aufnahmen');
        }
      } catch (e) {
        protokoll('Auswertung ${stufe.name} gescheitert: $e');
      }
      // Die Modelle dieser Stufe gleich abgeben, nicht erst nach dem Takt:
      // Sonst lägen CLIP, Gesichter und Texterkennung noch im Speicher,
      // während die Bildbeschreibung lädt – mit der Grafik lagerte ein
      // Container mit 4 GiB dabei fast ein Gigabyte aus.
      await _gibFrei();
    }
    protokoll('Auswertung fertig nach ${uhr.elapsed.inSeconds} s');
  }

  /// Ortsnamen für Aufnahmen mit Koordinate, aber ohne Land (#629) – bei
  /// jedem Lauf, nicht einmal: Koordinaten kommen auch ohne Namen an
  /// (Geräte ohne Ortsverzeichnis, ältere Rechner, die Fotokammer), und
  /// eine verbundene Kopie darf sie nicht selbst nachtragen. Vorher füllte
  /// der Server Namen nur beim Import, und solche Aufnahmen blieben für
  /// immer ohne. Unabhängig vom Schalter für die Auswertung: Das ist ein
  /// Nachschlagen im Speicher, keine Auswertung.
  Future<void> _ortsnamen() async {
    final db = bibliothek.db;
    try {
      final vorher = await db.countLocationNameBackfill();
      if (vorher == 0) return;
      final n = bibliothek.nachbearbeitung;
      await n.ortsverzeichnisBereit();
      final geo = n.ortsverzeichnis();
      if (geo == null || _beendet) return;
      await for (final _ in trageOrtsnamenNach(db, geo)) {
        if (_beendet) return;
      }
      final aufgeloest = vorher - await db.countLocationNameBackfill();
      if (aufgeloest > 0) protokoll('Ortsnamen: $aufgeloest Aufnahmen');
    } catch (e) {
      protokoll('Ortsnamen nicht nachgetragen: $e');
    }
  }

  /// Einmal je Bibliothek: was ein früherer Fehler an den Bilddateien
  /// hinterlassen hat (siehe bildnachlauf.dart). Unabhängig davon, ob
  /// ausgewertet wird – es sind keine Auswertungen, sondern Reparaturen.
  Future<void> _nachlaeufe() async {
    final db = bibliothek.db;
    final laeufe = <(String, Future<int> Function())>[
      (
        nachlaufRohvorschau,
        () => erneuereRohvorschauen(
          db,
          bibliothek.pfade,
          bibliothek.importe,
          abbrechen: () => _beendet,
        ),
      ),
      // Fotos ohne Miniatur, weil der Name ein anderes Format behauptete
      // als die Bytes (#523). Vor den Massen: Die kommen dabei mit.
      (
        nachlaufFehlendeVorschauen,
        () => ergaenzeFehlendeVorschauen(
          db,
          bibliothek.pfade,
          bibliothek.importe,
          abbrechen: () => _beendet,
        ),
      ),
      (
        nachlaufOriginalmasse,
        () => berichtigeOriginalmasse(
          db,
          bibliothek.pfade,
          abbrechen: () => _beendet,
        ),
      ),
      // Falsch verknüpfte Live Photos lösen und neu zuordnen (#213).
      (
        Nachbearbeitung.nachlaufLivePhotoPaare,
        () => bibliothek.nachbearbeitung.repariereLivePhotoPaare(),
      ),
      // Doppelte Gesichter auf den Videohälften von Live Photos (#226).
      // Nach den Paaren: Erst danach steht fest, welches Video eine
      // Videohälfte ist.
      (
        Nachbearbeitung.nachlaufLivePhotoGesichter,
        () => bibliothek.nachbearbeitung.entferneLivePhotoVideoGesichter(),
      ),
      // Urheber und Rechte aus den Dateien, die vor Schema 105 ohne sie
      // ankamen (#542) – bevor jemand die Vorlage auf sie anwendet.
      (
        nachlaufUrheberangaben,
        () => leseUrheberangabenNach(
          db,
          bibliothek.pfade,
          abbrechen: () => _beendet,
        ),
      ),
      // Welche Fotos von vor Schema 112 eine Gain Map tragen (#669) – damit
      // ein HDR-Bildschirm auch sie hell zeigt.
      (
        nachlaufGainMaps,
        () => leseGainMapsNach(db, bibliothek.pfade, abbrechen: () => _beendet),
      ),
    ];
    for (final (schluessel, lauf) in laeufe) {
      if (_beendet) return;
      if (await db.aufgabeFertigAm(schluessel) != null) continue;
      try {
        final n = await lauf();
        if (_beendet) return;
        await db.merkeAufgabenlauf(schluessel);
        protokoll('Nachlauf $schluessel: $n Aufnahmen');
      } catch (e) {
        protokoll('Nachlauf $schluessel gescheitert: $e');
      }
    }
    // Vorschauen auf die neue Grösse bringen (#332).
    await _etappe(
      nachlaufVorschaukante,
      'Vorschauen',
      (ab) => vergroessereVorschauen(
        db,
        bibliothek.pfade,
        bibliothek.importe,
        ab: ab,
        abbrechen: () => _beendet,
      ),
    );
    // Grossen JPEG ein Ansichtsbild für Handy und Browser (#333).
    await _etappe(
      nachlaufAnsichtsbilder,
      'Ansichtsbilder',
      (ab) => ergaenzeAnsichtsbilder(
        db,
        bibliothek.pfade,
        bibliothek.importe,
        ab: ab,
        abbrechen: () => _beendet,
      ),
    );
    // Grau abgelegte Gesichtsausschnitte farbig neu (#459). Die Geräte
    // bekommen sie über den Abgleich: neuer Name in der Zeile, neue Datei.
    await _etappe(nachlaufFarbigeAusschnitte, 'Gesichtsausschnitte', (
      ab,
    ) async {
      final r = await erneuereGraueAusschnitte(
        db,
        bibliothek.pfade,
        ab: ab,
        frist: const Duration(minutes: 2),
        abbrechen: () => _beendet,
      );
      return (neu: r.neu, weiter: r.weiter);
    });
    await _wartendeAusschnitte();
  }

  /// Was der Nachlauf der Ausschnitte überspringen musste (Papierkorb,
  /// fehlendes Original), bei jedem Lauf noch einmal – nur diese Gesichter,
  /// und ohne Bild nur ein Blick in die Datenbank.
  Future<void> _wartendeAusschnitte() async {
    final db = bibliothek.db;
    if (_beendet ||
        await db.aufgabeFertigAm(nachlaufFarbigeAusschnitte) == null) {
      return;
    }
    final offen = await offeneAusschnitte(bibliothek.pfade);
    if (offen.isEmpty) return;
    try {
      // Auch hier mit Frist: Was danach noch wartet, steht weiter in der
      // Liste und kommt beim nächsten Lauf dran.
      final r = await erneuereGraueAusschnitte(
        db,
        bibliothek.pfade,
        nur: offen,
        frist: const Duration(minutes: 2),
        abbrechen: () => _beendet,
      );
      if (r.neu > 0) {
        protokoll(
          'Nachlauf Gesichtsausschnitte: ${r.neu} neu, ${r.offen} warten',
        );
      }
    } catch (e) {
      protokoll('Nachlauf Gesichtsausschnitte gescheitert: $e');
    }
  }

  /// Ein Nachlauf, der Stunden dauert, immer nur für kurze Zeit: Neue
  /// Fotos sollen derweil nicht warten. Nach jeder Etappe kommt die
  /// Auswertung an die Reihe, dann die nächste.
  Future<void> _etappe(
    String schluessel,
    String name,
    Future<({int neu, String? weiter})> Function(String? ab) lauf,
  ) async {
    final db = bibliothek.db;
    if (_beendet || await db.aufgabeFertigAm(schluessel) != null) return;
    try {
      final r = await lauf(_etappeAb[schluessel]);
      if (_beendet) return;
      if (r.neu > 0) protokoll('Nachlauf $name: ${r.neu} neu');
      _etappeAb[schluessel] = r.weiter;
      if (r.weiter == null) {
        await db.merkeAufgabenlauf(schluessel);
        protokoll('Nachlauf $name fertig');
      } else {
        _nochmal = true;
      }
    } catch (e) {
      protokoll('Nachlauf $name gescheitert: $e');
    }
  }

  Future<void> _gibFrei() async {
    var etwas = false;
    for (final h in bibliothek.modelle.alle) {
      if (await h.freigebenWennUnbenutzt()) etwas = true;
    }
    // Die geschlossenen Sitzungen geben ihren Speicher an die
    // C-Bibliothek zurück, nicht ans System (siehe SpeicherRueckgabe).
    if (etwas) SpeicherRueckgabe.jetzt();
  }

  /// Hält einen laufenden Durchgang nach der aktuellen Aufnahme an und
  /// wartet auf ihn.
  Future<void> beende() async {
    _beendet = true;
    _warte?.cancel();
    _freigabe.cancel();
    bibliothek.auswertungAbbrechen = true;
    await _lauf;
    await _gibFrei();
  }
}

/// Lässt Arbeiten nacheinander laufen, in der Reihenfolge ihres Eintreffens.
class Rechenreihe {
  Future<void> _ende = Future.value();

  Future<T> nacheinander<T>(Future<T> Function() arbeit) {
    final vorher = _ende;
    final fertig = Completer<void>();
    _ende = fertig.future;
    return vorher.then((_) => arbeit()).whenComplete(fertig.complete);
  }
}
