import 'dart:async';
import 'dart:convert';

import 'package:shelf/shelf.dart';

/// Zählt die Anfragen, die gerade bearbeitet werden – damit der Server beim
/// Beenden auf sie warten kann (#534).
///
/// Bis 3.80 schloss der Server nach SIGTERM sofort alle Bibliotheken und
/// beendete sich. Ein Upload, der gerade importiert wurde, oder ein Befehl
/// mitten im Schreiben brach dann ab; das Gerät sah einen Fehler und
/// versuchte es von vorn.
///
/// Gezählt wird, bis der Handler seine Antwort hat. Bei einem Upload ist
/// das nach dem Lesen und Importieren; das Ausliefern einer Datei zählt
/// nicht mit – ein abgebrochener Download setzt mit `Range` fort.
class LaufendeAnfragen {
  var _anzahl = 0;
  var _beendet = false;
  Completer<void>? _leer;

  int get anzahl => _anzahl;
  bool get beendet => _beendet;

  Middleware get middleware =>
      (innen) => (anfrage) async {
        if (_beendet) {
          // Eine Verbindung, die offen blieb, bekommt nichts Neues mehr.
          return Response(
            503,
            body: jsonEncode({'fehler': 'Server wird beendet.'}),
            headers: {
              'content-type': 'application/json; charset=utf-8',
              'retry-after': '10',
              'connection': 'close',
            },
          );
        }
        _anzahl++;
        try {
          return await innen(anfrage);
        } finally {
          if (--_anzahl == 0) {
            _leer?.complete();
            _leer = null;
          }
        }
      };

  /// Nimmt nichts Neues mehr an und wartet, bis die laufenden Anfragen
  /// fertig sind – höchstens [frist]. `true`, wenn alle fertig wurden.
  Future<bool> beende(Duration frist) async {
    _beendet = true;
    if (_anzahl == 0) return true;
    final leer = (_leer ??= Completer<void>()).future;
    try {
      await leer.timeout(frist);
      return true;
    } on TimeoutException {
      return false;
    }
  }
}
