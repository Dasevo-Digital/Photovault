import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'heimnetz.dart';

/// Der Server ist nicht zu erreichen – das Gerät arbeitet offline weiter.
class KeineVerbindung implements Exception {
  KeineVerbindung(this.grund);
  final Object grund;
  @override
  String toString() => 'KeineVerbindung($grund)';
}

/// Der Server hat geantwortet, aber abgelehnt.
class Serverfehler implements Exception {
  Serverfehler(this.status, this.text, {this.erneutNach});

  /// Mit der Wartezeit aus `Retry-After` in [kopf], falls er sie nennt.
  Serverfehler.aus(int status, String text, Map<String, String> kopf)
    : this(status, text, erneutNach: erneutNachAus(kopf));

  final int status;
  final String text;

  /// Wann ein neuer Versuch frühestens Sinn hat – aus `Retry-After` einer
  /// Antwort 429 oder 503; `null`, wenn der Server es nicht sagt.
  final Duration? erneutNach;

  /// Das Token gilt nicht mehr (abgemeldet, abgelaufen).
  bool get abgemeldet => status == 401;

  @override
  String toString() => 'Serverfehler($status): $text';
}

/// Der Server hat keinen Platz für die Kopie der Bibliothek, die ein neues
/// Gerät holt (507 `pv_abzug_kein_platz`, #736). Ein neuer Versuch hilft
/// erst, wenn dort Platz geschaffen ist.
class AbzugOhnePlatz implements Exception {
  const AbzugOhnePlatz({this.noetig});

  /// Wie viele Bytes die Kopie braucht, wenn der Server es sagt.
  final int? noetig;

  /// Aus der Antwort des Servers, sonst `null`.
  static AbzugOhnePlatz? aus(Object fehler) {
    if (fehler is! Serverfehler || fehler.status != 507) return null;
    try {
      final j = jsonDecode(fehler.text);
      if (j is! Map || j['kennung'] != 'pv_abzug_kein_platz') return null;
      final n = j['noetig'];
      return AbzugOhnePlatz(noetig: n is int ? n : null);
    } on FormatException {
      return null;
    }
  }

  @override
  String toString() => 'AbzugOhnePlatz($noetig)';
}

/// Die Wartezeit aus `Retry-After` (Sekunden oder ein HTTP-Datum);
/// `null`, wenn der Kopf fehlt oder sich nicht lesen lässt.
Duration? erneutNachAus(Map<String, String> kopf) {
  final w = kopf['retry-after']?.trim();
  if (w == null || w.isEmpty) return null;
  final sekunden = int.tryParse(w);
  if (sekunden != null) {
    return sekunden < 0 ? null : Duration(seconds: sekunden);
  }
  try {
    final bis = HttpDate.parse(w).difference(DateTime.now());
    return bis.isNegative ? Duration.zero : bis;
  } on HttpException {
    return null;
  } on FormatException {
    return null;
  }
}

/// [text] als JSON, oder `null`, wenn es keins ist.
Object? jsonOderNull(String text) {
  try {
    return jsonDecode(text);
  } on FormatException {
    return null;
  }
}

/// Eine angemeldete Verbindung zu einem Photo Vault Server.
class Serververbindung {
  Serververbindung(
    this.basis,
    this.token, {
    http.Client? client,
    this.downloadStille = const Duration(seconds: 60),
    this.clientFassung,
    this.heimnetz,
  }) : _http =
           heimnetz?.umleitung(basis, client ?? http.Client()) ??
           client ??
           http.Client();

  /// z. B. `https://fotos.example.de/`
  final Uri basis;

  /// Im Heimnetz gehen die Anfragen an die Heimadresse des Servers (#699);
  /// `null`: immer an [basis]. [adresse] bleibt die von aussen.
  final Heimnetz? heimnetz;
  final String token;
  String? clientFassung;
  final http.Client _http;

  Map<String, String> get _kopf => {'authorization': 'Bearer $token'};

  Uri adresse(String pfad, [Map<String, String>? parameter]) {
    final b = basis.path.endsWith('/')
        ? basis
        : basis.replace(path: '${basis.path}/');
    final ziel = b.resolve(pfad.startsWith('/') ? pfad.substring(1) : pfad);
    return parameter == null ? ziel : ziel.replace(queryParameters: parameter);
  }

  /// Die ganze Anfrage, auch ihr Antwortinhalt, endet nach [zeitlimit]
  /// (#391). Bis 3.67.2 galt die Frist an mehreren Stellen nur bis zu den
  /// Kopfzeilen: Ein danach stockender Inhalt hielt Anfrage, Verbindung und
  /// Warteschlange unbegrenzt fest. Nach Ablauf wird die Anfrage selbst
  /// abgebrochen ([lauf] bekommt den Auslöser für `abortTrigger`), nicht nur
  /// das Warten auf sie; ein Client, der das nicht kann, wird zusätzlich nicht
  /// länger abgewartet. Fehler der Verbindung werden zu [KeineVerbindung].
  Future<T> _mitFrist<T>(
    Duration zeitlimit,
    Future<T> Function(Future<void> abbruch) lauf,
  ) async {
    final abbruch = Completer<void>();
    final uhr = Timer(zeitlimit, () {
      if (!abbruch.isCompleted) abbruch.complete();
    });
    try {
      return await lauf(abbruch.future).timeout(zeitlimit);
    } on SocketException catch (e) {
      throw KeineVerbindung(e);
    } on TimeoutException catch (e) {
      throw KeineVerbindung(e);
    } on http.ClientException catch (e) {
      throw KeineVerbindung(e);
    } finally {
      uhr.cancel();
    }
  }

  /// Mit [abbruch] endet die Anfrage, sobald er eintritt – mit
  /// [KeineVerbindung], wie eine abgerissene Leitung.
  Future<Map<String, Object?>> hole(
    String pfad, {
    Map<String, String>? parameter,
    Duration zeitlimit = const Duration(seconds: 30),
    Future<void>? abbruch,
  }) => _json(zeitlimit, (frist) async {
    final r = http.AbortableRequest(
      'GET',
      adresse(pfad, parameter),
      abortTrigger: abbruch == null ? frist : Future.any([frist, abbruch]),
    )..headers.addAll(_kopf);
    return http.Response.fromStream(await _http.send(r));
  });

  Future<Map<String, Object?>> schicke(
    String pfad,
    Object? inhalt, {
    Duration zeitlimit = const Duration(seconds: 60),
  }) => _json(zeitlimit, (frist) async {
    final r = http.AbortableRequest('POST', adresse(pfad), abortTrigger: frist)
      ..headers.addAll({..._kopf, 'content-type': 'application/json'})
      ..body = jsonEncode(inhalt);
    return http.Response.fromStream(await _http.send(r));
  });

  Future<Map<String, Object?>> _json(
    Duration zeitlimit,
    Future<http.Response> Function(Future<void> abbruch) anfrage,
  ) async {
    final r = await _mitFrist(zeitlimit, anfrage);
    if (r.statusCode >= 300) {
      throw Serverfehler.aus(r.statusCode, r.body, r.headers);
    }
    // Keine FormatException nach oben: Eine Antwort, die kein JSON ist
    // (ein Proxy, ein fremder Dienst), ist ein Fehler des Servers. Die
    // Aufrufer fangen Serverfehler und KeineVerbindung – eine
    // FormatException liess etwa das Fenster „Lade 1 von 1 hoch …“ beim
    // Beitragen offen stehen (SIC-196).
    final text = utf8.decode(r.bodyBytes, allowMalformed: true);
    final j = jsonOderNull(text);
    if (j == null && text.trim() != 'null') {
      throw Serverfehler(r.statusCode, r.body);
    }
    return j is Map ? j.cast<String, Object?>() : {'wert': j};
  }

  /// Eine Anfrage ohne JSON (tus): Fehler der Verbindung werden zu
  /// [KeineVerbindung], die Antwort kommt, wie sie ist.
  Future<http.Response> anfrage(
    String methode,
    String pfad, {
    Map<String, String> kopf = const {},
    List<int>? inhalt,
    Duration zeitlimit = const Duration(minutes: 5),
  }) => _mitFrist(zeitlimit, (frist) async {
    final r = http.AbortableRequest(methode, adresse(pfad), abortTrigger: frist)
      ..headers.addAll({..._kopf, ...kopf});
    if (inhalt != null) r.bodyBytes = inhalt;
    return http.Response.fromStream(await _http.send(r));
  });

  /// Ein Stück eines Uploads (tus `PATCH`, #708): [inhalt] geht als Strom,
  /// und die Frist hängt am Fortschritt statt an der Gesamtdauer. Geht
  /// länger als [stille] nichts mehr hinaus, bricht die Anfrage ab; ist der
  /// ganze Körper unterwegs, hat der Server noch [antwortFrist] für seine
  /// Antwort (beim letzten Stück samt Import). Mit der festen Frist von
  /// [anfrage] kam unter rund 0,9 Mbit/s kein Stück von 32 MB mehr durch.
  ///
  /// [gesendet] bekommt, wie viele Bytes des Körpers schon hinausgingen
  /// (bis auf den Puffer des Systems). Fehler der Verbindung und der Abbruch
  /// werden zu [KeineVerbindung].
  Future<http.Response> sendeStueck(
    String methode,
    String pfad, {
    required Uint8List inhalt,
    Map<String, String> kopf = const {},
    void Function(int gesendet)? gesendet,
    Duration stille = const Duration(minutes: 2),
    Duration antwortFrist = const Duration(minutes: 5),
  }) async {
    final abbruch = Completer<void>();
    void brichAb() {
      if (!abbruch.isCompleted) abbruch.complete();
    }

    var uhr = Timer(stille, brichAb);
    void stelle(Duration frist) {
      uhr.cancel();
      uhr = Timer(frist, brichAb);
    }

    const teil = 64 * 1024;
    Iterable<Uint8List> teile() sync* {
      for (var i = 0; i < inhalt.length; i += teil) {
        final ende = i + teil < inhalt.length ? i + teil : inhalt.length;
        yield Uint8List.sublistView(inhalt, i, ende);
      }
    }

    Future<http.Response> senden() async {
      final r =
          http.AbortableStreamedRequest(
              methode,
              adresse(pfad),
              abortTrigger: abbruch.future,
            )
            ..headers.addAll({..._kopf, ...kopf})
            ..contentLength = inhalt.length;
      var unterwegs = 0;
      unawaited(
        Stream.fromIterable(teile())
            .map<List<int>>((t) {
              unterwegs += t.length;
              stelle(unterwegs >= inhalt.length ? antwortFrist : stille);
              gesendet?.call(unterwegs);
              return t;
            })
            .pipe(r.sink)
            .catchError((Object e) => r.sink.addError(e)),
      );
      final antwort = await _http.send(r);
      stelle(antwortFrist);
      return http.Response.fromStream(antwort);
    }

    try {
      // Ein Client, der nicht abbrechen kann, wird nach der Frist
      // zumindest nicht länger abgewartet.
      return await Future.any([
        senden(),
        abbruch.future.then<http.Response>(
          (_) => throw TimeoutException('Upload stockt', stille),
        ),
      ]);
    } on SocketException catch (e) {
      brichAb();
      throw KeineVerbindung(e);
    } on TimeoutException catch (e) {
      throw KeineVerbindung(e);
    } on http.ClientException catch (e) {
      brichAb();
      throw KeineVerbindung(e);
    } finally {
      uhr.cancel();
    }
  }

  /// Wie lange ein Download ohne neue Bytes sein darf, ehe er als
  /// abgerissen gilt. Eine Gesamtfrist passte nicht: Ein grosses Video
  /// braucht über eine langsame Leitung lange, solange etwas kommt.
  final Duration downloadStille;

  /// Lädt [pfad] nach [ziel] – erst in eine Zwischendatei, dann an ihren
  /// Platz, damit nie eine halbe Datei als ganze dasteht. Stockt der Inhalt
  /// länger als [downloadStille], bricht der Download ab und lässt nichts
  /// liegen (#391); ein neuer Versuch holt die Datei von vorn.
  ///
  /// [fortschritt] bekommt die empfangenen Bytes und, wenn der Server sie
  /// nennt, die gesamten. Kommen weniger an, als der Server angekündigt
  /// hat, ist das ein Abbruch ([KeineVerbindung]) und keine fertige Datei.
  Future<void> ladeHerunter(
    String pfad,
    File ziel, {
    void Function(int erhalten, int? gesamt)? fortschritt,
  }) async {
    final abbruch = Completer<void>();
    void brichAb() {
      if (!abbruch.isCompleted) abbruch.complete();
    }

    await ziel.parent.create(recursive: true);
    // Auch bis zu den Kopfzeilen bricht die Frist die Anfrage selbst ab
    // (#395): Ein blosses `timeout` gab nur das Warten auf, und kam die
    // Antwort gleich danach, hörte ihr niemand mehr zu – die Verbindung
    // blieb belegt, bis der Server sie schloss.
    final wache = Timer(downloadStille, brichAb);
    final http.StreamedResponse r;
    try {
      r = await _http.send(
        http.AbortableRequest(
          'GET',
          adresse(pfad),
          abortTrigger: abbruch.future,
        )..headers.addAll(_kopf),
      );
    } on SocketException catch (e) {
      brichAb();
      throw KeineVerbindung(e);
    } on http.ClientException catch (e) {
      // Auch der Abbruch durch die Frist.
      throw KeineVerbindung(e);
    } finally {
      wache.cancel();
    }
    final inhalt = r.stream.timeout(
      downloadStille,
      onTimeout: (sink) {
        brichAb();
        sink
          ..addError(TimeoutException('Download stockt', downloadStille))
          ..close();
      },
    );
    if (r.statusCode != 200) {
      final String text;
      try {
        text = await http.ByteStream(inhalt).bytesToString();
      } on Object catch (e) {
        throw KeineVerbindung(e);
      }
      throw Serverfehler(r.statusCode, text);
    }
    final teil = File('${ziel.path}.teil');
    final aus = teil.openWrite();
    final gesamt = r.contentLength;
    var erhalten = 0;
    try {
      // Über addStream wie zuvor pipe: Die Platte bremst das Netz, statt
      // dass 100 MB im Speicher auf das Schreiben warten.
      await aus.addStream(
        inhalt.map((stueck) {
          erhalten += stueck.length;
          fortschritt?.call(erhalten, gesamt);
          return stueck;
        }),
      );
      await aus.close();
      if (gesamt != null && erhalten != gesamt) {
        throw StateError('unvollständig: $erhalten von $gesamt Bytes');
      }
    } catch (e) {
      try {
        await aus.close();
      } on Object {
        // Schon geschlossen oder nicht zu schliessen; gemeldet wird der
        // Abbruch.
      }
      brichAb();
      try {
        if (await teil.exists()) await teil.delete();
      } on FileSystemException {
        // Unter Windows womöglich noch offen; der nächste Versuch
        // überschreibt sie. Gemeldet wird der Abbruch, nicht das.
      }
      throw KeineVerbindung(e);
    }
    await teil.rename(ziel.path);
  }

  /// Legt [datei] auf dem Server unter [pfad] ab (`PUT`), als Ganzes –
  /// für abgeleitete Dateien, die klein genug sind, dass ein Abbruch nur
  /// einen neuen Versuch kostet. Die Frist gilt bis zur ganzen Antwort.
  Future<void> legeAb(String pfad, File datei) async {
    final (status, text) = await _mitFrist(const Duration(minutes: 5), (
      frist,
    ) async {
      final anfrage =
          http.AbortableStreamedRequest(
              'PUT',
              adresse(pfad),
              abortTrigger: frist,
            )
            ..headers.addAll(_kopf)
            ..headers['content-type'] = 'application/octet-stream'
            ..contentLength = await datei.length();
      unawaited(
        datei.openRead().pipe(anfrage.sink).catchError((Object e) {
          anfrage.sink.addError(e);
        }),
      );
      final r = await _http.send(anfrage);
      return (r.statusCode, await r.stream.bytesToString());
    });
    if (status != 204) throw Serverfehler(status, text);
  }

  /// Schickt [datei] als Körper an [pfad] (`POST`), Stück für Stück statt
  /// im Speicher – für Fotos und Videos in ein Album, das ein anderes
  /// Konto teilt (#105). [fortschritt] bekommt gesendete und gesamte
  /// Bytes. Die Antwort ist JSON wie bei [schicke].
  Future<Map<String, Object?>> schickeDatei(
    String pfad,
    File datei, {
    Map<String, String>? parameter,
    void Function(int gesendet, int gesamt)? fortschritt,
    Duration? zeitlimit,
  }) async {
    final gesamt = await datei.length();
    // Seit die Frist die Anfrage selbst abbricht (#391), muss sie für das
    // ganze Hochladen reichen: eine halbe Stunde und dazu, was die Datei
    // mit 1 Mbit/s braucht. Ein Video von 1 GB über einen langsamen Upload
    // käme sonst nie an (#395).
    zeitlimit ??=
        const Duration(minutes: 30) + Duration(seconds: gesamt ~/ 125000);
    return _json(zeitlimit, (frist) async {
      final anfrage =
          http.AbortableStreamedRequest(
              'POST',
              adresse(pfad, parameter),
              abortTrigger: frist,
            )
            ..headers.addAll(_kopf)
            ..headers['content-type'] = 'application/octet-stream'
            ..contentLength = gesamt;
      var gesendet = 0;
      unawaited(
        datei
            .openRead()
            .map((stueck) {
              gesendet += stueck.length;
              fortschritt?.call(gesendet, gesamt);
              return stueck;
            })
            .pipe(anfrage.sink)
            .catchError((Object e) => anfrage.sink.addError(e)),
      );
      return http.Response.fromStream(await _http.send(anfrage));
    });
  }

  void schliesse() => _http.close();
}
