import 'dart:collection';

import 'package:intl/intl.dart';

/// Die Geschwindigkeit des Uploads als gleitender Mittelwert über die
/// letzten [fenster] (#710). Gezählt wird, was seit der letzten Meldung
/// derselben Datei dazukam; eine neue Datei (oder ein Upload, der an einer
/// früheren Stelle weitergeht) setzt nur ihren Stand. So zählt ein
/// fortgesetzter Upload nicht als Sprung, und die Geschwindigkeit gilt über
/// das Ende einer Datei hinaus.
class Uploadtempo {
  Uploadtempo({
    this.fenster = const Duration(seconds: 8),
    this.mindestens = const Duration(seconds: 1),
    DateTime Function()? uhr,
  }) : _uhr = uhr ?? DateTime.now;

  /// Über so viel Zeit wird gemittelt …
  final Duration fenster;

  /// … und erst ab so viel Zeit überhaupt etwas genannt: Am Anfang füllt
  /// sich der Puffer des Systems, und die ersten Bytes gehen scheinbar
  /// sofort hinaus.
  final Duration mindestens;
  final DateTime Function() _uhr;

  final _proben = ListQueue<(DateTime, int)>();
  var _summe = 0;
  String? _datei;
  var _stand = 0;

  /// Von [datei] sind jetzt [bytes] hinaus.
  void melde(String datei, int bytes) {
    final jetzt = _uhr();
    if (datei == _datei && bytes >= _stand) _summe += bytes - _stand;
    _datei = datei;
    _stand = bytes;
    _proben.add((jetzt, _summe));
    while (_proben.isNotEmpty && jetzt.difference(_proben.first.$1) > fenster) {
      _proben.removeFirst();
    }
  }

  /// Bytes je Sekunde; `null`, solange zu wenig gemessen ist.
  double? get bytesJeSekunde {
    if (_proben.length < 2) return null;
    final (beginn, vorher) = _proben.first;
    final (ende, nachher) = _proben.last;
    final dauer = ende.difference(beginn);
    if (dauer < mindestens) return null;
    return (nachher - vorher) *
        Duration.microsecondsPerSecond /
        dauer.inMicroseconds;
  }
}

/// Wie lange der Rest von [von] Bytes ab [bytes] mit [tempo] (Bytes je
/// Sekunde) noch braucht; `null` ohne Tempo.
Duration? restzeit(int bytes, int von, double? tempo) {
  if (tempo == null || tempo <= 0) return null;
  final rest = von - bytes;
  if (rest <= 0) return Duration.zero;
  return Duration(seconds: (rest / tempo).ceil());
}

/// „2,4 MB/s“ bzw. „2.4 MB/s“ – in denselben Einheiten wie die Grössen in
/// den Angaben (1 MB = 1024 KB).
String tempoText(double bytesJeSekunde, String sprache) {
  final zahl = NumberFormat('0.0', sprache);
  if (bytesJeSekunde >= 1048576) {
    return '${zahl.format(bytesJeSekunde / 1048576)} MB/s';
  }
  return '${(bytesJeSekunde / 1024).round()} KB/s';
}

/// „45 s“, „3 min“ oder „1 h 5 min“ – die Einheiten sind auf Deutsch und
/// Englisch dieselben.
String dauerText(Duration d) {
  if (d < const Duration(minutes: 1)) return '${d.inSeconds} s';
  // Aufrunden: „noch 1 min“ statt „noch 0 min“ bei 59 s Rest.
  final minuten = (d.inSeconds / 60).ceil();
  if (minuten < 60) return '$minuten min';
  final h = minuten ~/ 60, m = minuten % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}
