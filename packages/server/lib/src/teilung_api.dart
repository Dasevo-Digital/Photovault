import 'albumsicht.dart';
import 'beschriftung_api.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show BooleanExpressionOperators, Variable;
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/protokoll.dart';
import 'package:kern/services/eigene_orte.dart';
import 'package:kern/services/herkunft.dart';
import 'package:kern/services/import_service.dart' show ImportOutcome;
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';

import 'albumregeln.dart';
import 'albumteilungen.dart';
import 'anmeldung_api.dart';
import 'bibliothek.dart';
import 'belegung.dart';
import 'bibliotheken.dart';
import 'gastbeitraege.dart';
import 'konten/kontodienst.dart';
import 'speicher.dart';
import 'zeilen_json.dart';
import 'zeitangaben.dart';

Response _json(
  Object? daten, {
  int status = 200,
  Map<String, String> kopf = const {},
}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
    ...kopf,
  },
);

/// Liefert eine Datei einer Aufnahme aus – dieselbe Auslieferung wie für
/// die eigenen Aufnahmen (`/api/v1/aufnahmen/<id>/<art>`). Mit [ohneOrt]
/// ohne den Ort (#463): siehe `dateiAus` in api.dart.
typedef Aufnahmedatei =
    Future<Response> Function(
      Request anfrage,
      Kontobereich bereich,
      AssetData aufnahme,
      String art, {
      bool ohneOrt,
      bool gast,
    });

/// Eine Zeile für ein anderes Konto ohne den Ort (#463): ohne Koordinaten,
/// Stadt und Land, dafür `ohneOrt`, damit die Oberfläche weiss, dass die
/// Dateien ohne Ort kommen (das Original ohne Ortsangaben, siehe `dateiAus`).
///
/// Der Stand bekommt [standOhneOrt] (#537): Der Browser behält eine Datei
/// unter ihrer Adresse ein Jahr; mit und ohne Ort sind es zwei Dateien.
Map<String, Object?> zeileOhneOrt(Map<String, Object?> j) {
  j
    ..remove('ort')
    ..remove('stadt')
    ..remove('land')
    ..['ohneOrt'] = true;
  if (j['stand'] case final String s) j['stand'] = '$s$standOhneOrt';
  return j;
}

/// Was am Stand einer Zeile ohne Ort hängt (siehe [zeileOhneOrt]).
const standOhneOrt = '-o';

/// Die Privatzonen, die für die Partnerfreigabe [f] gelten (#542): die des
/// Besitzers aus [db] – ein freigegebener Nachlasskontakt bekommt alles.
Future<Privatzonen> privatzonenFuer(Partnerfreigabe f, AppDatabase db) async =>
    f.nachlass ? Privatzonen.keine : await db.privatzonen();

/// Alben zwischen Konten teilen (#105).
///
/// **Für den Besitzer:** Er teilt ein Album mit anderen Konten dieses
/// Servers, jedes für sich zum Ansehen oder zum Beitragen.
///
/// **Für den Empfänger:** Unter „Geteilt mit mir“ sieht er die Alben, mit
/// allem, was gerade darin liegt, in denselben Fassungen wie seine eigenen
/// Aufnahmen – die Konten eines Servers kennen sich. Gesperrte Aufnahmen
/// und der Papierkorb des Besitzers kommen nie dazu. Persönliche Marken
/// des Besitzers (Favorit, Bewertung, Farbe) bleiben bei ihm.
///
/// **Der Ort (#463):** Je Teilung entscheidet der Besitzer, ob der
/// Empfänger den Ort bekommt. Ohne diese Erlaubnis – die Vorgabe – fehlt er
/// in den Zeilen, und jede Datei kommt ohne ihn: Bilder ohne GPS im EXIF,
/// das Original als JPEG mit Aufnahmezeit und Kamera, Videos nur als
/// Fassung ohne Metadaten. Dasselbe gilt für die Partnerfreigabe. Fotos in
/// einer Privatzone des Besitzers (#542) kommen immer so – auch mit der
/// Erlaubnis; die Entscheidung dazu liegt im Kern (`Privatzonen`).
///
/// **Beiträge:** Was ein Empfänger mit Recht zum Beitragen schickt, kommt
/// ohne Prüfung und ohne Rückfrage in die Bibliothek des Besitzers und ins
/// Album – anders als bei Gästen über einen Link, die niemand kennt. Wer
/// es geschickt hat, steht in server.sqlite ([Albumteilungen]) und an
/// jeder Kachel.
class Teilungsapi {
  Teilungsapi({
    required this.konten,
    required this.bibliotheken,
    required this.datei,
    this.speicher,
    this.belegungen,
    this.hoechstensBeitrag = 2 * 1024 * 1024 * 1024,
    this.leerlauf = uploadLeerlauf,
  });

  final Kontodienst konten;
  final Bibliotheken bibliotheken;
  final Aufnahmedatei datei;
  final Speicherwaechter? speicher;

  /// Ein Beitrag zählt beim Besitzer des Albums – auch gegen seine Grenze
  /// (#698).
  final Belegungen? belegungen;
  final int hoechstensBeitrag;

  /// Wie lange ein Beitrag ohne neues Stück stehen darf ([schreibeUpload]).
  final Duration leerlauf;

  Albumteilungen get _dienst => konten.albumteilungen;

  /// Was ein Empfänger von einer Aufnahme bekommt.
  static const _arten = {
    'miniatur',
    'ansicht',
    'vorschau',
    'voll',
    'original',
    'wiedergabe',
    'abspielbar',
    'jpeg',
    // Das Original mit Gain Map (#669) – nie ohne Ortsfreigabe.
    'hdr',
  };

  // --- Für den Besitzer ----------------------------------------------------

  /// Die anderen Konten des Servers: `{konten: [{id, name}]}` – zur Wahl,
  /// mit wem geteilt wird.
  Response andereKonten(Request r) {
    final ich = kontoVon(r).id;
    return _json({
      'konten': [
        for (final k in konten.alle())
          if (k.id != ich) {'id': k.id, 'name': k.name},
      ]..sort((a, b) => '${a['name']}'.compareTo('${b['name']}')),
    });
  }

  Future<AlbumData?> _eigenesAlbum(Request r, String album) async {
    final db = (await bibliotheken.fuer(kontoVon(r).id)).bibliothek.db;
    return (await db.alleAlben()).where((a) => a.id == album).firstOrNull;
  }

  Map<String, Object?>? _empfaengerJson(
    Albumteilung t, [
    Map<String, String> gruppen = const {},
  ]) {
    final k = konten.konto(t.empfaenger);
    if (k == null) return null;
    return {
      'id': t.id,
      'konto': k.id,
      'name': k.name,
      'beitragen': t.beitragen,
      'mitOrt': t.mitOrt,
      'angelegt': t.angelegt.toUtc().toIso8601String(),
      if (t.freiAb case final ab?) 'freiAb': ab.toUtc().toIso8601String(),
      if (t.gruppe case final g?) 'gruppe': {'id': g, 'name': gruppen[g] ?? ''},
    };
  }

  /// Mit wem [album] geteilt ist, nach Namen: `{teilungen: [{id, konto,
  /// name, beitragen, mitOrt, angelegt, gruppe?: {id, name}}], gruppen:
  /// [{id, name, beitragen, mitOrt, freiAb?, mitglieder}]}` – `gruppe` an
  /// einer Teilung heisst: Das Konto hat das Album über diese
  /// Familiengruppe (#724); ändern lässt es sich dann nur dort.
  Future<Response> vonAlbum(Request r, String album) async {
    if (await _eigenesAlbum(r, album) == null) {
      return _json({'fehler': 'Album unbekannt'}, status: 404);
    }
    final ich = kontoVon(r).id;
    final teilungen = _dienst.vonAlbum(ich, album);
    final mitGruppen = konten.familiengruppen.mitAlbum(ich, album);
    final namen = konten.familiengruppen.namen(ich, [
      for (final t in teilungen) ?t.gruppe,
      for (final g in mitGruppen) g.gruppe,
    ]);
    return _json({
      'teilungen': [for (final t in teilungen) ?_empfaengerJson(t, namen)]
        ..sort((a, b) => '${a['name']}'.compareTo('${b['name']}')),
      'gruppen': [
        for (final g in mitGruppen)
          if (namen[g.gruppe] case final name?)
            {
              'id': g.gruppe,
              'name': name,
              'beitragen': g.beitragen,
              'mitOrt': g.mitOrt,
              if (g.freiAb case final ab?)
                'freiAb': ab.toUtc().toIso8601String(),
              'mitglieder': teilungen.where((t) => t.gruppe == g.gruppe).length,
            },
      ]..sort((a, b) => '${a['name']}'.compareTo('${b['name']}')),
    });
  }

  /// `{beitragen, mitOrt?, freiAb?}` → teilt [album] mit [empfaenger]
  /// oder ändert sein Recht. Fehlt `mitOrt`, bleibt es, wie es war (neu:
  /// ohne Ort). `freiAb` (ISO-8601 oder `null`) macht eine Zeitkapsel
  /// daraus (#612) oder wieder eine gewöhnliche Teilung; fehlt es, bleibt
  /// es, wie es war.
  ///
  /// Hat [empfaenger] das Album über eine Familiengruppe (#724), ändert es
  /// sich nur dort (409) – wie beim Aufheben. Eine ältere App kennt keine
  /// Gruppen: Stellte sie hier den Ort um, gälte die Teilung danach für
  /// das Konto allein und bliebe, wenn es die Gruppe verlässt. Wer das
  /// wirklich will, schickt `einzeln: true` mit.
  Future<Response> teile(Request r, String album, String empfaenger) async {
    final ich = kontoVon(r).id;
    if (await _eigenesAlbum(r, album) == null) {
      return _json({'fehler': 'Album unbekannt'}, status: 404);
    }
    if (empfaenger == ich || konten.konto(empfaenger) == null) {
      return _json({'fehler': 'Konto unbekannt'}, status: 404);
    }
    final Object? k;
    try {
      k = jsonDecode(await r.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    final beitragen = k is Map && k['beitragen'] == true;
    final mitOrt = k is Map ? k['mitOrt'] : null;
    Object? freiAb = freiAbUnveraendert;
    if (k is Map && k.containsKey('freiAb')) {
      final wert = k['freiAb'];
      if (wert == null) {
        freiAb = null;
      } else if (wert is String && DateTime.tryParse(wert) != null) {
        final tag = DateTime.parse(wert).toUtc();
        // Ein Tag, der schon war, öffnete die Kapsel sofort – etwa nach
        // einem Tippfehler im Jahr oder einer halb getippten Eingabe
        // (#618). Sofort sichtbar heisst ausdrücklich `null`.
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
    final ueberGruppe = _dienst
        .vonAlbum(ich, album)
        .any((t) => t.empfaenger == empfaenger && t.gruppe != null);
    if (ueberGruppe && !(k is Map && k['einzeln'] == true)) {
      return _json({'fehler': 'über eine Gruppe geteilt'}, status: 409);
    }
    try {
      final t = _dienst.teile(
        besitzer: ich,
        album: album,
        empfaenger: empfaenger,
        beitragen: beitragen,
        mitOrt: mitOrt is bool ? mitOrt : null,
        freiAb: freiAb,
      );
      return _json(_empfaengerJson(t));
    } on StateError catch (e) {
      return _json({'fehler': e.message}, status: 409);
    }
  }

  /// Hört auf, [album] mit [empfaenger] zu teilen. Hat er es über eine
  /// Familiengruppe (#724), geht das nur dort (409); gab der Besitzer es
  /// ihm selbst und teilt es zugleich mit einer seiner Gruppen, behält er
  /// es über die Gruppe – in derselben Zeile, damit es für ihn nicht neu
  /// geteilt aussieht (#721).
  Future<Response> nichtMehrTeilen(
    Request r,
    String album,
    String empfaenger,
  ) async {
    final ich = kontoVon(r).id;
    final t = _dienst
        .vonAlbum(ich, album)
        .where((t) => t.empfaenger == empfaenger)
        .firstOrNull;
    if (t == null) return _json({'fehler': 'unbekannt'}, status: 404);
    if (t.gruppe != null) {
      return _json({'fehler': 'über eine Gruppe geteilt'}, status: 409);
    }
    konten.familiengruppen.gleicheAlbumAb(
      ich,
      album,
      empfaenger,
      einfuegen: false,
      eigeneAufheben: true,
    );
    return Response(204);
  }

  /// Was andere Konten in die eigenen Alben gelegt haben und noch nicht
  /// angesehen ist (#295): `{alben: [{id, name, anzahl, von: [...],
  /// zuletzt, titelbild?}]}`, das jüngste zuerst. Gezählt wird nur, was
  /// noch im Album liegt.
  Future<Response> neueBeitraege(Request r) async {
    final ich = kontoVon(r).id;
    final neu = _dienst.neueBeitraege(ich);
    if (neu.isEmpty) return _json({'alben': const []});
    final db = (await bibliotheken.fuer(ich)).bibliothek.db;
    final alben = {for (final a in await db.alleAlben()) a.id: a};
    final liste = <Map<String, Object?>>[];
    for (final n in neu) {
      final album = alben[n.album];
      if (album == null) continue;
      final drin = {for (final a in await db.albumAufnahmen(album.id)) a.id};
      final noch = [
        for (final a in n.aufnahmen)
          if (drin.contains(a)) a,
      ];
      if (noch.isEmpty) continue;
      liste.add({
        'id': album.id,
        'name': album.name,
        'anzahl': noch.length,
        'von': n.von,
        'zuletzt': n.zuletzt.toUtc().toIso8601String(),
        'titelbild': noch.last,
      });
    }
    return _json({'alben': liste});
  }

  /// Der Besitzer hat [album] geöffnet: Seine neuen Beiträge sind gesehen.
  /// Auch das Neue von der Familie (#721) in [album] ist damit gesehen.
  Future<Response> beitraegeGesehen(Request r, String album) async {
    _dienst.beitraegeGesehen(kontoVon(r).id, album);
    if (await _eigenesAlbum(r, album) != null) {
      konten.neuigkeiten.gesehen(kontoVon(r).id, ['album:$album']);
    }
    return Response(204);
  }

  Future<Response> beschriftungEigen(Request r, String album) =>
      _beschriftung(r, album: album);
  Future<Response> beschriftungGeteilt(Request r, String teilung) =>
      _beschriftung(r, teilung: teilung);
  Future<Response> beschriftungEntscheiden(
    Request r,
    String album,
    String id,
  ) => _beschriftung(r, album: album, entscheidung: id);
  Future<Response> _beschriftung(
    Request r, {
    String? album,
    String? teilung,
    String? entscheidung,
  }) async {
    final ort = await _ort(r, album: album, teilung: teilung);
    if (ort == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final konto = kontoVon(r);
    return beschriftungsAnfrage(
      r,
      ort.db,
      ort.album.id,
      konto: konto.id,
      name: konto.name,
      besitzer: konto.id == ort.besitzer,
      entscheidung: entscheidung,
      ortsverzeichnis: bibliotheken.ortsverzeichnis,
    );
  }

  // --- Kommentare und „Gefällt mir“ (#297) ----------------------------------
  //
  // Dieselben Wege für beide Seiten: der Besitzer unter
  // `/api/v1/alben/<Album>/…`, ein Empfänger unter
  // `/api/v1/geteilt/<Teilung>/…`. Wer das Album sehen darf, darf auch
  // etwas dazu sagen – auch ein Empfänger, der nur ansehen darf.

  /// Das Album hinter der Anfrage: das eigene [album] oder das der
  /// Teilung [teilung].
  Future<_Ort?> _ort(Request r, {String? album, String? teilung}) async {
    if (album != null) {
      final daten = await _eigenesAlbum(r, album);
      if (daten == null) return null;
      final b = await bibliotheken.fuer(kontoVon(r).id);
      return _Ort(kontoVon(r).id, daten, b.bibliothek.db);
    }
    final g = await _geteilt(r, teilung!);
    if (g == null) return null;
    return _Ort(g.teilung.besitzer, g.album, g.bereich.bibliothek.db);
  }

  /// `{kommentare: [{id, aufnahme?, name, text, angelegt, eigener,
  /// loeschbar}], gefaellt: {Aufnahme: {anzahl, ich, namen}}}` – nur zu
  /// dem, was gerade im Album liegt.
  Future<Response> _aktivitaet(Request r, _Ort? o) async {
    if (o == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final ich = kontoVon(r).id;
    final kommentare = _dienst.kommentare(o.besitzer, o.album.id);
    final gefaellt = _dienst.gefaelltIn(o.besitzer, o.album.id);
    // Nur die Aufnahmen, zu denen es etwas gibt – nicht das ganze Album.
    final drin = await o.db.sichtbarIn(o.album.id, {
      for (final k in kommentare) ?k.aufnahme,
      ...gefaellt.keys,
    });
    return _json({
      'kommentare': [
        for (final k in kommentare)
          if (k.aufnahme == null || drin.contains(k.aufnahme))
            {
              'id': k.id,
              'aufnahme': ?k.aufnahme,
              'name': k.name,
              'text': k.text,
              'angelegt': k.angelegt.toUtc().toIso8601String(),
              'eigener': k.von == ich,
              'loeschbar': k.von == ich || o.besitzer == ich,
            },
      ],
      'gefaellt': {
        for (final MapEntry(key: aufnahme, value: von) in gefaellt.entries)
          if (drin.contains(aufnahme))
            aufnahme: {
              'anzahl': von.length,
              'ich': von.contains(ich),
              'namen': [for (final k in von) ?konten.konto(k)?.name],
            },
      },
    });
  }

  /// `{text, aufnahme?}` → 201 mit dem Kommentar.
  Future<Response> _kommentiere(Request r, _Ort? o) async {
    if (o == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final Object? k;
    try {
      k = jsonDecode(await r.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    final text = k is Map ? k['text'] : null;
    final aufnahme = k is Map ? k['aufnahme'] : null;
    if (text is! String ||
        text.trim().isEmpty ||
        text.trim().length > Albumteilungen.kommentarHoechstens) {
      return _json({'fehler': 'Kommentar leer oder zu lang'}, status: 400);
    }
    if (aufnahme != null &&
        (aufnahme is! String ||
            !await o.db.sichtbarImAlbum(o.album.id, aufnahme))) {
      return _json({'fehler': 'nicht im Album'}, status: 404);
    }
    final ich = kontoVon(r);
    final Albumkommentar neu;
    try {
      neu = _dienst.kommentiere(
        besitzer: o.besitzer,
        album: o.album.id,
        aufnahme: aufnahme as String?,
        von: ich.id,
        name: ich.name,
        text: text,
      );
    } on StateError catch (e) {
      return _json({'fehler': e.message}, status: 409);
    }
    return _json({
      'id': neu.id,
      'aufnahme': ?neu.aufnahme,
      'name': neu.name,
      'text': neu.text,
      'angelegt': neu.angelegt.toUtc().toIso8601String(),
      'eigener': true,
      'loeschbar': true,
    }, status: 201);
  }

  /// Den eigenen Kommentar entfernen – der Besitzer des Albums jeden.
  Response _kommentarWeg(Request r, _Ort? o, String kommentar) {
    if (o == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final weg = _dienst.entferneKommentar(
      kommentar,
      besitzer: o.besitzer,
      album: o.album.id,
      konto: kontoVon(r).id,
    );
    return weg ? Response(204) : _json({'fehler': 'unbekannt'}, status: 404);
  }

  /// PUT: „Gefällt mir“; DELETE: nicht mehr.
  Future<Response> _gefaellt(Request r, _Ort? o, String aufnahme) async {
    if (o == null) return _json({'fehler': 'unbekannt'}, status: 404);
    if (!await o.db.sichtbarImAlbum(o.album.id, aufnahme)) {
      return _json({'fehler': 'nicht im Album'}, status: 404);
    }
    _dienst.gefaellt(
      o.besitzer,
      o.album.id,
      aufnahme,
      kontoVon(r).id,
      an: r.method == 'PUT',
    );
    return Response(204);
  }

  Future<Response> aktivitaetEigen(Request r, String album) async =>
      _aktivitaet(r, await _ort(r, album: album));
  Future<Response> aktivitaetGeteilt(Request r, String id) async =>
      _aktivitaet(r, await _ort(r, teilung: id));
  Future<Response> kommentierenEigen(Request r, String album) async =>
      _kommentiere(r, await _ort(r, album: album));
  Future<Response> kommentierenGeteilt(Request r, String id) async =>
      _kommentiere(r, await _ort(r, teilung: id));
  Future<Response> kommentarWegEigen(Request r, String album, String k) async =>
      _kommentarWeg(r, await _ort(r, album: album), k);
  Future<Response> kommentarWegGeteilt(Request r, String id, String k) async =>
      _kommentarWeg(r, await _ort(r, teilung: id), k);
  Future<Response> gefaelltEigen(Request r, String album, String a) async =>
      _gefaellt(r, await _ort(r, album: album), a);
  Future<Response> gefaelltGeteilt(Request r, String id, String a) async =>
      _gefaellt(r, await _ort(r, teilung: id), a);

  // --- Für den Empfänger ---------------------------------------------------

  /// Die Teilung [id] mit dem Album dahinter, wenn sie für das Konto der
  /// Anfrage bestimmt ist. Ist das Album weg, geht die Teilung mit.
  Future<_Geteilt?> _geteilt(Request r, String id) async {
    final t = _dienst.eine(id, kontoVon(r).id);
    if (t == null || t.empfaenger != kontoVon(r).id) return null;
    // Eine Zeitkapsel bleibt zu bis zu ihrem Tag (#612): kein Bild, kein
    // Kommentar, kein Beitrag – als gäbe es das Album noch nicht.
    if (t.verschlossen(DateTime.now())) return null;
    final bereich = await bibliotheken.fuer(t.besitzer);
    final album = (await bereich.bibliothek.db.alleAlben())
        .where((a) => a.id == t.album)
        .firstOrNull;
    if (album == null) {
      _dienst.entferneAlbum(t.besitzer, t.album);
      return null;
    }
    return _Geteilt(t, bereich, album);
  }

  /// Was mit dem Konto geteilt ist: `{alben: [{id, name, besitzer,
  /// beitragen, mitOrt, anzahl, titelbild?, titelstand?, zeitkapsel?,
  /// freiAb?}]}` – `id` ist die Kennung der Teilung, nicht die des Albums.
  /// Eine noch verschlossene Zeitkapsel (#612) trägt `zeitkapsel: true`
  /// und `freiAb`, aber weder Titelbild noch Anzahl.
  ///
  /// Je Besitzer einmal Alben, Anzahlen und Titelbilder: Vorher rechnete
  /// jedes geteilte Album sie für alle Alben seines Besitzers neu.
  Future<Response> mitMir(Request r) async {
    final ich = kontoVon(r).id;
    final teilungen = [
      for (final t in _dienst.mitKonto(ich))
        if (t.empfaenger == ich) t,
    ];
    final eintraege = <String, Map<String, Object?>>{};
    for (final besitzer in {for (final t in teilungen) t.besitzer}) {
      final db = (await bibliotheken.fuer(besitzer)).bibliothek.db;
      final alben = {for (final a in await db.alleAlben()) a.id: a};
      final eigene = [
        for (final t in teilungen)
          if (t.besitzer == besitzer) t,
      ];
      final geteilt = <AlbumData>[];
      for (final t in eigene) {
        final album = alben[t.album];
        if (album == null) {
          // Das Album ist weg; die Teilung geht mit (wie in _geteilt).
          _dienst.entferneAlbum(t.besitzer, t.album);
        } else {
          geteilt.add(album);
        }
      }
      if (geteilt.isEmpty) continue;
      final anzahlen = await db.albumAnzahlen();
      final titel = await db.albumTitelbilder(geteilt);
      final bilder = {
        for (final a in await db.assetsByIds(titel.values.toSet().toList()))
          a.id: a,
      };
      for (final t in eigene) {
        final album = alben[t.album];
        if (album == null) continue;
        // Eine verschlossene Zeitkapsel (#612): dass es sie gibt, von wem
        // und wann sie aufgeht – sonst nichts, kein Titelbild, keine Zahl.
        if (t.verschlossen(DateTime.now())) {
          eintraege[t.id] = {
            'id': t.id,
            'name': album.name,
            'besitzer': konten.konto(t.besitzer)?.name ?? '',
            'beitragen': false,
            'mitOrt': t.mitOrt,
            'anzahl': 0,
            'zeitkapsel': true,
            'freiAb': t.freiAb!.toUtc().toIso8601String(),
          };
          continue;
        }
        final bild = bilder[titel[album.id]];
        eintraege[t.id] = {
          'id': t.id,
          'name': album.name,
          'besitzer': konten.konto(t.besitzer)?.name ?? '',
          'beitragen': t.beitragen,
          'mitOrt': t.mitOrt,
          'anzahl': anzahlen[album.id] ?? 0,
          if (bild != null) 'titelbild': bild.id,
          if (bild != null) 'titelstand': bildstand(Rasterzeile.aus(bild)),
        };
      }
    }
    return _json({
      'alben': [for (final t in teilungen) ?eintraege[t.id]],
    });
  }

  /// Ein geteiltes Album: `{album: {id, name, besitzer, beitragen,
  /// mitOrt}, aufnahmen: [...]}` – die Zeilen wie im eigenen Raster, ohne
  /// die Marken des Besitzers und ohne Erlaubnis ohne den Ort
  /// ([zeileOhneOrt]), dazu `von`, wenn ein anderes Konto sie beigetragen
  /// hat, und `eigene`, wenn es dieses war.
  Future<Response> album(Request r, String id) async {
    final g = await _geteilt(r, id);
    if (g == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final aufnahmen = await g.bereich.bibliothek.db.albumAufnahmen(g.album.id);
    final von = _dienst.beitragende(
      g.teilung.besitzer,
      aufnahmen.map((a) => a.id),
    );
    final ich = kontoVon(r).id;
    final mitOrt = g.teilung.mitOrt;
    // Was in einer Privatzone des Besitzers liegt, kommt auch mit der
    // Erlaubnis ohne Ort (#542).
    final zonen = await g.bereich.bibliothek.db.privatzonen();
    return _json({
      'album': {
        'id': id,
        'name': g.album.name,
        'beschreibung': ?g.album.beschreibung,
        'besitzer': konten.konto(g.teilung.besitzer)?.name ?? '',
        'beitragen': g.teilung.beitragen,
        'mitOrt': mitOrt,
      },
      'aufnahmen': [
        for (final a in aufnahmen)
          {
            ...partnerzeileAlsJson(
              Rasterzeile.aus(a),
              mitOrt: zonen.ortErlaubt(mitOrt, a.latitude, a.longitude),
            ),
            if (von[a.id] case final b?) 'von': b.name,
            if (von[a.id]?.konto == ich) 'eigene': true,
          },
      ],
    });
  }

  /// Eine Datei einer Aufnahme aus einem geteilten Album – nur, was gerade
  /// darin liegt, oder die Videohälfte eines Live Photos darin.
  Future<Response> aufnahmedatei(
    Request r,
    String id,
    String aufnahme,
    String art,
  ) async {
    if (!_arten.contains(art)) return Response.notFound(null);
    final g = await _geteilt(r, id);
    if (g == null) return Response.notFound(null);
    final db = g.bereich.bibliothek.db;
    final a = await db.assetById(aufnahme);
    if (a == null || a.isLocked || a.isTrashed) return Response.notFound(null);
    final kandidaten = [a.id, ?a.linkedAssetId];
    final drin =
        await (db.select(db.albumAssets)..where(
              (t) => t.albumId.equals(g.album.id) & t.assetId.isIn(kandidaten),
            ))
            .get();
    if (drin.isEmpty) return Response.notFound(null);
    return datei(
      r,
      g.bereich,
      a,
      art,
      ohneOrt: !g.teilung.mitOrt || await db.inPrivatzone(a),
    );
  }

  /// Eine Aufnahme ins geteilte Album legen: der Körper ist die Datei,
  /// `?name=` ihr Name, `?geaendert=` ihre Änderungszeit in Millisekunden.
  /// → 201 `{aufnahme, ausgang}`; `ausgang` ist `imported` oder
  /// `duplicateSkipped` (dann lag sie beim Besitzer schon und kommt nur
  /// ins Album). 409, wenn sie beim Besitzer gesperrt ist oder im
  /// Papierkorb liegt ([Bibliothek.verborgen]).
  Future<Response> beitrag(Request r, String id) async {
    final g = await _geteilt(r, id);
    if (g == null) return _json({'fehler': 'unbekannt'}, status: 404);
    if (!g.teilung.beitragen) {
      return _json({'fehler': 'nur ansehen'}, status: 403);
    }
    if (speicher?.voll ?? false) {
      return _json({'fehler': 'Der Speicher ist voll.'}, status: 507);
    }
    final laenge = int.tryParse(r.headers['content-length'] ?? '');
    if (laenge == null) return _json({'fehler': 'Länge fehlt'}, status: 411);
    if (laenge <= 0 || laenge > hoechstensBeitrag) {
      return _json({'fehler': 'Datei zu gross'}, status: 413);
    }
    final besitzer = g.teilung.besitzer;
    // Bis zum Import reserviert, damit gleichzeitige Beiträge einander
    // sehen (#754); jeder Ausgang unten gibt den Platz frei.
    final kontingent = await belegungen?.reserviere(besitzer, laenge);
    if (belegungen != null && kontingent == null) {
      return _json(kontingentVoll(fremd: true), status: 507);
    }
    // Ob diese Datei mit allem, was gerade ankommt, noch passt – nicht nur
    // nach dem Stand der letzten Messung. Zugesagt wird mit dem Gelesenen
    // (Speicherwaechter.sageZu, #483).
    final platz = speicher?.sageZu(laenge);
    if (speicher != null && platz == null) {
      kontingent?.freigeben();
      return _json({'fehler': 'Der Speicher ist voll.'}, status: 507);
    }
    final b = g.bereich.bibliothek;
    final q = r.url.queryParameters;
    // Ein Rest nach einem Absturz geht beim nächsten Öffnen der Bibliothek
    // (Bibliotheken.fuer).
    final Directory ordner;
    try {
      ordner = await (await Directory(
        p.join(b.ordner.path, 'kontobeitraege'),
      ).create(recursive: true)).createTemp('beitrag_');
    } catch (_) {
      platz?.gib(geschrieben: false);
      kontingent?.freigeben();
      rethrow;
    }
    var importiert = false;
    try {
      final datei = File(
        p.join(ordner.path, Gastbeitraege.bereinigt(q['name'] ?? 'beitrag')),
      );
      final int geschrieben;
      try {
        geschrieben = await schreibeUpload(
          r.read(),
          datei,
          laenge: laenge,
          platz: platz,
          leerlauf: leerlauf,
        );
      } on TimeoutException {
        return _json(
          {'fehler': 'Zeitüberschreitung'},
          status: 408,
          kopf: {'connection': 'close'},
        );
      } on SpeicherVoll {
        return _json(
          {'fehler': 'Der Speicher ist voll.'},
          status: 507,
          kopf: {'connection': 'close'},
        );
      }
      if (geschrieben != laenge) {
        return _json({'fehler': 'unvollständig'}, status: 400);
      }
      if (zeitpunktAus(zeitAusText(q['geaendert'])) case final zeit?) {
        await datei.setLastModified(zeit);
      }
      final ergebnis = await b.importe.importFile(datei.path);
      var aufnahme = ergebnis.assetId;
      if (ergebnis.outcome == ImportOutcome.imported && aufnahme != null) {
        importiert = true;
        kontingent?.angenommen();
        final ich = kontoVon(r);
        _dienst.vermerkeBeitrag(
          besitzer: g.teilung.besitzer,
          aufnahme: aufnahme,
          von: ich.id,
          name: ich.name,
          album: g.album.id,
        );
        try {
          await b.nachbearbeitung.neueAufnahme(aufnahme);
        } catch (f) {
          protokoll('Nachbearbeitung eines Beitrags gescheitert: $f');
        }
        g.bereich.auswertung.anstossen();
      } else if (ergebnis.outcome == ImportOutcome.duplicateSkipped) {
        aufnahme = await b.kennungFuer(
          (await sha256.bind(datei.openRead()).first).toString(),
        );
        // Gesperrt oder im Papierkorb: nicht ins Album und ohne Kennung.
        if (aufnahme != null && await b.verborgen(aufnahme)) {
          return _json({
            'fehler': 'Diese Datei lässt sich nicht beitragen.',
          }, status: 409);
        }
      }
      if (aufnahme == null) {
        return _json({
          'fehler': 'Import gescheitert: ${ergebnis.error}',
        }, status: 415);
      }
      // Als Befehl wie jede Änderung am Album: So erfahren die Geräte des
      // Besitzers davon.
      // Auf die sichtbare Fassung: Liegt die Datei schon verdeckt in einem
      // Stapel (dasselbe Foto als HEIC), zeigte das Album sie sonst nicht.
      await b.db.fuehreAus(
        AlbumFuellen(g.album.id, [await b.db.sichtbareFassung(aufnahme)]),
      );
      return _json({
        'aufnahme': aufnahme,
        'ausgang': ergebnis.outcome.name,
      }, status: 201);
    } finally {
      await ordner.delete(recursive: true);
      // Importiert liegt sie in der Bibliothek; sonst ist sie wieder weg.
      platz?.gib(geschrieben: importiert);
      kontingent?.freigeben();
    }
  }

  /// Nimmt eine Aufnahme, die das Konto der Anfrage beigetragen hat,
  /// wieder aus dem Album (#290). Liegt sie in keinem anderen Album des
  /// Besitzers, kommt sie in dessen Papierkorb – von dort holt er sie
  /// zurück, wenn er sie behalten will. → 200 `{papierkorb}`; 403, wenn
  /// sie nicht von diesem Konto kam.
  Future<Response> beitragEntfernen(
    Request r,
    String id,
    String aufnahme,
  ) async {
    final g = await _geteilt(r, id);
    if (g == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final von = _dienst.beitragende(g.teilung.besitzer, [aufnahme])[aufnahme];
    if (von?.konto != kontoVon(r).id) {
      return _json({'fehler': 'nicht dein Beitrag'}, status: 403);
    }
    final db = g.bereich.bibliothek.db;
    final alben = {
      for (final z in await (db.select(
        db.albumAssets,
      )..where((t) => t.assetId.equals(aufnahme))).get())
        z.albumId,
    };
    if (!alben.contains(g.album.id)) {
      return _json({'fehler': 'nicht im Album'}, status: 404);
    }
    // Als Befehle wie jede andere Änderung: So erfahren die Geräte des
    // Besitzers davon.
    await db.fuehreAus(AusAlbumNehmen(g.album.id, [aufnahme]));
    final papierkorb = alben.length == 1;
    if (papierkorb) await db.fuehreAus(InDenPapierkorb([aufnahme]));
    return _json({'papierkorb': papierkorb});
  }

  /// Der Empfänger will das Album nicht mehr sehen.
  Future<Response> verlassen(Request r, String id) async {
    final ich = kontoVon(r).id;
    final t = _dienst.eine(id, ich);
    if (t == null || t.empfaenger != ich) {
      return _json({'fehler': 'unbekannt'}, status: 404);
    }
    _dienst.entferne(id, ich);
    return Response(204);
  }
  // --- Albumregeln (#298) -------------------------------------------------
  //
  // Ein eigenes Album füllt sich selbst mit den Fotos bestimmter Personen.
  // Gefüllt wird sofort beim Speichern und danach im Takt des
  // Albumregelablaufs – neue Fotos und neu erkannte Gesichter kommen über
  // den Abgleich, ohne dass jemand Bescheid sagt.

  Albumregeln get _regeln => konten.albumregeln;

  Future<Map<String, Object?>> _regelJson(AppDatabase db, Albumregel r) async {
    final da = await vorhandenePersonen(db, r.personen);
    return {
      'personen': [
        for (final p in r.personen)
          if (da[p] case final name?) {'id': p, 'name': name},
      ],
      // Personen, die es nicht mehr gibt (zusammengeführt, gelöscht).
      'fehlend': r.personen.where((p) => !da.containsKey(p)).length,
      'alle': r.alle,
      'ab': ?_tag(r.ab),
    };
  }

  /// `{regel: {personen: [{id, name}], fehlend, alle, ab?} | null}`.
  Future<Response> regel(Request r, String album) async {
    if (await _eigenesAlbum(r, album) == null) {
      return _json({'fehler': 'Album unbekannt'}, status: 404);
    }
    final ich = kontoVon(r).id;
    final regel = _regeln.regel(ich, album);
    final db = (await bibliotheken.fuer(ich)).bibliothek.db;
    return _json({'regel': regel == null ? null : await _regelJson(db, regel)});
  }

  /// `{personen: [Kennung], alle?, ab?: "JJJJ-MM-TT"}` → legt die Regel an
  /// oder ersetzt sie und füllt das Album gleich: `{regel, dazu}`.
  Future<Response> regelSetzen(Request r, String album) async {
    if (await _eigenesAlbum(r, album) == null) {
      return _json({'fehler': 'Album unbekannt'}, status: 404);
    }
    final Object? k;
    try {
      k = jsonDecode(await r.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    if (k is! Map) return _json({'fehler': 'kein JSON'}, status: 400);
    final personen = _personenAus(k['personen']);
    if (personen == null ||
        personen.isEmpty ||
        personen.length > Albumregeln.hoechstensPersonen) {
      return _json({
        'fehler': '1 bis ${Albumregeln.hoechstensPersonen} Personen',
      }, status: 400);
    }
    final ab = _tagAus(k['ab']);
    if (ab case (fehler: true, tag: _)) {
      return _json({'fehler': 'Datum unlesbar'}, status: 400);
    }
    final ich = kontoVon(r).id;
    final bereich = await bibliotheken.fuer(ich);
    final db = bereich.bibliothek.db;
    if ((await vorhandenePersonen(db, personen)).length != personen.length) {
      return _json({'fehler': 'Person unbekannt'}, status: 404);
    }
    final regel = _regeln.setze(
      besitzer: ich,
      album: album,
      personen: personen,
      alle: k['alle'] == true,
      ab: ab.tag,
    );
    final dazu = await fuelleAlbum(bereich, _regeln, regel);
    return _json({'regel': await _regelJson(db, regel), 'dazu': dazu});
  }

  /// Das Album füllt sich nicht mehr selbst; was darin liegt, bleibt.
  Future<Response> regelEntfernen(Request r, String album) async {
    _regeln.entferne(kontoVon(r).id, album);
    return Response(204);
  }

  // --- Partnerfreigabe (#293) ---------------------------------------------
  //
  // Ein Konto lässt ein anderes seine Bibliothek sehen – wie ein geteiltes
  // Album, nur ohne Album: die Zeitleiste, seitenweise, ohne Gesperrtes
  // und Papierkorb, ohne die Marken des Besitzers. Beitragen geht hier
  // nicht; dafür gibt es geteilte Alben.
  //
  // Seit #299 wahlweise nur ab einem Tag und nur mit bestimmten Personen.
  // Die Einschränkung gilt für alles, auch für jede einzelne Datei – nicht
  // nur für die Liste.

  /// `{meine: [{konto, name, ab?, personen?: [{id, name}], mitOrt,
  /// gruppe?: {id, name}}], gruppen: [{id, name, mitOrt}], mitMir: [{konto,
  /// name, anzahl, titelbild?, titelstand?, inZeitleiste, eingeschraenkt,
  /// mitOrt}]}` – wen dieses Konto seine Bibliothek sehen lässt (einzeln
  /// oder über Familiengruppen, #724), und wessen Bibliothek es sieht.
  Future<Response> partner(Request r) async {
    // Was als Nachlass fällig ist, gilt vor dem Nachsehen (#300).
    konten.nachlass.gibFaelligeFrei();
    final ich = kontoVon(r).id;
    final mitMir = <Map<String, Object?>>[];
    for (final f in _dienst.freigabenMit(ich)) {
      final k = konten.konto(f.besitzer);
      if (k == null) continue;
      final db = (await bibliotheken.fuer(f.besitzer)).bibliothek.db;
      final b = freigabeBedingung(ab: f.ab, personen: f.personen);
      // Gezählt wird, was die Zeitleiste der Freigabe zeigt (partnerzeilen):
      // ohne das Archiv des Besitzers.
      final anzahl = await db
          .customSelect(
            'SELECT count(*) AS n FROM assets WHERE $zeitleisteSichtbar${b.sql}',
            variables: b.werte,
          )
          .getSingle();
      final titel = await db
          .customSelect(
            'SELECT $rasterSpalten FROM assets WHERE $zeitleisteSichtbar${b.sql} '
            'ORDER BY coalesce(datum_von,file_created_at) DESC, id DESC LIMIT 1',
            variables: b.werte,
          )
          .getSingleOrNull();
      final t = titel == null ? null : Rasterzeile.ausZeile(titel);
      mitMir.add({
        'konto': k.id,
        'name': k.name,
        'anzahl': anzahl.read<int>('n'),
        'titelbild': ?t?.id,
        if (t != null) 'titelstand': bildstand(t),
        'inZeitleiste': f.inZeitleiste,
        'eingeschraenkt': f.eingeschraenkt,
        'mitOrt': f.mitOrt,
      });
    }
    final meine = <Map<String, Object?>>[];
    final freigaben = _dienst.freigabenVon(ich);
    final gruppen = [
      for (final g in konten.familiengruppen.vonBesitzer(ich))
        if (g.partner) g,
    ];
    final gruppennamen = {for (final g in gruppen) g.id: g.name};
    final eigene = freigaben.any((f) => f.personen != null)
        ? (await bibliotheken.fuer(ich)).bibliothek.db
        : null;
    for (final f in freigaben) {
      final k = konten.konto(f.partner);
      if (k == null) continue;
      final da = f.personen == null || eigene == null
          ? const <String, String>{}
          : await vorhandenePersonen(eigene, f.personen!);
      meine.add({
        'konto': k.id,
        'name': k.name,
        'ab': ?_tag(f.ab),
        if (f.personen case final ps?)
          'personen': [
            for (final p in ps)
              if (da[p] case final name?) {'id': p, 'name': name},
          ],
        // Zusammengeführt oder gelöscht: Die Einschränkung gilt weiter.
        if (f.personen case final ps?)
          'fehlend': ps.where((p) => !da.containsKey(p)).length,
        'mitOrt': f.mitOrt,
        if (f.gruppe case final g?)
          'gruppe': {'id': g, 'name': gruppennamen[g] ?? ''},
      });
    }
    return _json({
      'meine': meine,
      'gruppen': [
        for (final g in gruppen)
          {'id': g.id, 'name': g.name, 'mitOrt': g.partnerMitOrt},
      ],
      'mitMir': mitMir,
    });
  }

  /// Lässt [konto] die eigene Bibliothek sehen. Mit `{ab?, personen?}` im
  /// Körper nur ab diesem Tag und nur mit diesen Personen (#299) – das
  /// gilt dann auch für eine schon bestehende Freigabe. Ohne Körper bleibt
  /// eine bestehende, wie sie ist; ein leerer hebt die Einschränkung auf.
  /// `mitOrt` (#463) sagt, ob [konto] den Ort bekommt; allein im Körper
  /// ändert es nur das, fehlt es, bleibt es, wie es war (neu: ohne Ort).
  ///
  /// Sieht [konto] die Bibliothek über eine Familiengruppe (#724), ändert
  /// sie sich nur dort (409), ausser mit `einzeln: true` – wie bei
  /// [teile].
  Future<Response> partnerSetzen(Request r, String konto) async {
    final ich = kontoVon(r).id;
    if (konto == ich || konten.konto(konto) == null) {
      return _json({'fehler': 'Konto unbekannt'}, status: 404);
    }
    final text = await r.readAsString();
    Map<Object?, Object?>? k;
    if (text.trim().isNotEmpty) {
      try {
        final j = jsonDecode(text);
        if (j is! Map) return _json({'fehler': 'kein JSON'}, status: 400);
        k = j;
      } on FormatException {
        return _json({'fehler': 'kein JSON'}, status: 400);
      }
    }
    DateTime? ab;
    List<String>? personen;
    final mitOrt = k?['mitOrt'];
    if (mitOrt != null && mitOrt is! bool) {
      return _json({'fehler': 'mitOrt unlesbar'}, status: 400);
    }
    if (_dienst.partnerfreigabe(ich, konto)?.gruppe != null &&
        k?['einzeln'] != true) {
      return _json({'fehler': 'über eine Gruppe geteilt'}, status: 409);
    }
    // Ein Körper setzt die Einschränkung (ein leerer hebt sie auf) – nur
    // einer, der allein `mitOrt` ändert, lässt sie, wie sie ist.
    final einschraenken =
        k != null &&
        (k.containsKey('ab') ||
            k.containsKey('personen') ||
            !k.containsKey('mitOrt'));
    if (einschraenken) {
      final tag = _tagAus(k['ab']);
      if (tag.fehler) return _json({'fehler': 'Datum unlesbar'}, status: 400);
      ab = tag.tag;
      if (k['personen'] != null) {
        personen = _personenAus(k['personen']);
        if (personen == null ||
            personen.length > Albumteilungen.hoechstensPersonen) {
          return _json({
            'fehler': 'höchstens ${Albumteilungen.hoechstensPersonen} Personen',
          }, status: 400);
        }
        final db = (await bibliotheken.fuer(ich)).bibliothek.db;
        if ((await vorhandenePersonen(db, personen)).length !=
            personen.length) {
          return _json({'fehler': 'Person unbekannt'}, status: 404);
        }
      }
    }
    _dienst.partnerSetzen(ich, konto, mitOrt: mitOrt as bool?);
    if (einschraenken) {
      _dienst.partnerEinschraenken(ich, konto, ab: ab, personen: personen);
    }
    return Response(204);
  }

  /// Hört auf, [konto] die eigene Bibliothek sehen zu lassen – wie bei
  /// [nichtMehrTeilen] nicht, wenn es sie über eine Familiengruppe sieht.
  /// Gibt eine Gruppe sie ihm auch, bleibt die Zeile und gilt fortan über
  /// sie: mit dem Schalter für seine Zeitleiste und dem Tag der Freigabe.
  Response partnerEntfernen(Request r, String konto) {
    final ich = kontoVon(r).id;
    if (_dienst.partnerfreigabe(ich, konto)?.gruppe != null) {
      return _json({'fehler': 'über eine Gruppe geteilt'}, status: 409);
    }
    _dienst.nachlasszugangZurueck(ich, konto);
    konten.familiengruppen.gleichePartnerAb(
      ich,
      konto,
      einfuegen: false,
      eigeneAufheben: true,
    );
    return Response(204);
  }

  /// Höchstens so viele Aufnahmen übernimmt eine Anfrage (#700); die Apps
  /// schicken grössere Mengen in Teilen.
  static const uebernehmenHoechstens = 50;

  /// Fotos aus der Bibliothek von [konto] in die eigene übernehmen (#700):
  /// `{aufnahmen: [kennung, …]}` → siehe [_uebernimm]. Nur, was die
  /// Freigabe zeigt; ohne Ortsfreigabe und aus einer Privatzone ohne Ort.
  Future<Response> partnerUebernehmen(Request r, String konto) async {
    final ich = kontoVon(r);
    final f = _dienst.partnerfreigabe(konto, ich.id);
    if (f == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final ids = await _uebernahmeliste(r);
    if (ids == null) {
      return _json({'fehler': 'aufnahmen fehlen'}, status: 400);
    }
    final bereich = await bibliotheken.fuer(konto);
    final db = bereich.bibliothek.db;
    final zonen = await privatzonenFuer(f, db);
    final name = konten.konto(konto)?.name ?? konto;
    return _uebernimm(r, bereich, ids, (a) async {
      if (!await _partnerZeigt(f, db, [a.id])) return null;
      return (
        ohneOrt: !f.mitOrt || await db.inPrivatzone(a, zonen: zonen),
        herkunft: Herkunft(
          art: Herkunft.partner,
          konto: konto,
          name: name,
          aufnahme: a.id,
          am: DateTime.now(),
        ),
      );
    });
  }

  /// Fotos aus einem geteilten Album in die eigene Bibliothek übernehmen
  /// (#700) – wie [partnerUebernehmen], nur was gerade im Album liegt.
  Future<Response> geteiltUebernehmen(Request r, String id) async {
    final g = await _geteilt(r, id);
    if (g == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final ids = await _uebernahmeliste(r);
    if (ids == null) {
      return _json({'fehler': 'aufnahmen fehlen'}, status: 400);
    }
    final db = g.bereich.bibliothek.db;
    final drin = {
      for (final z in await (db.select(
        db.albumAssets,
      )..where((t) => t.albumId.equals(g.album.id))).get())
        z.assetId,
    };
    final besitzer = g.teilung.besitzer;
    final name = konten.konto(besitzer)?.name ?? besitzer;
    return _uebernimm(r, g.bereich, ids, (a) async {
      if (!drin.contains(a.id)) return null;
      return (
        ohneOrt: !g.teilung.mitOrt || await db.inPrivatzone(a),
        herkunft: Herkunft(
          art: Herkunft.geteiltesAlbum,
          konto: besitzer,
          name: name,
          aufnahme: a.id,
          album: id,
          albumName: g.album.name,
          am: DateTime.now(),
        ),
      );
    });
  }

  /// Die Kennungen aus `{aufnahmen: [...]}`; `null`, wenn keine Liste
  /// von höchstens [uebernehmenHoechstens] Kennungen.
  Future<List<String>?> _uebernahmeliste(Request r) async {
    final Object? k;
    try {
      k = jsonDecode(await r.readAsString());
    } on FormatException {
      return null;
    }
    final liste = k is Map ? k['aufnahmen'] : null;
    if (liste is! List ||
        liste.isEmpty ||
        liste.length > uebernehmenHoechstens) {
      return null;
    }
    final ids = <String>[];
    for (final w in liste) {
      if (w is! String || w.isEmpty || w.length > 200) return null;
      ids.add(w);
    }
    return ids.toSet().toList();
  }

  /// Übernimmt [ids] aus der Bibliothek in [quelle] in die des Kontos der
  /// Anfrage (#700): das Original – ohne Ort, wo [pruefe] es sagt –, dazu
  /// Aufnahmezeit, Beschreibung, Urheber und Rechte und, wenn erlaubt, den
  /// Ort ([uebernimmAngaben]). Eingelesen wird es wie jede Datei; was dort
  /// mit derselben Prüfsumme schon liegt oder schon aus derselben Quelle
  /// übernommen wurde, kommt nicht noch einmal. Die Kopie gehört danach
  /// dem Konto der Anfrage und zählt zu seinem Speicher: Sie bleibt, wenn
  /// die Freigabe endet oder der andere sein Original löscht.
  ///
  /// → 200 `{ergebnisse: [{quelle, aufnahme?, ausgang}]}`, `ausgang` je
  /// Aufnahme: `imported`, `duplicateSkipped` (dieselbe Datei lag schon
  /// da), `schonDa` (schon übernommen), `verborgen` (liegt gesperrt oder
  /// im Papierkorb), `wartet` (die Fassung ohne Ort eines Videos entsteht
  /// noch – später noch einmal), `fehlt` (die Freigabe zeigt sie nicht),
  /// `voll` (der Speicher reicht nicht oder – dann mit `code`
  /// [kontingentVollCode] – die Grenze des Kontos; danach kommt nichts
  /// mehr) oder
  /// `fehler`. [pruefe] gibt für eine Aufnahme, die die Freigabe nicht
  /// zeigt, `null`.
  Future<Response> _uebernimm(
    Request r,
    Kontobereich quelle,
    List<String> ids,
    Future<_Uebernahme?> Function(AssetData a) pruefe,
  ) async {
    if (speicher?.voll ?? false) {
      return _json({'fehler': 'Der Speicher ist voll.'}, status: 507);
    }
    final konto = kontoVon(r).id;
    final ziel = await bibliotheken.fuer(konto);
    final ergebnisse = <Map<String, Object?>>[];
    var neu = 0;
    for (final id in ids) {
      final e = await _uebernimmEine(
        ziel.bibliothek,
        konto,
        quelle,
        id,
        pruefe,
      );
      ergebnisse.add({'quelle': id, ...e});
      if (e['ausgang'] == 'imported') neu++;
      if (e['ausgang'] == 'voll') break;
    }
    if (neu > 0) ziel.auswertung.anstossen();
    return _json({'ergebnisse': ergebnisse});
  }

  Future<Map<String, Object?>> _uebernimmEine(
    Bibliothek b,
    String konto,
    Kontobereich quelle,
    String id,
    Future<_Uebernahme?> Function(AssetData a) pruefe,
  ) async {
    final a = await quelle.bibliothek.db.assetById(id);
    if (a == null || a.isLocked || a.isTrashed) return {'ausgang': 'fehlt'};
    final w = await pruefe(a);
    if (w == null) return {'ausgang': 'fehlt'};
    if (await uebernommeneAufnahme(
          b.db,
          konto: w.herkunft.konto,
          aufnahme: a.id,
        )
        case final schon?) {
      return await b.verborgen(schon)
          ? {'ausgang': 'verborgen'}
          : {'aufnahme': schon, 'ausgang': 'schonDa'};
    }
    // Dieselbe Auslieferung wie für den Empfänger im Browser: ohne Ort
    // die Fassung ohne Ortsangaben, sonst das Original.
    final antwort = await datei(
      Request('GET', Uri.parse('http://intern/uebernehmen')),
      quelle,
      a,
      'original',
      ohneOrt: w.ohneOrt,
    );
    if (antwort.statusCode != 200) {
      await antwort.read().drain<void>();
      return {'ausgang': antwort.statusCode == 202 ? 'wartet' : 'fehler'};
    }
    final laenge = antwort.contentLength;
    // Die Kopie zählt zur Grenze des übernehmenden Kontos (#698), bis zum
    // Import reserviert (#754).
    final kontingent = await belegungen?.reserviere(
      konto,
      laenge ?? a.fileSizeBytes,
    );
    if (belegungen != null && kontingent == null) {
      await antwort.read().drain<void>();
      return {'ausgang': 'voll', 'code': kontingentVollCode};
    }
    final platz = speicher?.sageZu(laenge ?? a.fileSizeBytes);
    if (speicher != null && platz == null) {
      kontingent?.freigeben();
      await antwort.read().drain<void>();
      return {'ausgang': 'voll'};
    }
    var importiert = false;
    Directory? ordner;
    try {
      // Ein Rest nach einem Absturz geht wie bei den Beiträgen beim
      // nächsten Öffnen der Bibliothek.
      ordner = await (await Directory(
        p.join(b.ordner.path, 'kontobeitraege'),
      ).create(recursive: true)).createTemp('uebernahme_');
      final datei = File(
        p.join(ordner.path, _uebernahmename(a, antwort, w.ohneOrt)),
      );
      if (laenge == null) {
        await antwort.read().pipe(datei.openWrite());
      } else {
        try {
          final geschrieben = await schreibeUpload(
            antwort.read(),
            datei,
            laenge: laenge,
            platz: platz,
            leerlauf: leerlauf,
          );
          if (geschrieben != laenge) return {'ausgang': 'fehler'};
        } on SpeicherVoll {
          return {'ausgang': 'voll'};
        } on TimeoutException {
          return {'ausgang': 'fehler'};
        }
      }
      final ergebnis = await b.importe.importFile(datei.path);
      final aufnahme = ergebnis.assetId;
      if (ergebnis.outcome == ImportOutcome.imported && aufnahme != null) {
        importiert = true;
        kontingent?.angenommen(await datei.length());
        await uebernimmAngaben(
          b.db,
          aufnahme,
          a,
          mitOrt: !w.ohneOrt,
          herkunft: w.herkunft,
        );
        try {
          await b.nachbearbeitung.neueAufnahme(aufnahme);
        } catch (f) {
          protokoll('Nachbearbeitung einer Übernahme gescheitert: $f');
        }
        return {'aufnahme': aufnahme, 'ausgang': 'imported'};
      }
      if (ergebnis.outcome == ImportOutcome.duplicateSkipped) {
        final da = await b.kennungFuer(
          (await sha256.bind(datei.openRead()).first).toString(),
        );
        if (da == null) return {'ausgang': 'fehler'};
        return await b.verborgen(da)
            ? {'ausgang': 'verborgen'}
            : {'aufnahme': da, 'ausgang': 'duplicateSkipped'};
      }
      protokoll('Übernahme von $id gescheitert: ${ergebnis.error}');
      return {'ausgang': 'fehler'};
    } finally {
      await ordner?.delete(recursive: true);
      platz?.gib(geschrieben: importiert);
      kontingent?.freigeben();
    }
  }

  /// Der Name, unter dem die übernommene Datei eingelesen wird: der des
  /// Originals – ohne Ort mit der Endung der Fassung, die kam (ein HEIC
  /// kommt dann als JPEG, ein Video als MP4).
  static String _uebernahmename(AssetData a, Response antwort, bool ohneOrt) {
    final name = Gastbeitraege.bereinigt(a.originalFileName);
    if (!ohneOrt) return name;
    final typ = antwort.headers['content-type'] ?? '';
    final endung = typ.startsWith('image/jpeg')
        ? '.jpg'
        : typ.startsWith('video/mp4')
        ? '.mp4'
        : null;
    final bisher = p.extension(name).toLowerCase();
    if (endung == null ||
        bisher == endung ||
        (endung == '.jpg' && bisher == '.jpeg')) {
      return name;
    }
    return '${p.basenameWithoutExtension(name)}$endung';
  }

  /// Will die Bibliothek von [konto] nicht mehr sehen.
  Response partnerVerlassen(Request r, String konto) {
    _dienst.partnerEntfernen(konto, kontoVon(r).id);
    return Response(204);
  }

  /// `{an}` → die Fotos von [konto] in der eigenen Zeitleiste zeigen oder
  /// nicht mehr (#299).
  Future<Response> partnerZeitleiste(Request r, String konto) async {
    final Object? k;
    try {
      k = jsonDecode(await r.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    final an = k is Map && k['an'] == true;
    return _dienst.partnerInZeitleiste(konto, kontoVon(r).id, an: an)
        ? Response(204)
        : _json({'fehler': 'unbekannt'}, status: 404);
  }

  /// Die Zeitleiste von [konto], wenn es die Anfrage sie sehen lässt:
  /// `{name, aufnahmen: [...], weiter}` – `?nach=` blättert weiter (wie
  /// `/api/v1/aufnahmen`), `?anzahl=` höchstens 1000.
  Future<Response> partnerAufnahmen(Request r, String konto) async {
    final f = _dienst.partnerfreigabe(konto, kontoVon(r).id);
    if (f == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final db = (await bibliotheken.fuer(konto)).bibliothek.db;
    final q = r.url.queryParameters;
    final anzahl = (int.tryParse(q['anzahl'] ?? '') ?? 300).clamp(1, 1000);
    final nach = q['nach']?.split('~');
    // Wie in der eigenen Zeitleiste: Was kein Lesezeichen ist, fängt
    // vorn an – auch eine Zeit, die DateTime nicht fasst (vorher ein 500).
    final zeit = nach != null && nach.length == 2
        ? lesezeichenzeit(nach[0])
        : null;
    final ab = zeit == null ? null : (zeit: zeit, id: nach![1]);
    final liste = await partnerzeilen(db, f, anzahl: anzahl, nach: ab);
    final zonen = await privatzonenFuer(f, db);
    return _json({
      'name': konten.konto(konto)?.name ?? '',
      'aufnahmen': [
        for (final z in liste)
          partnerzeileAlsJson(
            z,
            mitOrt: zonen.ortErlaubt(f.mitOrt, z.latitude, z.longitude),
          ),
      ],
      'weiter': liste.length < anzahl
          ? null
          : '${liste.last.sortierZeitpunkt.millisecondsSinceEpoch}~${liste.last.id}',
    });
  }

  /// Eine Datei aus der Bibliothek von [konto] – nichts Gesperrtes, nichts
  /// aus dem Papierkorb, und bei einer eingeschränkten Freigabe nur, was
  /// sie zeigt (oder die Videohälfte eines Live Photos darin).
  Future<Response> partnerDatei(
    Request r,
    String konto,
    String aufnahme,
    String art,
  ) async {
    final f = _dienst.partnerfreigabe(konto, kontoVon(r).id);
    if (!_arten.contains(art) || f == null) return Response.notFound(null);
    final bereich = await bibliotheken.fuer(konto);
    final db = bereich.bibliothek.db;
    final a = await db.assetById(aufnahme);
    if (a == null || a.isLocked || a.isTrashed) return Response.notFound(null);
    if (!await _partnerZeigt(f, db, [a.id, ?a.linkedAssetId])) {
      return Response.notFound(null);
    }
    return datei(
      r,
      bereich,
      a,
      art,
      ohneOrt:
          !f.mitOrt ||
          await db.inPrivatzone(a, zonen: await privatzonenFuer(f, db)),
    );
  }
}

/// Ob die Partnerfreigabe [f] eine der [kandidaten] zeigt – bei einer
/// eingeschränkten nur, was ihre Bedingung trifft.
Future<bool> _partnerZeigt(
  Partnerfreigabe f,
  AppDatabase db,
  List<String> kandidaten,
) async {
  if (!f.eingeschraenkt) return true;
  final b = freigabeBedingung(ab: f.ab, personen: f.personen);
  final drin = await db
      .customSelect(
        'SELECT 1 FROM assets WHERE id IN '
        '(${List.filled(kandidaten.length, '?').join(', ')}) '
        'AND $rasterSichtbar${b.sql} LIMIT 1',
        variables: [
          for (final k in kandidaten) Variable<String>(k),
          ...b.werte,
        ],
      )
      .getSingleOrNull();
  return drin != null;
}

/// Was das Übernehmen (#700) über eine Aufnahme der Quelle wissen muss:
/// ob sie ohne Ort kommt, und woher sie stammt.
typedef _Uebernahme = ({bool ohneOrt, Herkunft herkunft});

/// Eine Tageszahl als `JJJJ-MM-TT`, wie sie Browser und Apps schicken.
String? _tag(DateTime? t) => t == null
    ? null
    : '${t.year.toString().padLeft(4, '0')}-'
          '${t.month.toString().padLeft(2, '0')}-'
          '${t.day.toString().padLeft(2, '0')}';

/// Liest `JJJJ-MM-TT` als Tagesbeginn in der Ortszeit des Servers, wie
/// `aufgenommen` in den Zeilen. `null` oder leer heisst: kein Tag.
({DateTime? tag, bool fehler}) _tagAus(Object? w) {
  if (w == null || w == '') return (tag: null, fehler: false);
  if (w is! String) return (tag: null, fehler: true);
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(w);
  if (m == null) return (tag: null, fehler: true);
  final t = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  if (t.month != int.parse(m[2]!) || t.day != int.parse(m[3]!)) {
    return (tag: null, fehler: true);
  }
  return (tag: t, fehler: false);
}

/// Eine Liste von Personenkennungen aus dem Körper – `null`, wenn sie
/// keine ist.
List<String>? _personenAus(Object? w) {
  if (w is! List) return null;
  final ps = <String>[];
  for (final p in w) {
    if (p is! String || p.isEmpty || p.length > 100) return null;
    ps.add(p);
  }
  return ps.toSet().toList();
}

/// Die Zeitleiste einer Partnerfreigabe [f] aus der Bibliothek [db] des
/// Besitzers, seitenweise nach Aufnahmezeit – für die eigene Seite der
/// Bibliothek und für die gemischte Zeitleiste (#299).
Future<List<Rasterzeile>> partnerzeilen(
  AppDatabase db,
  Partnerfreigabe f, {
  required int anzahl,
  ({DateTime zeit, String id})? nach,
}) async {
  final b = freigabeBedingung(ab: f.ab, personen: f.personen);
  final zeilen = await db
      .customSelect(
        // Was der Partner archiviert hat, steht auch bei ihm nicht in der
        // Zeitleiste (#304).
        'SELECT $rasterSpalten FROM assets WHERE $zeitleisteSichtbar${b.sql}'
        '${nach == null ? '' : ' AND coalesce(datum_von,file_created_at) <= ? AND (coalesce(datum_von,file_created_at) < ? OR id < ?)'}'
        ' ORDER BY coalesce(datum_von,file_created_at) DESC, id DESC LIMIT ?',
        variables: [
          ...b.werte,
          if (nach != null) ...[
            Variable<DateTime>(nach.zeit),
            Variable<DateTime>(nach.zeit),
            Variable<String>(nach.id),
          ],
          Variable<int>(anzahl),
        ],
        readsFrom: {db.assets, db.faces},
      )
      .get();
  return [for (final z in zeilen) Rasterzeile.ausZeile(z)];
}

/// Eine Zeile aus der Bibliothek eines anderen Kontos – einer geteilten
/// oder einem geteilten Album – ohne die persönlichen Marken des Besitzers
/// und ohne [mitOrt] auch ohne den Ort ([zeileOhneOrt]). Seine
/// Beschreibung bleibt bei ihm, wie die übrigen Angaben der Bibliothek.
Map<String, Object?> partnerzeileAlsJson(
  Rasterzeile z, {
  required bool mitOrt,
}) {
  final j = zeileAlsJson(z)
    ..remove('favorit')
    ..remove('bewertung')
    ..remove('farbe')
    ..remove('beschreibung');
  return mitOrt ? j : zeileOhneOrt(j);
}

/// Wo ein Kommentar hingehört: das Album von [besitzer].
class _Ort {
  _Ort(this.besitzer, this.album, this.db);

  final String besitzer;
  final AlbumData album;
  final AppDatabase db;
}

class _Geteilt {
  _Geteilt(this.teilung, this.bereich, this.album);

  final Albumteilung teilung;
  final Kontobereich bereich;
  final AlbumData album;
}
