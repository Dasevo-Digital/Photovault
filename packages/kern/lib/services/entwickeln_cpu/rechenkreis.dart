import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

/// Eine Rechnung über einen Teil eines Bildes – Zeilen oder Spalten, je
/// nachdem, was die Stufe braucht. Läuft in einem Helfer des
/// [Rechenkreis]; die Felder reisen mit (kopiert), die Bilder selbst
/// liegen im gemeinsamen Speicher ([Bildpuffer]).
abstract class Teilaufgabe {
  const Teilaufgabe();

  /// Rechnet die Teile [von] bis ausschliesslich [bis].
  void rechne(int von, int bis);
}

/// Eine Rechnung, die als Ganzes in einem Helfer läuft – Dekodieren und
/// Kodieren, die sich nicht teilen lassen.
abstract class Einzelaufgabe<R> {
  const Einzelaufgabe();

  FutureOr<R> rechne();
}

/// Ein Abbruch von aussen, etwa weil die Zeitgrenze erreicht ist.
class EntwicklungAbgebrochen implements Exception {
  const EntwicklungAbgebrochen();

  @override
  String toString() => 'pv_entwicklung_abgebrochen';
}

/// Ein Fehler in einem Helfer – mit dem Text, den er dort hatte.
class HelferFehler implements Exception {
  const HelferFehler(this.text);

  final String text;

  @override
  String toString() => 'Helfer: $text';
}

/// Die Helfer der Entwicklung auf dem Prozessor (#793): ein paar Isolate,
/// die eine Stufe über Streifen des Bildes verteilt rechnen.
///
/// **Warum eigene Isolate statt `Isolate.run` je Streifen.** Eine
/// Entwicklung hat bis zu zwanzig Durchgänge, jeder über Dutzende
/// Streifen. Ein neues Isolat je Streifen kostete jedes Mal den Start und
/// das Aufwärmen der Tabellen; diese Helfer halten beides für eine ganze
/// Entwicklung.
///
/// **Der Reihe nach verteilt.** Jeder Helfer bekommt einen Streifen, und
/// wer fertig ist, den nächsten. So wartet niemand auf einen Helfer, den
/// das System gerade zurückstellt.
///
/// Nach der Rechnung [schliesse]n – die Helfer halten sonst ihren Speicher.
class Rechenkreis {
  Rechenkreis._(this._helfer);

  final List<_Helfer> _helfer;
  var _geschlossen = false;

  /// Wie viele Helfer ohne Angabe laufen: einer je Kern, höchstens acht.
  /// Mehr bringen bei den Stufen hier kaum etwas, weil sie am Speicher
  /// hängen, und der Server hat noch anderes zu tun.
  static int get vorgabe =>
      math.max(1, math.min(8, Platform.numberOfProcessors));

  /// Startet [helfer] Isolate (ohne Angabe [vorgabe]).
  static Future<Rechenkreis> oeffne({int? helfer}) async {
    final anzahl = math.max(1, helfer ?? vorgabe);
    final starts = [for (var i = 0; i < anzahl; i++) _Helfer.starte()];
    final liste = <_Helfer>[];
    Object? fehler;
    for (final s in starts) {
      try {
        liste.add(await s);
      } catch (e) {
        fehler ??= e;
      }
    }
    if (fehler != null) {
      for (final h in liste) {
        h.beende();
      }
      throw fehler;
    }
    return Rechenkreis._(liste);
  }

  int get anzahl => _helfer.length;

  /// Rechnet [aufgabe] über [teile] Teile (Zeilen oder Spalten), in
  /// Streifen von mindestens [mindestens] Teilen verteilt.
  ///
  /// [abgebrochen] wird vor jedem Streifen gefragt; sagt es ja, gehen
  /// keine weiteren hinaus, und nach den laufenden wirft es
  /// [EntwicklungAbgebrochen].
  Future<void> verteile(
    Teilaufgabe aufgabe,
    int teile, {
    int mindestens = 8,
    bool Function()? abgebrochen,
  }) async {
    if (_geschlossen) throw StateError('pv_rechenkreis_zu');
    if (teile <= 0) return;
    // Viermal so viele Streifen wie Helfer: genug zum Ausgleichen, wenig
    // genug, dass die Aufgabe nicht zu oft reist.
    final streifen = math.max(
      1,
      math.min(anzahl * 4, (teile / math.max(1, mindestens)).ceil()),
    );
    final offen = Queue<(int, int)>();
    for (var i = 0; i < streifen; i++) {
      final von = teile * i ~/ streifen;
      final bis = teile * (i + 1) ~/ streifen;
      if (bis > von) offen.add((von, bis));
    }
    Object? fehler;
    var abbruch = false;
    Future<void> arbeite(_Helfer h) async {
      while (offen.isNotEmpty && fehler == null && !abbruch) {
        if (abgebrochen?.call() ?? false) {
          abbruch = true;
          break;
        }
        final (von, bis) = offen.removeFirst();
        try {
          await h.sende(aufgabe, von, bis);
        } catch (e) {
          fehler ??= e;
        }
      }
    }

    await Future.wait([for (final h in _helfer) arbeite(h)]);
    if (fehler != null) throw fehler!;
    if (abbruch) throw const EntwicklungAbgebrochen();
  }

  /// Rechnet [aufgabe] in einem der Helfer.
  Future<R> einzeln<R>(Einzelaufgabe<R> aufgabe) async {
    if (_geschlossen) throw StateError('pv_rechenkreis_zu');
    // Der mit den wenigsten offenen Aufträgen.
    final h = _helfer.reduce((a, b) => a.offen <= b.offen ? a : b);
    return await h.sende(aufgabe, 0, 0) as R;
  }

  /// Beendet alle Helfer. Laufende Aufträge scheitern dann.
  Future<void> schliesse() async {
    if (_geschlossen) return;
    _geschlossen = true;
    for (final h in _helfer) {
      h.beende();
    }
  }
}

class _Helfer {
  _Helfer._(this._von) {
    _von.listen((nachricht) {
      // Als Erstes schickt der Helfer seinen eigenen Port.
      if (nachricht is SendPort) {
        _bereit.complete(nachricht);
        return;
      }
      final (nummer, ergebnis, fehler) = nachricht as (int, Object?, Object?);
      final c = _wartend.remove(nummer);
      if (c == null) return;
      if (fehler is String) {
        c.completeError(HelferFehler(fehler));
      } else if (fehler != null) {
        c.completeError(fehler);
      } else {
        c.complete(ergebnis);
      }
    });
  }

  final ReceivePort _von;
  final _bereit = Completer<SendPort>();
  late final Isolate _isolat;
  late final SendPort _an;
  final _wartend = <int, Completer<Object?>>{};
  var _naechste = 0;

  int get offen => _wartend.length;

  static Future<_Helfer> starte() async {
    final h = _Helfer._(ReceivePort());
    try {
      h._isolat = await Isolate.spawn(
        _helferlauf,
        h._von.sendPort,
        debugName: 'Entwicklungshelfer',
      );
      h._an = await h._bereit.future;
    } catch (_) {
      h._von.close();
      rethrow;
    }
    return h;
  }

  Future<Object?> sende(Object aufgabe, int von, int bis) {
    final nummer = _naechste++;
    final c = Completer<Object?>();
    _wartend[nummer] = c;
    _an.send((nummer, aufgabe, von, bis));
    return c.future;
  }

  void beende() {
    for (final c in _wartend.values) {
      c.completeError(StateError('pv_rechenkreis_zu'));
    }
    _wartend.clear();
    _an.send(null);
    _von.close();
    _isolat.kill(priority: Isolate.beforeNextEvent);
  }
}

/// Der Lauf eines Helfers: den eigenen Port melden, dann Aufträge rechnen,
/// bis `null` kommt.
void _helferlauf(SendPort zurueck) {
  final ein = ReceivePort();
  zurueck.send(ein.sendPort);
  ein.listen((nachricht) async {
    if (nachricht == null) {
      ein.close();
      return;
    }
    final (nummer, aufgabe, von, bis) = nachricht as (int, Object, int, int);
    try {
      Object? ergebnis;
      if (aufgabe is Teilaufgabe) {
        aufgabe.rechne(von, bis);
      } else if (aufgabe is Einzelaufgabe) {
        ergebnis = await aufgabe.rechne();
      }
      zurueck.send((nummer, ergebnis, null));
    } catch (e, spur) {
      // Eigene Ausnahmen (BildNichtLesbar …) reisen als sie selbst zurück,
      // damit der Aufrufer sie unterscheiden kann; alles andere als Text.
      if (e is Exception) {
        try {
          zurueck.send((nummer, null, e));
          return;
        } catch (_) {}
      }
      zurueck.send((nummer, null, '$e\n$spur'));
    }
  });
}
