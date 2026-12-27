import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import 'verbindung.dart';

/// Wo ein Gerät den Server im Heimnetz erreicht (#699): seine Adresse dort
/// und der Fingerabdruck seines Zertifikats.
///
/// Der Server meldet beides über `GET /api/v1/heimnetz` – das Gerät lernt
/// es also über die Adresse von aussen, deren Zertifikat eine
/// Zertifizierungsstelle beglaubigt. Im Heimnetz zeigt er dann ein selbst
/// ausgestelltes Zertifikat; gilt es nur mit genau diesem Fingerabdruck,
/// kann sich kein anderes Gerät unter derselben Adresse als er ausgeben.
/// Ein fremdes WLAN hat oft denselben privaten Adressbereich wie das
/// eigene: Dort scheitert schon der Handschlag, bevor eine Anfrage – und
/// mit ihr das Token – hinausgeht.
class Heimadresse {
  const Heimadresse(this.adresse, this.fingerabdruck);

  /// Immer `https` und mit `/` am Ende, z. B. `https://nas.example:8791/`.
  final Uri adresse;

  /// SHA-256 des Zertifikats (DER), 64 Zeichen hexadezimal, klein.
  final String fingerabdruck;

  /// Was der Server meldet, oder `null`, wenn er keine meldet oder die
  /// Angabe nicht taugt: Ohne TLS oder ohne Fingerabdruck gibt es keinen
  /// Weg übers Heimnetz.
  static Heimadresse? ausJson(Object? j) {
    if (j is! Map) return null;
    final a = j['adresse'];
    final f = j['fingerabdruck'];
    if (a is! String || f is! String) return null;
    final u = Uri.tryParse(a.trim());
    if (u == null || u.scheme != 'https' || u.host.isEmpty) return null;
    final abdruck = f.trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(abdruck)) return null;
    return Heimadresse(
      u.replace(
        path: u.path.endsWith('/') ? u.path : '${u.path}/',
        query: null,
        fragment: null,
      ),
      abdruck,
    );
  }

  Map<String, Object?> alsJson() => {
    'adresse': '$adresse',
    'fingerabdruck': fingerabdruck,
  };

  @override
  bool operator ==(Object other) =>
      other is Heimadresse &&
      other.adresse == adresse &&
      other.fingerabdruck == fingerabdruck;

  @override
  int get hashCode => Object.hash(adresse, fingerabdruck);

  @override
  String toString() => 'Heimadresse($adresse)';
}

/// SHA-256 eines Zertifikats in DER, wie [Heimadresse.fingerabdruck].
String fingerabdruckVon(List<int> der) => sha256.convert(der).toString();

/// Ob ein Zertifikat ([der]), das [host]:[port] im Handschlag zeigt, das
/// des Servers unter [heim] ist.
bool zertifikatPasst(Heimadresse heim, List<int> der, String host, int port) =>
    host.toLowerCase() == heim.adresse.host.toLowerCase() &&
    port == heim.adresse.port &&
    fingerabdruckVon(der) == heim.fingerabdruck;

/// Ein Client, der nur mit dem Server unter [heim] spricht: ohne die
/// Zertifizierungsstellen des Systems, ohne Proxy, und nur mit dem
/// Zertifikat, dessen Fingerabdruck die App gelernt hat.
http.Client gepinnterClient(Heimadresse heim) {
  final c = HttpClient(context: SecurityContext(withTrustedRoots: false))
    // Im Heimnetz steht die Verbindung in einem Augenblick. Nach einem
    // Wechsel ins Mobilnetz hinge ein Verbindungsaufbau zu einer privaten
    // Adresse sonst bis zur Frist des Systems.
    ..connectionTimeout = const Duration(seconds: 3)
    ..badCertificateCallback = (zertifikat, host, port) =>
        zertifikatPasst(heim, zertifikat.der, host, port);
  c.findProxy = (_) => 'DIRECT';
  return IOClient(c);
}

/// Wählt für die Verbindungen eines Geräts zwischen der Heimadresse des
/// Servers und seiner Adresse von aussen (#699).
///
/// **Ohne WLAN-Namen.** Der bräuchte unter iOS das Recht auf den Standort
/// und erkennt ein Netz nicht verlässlich. Stattdessen probiert das Gerät
/// bei jedem Netzwechsel, vor jedem Lauf der Sicherung und, wenn die
/// Adresse von aussen nicht antwortet, die Heimadresse mit kurzer [frist]
/// (ohne Token, `GET /api/v1/zustand`). Antwortet dort der Server mit dem
/// gelernten Zertifikat, gehen die Anfragen dorthin, sonst nach aussen.
/// Scheitert eine Anfrage an die Heimadresse, gilt sie nicht mehr, bis die
/// nächste Prüfung gelingt.
///
/// Umgeleitet wird in [umleitung], unter der [Serververbindung]: Ihre
/// Adresse ([Serververbindung.adresse]) bleibt die von aussen. Was ein
/// Spieler oder die Karte selbst lädt, geht weiter dorthin – sie kennen das
/// Zertifikat im Heimnetz nicht.
class Heimnetz {
  Heimnetz([
    Heimadresse? heim,
    this.frist = const Duration(seconds: 1),
    this.ruhe = const Duration(seconds: 30),
    http.Client Function(Heimadresse heim)? client,
  ]) : _heim = heim,
       _neuerClient = client ?? gepinnterClient;

  /// So lange darf die Prüfung der Heimadresse dauern.
  final Duration frist;

  /// So lange nach einer Prüfung gibt es keine weitere von selbst – nur
  /// [pruefe] prüft sofort.
  final Duration ruhe;

  final http.Client Function(Heimadresse heim) _neuerClient;

  Heimadresse? _heim;
  http.Client? _client;
  var _aktiv = false;
  Future<bool>? _laufend;
  Stopwatch? _seitPruefung;
  final _wechsel = StreamController<bool>.broadcast(sync: true);
  var _geschlossen = false;

  /// Was der Server zuletzt über sein Heimnetz gemeldet hat; `null`: nichts.
  Heimadresse? get heim => _heim;

  /// Ob die Anfragen gerade über die Heimadresse gehen.
  bool get imHeimnetz => _aktiv && _heim != null;

  /// Meldet jeden Wechsel von [imHeimnetz].
  Stream<bool> get wechsel => _wechsel.stream;

  /// Setzt, was der Server meldet. Eine neue Adresse oder ein neues
  /// Zertifikat gilt erst nach einer neuen Prüfung, die gleich beginnt.
  void setze(Heimadresse? heim) {
    if (heim == _heim) return;
    _heim = heim;
    _client?.close();
    _client = null;
    _setzeAktiv(false);
    _seitPruefung = null;
    if (heim != null) unawaited(pruefe());
  }

  /// Fragt den Server über [s] nach seiner Heimadresse
  /// (`GET /api/v1/heimnetz`) und übernimmt sie mit [setze]. `true`, wenn
  /// sie sich geändert hat – dann gehört sie in die `Verbindungsdatei`.
  ///
  /// Nur über eine Adresse mit TLS: Über reines HTTP könnte die Antwort
  /// von jedem im selben Netz stammen. Ein älterer Server (404) meldet
  /// keine; Fehler der Verbindung gehen nach oben, und es bleibt, was war.
  Future<bool> lerne(Serververbindung s) async {
    if (s.basis.scheme != 'https') return false;
    Heimadresse? neu;
    try {
      neu = Heimadresse.ausJson(
        await s.hole('api/v1/heimnetz', zeitlimit: const Duration(seconds: 15)),
      );
    } on Serverfehler catch (e) {
      if (e.status != 404) rethrow;
    }
    if (neu == _heim) return false;
    setze(neu);
    return true;
  }

  /// Probiert die Heimadresse – bei einem Netzwechsel, vor einem Lauf.
  /// Läuft schon eine Prüfung derselben Adresse, gilt deren Ergebnis.
  Future<bool> pruefe() {
    final h = _heim;
    if (_laufend case final f? when identical(_laufendFuer, h)) return f;
    _laufendFuer = h;
    final f = _pruefe(h).catchError((Object _) => false);
    _laufend = f;
    unawaited(
      f.whenComplete(() {
        if (identical(_laufend, f)) _laufend = null;
      }),
    );
    return f;
  }

  Heimadresse? _laufendFuer;

  Future<bool> _pruefe(Heimadresse? h) async {
    if (h == null || _geschlossen) {
      _setzeAktiv(false);
      return false;
    }
    _seitPruefung = Stopwatch()..start();
    final ok = await _antwortet(h);
    // Inzwischen eine andere Adresse: Diese Prüfung sagt über sie nichts.
    if (!identical(h, _heim)) return imHeimnetz;
    _setzeAktiv(ok);
    return ok;
  }

  Future<bool> _antwortet(Heimadresse h) async {
    final abbruch = Completer<void>();
    final uhr = Timer(frist, () {
      if (!abbruch.isCompleted) abbruch.complete();
    });
    try {
      final r = await _gepinnt(h)
          .send(
            http.AbortableRequest(
              'GET',
              h.adresse.resolve('api/v1/zustand'),
              abortTrigger: abbruch.future,
            ),
          )
          .timeout(frist);
      await r.stream.drain<void>().timeout(frist);
      return r.statusCode == 200;
    } on Object {
      return false;
    } finally {
      uhr.cancel();
    }
  }

  http.Client _gepinnt(Heimadresse h) => _client ??= _neuerClient(h);

  void _setzeAktiv(bool an) {
    if (_aktiv == an) return;
    _aktiv = an;
    if (!_geschlossen) _wechsel.add(imHeimnetz);
  }

  /// Prüft von selbst, wenn die letzte Prüfung länger als [ruhe] her ist.
  void _bald() {
    if (_heim == null || _laufend != null || _geschlossen) return;
    final seit = _seitPruefung;
    if (seit != null && seit.elapsed < ruhe) return;
    unawaited(pruefe());
  }

  /// Eine Anfrage an die Heimadresse ist gescheitert.
  void _verloren() {
    _setzeAktiv(false);
    _bald();
  }

  /// Die Adresse von aussen antwortet nicht – vielleicht ist zu Hause
  /// das Internet weg, der Server im Heimnetz aber da.
  void _aussenGescheitert() {
    if (!_aktiv) _bald();
  }

  /// Leitet die Anfragen, die [innen] an [aussen] schicken würde, im
  /// Heimnetz an die Heimadresse um (siehe oben). [innen] schliesst mit
  /// dem zurückgegebenen Client; die Heimadresse gehört allen.
  http.Client umleitung(Uri aussen, http.Client innen) =>
      _Umleitung(this, _mitSchraegstrich(aussen), innen);

  /// Wohin eine Anfrage an [url] (unter [aussen]) gerade gehen soll:
  /// `null` heisst wie sie ist.
  ({http.Client client, Uri url})? _ziel(Uri aussen, Uri url) {
    final h = _heim;
    if (!_aktiv || h == null || _geschlossen) return null;
    if (url.scheme != aussen.scheme ||
        url.host != aussen.host ||
        url.port != aussen.port ||
        !url.path.startsWith(aussen.path)) {
      return null;
    }
    final rest = url.path.substring(aussen.path.length);
    final ziel = Uri.parse(
      '${h.adresse}$rest${url.hasQuery ? '?${url.query}' : ''}',
    );
    return (client: _gepinnt(h), url: ziel);
  }

  void schliesse() {
    _geschlossen = true;
    _client?.close();
    _client = null;
    _aktiv = false;
    unawaited(_wechsel.close());
  }

  static Uri _mitSchraegstrich(Uri u) =>
      u.path.endsWith('/') ? u : u.replace(path: '${u.path}/');
}

/// Siehe [Heimnetz.umleitung].
class _Umleitung extends http.BaseClient {
  _Umleitung(this._netz, this._aussen, this._innen);

  final Heimnetz _netz;
  final Uri _aussen;
  final http.Client _innen;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest anfrage) async {
    final ziel = _netz._ziel(_aussen, anfrage.url);
    if (ziel == null) {
      try {
        return await _innen.send(anfrage);
      } on http.RequestAbortedException {
        rethrow;
      } on Exception catch (e) {
        if (e is SocketException || e is http.ClientException) {
          _netz._aussenGescheitert();
        }
        rethrow;
      }
    }
    try {
      return await ziel.client.send(_umgelenkt(anfrage, ziel.url));
    } on http.RequestAbortedException {
      // Abgebrochen hat der Aufrufer oder seine Frist; über die Adresse
      // sagt das nichts.
      rethrow;
    } on Exception catch (e) {
      _netz._verloren();
      // Ein abgelehnter Handschlag kommt als TlsException, nicht als
      // ClientException – für die Verbindung ist er wie keine Leitung.
      if (e is http.ClientException) rethrow;
      throw http.ClientException('$e', ziel.url);
    }
  }

  /// [anfrage] unter [url], mit allem, was sie trägt.
  static http.BaseRequest _umgelenkt(http.BaseRequest anfrage, Uri url) {
    final neu =
        http.AbortableStreamedRequest(
            anfrage.method,
            url,
            abortTrigger: anfrage is http.Abortable
                ? anfrage.abortTrigger
                : null,
          )
          ..headers.addAll(anfrage.headers)
          ..followRedirects = anfrage.followRedirects
          ..maxRedirects = anfrage.maxRedirects
          ..persistentConnection = anfrage.persistentConnection
          ..contentLength = anfrage.contentLength;
    unawaited(
      anfrage.finalize().pipe(neu.sink).catchError((Object e) {
        neu.sink.addError(e);
      }),
    );
    return neu;
  }

  @override
  void close() => _innen.close();
}
