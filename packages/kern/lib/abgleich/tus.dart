import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'verbindung.dart';

/// Hochladen in Stücken nach tus 1.0.0 – der Weg, den der Server für
/// Dateien nimmt (Reverse Proxys begrenzen die Grösse einer Anfrage).
///
/// Bricht die Verbindung ab, fragt der Client nach, wie viel angekommen
/// ist (`HEAD`), und macht dort weiter.
class TusHochladen {
  TusHochladen(
    this.verbindung, {
    this.stueck = 32 * 1024 * 1024,
    this.kleinstesStueck = 4 * 1024 * 1024,
    this.stueckDauer = const Duration(seconds: 60),
    this.stille = const Duration(minutes: 2),
    this.antwortFrist = const Duration(minutes: 5),
    this.warte = _warte,
    this.meldeTakt = const Duration(milliseconds: 250),
  }) : _groesse = stueck;

  final Serververbindung verbindung;

  /// Wie gross ein Stück höchstens ist – kleiner als das, was ein Proxy
  /// durchlässt (siehe README des Servers: nginx mit 64 MB).
  final int stueck;

  /// Bei langsamem Upload werden die Stücke kleiner (#708), aber nicht
  /// kleiner als das (oder [stueck], wenn das kleiner ist): So lange soll
  /// ein Stück etwa brauchen ([stueckDauer]). Ein puffernder Proxy (nginx
  /// mit `proxy_request_buffering`) verwirft ein abgebrochenes Stück ganz;
  /// über 0,5 Mbit/s brauchte eines von 32 MB fast neun Minuten.
  final int kleinstesStueck;
  final Duration stueckDauer;

  /// Wie lange ein Stück ohne Fortschritt hinausgehen darf und wie lange
  /// der Server danach für seine Antwort hat (siehe
  /// [Serververbindung.sendeStueck]).
  final Duration stille;
  final Duration antwortFrist;

  /// Wie oft `fortschritt` innerhalb eines Stücks höchstens kommt (#710):
  /// Vorher kam er erst nach jedem Stück, bei einem grossen Video über
  /// langsames Netz also minutenlang nicht.
  final Duration meldeTakt;

  /// Wartet nach einem Abbruch vor dem nächsten Versuch (für Tests
  /// ersetzbar).
  final Future<void> Function(Duration) warte;
  static Future<void> _warte(Duration d) => Future<void>.delayed(d);

  /// Die Grösse des nächsten Stücks. Gilt über eine Datei hinaus: Wer
  /// dieselbe Instanz für mehrere Dateien nimmt, fängt nicht jedes Mal mit
  /// [stueck] an.
  int _groesse;

  /// Die Grösse des nächsten Stücks, nachdem eines mit [bytes] [dauer]
  /// gebraucht hat: so viel, wie in [stueckDauer] hinausgeht, zwischen
  /// [kleinstesStueck] und [stueck].
  int naechstesStueck(int bytes, Duration dauer) {
    final unten = min(kleinstesStueck, stueck);
    if (dauer <= Duration.zero) return stueck;
    final ziel = bytes * stueckDauer.inMicroseconds / dauer.inMicroseconds;
    if (ziel >= stueck) return stueck;
    return max(unten, ziel.floor());
  }

  static const _tus = {'tus-resumable': '1.0.0'};

  /// Lädt [datei] nach [pfad] (z. B. `api/v1/hochladen`) und gibt die
  /// Kopfzeilen der letzten Antwort zurück (`pv-ausgang`, `pv-aufnahme`).
  ///
  /// [fortsetzen] ist der Ort eines früher angefangenen Uploads derselben
  /// Datei: Dort geht es an der Stelle weiter, die der Server hat – auch
  /// nach einem Neustart der App. Kennt der Server ihn nicht mehr (oder
  /// passt die Länge nicht), beginnt ein neuer. [angelegt] meldet den Ort
  /// eines neuen Uploads, damit ihn der Aufrufer merken kann.
  ///
  /// [abbrechen] wird vor jedem Stück gefragt; sagt es ja, endet [lade] mit
  /// [Abgebrochen]. Der Upload bleibt dann auf dem Server liegen.
  ///
  /// [fortschritt] kommt nach jedem Stück mit dem Stand des Servers und
  /// dazwischen höchstens alle [meldeTakt] mit dem, was schon hinausging.
  Future<Map<String, String>> lade(
    File datei,
    String pfad,
    Map<String, String> metadaten, {
    void Function(int erledigt, int gesamt)? fortschritt,
    String? fortsetzen,
    void Function(String ort)? angelegt,
    bool Function()? abbrechen,
  }) async {
    final laenge = await datei.length();
    String? ort;
    var versatz = 0;
    if (fortsetzen != null) {
      final s = await verbindung.anfrage('HEAD', fortsetzen, kopf: _tus);
      if (s.statusCode == 200 &&
          s.headers['upload-length'] == '$laenge' &&
          int.tryParse(s.headers['upload-offset'] ?? '') != null) {
        ort = fortsetzen;
        versatz = int.parse(s.headers['upload-offset']!);
        if (versatz >= laenge) {
          try {
            return await _ergebnis(ort);
          } on _KeinErgebnis {
            // Der Server fiel beim Import aus und meldet das noch nicht
            // selbst. Hier warten hiesse, bei jedem Lauf an diesem Foto
            // hängen zu bleiben und nie zu den Fotos dahinter zu kommen.
            ort = null;
            versatz = 0;
          }
        }
      } else if (s.statusCode != 404 &&
          s.statusCode != 410 &&
          s.statusCode != 200) {
        throw Serverfehler.aus(s.statusCode, s.body, s.headers);
      }
    }
    if (ort == null) {
      final neu = await verbindung.anfrage(
        'POST',
        pfad,
        kopf: {
          ..._tus,
          'upload-length': '$laenge',
          'upload-metadata': [
            for (final e in metadaten.entries)
              '${e.key} ${base64.encode(utf8.encode(e.value))}',
          ].join(','),
        },
      );
      if (neu.statusCode != 201) {
        throw Serverfehler.aus(neu.statusCode, neu.body, neu.headers);
      }
      ort = neu.headers['location']!;
      angelegt?.call(ort);
    }
    var fehlversuche = 0;
    final takt = Stopwatch()..start();
    var gemeldet = Duration.zero;
    final roh = await datei.open();
    try {
      while (true) {
        if (abbrechen?.call() ?? false) throw const Abgebrochen();
        final n = min(_groesse, laenge - versatz);
        await roh.setPosition(versatz);
        final bytes = await roh.read(n);
        final uhr = Stopwatch()..start();
        try {
          final r = await verbindung.sendeStueck(
            'PATCH',
            ort,
            kopf: {
              ..._tus,
              'upload-offset': '$versatz',
              'content-type': 'application/offset+octet-stream',
            },
            inhalt: bytes,
            stille: stille,
            antwortFrist: antwortFrist,
            gesendet: fortschritt == null
                ? null
                : (g) {
                    // Das Ende des Stücks meldet die Antwort des Servers.
                    if (g >= n || takt.elapsed - gemeldet < meldeTakt) return;
                    gemeldet = takt.elapsed;
                    fortschritt(versatz + g, laenge);
                  },
          );
          if (r.statusCode == 409) {
            // Ohne Stand: Der Upload ist fertig, ein anderer Lauf hat ihn
            // zu Ende gebracht.
            final stand = int.tryParse(r.headers['upload-offset'] ?? '');
            if (stand == null) return await _ergebnis(ort);
            versatz = stand;
            continue;
          }
          if (r.statusCode != 204) {
            throw Serverfehler.aus(r.statusCode, r.body, r.headers);
          }
          versatz = int.parse(r.headers['upload-offset']!);
          fehlversuche = 0;
          gemeldet = takt.elapsed;
          fortschritt?.call(versatz, laenge);
          if (versatz >= laenge) return r.headers;
          _groesse = naechstesStueck(n, uhr.elapsed);
        } on KeineVerbindung {
          if (++fehlversuche > 5) rethrow;
          // Ein abgebrochenes Stück ist hinter einem puffernden Proxy ganz
          // verloren: das nächste kleiner.
          _groesse = max(min(kleinstesStueck, stueck), _groesse ~/ 2);
          await warte(Duration(seconds: 1 << fehlversuche));
          final s = await verbindung.anfrage('HEAD', ort, kopf: _tus);
          if (s.statusCode != 200) {
            throw Serverfehler.aus(s.statusCode, s.body, s.headers);
          }
          final vorher = versatz;
          versatz = int.parse(s.headers['upload-offset']!);
          // Kam trotz Abbruch etwas an, geht es voran (#708): Nur Abbrüche
          // ohne jeden Fortschritt zählen. Vorher beendeten sechs Abbrüche
          // den ganzen Lauf, auch wenn jeder ein Stück weiterkam.
          if (versatz > vorher) {
            fehlversuche = 0;
            fortschritt?.call(versatz, laenge);
          }
          // Das letzte Stück kam an, nur die Antwort nicht: Das Ergebnis
          // des Imports steht im Stand.
          if (versatz >= laenge) return await _ergebnis(ort);
        }
      }
    } finally {
      await roh.close();
    }
  }

  /// [lade], aber nach einem vorübergehenden Fehler ([voruebergehend])
  /// noch einmal – nach den Wartezeiten in [abstaende], und an der Stelle,
  /// die der Server schon hat.
  ///
  /// **Warum.** Ein Import von 55 Fotos einer SD-Karte endete mit „41 kamen
  /// nicht herein“ (#335): Nach dem 14. Foto scheiterten alle übrigen
  /// innerhalb einer Sekunde, ohne dass der Server eines davon sah. Ein
  /// Proxy, der kurz abweist, oder eine Leitung, die kurz weg ist, darf so
  /// nicht den Rest eines Imports kosten. Mit leeren [abstaende] gibt es
  /// genau einen Versuch.
  Future<Map<String, String>> ladeBeharrlich(
    File datei,
    String pfad,
    Map<String, String> metadaten, {
    List<Duration> abstaende = wiederholungsabstaende,
    Future<void> Function(Duration)? warte,
  }) async {
    String? ort;
    for (var versuch = 0; ; versuch++) {
      try {
        return await lade(
          datei,
          pfad,
          metadaten,
          fortsetzen: ort,
          angelegt: (o) => ort = o,
        );
      } on Object catch (e) {
        if (!voruebergehend(e) || versuch >= abstaende.length) rethrow;
        await (warte ?? Future<void>.delayed)(wartezeit(e, abstaende[versuch]));
      }
    }
  }

  /// Wie lange vor dem nächsten Versuch nach [fehler] zu warten ist: der
  /// eigene [abstand], aber nie kürzer, als der Server mit `Retry-After`
  /// verlangt (429, 503). Wer früher wiederkommt, wird nur wieder
  /// abgewiesen.
  static Duration wartezeit(Object fehler, Duration abstand) {
    final verlangt = fehler is Serverfehler ? fehler.erneutNach : null;
    return verlangt != null && verlangt > abstand ? verlangt : abstand;
  }

  /// Wie lange [ladeBeharrlich] vor dem ersten, zweiten … neuen Versuch
  /// wartet: zusammen gut eine Minute.
  static const wiederholungsabstaende = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 20),
    Duration(seconds: 30),
  ];

  /// Ob ein neuer Versuch mit derselben Datei Aussicht hat: keine
  /// Verbindung, Zeitüberschreitung, zu viele Anfragen, oder der Server
  /// (bzw. ein Proxy davor) ist gerade nicht bereit. Alles andere – eine
  /// abgelehnte Datei, ein fehlendes Recht – scheitert beim zweiten Mal
  /// genauso.
  static bool voruebergehend(Object fehler) =>
      fehler is KeineVerbindung ||
      (fehler is Serverfehler &&
          const {408, 425, 429, 500, 502, 503, 504}.contains(fehler.status));

  /// Verwirft den angefangenen Upload an [ort] (tus `DELETE`): Einer, der
  /// nie zu Ende kommt, läge sonst bis zu seiner Frist am Server und zählte
  /// dort mit seiner angekündigten Länge zur Grenze des Kontos. `true`,
  /// wenn er weg ist (auch, wenn der Server ihn nicht mehr kannte). Wirft
  /// nicht: Was liegen bleibt, räumt der Server nach der Frist selbst ab.
  Future<bool> verwirf(String ort) async {
    try {
      final r = await verbindung.anfrage(
        'DELETE',
        ort,
        kopf: _tus,
        zeitlimit: const Duration(seconds: 30),
      );
      return const {204, 404, 410}.contains(r.statusCode);
    } on Object {
      return false;
    }
  }

  /// Das Ergebnis eines vollständig angekommenen Uploads aus seinem Stand
  /// (`GET`), in der Form der Kopfzeilen der letzten Antwort. Wartet kurz,
  /// falls der Server noch importiert.
  Future<Map<String, String>> _ergebnis(String ort) async {
    for (var i = 0; i < 60; i++) {
      final s = await verbindung.anfrage('GET', ort);
      if (s.statusCode != 200) {
        throw Serverfehler.aus(s.statusCode, s.body, s.headers);
      }
      final j = jsonDecode(s.body);
      final e = j is Map ? j['ergebnis'] : null;
      if (e is Map && e['ausgang'] is String) {
        return {
          'pv-ausgang': e['ausgang']! as String,
          if (e['aufnahme'] is String) 'pv-aufnahme': e['aufnahme']! as String,
          if (e['fehler'] is String)
            'pv-fehler': Uri.encodeComponent(e['fehler']! as String),
        };
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    throw _KeinErgebnis(TimeoutException('tus', const Duration(minutes: 1)));
  }
}

/// Der Upload ist angekommen, aber ein Ergebnis kam in der Wartezeit nicht.
class _KeinErgebnis extends KeineVerbindung {
  _KeinErgebnis(super.grund);
}

/// [TusHochladen.lade] hat auf Wunsch aufgehört; der Upload lässt sich mit
/// seinem Ort fortsetzen.
class Abgebrochen implements Exception {
  const Abgebrochen();

  @override
  String toString() => 'Abgebrochen';
}
