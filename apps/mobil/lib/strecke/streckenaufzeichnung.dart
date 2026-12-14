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

/// Nach so langer Stille wiederholt die Aufzeichnung den letzten Punkt
/// (#619). Nicht schon nach [streckeStillstand]: Ohne Punkt ist man auch
/// im Tunnel oder im Zug ohne Empfang, und dort rechnet das Verorten
/// zwischen dem letzten Punkt davor und dem ersten danach – ein
/// wiederholter Punkt hielte jedes Foto bis dahin am Eingang fest. Zehn
/// Minuten reichen, damit eine Rast keine Lücke über der halben Stunde
/// bekommt.
const Duration streckeStilleWecker = Duration(minutes: 10);

/// So viel älter als der Start (oder das Fortsetzen) darf ein Punkt sein
/// (#619). iOS meldet beim Start oft zuerst den letzten bekannten
/// Standort mit dessen alter Zeit – vom Parkplatz gestern, vom Bahnhof
/// vor einer Stunde –, und die Strecke begänne mit einem Sprung dorthin.
/// Eine frische Messung ist höchstens ein paar Sekunden alt.
const Duration streckeHoechstesAlter = Duration(seconds: 15);

/// Baut einen Wecker: im Betrieb [Timer.new], im Test einen von Hand.
typedef Weckerbau = Timer Function(Duration dauer, void Function() rufe);

/// Nimmt die Strecke auf und hält sie in [datei], Punkt für Punkt.
class Streckenaufzeichnung extends ChangeNotifier {
  Streckenaufzeichnung({
    required this.datei,
    required this.quelle,
    DateTime Function()? jetzt,
    Weckerbau? wecker,
  }) : _jetzt = jetzt ?? DateTime.now,
       _wecker = wecker ?? Timer.new;

  /// Die Datei der laufenden Aufzeichnung: eine Zeile JSON je Punkt.
  final Future<File> Function() datei;
  final Standortquelle quelle;

  /// Die Uhr – für Tests einstellbar.
  final DateTime Function() _jetzt;
  final Weckerbau _wecker;

  final List<Standort> _punkte = [];
  List<Standort> get punkte => List.unmodifiable(_punkte);

  StreamSubscription<Standort>? _abo;
  bool get laeuft => _abo != null;

  /// Liegt eine Strecke da, die nicht läuft – nach einem Neustart der App
  /// oder einer Pause?
  bool get liegtVor => !laeuft && _punkte.isNotEmpty;

  double _km = 0;
  double get laengeKm => _km;

  Future<void>? _laden;

  /// Ein Fehler der Standortfolge (etwa: Ortung im Betrieb abgeschaltet).
  Object? fehler;

  /// Seit wann die Aufzeichnung (wieder) läuft; `null`, solange sie
  /// steht. Siehe [streckeHoechstesAlter].
  DateTime? _seit;

  /// Zählt jedes [verwirf] – ein Start oder ein Laden, das währenddessen
  /// auf das Gerät wartete, gilt danach nicht mehr.
  int _lauf = 0;

  /// Der Wecker für den Stillstand, siehe [_weckeBeiStille].
  Timer? _stille;

  /// Ob in der Datei gerade Punkte fehlen, die hier schon da sind – weil
  /// ein Schreiben scheiterte (etwa: Speicher voll). Das nächste
  /// Schreiben versucht, die ganze Datei neu zu schreiben (#619).
  bool get dateiUnvollstaendig => _dateiUnvollstaendig;
  bool _dateiUnvollstaendig = false;

  /// Wie viele der [_punkte], von vorn gezählt, sicher in der Datei
  /// stehen. `-1`: Die Datei ist neu zu schreiben, ihr Ende ist kaputt.
  int _inDatei = 0;

  /// Liest eine liegengebliebene Aufzeichnung ein. Mehrfach aufrufbar;
  /// ein zweiter Aufruf wartet auf den ersten – sonst begänne ein Start,
  /// der gleich nach dem Öffnen der Seite kommt, vor der liegenden
  /// Strecke.
  Future<void> laden() => _laden ??= _lade();

  Future<void> _lade() async {
    final lauf = _lauf;
    final f = await datei();
    if (!await f.exists()) return;
    final zeilen = await f.readAsLines();
    // Inzwischen verworfen: Was gelesen ist, gilt nicht mehr.
    if (lauf != _lauf) return;
    var heil = true;
    for (final zeile in zeilen) {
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
        heil = false;
      }
    }
    // Hinter einer halben Zeile ginge der nächste Punkt in derselben
    // Zeile mit verloren: Dann schreibt das nächste Schreiben die Datei
    // neu.
    _inDatei = heil ? _punkte.length : -1;
    notifyListeners();
  }

  /// Startet die Aufzeichnung oder setzt eine liegende fort.
  Future<Standorterlaubnis> starte() async {
    await laden();
    if (laeuft) return Standorterlaubnis.ja;
    final lauf = _lauf;
    final erlaubnis = await quelle.erlaube();
    if (erlaubnis != Standorterlaubnis.ja) return erlaubnis;
    // Während der Frage nach der Erlaubnis verworfen (etwa beim Abmelden)
    // oder schon von einem zweiten Aufruf gestartet.
    if (lauf != _lauf || laeuft) return erlaubnis;
    fehler = null;
    _seit = _jetzt().toUtc();
    _abo = quelle.folge().listen(
      (s) => unawaited(nimm(s)),
      onError: (Object e) {
        fehler = e;
        // Ohne Ortung ist Stille kein Stillstand.
        _stille?.cancel();
        _stille = null;
        notifyListeners();
      },
    );
    notifyListeners();
    return erlaubnis;
  }

  /// Hält an, ohne etwas wegzuwerfen – erst zurück, wenn jeder schon
  /// genommene Punkt in der Datei steht (oder das Schreiben scheiterte,
  /// siehe [dateiUnvollstaendig]).
  Future<void> pausiere() async {
    _stille?.cancel();
    _stille = null;
    _seit = null;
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
    final seit = _seit;
    if (seit != null && s.zeit.isBefore(seit.subtract(streckeHoechstesAlter))) {
      return false;
    }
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
    await _nimmAuf(s);
    return true;
  }

  Future<void> _nimmAuf(Standort s) {
    _anhaengen(s);
    notifyListeners();
    _weckeBeiStille();
    final bis = _punkte.length;
    return _schreiben = _schreiben.then((_) => _schreibeBis(bis));
  }

  /// Wer steht, bekommt vom Gerät keinen Punkt: Es meldet sich erst nach
  /// zehn Metern wieder, der Akku wegen (siehe `Geraetestandort`). Damit
  /// die Spur bei einer Rast keine Lücke über der halben Stunde bekommt,
  /// die das Verorten überbrückt, wiederholt die Aufzeichnung nach
  /// [streckeStilleWecker] ohne neuen Punkt den letzten mit der Zeit von
  /// jetzt (#619).
  ///
  /// Nur, solange sie läuft, und nur für einen Punkt aus diesem Lauf:
  /// Nach einer Pause kann man längst woanders sein. Der erste Punkt nach
  /// dem Fortsetzen kommt deshalb wieder vom Gerät.
  void _weckeBeiStille() {
    _stille?.cancel();
    _stille = null;
    final seit = _seit;
    final letzter = _punkte.lastOrNull;
    if (!laeuft || seit == null || letzter == null) return;
    if (letzter.zeit.isBefore(seit.subtract(streckeHoechstesAlter))) return;
    _stille = _wecker(streckeStilleWecker, _stilleVorbei);
  }

  void _stilleVorbei() {
    _stille = null;
    final letzter = _punkte.lastOrNull;
    if (!laeuft || letzter == null) return;
    // Die Zeit der Messungen kommt vom Gerät der Ortung, nicht von der Uhr
    // des Telefons; geht diese nach, läge „jetzt“ vor dem letzten Punkt.
    final frueheste = letzter.zeit.add(streckeStilleWecker);
    final jetzt = _jetzt().toUtc();
    unawaited(
      _nimmAuf((
        zeit: jetzt.isBefore(frueheste) ? frueheste : jetzt,
        breite: letzter.breite,
        laenge: letzter.laenge,
        hoehe: letzter.hoehe,
        genauigkeit: letzter.genauigkeit,
      )),
    );
  }

  /// Die Schreibvorgänge, einer nach dem anderen. Zwei gleichzeitige
  /// Anhänge an dieselbe Datei sehen beide dasselbe Ende und überschreiben
  /// sich – kommen zwei Standorte rasch nacheinander, fehlte sonst einer.
  ///
  /// Schlägt nie fehl (#619): Ein gescheitertes Schreiben (Speicher voll)
  /// liesse sonst jedes weitere und auch Anhalten, Speichern und
  /// Verwerfen scheitern.
  Future<void> _schreiben = Future.value();

  /// Bringt die ersten [bis] Punkte in die Datei. Fehlen davor welche
  /// (ein Schreiben scheiterte), schreibt es die Datei ganz neu – über
  /// eine zweite Datei, damit ein erneuter Fehler nicht auch das schon
  /// Geschriebene nimmt.
  Future<void> _schreibeBis(int bis) async {
    if (_inDatei >= bis) return;
    try {
      final f = await datei();
      await f.parent.create(recursive: true);
      if (_inDatei == bis - 1) {
        await f.writeAsString(
          _zeile(_punkte[bis - 1]),
          mode: FileMode.append,
          flush: true,
        );
        _inDatei = bis;
      } else {
        final alle = _punkte.toList();
        final neu = File('${f.path}.neu');
        await neu.writeAsString(alle.map(_zeile).join(), flush: true);
        await neu.rename(f.path);
        _inDatei = alle.length;
      }
      if (_dateiUnvollstaendig) {
        _dateiUnvollstaendig = false;
        notifyListeners();
      }
    } on Object catch (e) {
      debugPrint('Strecke nicht geschrieben: $e');
      // Womöglich steht eine halbe Zeile am Ende: neu schreiben.
      _inDatei = -1;
      if (!_dateiUnvollstaendig) {
        _dateiUnvollstaendig = true;
        notifyListeners();
      }
    }
  }

  static String _zeile(Standort s) =>
      '${jsonEncode([s.breite, s.laenge, s.hoehe, s.zeit.millisecondsSinceEpoch])}\n';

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

  /// Beendet die Aufzeichnung und übergibt sie als Spur an [speichere]
  /// (im Betrieb: als Befehl an die Kopie). Gibt die Spur zurück – `null`,
  /// wenn sie zu kurz ist; unter zwei Punkten gibt es keine Strecke, sie
  /// ist dann verworfen.
  ///
  /// Die Datei ist erst weg, wenn [speichere] geklappt hat (#619). Wirft
  /// es, liegt die Strecke angehalten da wie nach einer Pause, und der
  /// Fehler geht weiter.
  Future<SpurAnlegen?> beende({
    required String id,
    required String name,
    required DateTime jetzt,
    required Future<void> Function(SpurAnlegen spur) speichere,
  }) async {
    await pausiere();
    if (_punkte.length < 2) {
      await verwirf();
      return null;
    }
    final spur = spurAusStrecke(_punkte, id: id, name: name, jetzt: jetzt);
    await speichere(spur);
    await verwirf();
    return spur;
  }

  /// Hält an und wirft alles weg, auch die Datei.
  Future<void> verwirf() async {
    _lauf++;
    await pausiere();
    _punkte.clear();
    _km = 0;
    fehler = null;
    await _schreiben;
    _inDatei = 0;
    _dateiUnvollstaendig = false;
    try {
      final f = await datei();
      if (await f.exists()) await f.delete();
      final neu = File('${f.path}.neu');
      if (await neu.exists()) await neu.delete();
    } on Object catch (e) {
      debugPrint('Strecke nicht gelöscht: $e');
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _stille?.cancel();
    unawaited(_abo?.cancel());
    super.dispose();
  }
}

/// So viele Punkte gehen höchstens in eine Spur (#619). Im Befehl braucht
/// ein Punkt als `[breite, länge, höhe, zeit]` bis gut 75 Bytes; 40 000
/// sind also um 3 MB – sicher unter den 6 MB, über denen die
/// Warteschlange einen Befehl gar nicht erst annimmt
/// (`Abgleichsgrenzen.befehlBytes`; ohne Ausdünnen ab etwa 80 000
/// Punkten). Alle zehn Meter ein Punkt sind 40 000 erst nach 400 km.
const int streckeHoechstePunkte = 40000;

/// Länger liegen zwei Punkte nach dem Ausdünnen nur auseinander, wenn die
/// Aufzeichnung selbst eine solche Lücke hatte – weit unter der halben
/// Stunde, die das Verorten überbrückt (`gpxHoechsteLuecke`).
const Duration streckeAusduennZeit = Duration(minutes: 5);

/// Dünnt eine lange Strecke auf höchstens [hoechstens] Punkte aus, siehe
/// [streckeHoechstePunkte]. Kürzere bleiben, wie sie sind.
///
/// Nicht nach Douglas-Peucker: Das hielte die Form, ließe aber auf einer
/// geraden Strecke nur die Enden stehen – auch über eine Rast hinweg. Das
/// Verorten rechnet zwischen zwei Punkten nach der Zeit; ein Foto von der
/// Rast läge dann irgendwo auf der Geraden. Hier bleibt ein Punkt, wenn er
/// mindestens `abstand` Meter vom zuletzt behaltenen liegt, wenn seit
/// diesem [streckeAusduennZeit] vergangen ist oder wenn danach eine so
/// lange Lücke kommt; erster und letzter bleiben immer. Der Abstand
/// beginnt bei 20 m und verdoppelt sich, bis die Zahl passt. Erst über
/// Monate hinweg reichte das nicht, dann bleibt gleichmäßig jeder n-te.
List<Standort> duenneAus(
  List<Standort> punkte, {
  int hoechstens = streckeHoechstePunkte,
}) {
  if (punkte.length <= hoechstens || hoechstens < 2) return punkte;
  for (
    var abstand = 2 * streckeMindestabstand;
    abstand <= 100000;
    abstand *= 2
  ) {
    final behalten = _behalte(punkte, abstand);
    if (behalten.length <= hoechstens) return behalten;
  }
  final schritt = ((punkte.length - 1) / (hoechstens - 1)).ceil();
  return [
    for (var i = 0; i < punkte.length; i += schritt) punkte[i],
    if ((punkte.length - 1) % schritt != 0) punkte.last,
  ];
}

List<Standort> _behalte(List<Standort> punkte, double abstand) {
  final behalten = [punkte.first];
  for (var i = 1; i < punkte.length - 1; i++) {
    final p = punkte[i];
    final l = behalten.last;
    if (p.zeit.difference(l.zeit) >= streckeAusduennZeit ||
        punkte[i + 1].zeit.difference(p.zeit) >= streckeAusduennZeit ||
        ReverseGeocoder.haversineKm(l.breite, l.laenge, p.breite, p.laenge) *
                1000 >=
            abstand) {
      behalten.add(p);
    }
  }
  behalten.add(punkte.last);
  return behalten;
}

/// Die Strecke als Befehl, der sie beim Server anlegt – derselbe wie für
/// eine GPX-Datei am Rechner. Länge und Höhenmeter rechnet der Kern wie
/// dort, aus allen Punkten; mit geht eine sehr lange Strecke ausgedünnt
/// ([duenneAus]).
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
      for (final p in duenneAus(punkte))
        (breite: p.breite, laenge: p.laenge, hoehe: p.hoehe, zeit: p.zeit),
    ],
  );
}
