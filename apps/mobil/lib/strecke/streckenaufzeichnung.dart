/// Die Strecke, die das Handy für eine Kamera ohne GPS aufzeichnet (#611).
///
/// Wer mit einer Systemkamera unterwegs ist, hat danach Fotos ohne Ort.
/// Das Handy in der Tasche weiss aber, wo man war: Es zeichnet die
/// Strecke auf, schickt sie als Spur an den Server, und der Rechner legt
/// die Aufnahmezeiten der Kamerafotos darüber („Fotos nach Spur
/// verorten“) – wie bei einer GPX-Datei, nur ohne Datei.
///
/// **Jeder Punkt geht sofort in eine Datei.** iOS und Android beenden
/// eine App im Hintergrund, wann sie wollen; eine Strecke, die nur im
/// Speicher läge, wäre nach drei Stunden Wanderung weg. So bleibt sie
/// liegen, und die Seite bietet beim nächsten Öffnen an, sie
/// fortzusetzen oder zu speichern.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kern/befehle/befehl.dart';
import 'package:kern/services/reverse_geocoder.dart';
import 'package:kern/services/spurkennzahlen.dart';

/// Ein gemessener Ort.
typedef Standort = ({
  DateTime zeit,
  double breite,
  double laenge,
  double? hoehe,

  /// Wie genau die Messung ist, in Metern (Radius).
  double genauigkeit,
});

/// Was das Gerät zum Standort sagt.
enum Standorterlaubnis {
  ja,

  /// Abgelehnt – beim nächsten Versuch fragt das System erneut.
  nein,

  /// Abgelehnt für immer: Nur noch in den Einstellungen änderbar.
  nieMehr,

  /// Die Ortungsdienste des Geräts sind aus.
  dienstAus,
}

/// Woher die Standorte kommen – im Betrieb das Gerät, im Test eine Liste.
abstract interface class Standortquelle {
  Future<Standorterlaubnis> erlaube();
  Stream<Standort> folge();
}

/// Messungen, die ungenauer sind, verwirft die Aufzeichnung. Ein Handy in
/// der Tasche liegt meist bei 5–15 m; 50 m und mehr sind Sprünge über
/// Mobilfunk, die eine Strecke kreuz und quer durchs Tal zögen.
const double streckeHoechsteUngenauigkeit = 50;

/// Näher als so viele Meter am letzten Punkt zählt ein neuer nur, wenn
/// seit diesem [streckeStillstand] vergangen ist. Wer steht, soll nicht
/// tausend Punkte an derselben Stelle sammeln – aber die Zeit muss
/// weiterlaufen, sonst fände das Verorten für ein Foto von der
/// Gipfelrast keinen Punkt (die Spur hätte dort eine Lücke über der
/// erlaubten halben Stunde).
const double streckeMindestabstand = 10;
const Duration streckeStillstand = Duration(minutes: 2);

/// Nimmt die Strecke auf und hält sie in [datei], Punkt für Punkt.
class Streckenaufzeichnung extends ChangeNotifier {
  Streckenaufzeichnung({required this.datei, required this.quelle});

  /// Die Datei der laufenden Aufzeichnung: eine Zeile JSON je Punkt.
  final Future<File> Function() datei;
  final Standortquelle quelle;

  final List<Standort> _punkte = [];
  List<Standort> get punkte => List.unmodifiable(_punkte);

  StreamSubscription<Standort>? _abo;
  bool get laeuft => _abo != null;

  /// Liegt eine Strecke da, die nicht läuft – nach einem Neustart der App
  /// oder einer Pause?
  bool get liegtVor => !laeuft && _punkte.isNotEmpty;

  double _km = 0;
  double get laengeKm => _km;

  bool _geladen = false;

  /// Ein Fehler der Standortfolge (etwa: Ortung im Betrieb abgeschaltet).
  Object? fehler;

  /// Liest eine liegengebliebene Aufzeichnung ein. Mehrfach aufrufbar.
  Future<void> laden() async {
    if (_geladen) return;
    _geladen = true;
    final f = await datei();
    if (!await f.exists()) return;
    for (final zeile in await f.readAsLines()) {
      if (zeile.trim().isEmpty) continue;
      try {
        final w = (jsonDecode(zeile) as List).cast<num?>();
        _anhaengen((
          breite: w[0]!.toDouble(),
          laenge: w[1]!.toDouble(),
          hoehe: w[2]?.toDouble(),
          zeit: DateTime.fromMillisecondsSinceEpoch(w[3]!.toInt(), isUtc: true),
          genauigkeit: 0,
        ));
      } on Object {
        // Eine halb geschriebene letzte Zeile – die App wurde mitten im
        // Schreiben beendet. Der Rest ist gut.
      }
    }
    notifyListeners();
  }

  /// Startet die Aufzeichnung oder setzt eine liegende fort.
  Future<Standorterlaubnis> starte() async {
    await laden();
    if (laeuft) return Standorterlaubnis.ja;
    final erlaubnis = await quelle.erlaube();
    if (erlaubnis != Standorterlaubnis.ja) return erlaubnis;
    fehler = null;
    _abo = quelle.folge().listen(
      (s) => unawaited(nimm(s)),
      onError: (Object e) {
        fehler = e;
        notifyListeners();
      },
    );
    notifyListeners();
    return erlaubnis;
  }

  /// Hält an, ohne etwas wegzuwerfen – erst zurück, wenn jeder schon
  /// genommene Punkt in der Datei steht.
  Future<void> pausiere() async {
    await _abo?.cancel();
    _abo = null;
    notifyListeners();
    await _schreiben;
  }

  /// Nimmt einen Standort auf, wenn er etwas Neues sagt. Gibt zurück, ob
  /// er genommen wurde.
  @visibleForTesting
  Future<bool> nimm(Standort s) async {
    if (s.genauigkeit > streckeHoechsteUngenauigkeit) return false;
    final letzter = _punkte.lastOrNull;
    if (letzter != null) {
      if (!s.zeit.isAfter(letzter.zeit)) return false;
      final meter =
          ReverseGeocoder.haversineKm(
            letzter.breite,
            letzter.laenge,
            s.breite,
            s.laenge,
          ) *
          1000;
      if (meter < streckeMindestabstand &&
          s.zeit.difference(letzter.zeit) < streckeStillstand) {
        return false;
      }
    }
    _anhaengen(s);
    notifyListeners();
    final zeile =
        '${jsonEncode([s.breite, s.laenge, s.hoehe, s.zeit.millisecondsSinceEpoch])}\n';
    await (_schreiben = _schreiben.then((_) async {
      final f = await datei();
      await f.parent.create(recursive: true);
      await f.writeAsString(zeile, mode: FileMode.append, flush: true);
    }));
    return true;
  }

  /// Die Schreibvorgänge, einer nach dem anderen. Zwei gleichzeitige
  /// Anhänge an dieselbe Datei sehen beide dasselbe Ende und überschreiben
  /// sich – kommen zwei Standorte rasch nacheinander, fehlte sonst einer.
  Future<void> _schreiben = Future.value();

  void _anhaengen(Standort s) {
    final letzter = _punkte.lastOrNull;
    if (letzter != null) {
      _km += ReverseGeocoder.haversineKm(
        letzter.breite,
        letzter.laenge,
        s.breite,
        s.laenge,
      );
    }
    _punkte.add(s);
  }

  /// Beendet die Aufzeichnung und gibt sie als Spur zurück – `null`, wenn
  /// sie zu kurz ist (unter zwei Punkten gibt es keine Strecke). Die
  /// Datei ist danach weg; wer den Befehl nicht ausführt, verliert sie.
  Future<SpurAnlegen?> beende({
    required String id,
    required String name,
    required DateTime jetzt,
  }) async {
    await pausiere();
    final spur = _punkte.length < 2
        ? null
        : spurAusStrecke(_punkte, id: id, name: name, jetzt: jetzt);
    await verwirf();
    return spur;
  }

  /// Hält an und wirft alles weg.
  Future<void> verwirf() async {
    await pausiere();
    _punkte.clear();
    _km = 0;
    await _schreiben;
    final f = await datei();
    if (await f.exists()) await f.delete();
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_abo?.cancel());
    super.dispose();
  }
}

/// Die Strecke als Befehl, der sie beim Server anlegt – derselbe wie für
/// eine GPX-Datei am Rechner. Länge und Höhenmeter rechnet der Kern wie
/// dort.
SpurAnlegen spurAusStrecke(
  List<Standort> punkte, {
  required String id,
  required String name,
  required DateTime jetzt,
}) {
  final zahlen = spurkennzahlen([
    for (final p in punkte)
      (zeit: p.zeit, breite: p.breite, laenge: p.laenge, hoehe: p.hoehe),
  ]);
  return SpurAnlegen(
    id: id,
    name: name,
    // Als Herkunft nur ein Wort, kein Pfad: Es gibt keine Datei.
    quelle: 'handy',
    laengeKm: zahlen.laengeKm,
    aufstieg: zahlen.aufstieg,
    abstieg: zahlen.abstieg,
    angelegtAm: jetzt,
    punkte: [
      for (final p in punkte)
        (breite: p.breite, laenge: p.laenge, hoehe: p.hoehe, zeit: p.zeit),
    ],
  );
}
