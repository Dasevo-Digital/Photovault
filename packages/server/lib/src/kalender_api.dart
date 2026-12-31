import 'dart:convert';

import 'package:kern/services/kalender_bibliothek.dart';
import 'package:kern/services/kalenderquellen.dart';
import 'package:kern/services/kalendertermine.dart';
import 'package:shelf/shelf.dart';

import 'albumregeln.dart' show freigabeBedingung;
import 'albumteilungen.dart';
import 'anmeldung_api.dart';
import 'bibliotheken.dart';
import 'kalender.dart';
import 'konten/kontodienst.dart';

Response _json(Object? daten, {int status = 200}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
  },
);

Response _fehler(String kennung, {int status = 422}) =>
    _json({'fehler': kennung}, status: status);

Response _unbekannt() => _fehler('pv_kalender_unbekannt', status: 404);

/// Der Familienkalender (#763) unter `/api/v1/familienkalender` – nicht
/// unter `/api/v1/kalender`, das ist seit #185 die Kalenderansicht der
/// Fotos nach Jahren und Monaten.
///
/// **Nur der Besitzer.** Jeder Weg arbeitet auf den Kalendern des Kontos
/// der Anfrage. Die Abo-Adresse geht einmal hinein und kommt nie heraus:
/// Keine Antwort trägt sie, auch nicht die nach dem Anlegen.
///
/// **Termine an Partner nur auf Wunsch.** `termine` liefert die eigenen
/// und die der Konten, die dieses Konto ihre Bibliothek sehen lassen
/// (#293) – von denen aber nur, wenn ihr Besitzer `anPartner` gesetzt hat,
/// und nur so weit, wie die Freigabe reicht (ab einem Tag, mit bestimmten
/// Personen).
class Kalenderapi {
  Kalenderapi({required this.konten, required this.bibliotheken});

  final Kontodienst konten;
  final Bibliotheken bibliotheken;

  Kalenderdienst get _kalender => konten.kalender;

  /// Die zuletzt gerechneten Termine je Konto (und je Partnerfreigabe) –
  /// gültig, solange sich weder die Kalender noch die Bibliothek ändern.
  final _vorrat = <String, ({String stand, List<Termin> termine})>{};

  Future<Object?> _koerper(Request r) async {
    final text = await r.readAsString();
    if (text.trim().isEmpty) return const <String, Object?>{};
    return jsonDecode(text);
  }

  /// Die Termine von [besitzer] mit Fotos – gemessen an den Fotos, die
  /// [fuer] sieht, wenn es um einen Partner geht.
  Future<List<Termin>> _termine(
    String besitzer, {
    Partnerfreigabe? fuer,
  }) async {
    final b = (await bibliotheken.fuer(besitzer)).bibliothek;
    if (!_kalender.hatKalender(besitzer)) {
      _vorrat.remove(besitzer);
      if (fuer == null) b.db.kalendertermine = const [];
      return const [];
    }
    final schluessel = fuer == null ? besitzer : '$besitzer>${fuer.partner}';
    final stand =
        '${_kalender.standVon(besitzer)}|${await b.protokoll.stand()}'
        '|${fuer?.ab?.millisecondsSinceEpoch}|${fuer?.personen?.join(',')}'
        '|${DateTime.now().day}';
    final alt = _vorrat[schluessel];
    if (alt != null && alt.stand == stand) return alt.termine;
    final e = _kalender.einstellung(besitzer);
    final bed = fuer == null
        ? null
        : freigabeBedingung(ab: fuer.ab, personen: fuer.personen);
    final jetzt = DateTime.now();
    final termine = termineMitFotos(
      termineAus(
        _kalender.eintraege(besitzer),
        bis: DateTime(jetzt.year, jetzt.month, jetzt.day + 2),
        ausschluss: e.ausschluss,
        konto: fuer == null ? null : besitzer,
      ),
      await aufnahmezeitenFuerTermine(
        b.db,
        bedingung: bed?.sql ?? '',
        werte: bed?.werte ?? const [],
      ),
    );
    _vorrat[schluessel] = (stand: stand, termine: termine);
    if (fuer == null) b.db.kalendertermine = termine;
    return termine;
  }

  /// Die eigenen Termine von [konto] mit Fotos; legt sie zugleich für die
  /// Suche in seine Bibliothek ([AppDatabase.kalendertermine]).
  Future<List<Termin>> eigeneTermine(String konto) => _termine(konto);

  /// `GET` → `{quellen: [{id, name, art, aktiv, angelegt, abgerufen?,
  /// fehler?, anzahl}], ausschluss, anPartner}` – ohne Adressen.
  Response stand(Request r) => _json(_kalender.stand(kontoVon(r).id).alsJson());

  /// `POST {name, inhalt}` → 201 `{quelle}`: eine ICS-Datei.
  Future<Response> datei(Request r) async {
    final Object? k;
    try {
      k = await _koerper(r);
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    if (k is! Map || k['inhalt'] is! String) {
      return _json({'fehler': 'inhalt fehlt'}, status: 400);
    }
    final name = k['name'];
    try {
      final q = _kalender.legeDateiAn(
        kontoVon(r).id,
        name is String ? name : '',
        k['inhalt'] as String,
      );
      return _json({'quelle': q.alsJson()}, status: 201);
    } on Kalenderfehler catch (f) {
      return _fehler(f.kennung);
    }
  }

  /// `POST {adresse, name?}` → 201 `{quelle}`: eine Abo-Adresse, gleich
  /// abgerufen. Lässt sie sich nicht abrufen, wird nichts angelegt (422).
  Future<Response> abo(Request r) async {
    final Object? k;
    try {
      k = await _koerper(r);
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    if (k is! Map || k['adresse'] is! String) {
      return _json({'fehler': 'adresse fehlt'}, status: 400);
    }
    final name = k['name'];
    try {
      final q = await _kalender.legeAboAn(
        kontoVon(r).id,
        k['adresse'] as String,
        name: name is String ? name : null,
      );
      return _json({'quelle': q.alsJson()}, status: 201);
    } on Kalenderfehler catch (f) {
      return _fehler(f.kennung);
    }
  }

  /// `POST {aktiv?, name?}` → `{quelle}`.
  Future<Response> aendern(Request r, String id) async {
    final Object? k;
    try {
      k = await _koerper(r);
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    if (k is! Map) return _json({'fehler': 'kein JSON'}, status: 400);
    final aktiv = k['aktiv'];
    final name = k['name'];
    final q = _kalender.aendere(
      kontoVon(r).id,
      id,
      aktiv: aktiv is bool ? aktiv : null,
      name: name is String && name.trim().isNotEmpty ? name : null,
    );
    return q == null ? _unbekannt() : _json({'quelle': q.alsJson()});
  }

  /// `DELETE` – der Kalender und mit ihm seine Titel.
  Response entfernen(Request r, String id) =>
      _kalender.entferne(kontoVon(r).id, id) ? _json({}) : _unbekannt();

  /// `POST` → `{quelle}`: eine Abo-Adresse sofort abrufen. Ein Fehler steht
  /// dann in `quelle.fehler`; die bisherigen Einträge bleiben.
  Future<Response> abrufen(Request r, String id) async {
    final q = await _kalender.rufeAb(kontoVon(r).id, id);
    return q == null ? _unbekannt() : _json({'quelle': q.alsJson()});
  }

  /// `POST {ausschluss?: [Wort], anPartner?}` → der Stand wie bei `GET`.
  Future<Response> einstellungen(Request r) async {
    final Object? k;
    try {
      k = await _koerper(r);
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    if (k is! Map) return _json({'fehler': 'kein JSON'}, status: 400);
    final aus = k['ausschluss'];
    final an = k['anPartner'];
    if (aus != null && (aus is! List || aus.any((w) => w is! String))) {
      return _json({'fehler': 'ausschluss ist keine Wortliste'}, status: 400);
    }
    final konto = kontoVon(r).id;
    _kalender.setzeEinstellung(
      konto,
      ausschluss: aus == null ? null : [for (final w in aus as List) '$w'],
      anPartner: an is bool ? an : null,
    );
    return _json(_kalender.stand(konto).alsJson());
  }

  /// `GET` → `{termine: [{titel, von, bis, ganztaegig?, konto?}]}`: die
  /// Termine mit Fotos, die eigenen und die von Partnern, die sie
  /// mitgeben (`konto` ist dann der Partner). Ganztägige mit `JJJJ-MM-TT`,
  /// die übrigen als Zeitpunkt in UTC.
  Future<Response> termine(Request r) async {
    final ich = kontoVon(r).id;
    final alle = <Termin>[...await _termine(ich)];
    for (final f in konten.albumteilungen.freigabenMit(ich)) {
      if (!_kalender.einstellung(f.besitzer).anPartner) continue;
      try {
        alle.addAll(await _termine(f.besitzer, fuer: f));
      } catch (e) {
        // Eine Bibliothek, die sich nicht öffnen lässt, darf die eigenen
        // Termine nicht mitreissen.
      }
    }
    return _json({
      'termine': [for (final t in alle) t.alsJson()],
    });
  }
}
