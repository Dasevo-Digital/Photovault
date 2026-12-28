import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:kern/protokoll.dart';

/// Wie es um den Speicher steht: genug, knapp (Warnung) oder voll (keine
/// neuen Uploads mehr).
enum Speicherstufe { ausreichend, knapp, voll }

/// Der Platz auf dem Dateisystem der Daten, in Bytes.
class Speicherstand {
  const Speicherstand({required this.gesamt, required this.frei});

  final int gesamt;
  final int frei;

  double get anteilBelegt => gesamt <= 0 ? 0 : (gesamt - frei) / gesamt;
}

/// Liest die Ausgabe von `df -Pk` – das Format, das POSIX vorschreibt:
/// eine Kopfzeile, dann `Dateisystem 1024-Blöcke Belegt Verfügbar
/// Anteil Eingehängt`. Ein langer Gerätename steht dank `-P` in derselben
/// Zeile.
///
/// **Von rechts gelesen (#737).** Gerätename und Einhängepunkt dürfen
/// Leerzeichen enthalten – eine CIFS-Freigabe `//nas/Photo Vault`, ein
/// Docker-Volume mit cifs-Treiber. Vorher zählten die Spalten 1 und 3 nach
/// dem Leerraum; mit einem Leerzeichen im Gerätenamen rutschten die Zahlen
/// weiter, das Ergebnis war `null`, und der Speicherwächter liess still
/// jeden Upload zu. Jetzt zählt das Feld mit dem Anteil (`68%`), vor
/// dem drei Zahlen stehen: Blöcke, belegt, verfügbar.
Speicherstand? speicherAusDf(String ausgabe) {
  final zeilen = ausgabe.trim().split('\n');
  if (zeilen.length < 2) return null;
  final spalten = zeilen.last.trim().split(RegExp(r'\s+'));
  if (spalten.length < 6) return null;
  final anteil = RegExp(r'^(\d+%|-)$');
  // Vorn mindestens der Gerätename, hinten mindestens der Einhängepunkt.
  for (var i = spalten.length - 2; i >= 4; i--) {
    if (!anteil.hasMatch(spalten[i])) continue;
    final bloecke = int.tryParse(spalten[i - 3]);
    final belegt = int.tryParse(spalten[i - 2]);
    final verfuegbar = int.tryParse(spalten[i - 1]);
    if (bloecke == null || belegt == null || verfuegbar == null) continue;
    return Speicherstand(gesamt: bloecke * 1024, frei: verfuegbar * 1024);
  }
  return null;
}

Future<Speicherstand?> _df(Directory ort) async {
  try {
    final r = await Process.run('df', ['-Pk', ort.path]);
    final s = r.exitCode == 0 ? speicherAusDf('${r.stdout}') : null;
    if (s == null) {
      final ausgabe = '${r.exitCode == 0 ? r.stdout : r.stderr}'.trim();
      _grundDerMessung = r.exitCode == 0
          ? 'df -Pk unlesbar: $ausgabe'
          : 'df -Pk mit Code ${r.exitCode}: $ausgabe';
    }
    return s;
  } on ProcessException catch (e) {
    _grundDerMessung = 'df fehlt: ${e.message}';
    return null;
  }
}

/// Warum die letzte Messung mit `df` nichts ergab – fürs Protokoll.
String? _grundDerMessung;

/// Hält den freien Platz unter den Daten im Blick (Issue #123).
///
/// **Knapp** heisst: höchstens noch [warnAnteil] frei geblieben – oder
/// weniger als [warnFrei], damit auch eine grosse Platte rechtzeitig
/// warnt. Dann warnen die Apps. **Voll** heisst: weniger als [mindestFrei].
/// Dann nimmt der Server keine neuen Uploads an, denn eine Platte, die
/// mitten im Schreiben der Datenbank voll läuft, kann sie beschädigen –
/// alles andere läuft weiter.
///
/// Jeder Wechsel der Stufe steht im Protokoll.
class Speicherwaechter {
  Speicherwaechter(
    this.ort, {
    this.warnAnteil = 0.85,
    this.warnFrei = 10 * _gb,
    this.mindestFrei = 2 * _gb,
    this.takt = const Duration(minutes: 5),
    Future<Speicherstand?> Function(Directory ort)? messung,
  }) : _messung = messung ?? _df;

  static const _gb = 1000 * 1000 * 1000;

  final Directory ort;
  final double warnAnteil;
  final int warnFrei;
  final int mindestFrei;
  final Duration takt;
  final Future<Speicherstand?> Function(Directory ort) _messung;

  Speicherstand? _stand;
  Speicherstand? get stand => _stand;
  Speicherstufe? _stufe;

  /// Ob schon im Protokoll steht, dass nichts zu messen war (#737).
  var _ohneMessungGemeldet = false;

  /// `null`, solange nichts gemessen werden konnte (kein `df`).
  Speicherstufe? get stufe => _stufe;

  /// Voll nach der letzten Messung – oder weil laufende Uploads den Rest
  /// schon zugesagt bekommen haben ([reserviere]).
  bool get voll =>
      _stufe == Speicherstufe.voll ||
      (_stand != null && _stand!.frei - _reserviert < mindestFrei);

  Timer? _uhr;

  /// Bytes, die laufende Uploads zugesagt bekamen und die noch keine
  /// Messung sieht.
  int _reserviert = 0;
  int get reserviert => _reserviert;

  /// Zusagen, deren Dateien fertig auf der Platte liegen: Sie fallen weg,
  /// sobald eine Messung, die danach begann, sie mitzählt.
  final _gemessenFrei = <int>[];
  bool _messungGeplant = false;

  /// Sagt [bytes] für einen Upload zu, wenn sie noch passen: frei nach der
  /// letzten Messung, abzüglich aller laufenden Zusagen, und dann noch
  /// [mindestFrei] übrig. `null`, wenn nicht.
  ///
  /// Vorher galt nur [voll] zu Beginn einer Anfrage – ein Wert, der bis zu
  /// [takt] alt ist. Hundert gleichzeitige grosse Uploads bestanden alle
  /// diese Prüfung, bevor die nächste Messung kam, und schrieben die
  /// Platte voll; danach scheiterte jede Datenbank darauf.
  ///
  /// Ohne Messung (kein `df`) lässt sich nichts prüfen; dann gilt die
  /// Zusage, gezählt wird trotzdem.
  Speicherzusage? reserviere(int bytes) {
    if (!_passt(bytes)) return null;
    _reserviert += bytes;
    return Speicherzusage._(this, bytes);
  }

  bool _passt(int bytes) {
    final s = _stand;
    return s == null || s.frei - _reserviert - bytes >= mindestFrei;
  }

  /// Ob [bytes] jetzt noch passen, ohne etwas zuzusagen – für einen
  /// Upload, der erst angelegt wird und später in Stücken kommt (#534).
  bool passt(int bytes) => _passt(bytes);

  /// Um so viel wächst eine Zusage aus [sageZu] auf einmal.
  static const zusageSchritt = 64 * 1024 * 1024;

  /// Für einen Upload, der [angekuendigt] Bytes nennt: `null`, wenn sie
  /// jetzt nicht passen ([reserviere]), sonst eine Zusage über den ersten
  /// [zusageSchritt], die mit dem Gelesenen wächst ([schreibeUpload]).
  ///
  /// **Nicht die ganze Länge vorab (#483).** Ein Gast, der nach dem Kopf
  /// nichts mehr schickte, hielt sonst bis zu 2 GB, solange seine
  /// Verbindung stand – und mit ihnen [voll] für alle Uploads aller Konten,
  /// während die Messung genug Platz sah. Jetzt hält ein stehender Upload
  /// höchstens, was schon kam, und einen Schritt.
  Speicherzusage? sageZu(int angekuendigt) => _passt(angekuendigt)
      ? reserviere(math.min(angekuendigt, zusageSchritt))
      : null;

  void _gib(int bytes, {required bool geschrieben}) {
    if (!geschrieben) {
      _reserviert -= bytes;
      return;
    }
    // Die Datei liegt jetzt auf der Platte; die nächste Messung sieht sie.
    _gemessenFrei.add(bytes);
    if (_messungGeplant) return;
    _messungGeplant = true;
    Timer(Duration.zero, () {
      _messungGeplant = false;
      unawaited(pruefe());
    });
  }

  Speicherstufe stufeFuer(Speicherstand s) => s.frei < mindestFrei
      ? Speicherstufe.voll
      : s.frei < warnFrei || s.anteilBelegt >= warnAnteil
      ? Speicherstufe.knapp
      : Speicherstufe.ausreichend;

  Future<void> pruefe() async {
    // Was vor Beginn dieser Messung fertig geschrieben war, zählt sie mit.
    final gesehen = [..._gemessenFrei];
    _gemessenFrei.clear();
    final s = await _messung(ort);
    if (s == null) {
      _gemessenFrei.addAll(gesehen);
      // Einmal ins Protokoll (#737): Ohne Messung nimmt der Server jeden
      // Upload an, und bisher stand nirgends, warum.
      if (!_ohneMessungGemeldet && _stand == null) {
        _ohneMessungGemeldet = true;
        protokoll(
          'Speicher: freier Platz unter ${ort.path} nicht messbar'
          '${_grundDerMessung == null ? '' : ' ($_grundDerMessung)'} – '
          'Uploads werden ohne Prüfung des Platzes angenommen',
        );
      }
      return;
    }
    _stand = s;
    for (final b in gesehen) {
      _reserviert -= b;
    }
    final neu = stufeFuer(s);
    final vorher = _stufe;
    _stufe = neu;
    if (neu == vorher) return;
    final text =
        '${_zahl(s.frei)} GB frei von ${_zahl(s.gesamt)} GB '
        '(${(s.anteilBelegt * 100).round()} % belegt)';
    protokoll(switch (neu) {
      Speicherstufe.ausreichend =>
        vorher == null
            ? 'Speicher: $text'
            : 'Speicher wieder ausreichend: $text',
      Speicherstufe.knapp => 'Speicher knapp: $text',
      Speicherstufe.voll =>
        'Speicher voll: $text – neue Uploads werden abgewiesen',
    });
  }

  static String _zahl(int bytes) => (bytes / _gb).toStringAsFixed(1);

  void starte() {
    unawaited(pruefe());
    _uhr = Timer.periodic(takt, (_) => pruefe());
  }

  void beende() => _uhr?.cancel();

  Map<String, Object?> alsJson() => {
    'stufe': _stufe?.name ?? 'unbekannt',
    if (_stand case final s?) ...{
      'gesamt': s.gesamt,
      'frei': s.frei,
      'belegt': double.parse(s.anteilBelegt.toStringAsFixed(4)),
    },
    'warnungAb': warnAnteil,
    'mindestFrei': mindestFrei,
  };
}

/// Eine Zusage von Platz für einen Upload ([Speicherwaechter.reserviere]).
class Speicherzusage {
  Speicherzusage._(this._waechter, this._bytes);
  final Speicherwaechter _waechter;
  int _bytes;
  int get bytes => _bytes;
  var _gegeben = false;

  /// Wächst, bis die Zusage [gelesen] Bytes deckt – in Schritten von
  /// [Speicherwaechter.zusageSchritt], aber nicht über [bis]. `false`, wenn
  /// der Platz dafür nicht mehr reicht; dann bleibt sie, wie sie war.
  bool wachse(int gelesen, {required int bis}) {
    if (_gegeben) return false;
    if (gelesen <= _bytes) return true;
    final mehr = math.max(
      gelesen - _bytes,
      math.min(Speicherwaechter.zusageSchritt, bis - _bytes),
    );
    if (!_waechter._passt(mehr)) return false;
    _waechter._reserviert += mehr;
    _bytes += mehr;
    return true;
  }

  /// Gibt die Zusage zurück: [geschrieben], wenn die Datei auf der Platte
  /// bleibt (dann erst nach der nächsten Messung), sonst sofort. Mehrmals
  /// aufgerufen zählt nur das erste Mal.
  void gib({required bool geschrieben}) {
    if (_gegeben) return;
    _gegeben = true;
    _waechter._gib(_bytes, geschrieben: geschrieben);
  }
}

/// Für den Rest eines Uploads reicht der Platz nicht mehr
/// ([Speicherzusage.wachse]).
class SpeicherVoll implements Exception {
  const SpeicherVoll();
}

/// Wie lange ein Upload ohne ein neues Stück stehen darf ([schreibeUpload]).
const uploadLeerlauf = Duration(seconds: 60);

/// Schreibt den Körper [koerper] eines Uploads mit der angekündigten Länge
/// [laenge] nach [ziel] und gibt zurück, wie viele Bytes kamen – mehr als
/// [laenge], wenn der Absender mehr schickte; dann ist danach Schluss.
///
/// [platz] wächst mit dem Gelesenen ([Speicherwaechter.sageZu]); reicht er
/// nicht mehr: [SpeicherVoll]. Kommt [leerlauf] lang kein Stück:
/// [TimeoutException] (#483). Ohne diese Frist hielt ein Upload, der nach
/// dem Kopf nichts mehr schickte – ein Telefon, das mitten darin
/// einschlief, oder ein Gast mit Absicht –, Verbindung und Zusage, bis die
/// Verbindung von selbst endete.
///
/// Mit [anhaengen] kommt es an das Ende von [ziel] (ein weiteres Stück
/// eines tus-Uploads, #534), sonst ersetzt es die Datei.
Future<int> schreibeUpload(
  Stream<List<int>> koerper,
  File ziel, {
  required int laenge,
  required Speicherzusage? platz,
  Duration leerlauf = uploadLeerlauf,
  bool anhaengen = false,
}) async {
  var gelesen = 0;
  final senke = ziel.openWrite(
    mode: anhaengen ? FileMode.append : FileMode.write,
  );
  var gescheitert = false;
  try {
    await senke.addStream(
      koerper
          .timeout(leerlauf)
          .takeWhile((stueck) {
            gelesen += stueck.length;
            return gelesen <= laenge;
          })
          .map((stueck) {
            if (platz != null && !platz.wachse(gelesen, bis: laenge)) {
              throw const SpeicherVoll();
            }
            return stueck;
          }),
    );
  } catch (_) {
    gescheitert = true;
    rethrow;
  } finally {
    try {
      await senke.close();
    } catch (_) {
      // Nach einem Abbruch meldet das Schliessen denselben Fehler noch
      // einmal; der erste zählt.
      if (!gescheitert) rethrow;
    }
  }
  return gelesen;
}
