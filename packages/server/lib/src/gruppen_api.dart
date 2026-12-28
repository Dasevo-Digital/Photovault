import 'dart:convert';

import 'package:kern/db/database.dart';
import 'package:shelf/shelf.dart';

import 'albumteilungen.dart';
import 'anmeldung_api.dart';
import 'bibliotheken.dart';
import 'familiengruppen.dart';
import 'konten/kontodienst.dart';

Response _json(Object? daten, {int status = 200}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
  },
);

Response _unbekannt() => _json({'fehler': 'Gruppe unbekannt'}, status: 404);

/// Familiengruppen für Freigaben (#724): Ein Konto legt Gruppen anderer
/// Konten an und teilt Alben und seine Bibliothek mit ihnen.
///
/// **Nur der Besitzer.** Jeder Weg sucht die Gruppe zusammen mit dem
/// Konto der Anfrage; eine fremde Gruppe ist „unbekannt“ (404) – auch für
/// ihre Mitglieder, die ihre Kennung nie zu sehen bekommen. Ein Mitglied
/// sieht nur, was es über die Gruppe hat: geteilte Alben und
/// Bibliotheken unter „Geteilt mit mir“, wie jede andere Teilung.
class Gruppenapi {
  Gruppenapi({required this.konten, required this.bibliotheken});

  final Kontodienst konten;
  final Bibliotheken bibliotheken;

  Familiengruppen get _gruppen => konten.familiengruppen;

  Future<Map<String, AlbumData>> _alben(String konto) async {
    final db = (await bibliotheken.fuer(konto)).bibliothek.db;
    return {for (final a in await db.alleAlben()) a.id: a};
  }

  /// Eine Gruppe als JSON. Alben, die es nicht mehr gibt, räumt es weg.
  Map<String, Object?> _gruppeJson(
    Familiengruppe g,
    Map<String, AlbumData> alben,
  ) {
    final mitglieder = [
      for (final k in g.mitglieder)
        if (konten.konto(k) case final konto?)
          {'konto': konto.id, 'name': konto.name},
    ]..sort((a, b) => '${a['name']}'.compareTo('${b['name']}'));
    final geteilt = <Map<String, Object?>>[];
    for (final t in g.alben) {
      final album = alben[t.album];
      if (album == null) {
        konten.albumteilungen.entferneAlbum(g.besitzer, t.album);
        continue;
      }
      geteilt.add({
        'id': album.id,
        'name': album.name,
        'beitragen': t.beitragen,
        'mitOrt': t.mitOrt,
        if (t.freiAb case final ab?) 'freiAb': ab.toUtc().toIso8601String(),
      });
    }
    return {
      'id': g.id,
      'name': g.name,
      'mitglieder': mitglieder,
      'alben': geteilt,
      'partner': g.partner,
      'partnerMitOrt': g.partnerMitOrt,
    };
  }

  Future<Object?> _koerper(Request r) async {
    final text = await r.readAsString();
    if (text.trim().isEmpty) return const <String, Object?>{};
    return jsonDecode(text);
  }

  /// `{gruppen: [{id, name, mitglieder: [{konto, name}], alben: [{id,
  /// name, beitragen, mitOrt, freiAb?}], partner, partnerMitOrt}]}` – nur
  /// die eigenen.
  Future<Response> liste(Request r) async {
    final ich = kontoVon(r).id;
    final gruppen = _gruppen.vonBesitzer(ich);
    final alben = gruppen.any((g) => g.alben.isNotEmpty)
        ? await _alben(ich)
        : const <String, AlbumData>{};
    return _json({
      'gruppen': [for (final g in gruppen) _gruppeJson(g, alben)],
    });
  }

  /// Die Konten aus [w], wenn es eine Liste anderer Konten dieses Servers
  /// ist – sonst `null`.
  List<String>? _kontenAus(Object? w, String ich) {
    if (w == null) return const [];
    if (w is! List) return null;
    final ids = <String>[];
    for (final k in w) {
      if (k is! String || k == ich || konten.konto(k) == null) return null;
      ids.add(k);
    }
    return ids;
  }

  /// `{name, mitglieder?: [Konto]}` → 201 mit der Gruppe.
  Future<Response> anlegen(Request r) async {
    final ich = kontoVon(r).id;
    final Object? k;
    try {
      k = await _koerper(r);
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    if (k is! Map) return _json({'fehler': 'kein JSON'}, status: 400);
    final name = Familiengruppen.gueltigerName(k['name']);
    if (name == null) {
      return _json({'fehler': 'Der Name fehlt oder ist zu lang.'}, status: 400);
    }
    final mitglieder = _kontenAus(k['mitglieder'], ich);
    if (mitglieder == null) {
      return _json({'fehler': 'Konto unbekannt'}, status: 404);
    }
    try {
      final g = _gruppen.lege(ich, name, mitglieder: mitglieder);
      return _json(_gruppeJson(g, const {}), status: 201);
    } on StateError catch (e) {
      return _json({'fehler': e.message}, status: 409);
    } on ArgumentError catch (e) {
      return _json({'fehler': '${e.message}'}, status: 400);
    }
  }

  /// `{name}` → benennt die Gruppe um, 200 mit der Gruppe.
  Future<Response> umbenennen(Request r, String id) async {
    final ich = kontoVon(r).id;
    final Object? k;
    try {
      k = await _koerper(r);
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    final name = k is Map ? Familiengruppen.gueltigerName(k['name']) : null;
    if (name == null) {
      return _json({'fehler': 'Der Name fehlt oder ist zu lang.'}, status: 400);
    }
    try {
      if (!_gruppen.benenne(ich, id, name)) return _unbekannt();
    } on StateError catch (e) {
      return _json({'fehler': e.message}, status: 409);
    }
    return _antwort(ich, id);
  }

  Future<Response> _antwort(String ich, String id) async {
    final g = _gruppen.eine(ich, id);
    if (g == null) return _unbekannt();
    return _json(
      _gruppeJson(
        g,
        g.alben.isEmpty ? const <String, AlbumData>{} : await _alben(ich),
      ),
    );
  }

  /// Löscht die Gruppe; ihre Mitglieder verlieren, was sie über sie
  /// hatten.
  Response loeschen(Request r, String id) =>
      _gruppen.loesche(kontoVon(r).id, id) ? Response(204) : _unbekannt();

  /// Nimmt [konto] auf → 200 mit der Gruppe.
  Future<Response> mitgliedAufnehmen(Request r, String id, String konto) async {
    final ich = kontoVon(r).id;
    if (_gruppen.eine(ich, id) == null) return _unbekannt();
    if (konto == ich || konten.konto(konto) == null) {
      return _json({'fehler': 'Konto unbekannt'}, status: 404);
    }
    try {
      _gruppen.nimmAuf(ich, id, konto);
    } on StateError catch (e) {
      return _json({'fehler': e.message}, status: 409);
    }
    return _antwort(ich, id);
  }

  /// Nimmt [konto] aus der Gruppe.
  Response mitgliedEntfernen(Request r, String id, String konto) {
    final ich = kontoVon(r).id;
    if (_gruppen.eine(ich, id) == null) return _unbekannt();
    _gruppen.entferneMitglied(ich, id, konto);
    return Response(204);
  }

  /// `{beitragen, mitOrt, freiAb?}` → teilt das eigene [album] mit der
  /// Gruppe [id] oder ändert die Rechte. `freiAb` wie beim Teilen mit
  /// einem Konto: ein Tag in der Zukunft, `null` für sofort, fehlt es,
  /// bleibt es.
  Future<Response> albumTeilen(Request r, String album, String id) async {
    final ich = kontoVon(r).id;
    if (_gruppen.eine(ich, id) == null) return _unbekannt();
    if (!(await _alben(ich)).containsKey(album)) {
      return _json({'fehler': 'Album unbekannt'}, status: 404);
    }
    final Object? k;
    try {
      k = await _koerper(r);
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    if (k is! Map) return _json({'fehler': 'kein JSON'}, status: 400);
    Object? freiAb = freiAbUnveraendert;
    if (k.containsKey('freiAb')) {
      final wert = k['freiAb'];
      if (wert == null) {
        freiAb = null;
      } else if (wert is String && DateTime.tryParse(wert) != null) {
        final tag = DateTime.parse(wert).toUtc();
        if (!tag.isAfter(DateTime.now().toUtc())) {
          return _json({
            'fehler': 'freiAb liegt nicht in der Zukunft',
          }, status: 400);
        }
        freiAb = tag;
      } else {
        return _json({'fehler': 'freiAb ist kein Datum'}, status: 400);
      }
    }
    _gruppen.teileAlbum(
      ich,
      id,
      album,
      beitragen: k['beitragen'] == true,
      mitOrt: k['mitOrt'] == true,
      freiAb: freiAb,
    );
    return _antwort(ich, id);
  }

  /// Hört auf, [album] mit der Gruppe [id] zu teilen.
  Response albumNichtMehr(Request r, String album, String id) {
    final ich = kontoVon(r).id;
    if (_gruppen.eine(ich, id) == null) return _unbekannt();
    return _gruppen.albumNichtMehr(ich, id, album)
        ? Response(204)
        : _json({'fehler': 'nicht geteilt'}, status: 404);
  }

  /// `{mitOrt?}` → die Gruppe sieht die ganze eigene Bibliothek.
  Future<Response> partnerSetzen(Request r, String id) async {
    final ich = kontoVon(r).id;
    final Object? k;
    try {
      k = await _koerper(r);
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    final mitOrt = k is Map ? k['mitOrt'] : null;
    if (mitOrt != null && mitOrt is! bool) {
      return _json({'fehler': 'mitOrt unlesbar'}, status: 400);
    }
    return _gruppen.partner(ich, id, an: true, mitOrt: mitOrt as bool?)
        ? Response(204)
        : _unbekannt();
  }

  /// Die Gruppe sieht die eigene Bibliothek nicht mehr.
  Response partnerEntfernen(Request r, String id) =>
      _gruppen.partner(kontoVon(r).id, id, an: false)
      ? Response(204)
      : _unbekannt();
}
