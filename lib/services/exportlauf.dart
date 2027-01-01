import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:kern/db/database.dart';
import 'package:kern/services/raw_formats.dart';
import 'package:path/path.dart' as p;

import 'export_service.dart';

/// Was ein [Exportlauf] geschafft hat.
class Exportbilanz {
  const Exportbilanz({
    required this.exportiert,
    required this.datenschutzAusgelassen,
    required this.ohneWasserzeichen,
    required this.privat,
    required this.gescheitert,
    required this.abgebrochen,
    this.exportierteIds = const [],
    this.nurGespeicherteFassung = 0,
  });

  /// Was ganz im Zielordner liegt.
  final int exportiert;

  /// Ausgelassen, weil sich die Zusage nicht halten liess: ohne Angaben
  /// ([DatenschutzNichtMoeglich]), mit Wasserzeichen
  /// ([WasserzeichenNichtMoeglich]), ohne Ort ([OrtNichtEntfernbar]).
  final int datenschutzAusgelassen, ohneWasserzeichen, privat;
  final int gescheitert;

  /// Ob der Nutzer abgebrochen hat. Was dann noch in Arbeit war, liegt
  /// nicht im Zielordner, auch nicht halb.
  final bool abgebrochen;

  /// Welche Aufnahmen ganz im Zielordner liegen, in der Reihenfolge des
  /// Laufs – für „Zuletzt geteilt“ (#764).
  final List<String> exportierteIds;

  /// Wie viele der exportierten Fotos in ihrer gespeicherten Entwicklung
  /// hinausgingen, obwohl der Export grösser sein sollte (#788): Die
  /// Entwicklung liess sich nicht aus dem Original rechnen.
  final int nurGespeicherteFassung;
}

/// Viele Aufnahmen in einen Ordner exportieren – einige nebeneinander und
/// abbrechbar (#659). Ein Helfer für die Auswahl und das Album.
///
/// **Warum nebeneinander.** Bis hierher ging es Foto für Foto. Gemessen
/// beim Melden (#659): Mit Wasserzeichen oder Ausgabeprofil kostet ein
/// Foto mit 24 Megapixeln 1,6 s; zwölf davon brauchten einzeln 8,0 s, zu
/// viert 2,2 s. Wie viele es sind, hängt an den Kernen
/// ([standardNebeneinander]); wo das Rendern viel Speicher braucht (RAW,
/// sehr grosse Dateien), läuft davon höchstens die Hälfte gleichzeitig.
/// Nur kopiert wird höchstens zu zweit: Dann bremst die Platte, nicht der
/// Rechner.
///
/// **Warum abbrechbar.** Das Fenster dazu hatte keinen Knopf: Wer
/// versehentlich ein paar tausend Fotos exportierte, konnte nur die App
/// beenden – und fand danach womöglich eine halbe Datei im Zielordner.
/// Nach [abbrechen] beginnt keine Aufnahme mehr, und was gerade in Arbeit
/// ist, wird verworfen ([ExportAbgebrochen]). Was fertig ist, bleibt.
class Exportlauf {
  Exportlauf(this._exporter, this.ziel, {this.vorgabe, int? nebeneinander})
    : nebeneinander = math.max(
        1,
        nebeneinander ??
            (_rendert(vorgabe)
                ? standardNebeneinander
                : math.min(2, standardNebeneinander)),
      );

  /// Die Hälfte der Kerne, höchstens vier: Rendern, Farbumrechnung und
  /// Wasserzeichen rechnen je Foto selbst auf mehreren.
  static int get standardNebeneinander =>
      math.min(4, math.max(1, Platform.numberOfProcessors ~/ 2));

  /// Ab dieser Grösse braucht eine Aufnahme beim Rendern viel Speicher.
  static const grossAb = 64 * 1024 * 1024;

  final ExportService _exporter;
  final String ziel;
  final Exportvorgabe? vorgabe;
  final int nebeneinander;
  final _zielnamen = Zielnamen();
  var _abgebrochen = false;

  bool get abgebrochen => _abgebrochen;

  void abbrechen() => _abgebrochen = true;

  static bool _rendert(Exportvorgabe? v) =>
      v != null && (v.nachJpeg || v.raw16 || v.metadatenEntfernen);

  /// Ob [a] beim Rendern viel Speicher braucht: eine RAW-Datei voll
  /// entwickelt, ein sehr grosses Bild.
  bool _schwer(AssetData a) =>
      _rendert(vorgabe) &&
      (vorgabe!.raw16 ||
          rawImageExtensions.contains(
            p.extension(a.originalFileName).toLowerCase(),
          ) ||
          a.fileSizeBytes > grossAb);

  /// Exportiert [assets] in [ziel]. [fortschritt] erfährt nach jeder
  /// Aufnahme, wie viele erledigt sind – exportiert, ausgelassen oder
  /// gescheitert.
  Future<Exportbilanz> laufe(
    List<AssetData> assets, {
    void Function(int erledigt)? fortschritt,
  }) async {
    var naechste = 0, erledigt = 0;
    var exportiert = 0, ausgelassen = 0, ohneZeichen = 0, privat = 0;
    var gescheitert = 0, nurGespeichert = 0;
    final fertig = <int>{};
    // Wie viele schwere Aufnahmen gleichzeitig laufen dürfen, und wer auf
    // einen Platz wartet.
    var schwerFrei = math.max(1, nebeneinander ~/ 2);
    final wartend = <Completer<void>>[];

    Future<void> einzeln(AssetData asset, int nummer) async {
      final schwer = _schwer(asset);
      if (schwer) {
        if (schwerFrei == 0) {
          final platz = Completer<void>();
          wartend.add(platz);
          await platz.future;
        } else {
          schwerFrei--;
        }
      }
      var begrenzt = false;
      try {
        // Die laufende Nummer zählt die Fotos des Laufs in ihrer
        // Reihenfolge, nicht die erfolgreichen und nicht die zuerst
        // fertigen.
        await _exporter.exportAsset(
          asset,
          ziel,
          vorgabe: vorgabe,
          nummer: nummer,
          zielnamen: _zielnamen,
          abgebrochen: () => _abgebrochen,
          nurGespeicherteFassung: () => begrenzt = true,
        );
        exportiert++;
        if (begrenzt) nurGespeichert++;
        fertig.add(nummer - 1);
      } on ExportAbgebrochen {
        // Verworfen, nicht gescheitert.
      } on DatenschutzNichtMoeglich {
        // Kein Fehlschlag, sondern eine eingehaltene Zusage: Diese
        // Aufnahme liesse sich nur ungesäubert ausliefern.
        ausgelassen++;
      } on WasserzeichenNichtMoeglich {
        // Dieselbe Zusage für das Wasserzeichen (#497).
        ohneZeichen++;
      } on OrtNichtEntfernbar {
        // Und für die Privatzone (#542).
        privat++;
      } catch (_) {
        // Eine einzelne Datei überspringen, den Rest weiter exportieren.
        gescheitert++;
      } finally {
        if (schwer) {
          if (wartend.isNotEmpty) {
            wartend.removeAt(0).complete();
          } else {
            schwerFrei++;
          }
        }
      }
      fortschritt?.call(++erledigt);
    }

    Future<void> arbeiter() async {
      while (!_abgebrochen && naechste < assets.length) {
        final i = naechste++;
        await einzeln(assets[i], i + 1);
      }
    }

    await Future.wait([
      for (var i = 0; i < math.min(nebeneinander, assets.length); i++)
        arbeiter(),
    ]);
    return Exportbilanz(
      exportiert: exportiert,
      datenschutzAusgelassen: ausgelassen,
      ohneWasserzeichen: ohneZeichen,
      privat: privat,
      gescheitert: gescheitert,
      abgebrochen: _abgebrochen,
      exportierteIds: [for (final i in fertig.toList()..sort()) assets[i].id],
      nurGespeicherteFassung: nurGespeichert,
    );
  }
}

/// Ein Teil eines Exports in mehreren Vorgaben auf einmal (#616): der
/// Unterordner im Zielordner und die Vorgabe dafür.
typedef Exportteil = ({String ordner, Exportvorgabe vorgabe});

/// Namen für die Unterordner eines [Mehrfachexport]s aus den Namen der
/// Vorgaben – in derselben Reihenfolge, jeder zulässig und keiner doppelt.
///
/// Vorgaben heissen, wie ihr Besitzer will, auch „Web/Social“ oder „Druck:
/// A4“. Zeichen, die unter Windows oder macOS nicht in einen Ordnernamen
/// dürfen, werden zu „-“; Punkte und Leerzeichen am Ende fallen weg
/// (Windows schneidet sie sonst selbst ab, und zwei Namen fielen
/// zusammen). Zwei gleiche Namen – auch nur in Gross- und Kleinschreibung
/// verschieden, was macOS und Windows nicht unterscheiden – werden
/// durchgezählt: „Web“, „Web (2)“.
List<String> unterordnerNamen(List<String> vorgaben) {
  // Unter Windows Gerätenamen, kein Ordner.
  final reserviert = {
    'con',
    'prn',
    'aux',
    'nul',
    for (var i = 1; i <= 9; i++) ...['com$i', 'lpt$i'],
  };
  final vergeben = <String>{};
  final namen = <String>[];
  for (final roh in vorgaben) {
    var name = roh
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '-')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceAll(RegExp(r'[. ]+$'), '');
    while (name.startsWith('.')) {
      name = name.substring(1).trimLeft();
    }
    if (name.isEmpty || reserviert.contains(name.toLowerCase())) {
      name = name.isEmpty ? 'Export' : '$name-';
    }
    if (name.length > 80) name = name.substring(0, 80).trimRight();
    var kandidat = name;
    for (var i = 2; vergeben.contains(kandidat.toLowerCase()); i++) {
      kandidat = '$name ($i)';
    }
    vergeben.add(kandidat.toLowerCase());
    namen.add(kandidat);
  }
  return namen;
}

/// Dieselben Aufnahmen in mehreren Vorgaben auf einmal (#616), etwa in
/// voller Auflösung, 2048 px fürs Web und 1080 px für soziale Netze – jede
/// in ihren eigenen Unterordner von [ziel].
///
/// Die Vorgaben laufen nacheinander, jede als gewöhnlicher [Exportlauf]
/// mit dessen Nebeneinander. Alle gleichzeitig zu rechnen brächte nichts:
/// Ein Lauf nutzt die Kerne schon, und mehrere volle Auflösungen
/// nebeneinander brauchten nur mehr Speicher. [abbrechen] beendet den
/// laufenden Teil wie beim einfachen Export, und kein weiterer beginnt.
class Mehrfachexport {
  Mehrfachexport(this._exporter, this.ziel, this.teile, {this.nebeneinander});

  final ExportService _exporter;
  final String ziel;
  final List<Exportteil> teile;
  final int? nebeneinander;
  Exportlauf? _laufend;
  var _abgebrochen = false;

  bool get abgebrochen => _abgebrochen;

  void abbrechen() {
    _abgebrochen = true;
    _laufend?.abbrechen();
  }

  /// Exportiert [assets] in jeder Vorgabe. [fortschritt] zählt über alle
  /// Teile: bis `assets.length * teile.length`. Die Bilanz zählt Dateien,
  /// nicht Fotos – ein Foto in drei Vorgaben sind drei.
  Future<Exportbilanz> laufe(
    List<AssetData> assets, {
    void Function(int erledigt)? fortschritt,
  }) async {
    var exportiert = 0, ausgelassen = 0, ohneZeichen = 0, privat = 0;
    var gescheitert = 0, nurGespeichert = 0, vorher = 0;
    final ids = <String>{};
    for (final teil in teile) {
      if (_abgebrochen) break;
      final ordner = Directory(p.join(ziel, teil.ordner));
      final neu = !await ordner.exists();
      await ordner.create(recursive: true);
      final lauf = _laufend = Exportlauf(
        _exporter,
        ordner.path,
        vorgabe: teil.vorgabe,
        nebeneinander: nebeneinander,
      );
      if (_abgebrochen) lauf.abbrechen();
      final b = await lauf.laufe(
        assets,
        fortschritt: (n) => fortschritt?.call(vorher + n),
      );
      vorher += assets.length;
      exportiert += b.exportiert;
      ausgelassen += b.datenschutzAusgelassen;
      ohneZeichen += b.ohneWasserzeichen;
      privat += b.privat;
      gescheitert += b.gescheitert;
      nurGespeichert += b.nurGespeicherteFassung;
      ids.addAll(b.exportierteIds);
      // Ein Ordner, in dem nichts ankam (abgebrochen, alles ausgelassen),
      // bliebe als leere Hülle liegen – nur den, den dieser Lauf anlegte.
      if (neu && b.exportiert == 0 && await ordner.list().isEmpty) {
        await ordner.delete();
      }
    }
    _laufend = null;
    return Exportbilanz(
      exportiert: exportiert,
      datenschutzAusgelassen: ausgelassen,
      ohneWasserzeichen: ohneZeichen,
      privat: privat,
      gescheitert: gescheitert,
      abgebrochen: _abgebrochen,
      exportierteIds: ids.toList(),
      nurGespeicherteFassung: nurGespeichert,
    );
  }
}
