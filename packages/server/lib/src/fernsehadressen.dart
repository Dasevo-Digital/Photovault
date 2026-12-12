import 'dart:convert';
import 'dart:math';

import 'package:kern/db/database.dart';
import 'package:shelf/shelf.dart';

import 'anmeldung_api.dart';
import 'bibliotheken.dart';
import 'teilung_api.dart' show Aufnahmedatei;

/// Eine ausgestellte Fernsehadresse: welches Video, für wen, bis wann.
typedef Fernsehadresse = ({
  String konto,
  String geraet,
  String aufnahme,
  String art,
  DateTime bis,
});

/// Kurzlebige Adressen, unter denen ein Fernseher ein Video abholt (#542).
///
/// **Warum es sie gibt.** Beim Streamen auf den Fernseher – Google Cast aus
/// Chrome, AirPlay aus Safari oder vom iPhone – spielt nicht der Browser
/// und nicht das Telefon das Video: Der Fernseher (Chromecast, Apple TV)
/// holt es selbst unter der Adresse, die er bekommt. Er hat weder das
/// Cookie der Weboberfläche noch das Token der App, und unter der
/// gewöhnlichen Adresse antwortet der Server mit 401.
///
/// **Was eine Adresse erlaubt.** Genau ein Video eines Kontos in genau
/// einer Fassung (`wiedergabe` oder `abspielbar`), für [gueltig] ab dem
/// Ausstellen, nur zum Lesen. Wer sie kennt, kann das Video in dieser Zeit
/// abrufen – wie bei einem geteilten Link, nur ohne Eintrag in der Liste
/// und ohne Verwaltung. Sie steht nur im Speicher dieses Servers (ein
/// Neustart macht alle ungültig) und ist so schwer zu erraten wie ein
/// Anmeldetoken (32 Zufallsbytes).
///
/// **Bei jedem Abruf geprüft:** ob das Gerät, das sie geholt hat, noch
/// angemeldet ist, und ob die Aufnahme noch zu sehen ist. Wer ein Gerät
/// abmeldet oder ein Video sperrt, nimmt damit auch dessen Adressen zurück.
class Fernsehadressen {
  Fernsehadressen({
    this.gueltig = const Duration(hours: 4),
    this.hoechstens = 2000,
    this.jeKonto = 200,
    DateTime Function()? uhr,
    Random? zufall,
  }) : _uhr = uhr ?? DateTime.now,
       _zufall = zufall ?? Random.secure();

  /// So lange gilt eine Adresse – genug für einen Spielfilm mit Pause.
  final Duration gueltig;

  /// So viele stehen höchstens im Speicher; darüber fällt die älteste weg.
  final int hoechstens;

  /// So viele hält ein Konto höchstens (#594); darüber fällt seine älteste
  /// weg. Vorher galt nur [hoechstens] für alle zusammen: Ein Konto, das
  /// viele Adressen ausstellte, verdrängte die laufenden Filme der anderen.
  final int jeKonto;

  final DateTime Function() _uhr;
  final Random _zufall;

  /// In der Reihenfolge des Ausstellens (die älteste zuerst).
  final _eintraege = <String, Fernsehadresse>{};

  /// Die Fassungen, die ein Fernseher bekommt – was der Betrachter abspielt.
  static const arten = {'wiedergabe', 'abspielbar'};

  int get anzahl => _eintraege.length;

  /// Stellt eine Adresse aus. Für dasselbe Video in derselben Fassung und
  /// dasselbe Gerät kommt dieselbe zurück, solange sie noch mehr als die
  /// Hälfte ihrer Zeit vor sich hat – sonst wüchse die Liste mit jedem
  /// Öffnen des Betrachters.
  ({String token, DateTime bis}) stelleAus({
    required String konto,
    required String geraet,
    required String aufnahme,
    required String art,
  }) {
    if (!arten.contains(art)) throw ArgumentError.value(art, 'art');
    final jetzt = _uhr();
    _eintraege.removeWhere((_, e) => !jetzt.isBefore(e.bis));
    for (final MapEntry(key: token, value: e) in _eintraege.entries) {
      if (e.konto == konto &&
          e.geraet == geraet &&
          e.aufnahme == aufnahme &&
          e.art == art &&
          e.bis.difference(jetzt) > gueltig ~/ 2) {
        return (token: token, bis: e.bis);
      }
    }
    final eigene = [
      for (final MapEntry(key: token, value: e) in _eintraege.entries)
        if (e.konto == konto) token,
    ];
    for (var i = 0; i <= eigene.length - jeKonto; i++) {
      _eintraege.remove(eigene[i]);
    }
    while (_eintraege.length >= hoechstens) {
      _eintraege.remove(_eintraege.keys.first);
    }
    final token = base64Url
        .encode(List.generate(32, (_) => _zufall.nextInt(256)))
        .replaceAll('=', '');
    final bis = jetzt.add(gueltig);
    _eintraege[token] = (
      konto: konto,
      geraet: geraet,
      aufnahme: aufnahme,
      art: art,
      bis: bis,
    );
    return (token: token, bis: bis);
  }

  /// Die Adresse hinter [token], wenn sie noch gilt.
  Fernsehadresse? loese(String token) {
    final e = _eintraege[token];
    if (e == null) return null;
    if (!_uhr().isBefore(e.bis)) {
      _eintraege.remove(token);
      return null;
    }
    return e;
  }
}

/// Die beiden Wege dazu (#542):
///
/// - `POST /api/v1/aufnahmen/<id>/fernsehadresse` `{art?}` →
///   `{adresse, bis}` – angemeldet; `adresse` ist ein Pfad auf diesem
///   Server.
/// - `GET /api/v1/fernsehen/<token>/<art>` – ohne Anmeldung, mit Teilabruf;
///   404, sobald die Adresse nicht mehr gilt.
class Fernsehapi {
  Fernsehapi({
    required this.adressen,
    required this.bibliotheken,
    required this.datei,
    required this.angemeldet,
  });

  final Fernsehadressen adressen;
  final Bibliotheken bibliotheken;
  final Aufnahmedatei datei;

  /// Ob das Gerät [geraet] des Kontos [konto] noch angemeldet ist – sonst
  /// öffnete ein Abruf die Bibliothek eines gelöschten Kontos neu.
  final bool Function(String konto, String geraet) angemeldet;

  Future<Response> ausstellen(Request anfrage, String id) async {
    var art = 'wiedergabe';
    final text = await anfrage.readAsString();
    if (text.trim().isNotEmpty) {
      final Object? k;
      try {
        k = jsonDecode(text);
      } on FormatException {
        return _json({'fehler': 'kein JSON'}, status: 400);
      }
      if (k is! Map) return _json({'fehler': 'kein Objekt'}, status: 400);
      final gewuenscht = k['art'];
      if (gewuenscht != null) {
        if (gewuenscht is! String ||
            !Fernsehadressen.arten.contains(gewuenscht)) {
          return _json({'fehler': 'art'}, status: 400);
        }
        art = gewuenscht;
      }
    }
    final konto = kontoVon(anfrage);
    final bereich = await bibliotheken.fuer(konto.id);
    final a = await bereich.bibliothek.db.assetById(id);
    if (a == null || a.isLocked || a.isTrashed || a.type != 'VIDEO') {
      return Response.notFound(null);
    }
    final (:token, :bis) = adressen.stelleAus(
      konto: konto.id,
      geraet: geraetVon(anfrage).id,
      aufnahme: id,
      art: art,
    );
    return _json({
      'adresse': '/api/v1/fernsehen/$token/$art',
      'bis': bis.toUtc().toIso8601String(),
    });
  }

  Future<Response> abrufen(Request anfrage, String token, String art) async {
    final e = adressen.loese(token);
    if (e == null || e.art != art || !angemeldet(e.konto, e.geraet)) {
      return Response.notFound(null);
    }
    final bereich = await bibliotheken.fuer(e.konto);
    final a = await bereich.bibliothek.db.assetById(e.aufnahme);
    // Im Papierkorb ist es gelöscht (#594) – wie überall sonst.
    if (a == null || a.isLocked || a.isTrashed) return Response.notFound(null);
    final antwort = await datei(anfrage, bereich, a, art);
    return antwort.change(
      headers: {
        // Der Empfänger auf dem Fernseher ist eine Seite eines anderen
        // Ursprungs (beim Chromecast die des Standard-Empfängers): Ohne
        // diese beiden Köpfe verweigerte er das Video.
        'cross-origin-resource-policy': 'cross-origin',
        'access-control-allow-origin': '*',
        // Die Adresse ist ein Schlüssel – kein Zwischenspeicher hebt sie
        // samt Inhalt auf.
        'cache-control': 'private, no-store',
      },
    );
  }
}

Response _json(Object? daten, {int status = 200}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
  },
);
