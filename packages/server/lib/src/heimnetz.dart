import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:kern/abgleich/serveradresse.dart' show imEigenenNetz;
import 'package:pointycastle/export.dart';
import 'package:shelf/shelf.dart';

/// Der Weg übers Heimnetz (#699): Geräte, die den Server sonst von aussen
/// über den Reverse Proxy erreichen, sprechen zu Hause direkt mit ihm.
///
/// Dafür lauscht der Server zusätzlich auf einem eigenen Port mit TLS, mit
/// einem selbst ausgestellten Zertifikat ([Heimnetzzertifikat]). Unter
/// welcher [adresse] die Geräte ihn dort finden, steht in
/// `PV_HEIMADRESSE`; er meldet sie samt dem Fingerabdruck des Zertifikats
/// angemeldeten Geräten (`GET /api/v1/heimnetz`) – über die Adresse von
/// aussen, deren Zertifikat eine Zertifizierungsstelle beglaubigt. Ein
/// Gerät schickt sein Token dann nur an den, der genau dieses Zertifikat
/// zeigt (siehe `Heimnetz` im Kern).
class Heimnetzweg {
  Heimnetzweg({required this.adresse, required this.zertifikat});

  /// z. B. `https://nas.example:8791/`
  final Uri adresse;
  final Heimnetzzertifikat zertifikat;

  Map<String, Object?> alsJson() => {
    'adresse': '$adresse',
    'fingerabdruck': zertifikat.fingerabdruck,
  };
}

/// Der Port fürs Heimnetz nimmt nur Verbindungen aus dem eigenen Netz an:
/// von einer privaten Adresse, Loopback oder Link-Local; von aussen ist
/// der Weg über den Reverse Proxy.
///
/// Auf die Quelladresse allein ist dabei kein Verlass: Leitet Docker den
/// Port über `docker-proxy` weiter (IPv6, Docker Desktop, rootless), sieht
/// der Server jede Verbindung vom Gateway des Netzes, auch eine von
/// aussen. Deshalb gilt an diesem Port zweierlei (#699):
/// - Köpfe eines Proxys (`X-Forwarded-For`, `Forwarded`, `X-Real-IP`, …)
///   fallen weg. Davor steht nie ein Proxy, und ein Gerät im Netz könnte
///   sich sonst mit `PV_PROXY=privat` jede Adresse geben – an der Bremse
///   für Anmeldeversuche vorbei.
/// - Was der Server nur dem Heimnetz erlaubt (das erste Konto einrichten,
///   die Gesundheit ohne Anmeldung), gibt es hier nie; die Anfrage trägt
///   dafür [heimnetzportKennung] ([Absender.ausDemHeimnetz]). Die Geräte
///   brauchen das nicht: Sie kommen mit ihrem Token.
Middleware get nurAusDemHeimnetz =>
    (innerer) => (anfrage) {
      final info = anfrage.context['shelf.io.connection_info'];
      if (info is HttpConnectionInfo && imEigenenNetz(info.remoteAddress)) {
        return innerer(
          anfrage.change(
            headers: {for (final k in proxykoepfe) k: null},
            context: {heimnetzportKennung: true},
          ),
        );
      }
      return Response.forbidden(
        'Nur aus dem Heimnetz.',
        headers: {'content-type': 'text/plain; charset=utf-8'},
      );
    };

/// Steht im Kontext einer Anfrage, die über den Port fürs Heimnetz kam.
const heimnetzportKennung = 'pv.heimnetzport';

/// Was ein Proxy über den Absender sagt – am Port fürs Heimnetz ohne
/// Geltung.
const proxykoepfe = {
  'forwarded',
  'x-forwarded-for',
  'x-forwarded-host',
  'x-forwarded-proto',
  'x-forwarded-port',
  'x-real-ip',
};

/// Das selbst ausgestellte Zertifikat für den Port im Heimnetz: ECDSA mit
/// P-256 und SHA-256, ausgestellt auf den Host der Heimadresse.
///
/// Es liegt in `PV_DATEN/heimnetz.zertifikat`, nur für den Besitzer
/// lesbar. Der Server erneuert es von selbst, wenn sich der Host ändert
/// oder die Laufzeit zu Ende geht; die Geräte lernen den neuen
/// Fingerabdruck beim nächsten Kontakt von aussen. Bis dahin gehen ihre
/// Anfragen von aussen.
class Heimnetzzertifikat {
  Heimnetzzertifikat._(this.host, this.zertifikat, this.schluessel);

  /// Für wen es ausgestellt ist.
  final String host;

  /// Das Zertifikat in DER.
  final Uint8List zertifikat;

  /// Der private Schlüssel in DER (SEC 1).
  final Uint8List schluessel;

  /// So lange gilt ein neues. Mehr nimmt iOS für ein Zertifikat eines
  /// Servers nicht an (825 Tage).
  static const laufzeit = Duration(days: 800);

  /// So lange vor dem Ende erneuert der Server es.
  static const vorlauf = Duration(days: 30);

  String get fingerabdruck => sha256.convert(zertifikat).toString();

  /// Für `HttpServer.bindSecure` bzw. `shelf_io.serve`.
  SecurityContext get kontext => SecurityContext()
    ..useCertificateChainBytes(utf8.encode(_pem('CERTIFICATE', zertifikat)))
    ..usePrivateKeyBytes(utf8.encode(_pem('EC PRIVATE KEY', schluessel)));

  /// Bis wann es gilt, aus dem Zertifikat gelesen.
  DateTime get bis => _gueltigBis;
  late final DateTime _gueltigBis = _liesBis(zertifikat);

  /// Ein neues Paar aus Schlüssel und Zertifikat für [host] (Name oder
  /// IP-Adresse).
  static Heimnetzzertifikat erzeuge(String host, {DateTime? jetzt}) {
    final zufall = FortunaRandom()
      ..seed(
        KeyParameter(
          Uint8List.fromList(
            List.generate(32, (_) => Random.secure().nextInt(256)),
          ),
        ),
      );
    final kurve = ECDomainParameters('secp256r1');
    final paar =
        (ECKeyGenerator()..init(
              ParametersWithRandom(ECKeyGeneratorParameters(kurve), zufall),
            ))
            .generateKeyPair();
    final privat = paar.privateKey;
    final oeffentlich = paar.publicKey.Q!.getEncoded(false);

    final ab = (jetzt ?? DateTime.now()).toUtc().subtract(
      const Duration(days: 1),
    );
    final seriennummer = Uint8List.fromList(
      List.generate(16, (_) => Random.secure().nextInt(256)),
    )..[0] &= 0x7f;
    final name = _seq([
      _set([
        _seq([_oid(_oidName), _utf8('Photo Vault')]),
      ]),
    ]);
    final ip = InternetAddress.tryParse(host);
    final san = _seq([
      ip == null ? _tlv(0x82, ascii.encode(host)) : _tlv(0x87, ip.rawAddress),
    ]);
    final tbs = _seq([
      _tlv(0xa0, _ganz(BigInt.two)),
      _ganz(_alsZahl(seriennummer)),
      _seq([_oid(_oidEcdsaSha256)]),
      name,
      _seq([_zeit(ab), _zeit(ab.add(laufzeit))]),
      name,
      _seq([
        _seq([_oid(_oidEcSchluessel), _oid(_oidP256)]),
        _bits(oeffentlich),
      ]),
      _tlv(
        0xa3,
        _seq([
          _seq([_oid(_oidSan), _oktette(san)]),
          _seq([
            _oid(_oidNutzung),
            _oktette(_seq([_oid(_oidServerAuth)])),
          ]),
        ]),
      ),
    ]);
    final unterschrift =
        (ECDSASigner(SHA256Digest(), HMac(SHA256Digest(), 64))
                  ..init(true, PrivateKeyParameter<ECPrivateKey>(privat)))
                .generateSignature(tbs)
            as ECSignature;
    final zertifikat = _seq([
      tbs,
      _seq([_oid(_oidEcdsaSha256)]),
      _bits(_seq([_ganz(unterschrift.r), _ganz(unterschrift.s)])),
    ]);
    final schluessel = _seq([
      _ganz(BigInt.one),
      _oktette(_feste(privat.d!, 32)),
      _tlv(0xa0, _oid(_oidP256)),
      _tlv(0xa1, _bits(oeffentlich)),
    ]);
    return Heimnetzzertifikat._(host, zertifikat, schluessel);
  }

  /// Liest das Zertifikat aus [datei] – oder legt ein neues an, wenn es
  /// fehlt, für einen anderen Host gilt oder bald abläuft.
  static Heimnetzzertifikat ladeOderLegeAn(
    File datei,
    String host, {
    DateTime? jetzt,
  }) {
    final heute = (jetzt ?? DateTime.now()).toUtc();
    if (datei.existsSync()) {
      try {
        final j = jsonDecode(datei.readAsStringSync()) as Map;
        final z = Heimnetzzertifikat._(
          j['host'] as String,
          base64.decode(j['zertifikat'] as String),
          base64.decode(j['schluessel'] as String),
        );
        if (z.host == host && z.bis.isAfter(heute.add(vorlauf))) {
          z.kontext; // lässt es sich laden?
          return z;
        }
      } on Object {
        // Unlesbar: ein neues. Die Geräte lernen es wie nach einem Ablauf.
      }
    }
    final neu = erzeuge(host, jetzt: heute);
    datei.parent.createSync(recursive: true);
    final teil = File('${datei.path}.neu');
    // Erst leer anlegen und einschränken, dann schreiben: Der Schlüssel
    // soll keinen Augenblick für andere lesbar auf der Platte liegen.
    teil.createSync();
    if (!Platform.isWindows) Process.runSync('chmod', ['600', teil.path]);
    teil.writeAsStringSync(
      jsonEncode({
        'host': host,
        'zertifikat': base64.encode(neu.zertifikat),
        'schluessel': base64.encode(neu.schluessel),
      }),
      flush: true,
    );
    teil.renameSync(datei.path);
    return neu;
  }

  static String _pem(String art, List<int> der) {
    final b = base64.encode(der);
    final zeilen = [
      for (var i = 0; i < b.length; i += 64)
        b.substring(i, min(i + 64, b.length)),
    ];
    return '-----BEGIN $art-----\n${zeilen.join('\n')}\n-----END $art-----\n';
  }

  /// `notAfter` aus dem Zertifikat – vom eigenen Aufbau, nicht allgemein:
  /// das fünfte Feld des TBSCertificate, darin die zweite Zeit.
  static DateTime _liesBis(Uint8List der) {
    final zertifikat = _lies(der, 0);
    final tbs = _lies(der, zertifikat.start);
    var feld = _lies(der, tbs.start);
    for (var i = 0; i < 4; i++) {
      feld = _lies(der, feld.weiter);
    }
    final ab = _lies(der, feld.start);
    final bis = _lies(der, ab.weiter);
    return _zeitAus(
      ascii.decode(der.sublist(bis.start, bis.ende)),
      utc: der[ab.weiter] == 0x17,
    );
  }
}

// --- DER, nur was das Zertifikat braucht -------------------------------

const _oidName = '2.5.4.3';
const _oidEcSchluessel = '1.2.840.10045.2.1';
const _oidP256 = '1.2.840.10045.3.1.7';
const _oidEcdsaSha256 = '1.2.840.10045.4.3.2';
const _oidSan = '2.5.29.17';
const _oidNutzung = '2.5.29.37';
const _oidServerAuth = '1.3.6.1.5.5.7.3.1';

Uint8List _tlv(int tag, List<int> inhalt) {
  final n = inhalt.length;
  final laenge = n < 0x80
      ? [n]
      : n < 0x100
      ? [0x81, n]
      : n < 0x10000
      ? [0x82, n >> 8, n & 0xff]
      : [0x83, n >> 16, (n >> 8) & 0xff, n & 0xff];
  return Uint8List.fromList([tag, ...laenge, ...inhalt]);
}

Uint8List _seq(List<List<int>> teile) =>
    _tlv(0x30, [for (final t in teile) ...t]);

Uint8List _set(List<List<int>> teile) =>
    _tlv(0x31, [for (final t in teile) ...t]);

Uint8List _ganz(BigInt wert) {
  var b = _feste(wert, (wert.bitLength + 7) ~/ 8);
  if (b.isEmpty || b[0] & 0x80 != 0) b = Uint8List.fromList([0, ...b]);
  return _tlv(0x02, b);
}

Uint8List _feste(BigInt wert, int laenge) {
  final b = Uint8List(laenge);
  var w = wert;
  for (var i = laenge - 1; i >= 0; i--) {
    b[i] = (w & BigInt.from(0xff)).toInt();
    w >>= 8;
  }
  return b;
}

BigInt _alsZahl(List<int> b) =>
    b.fold(BigInt.zero, (w, x) => (w << 8) | BigInt.from(x));

Uint8List _oid(String text) {
  final teile = text.split('.').map(int.parse).toList();
  final aus = <int>[40 * teile[0] + teile[1]];
  for (final t in teile.skip(2)) {
    final stuecke = <int>[t & 0x7f];
    for (var w = t >> 7; w > 0; w >>= 7) {
      stuecke.insert(0, (w & 0x7f) | 0x80);
    }
    aus.addAll(stuecke);
  }
  return _tlv(0x06, aus);
}

Uint8List _bits(List<int> b) => _tlv(0x03, [0, ...b]);

Uint8List _oktette(List<int> b) => _tlv(0x04, b);

Uint8List _utf8(String s) => _tlv(0x0c, utf8.encode(s));

/// UTCTime bis 2049, danach GeneralizedTime (RFC 5280, 4.1.2.5).
Uint8List _zeit(DateTime t) {
  final u = t.toUtc();
  String zwei(int n) => n.toString().padLeft(2, '0');
  final rest =
      '${zwei(u.month)}${zwei(u.day)}${zwei(u.hour)}${zwei(u.minute)}'
      '${zwei(u.second)}Z';
  return u.year < 2050
      ? _tlv(0x17, ascii.encode('${zwei(u.year % 100)}$rest'))
      : _tlv(0x18, ascii.encode('${u.year}$rest'));
}

DateTime _zeitAus(String text, {required bool utc}) {
  final jahr = utc ? 2000 + int.parse(text.substring(0, 2)) : null;
  final s = utc ? text.substring(2) : text.substring(4);
  int n(int i) => int.parse(s.substring(i, i + 2));
  return DateTime.utc(
    jahr ?? int.parse(text.substring(0, 4)),
    n(0),
    n(2),
    n(4),
    n(6),
    n(8),
  );
}

/// Ein Element ab [stelle]: wo sein Inhalt liegt und wo das nächste
/// beginnt.
({int start, int ende, int weiter}) _lies(Uint8List der, int stelle) {
  var i = stelle + 1;
  var laenge = der[i++];
  if (laenge & 0x80 != 0) {
    final n = laenge & 0x7f;
    laenge = 0;
    for (var k = 0; k < n; k++) {
      laenge = (laenge << 8) | der[i++];
    }
  }
  return (start: i, ende: i + laenge, weiter: i + laenge);
}
