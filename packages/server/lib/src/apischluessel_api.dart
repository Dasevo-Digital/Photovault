import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show BooleanExpressionOperators, Variable;
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/protokoll.dart';
import 'package:kern/services/ortsuebersicht.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'absender.dart';
import 'anmeldung_api.dart';
import 'bibliotheken.dart';
import 'konten/apischluessel.dart';
import 'konten/bremse.dart';
import 'konten/kontodienst.dart';
import 'teilung_api.dart' show Aufnahmedatei;
import 'zeilen_json.dart';

const _schluesselKontext = 'pv.apischluessel';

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

/// Die Dateien, die ein Schlüssel mit [Apischluessel.lesen] abrufen darf –
/// dieselben wie ein Gerät.
const _lesenArten = {
  'miniatur',
  'vorschau',
  'ansicht',
  'voll',
  'original',
  'wiedergabe',
  'jpeg',
  'abspielbar',
  'hdr',
};

/// Die ein Bilderrahmen braucht ([Apischluessel.rahmen]): Bilder, kein
/// Original – und immer ohne Ort.
const _rahmenArten = {'miniatur', 'vorschau', 'ansicht', 'voll'};

/// API-Schlüssel mit eingeschränkten Rechten (#542).
///
/// **Was ein Schlüssel darf, steht hier und nirgends sonst.** [zugang]
/// fängt jede Anfrage mit einem Schlüssel ab, bevor sie die Anmeldung der
/// Geräte erreicht, und gibt sie nur an die eigenen Wege weiter
/// ([_wege]); alles andere ist verboten (403). So kommt ein Schlüssel nie
/// an Konten, Passwörter, Geräte, Freigaben oder andere Schlüssel, auch
/// nicht an einen Weg, den es heute noch nicht gibt.
///
/// Der Schlüssel kommt als `Authorization: Bearer pvk_…` – oder als
/// Passwort einer Basic-Anmeldung, wie Home Assistant und viele
/// Bilderrahmen sie für eine Bildadresse anbieten. Nie in der Adresse:
/// Die landet in Protokollen und Verläufen.
///
/// Verwaltet werden die Schlüssel mit der Anmeldung eines Geräts oder des
/// Browsers: [liste], [anlegen], [widerrufen] unter
/// `/api/v1/konto/schluessel`.
class Apischluesselapi {
  Apischluesselapi({
    required this.konten,
    required this.bibliotheken,
    required this.absender,
    required this.datei,
    required this.innen,
    DateTime Function()? uhr,
    Bremse? bremse,
    this.gleichzeitig = 16,
  }) : _uhr = uhr ?? konten.apischluessel.jetzt,
       // Eine eigene Bremse: Ein widerrufener Schlüssel, den ein Rahmen
       // weiter schickt, soll nicht die Anmeldung von derselben Adresse
       // sperren.
       bremse =
           bremse ??
           Bremse(uhr: uhr ?? konten.apischluessel.jetzt, jeAdresse: 30);

  final Kontodienst konten;
  final Bibliotheken bibliotheken;
  final Absender absender;

  /// Die Auslieferung einer Datei (`dateiAus` in api.dart).
  final Aufnahmedatei datei;

  /// Die Schnittstelle hinter der Anmeldung, mit denselben Grenzen wie
  /// für Geräte – Hochladen nimmt denselben Weg wie vom Telefon.
  final Handler innen;

  /// Unbekannte Schlüssel je Adresse.
  final Bremse bremse;

  /// Höchstens so viele Anfragen eines Schlüssels zugleich – wie
  /// `anfragegrenzen` je Gerät.
  final int gleichzeitig;

  final DateTime Function() _uhr;

  Apischluesseldienst get _dienst => konten.apischluessel;

  final _laufend = <String, int>{};
  final _gemeldet = <String, DateTime>{};

  /// Die Wege für Schlüssel. Was hier fehlt, ist verboten.
  late final Router _wege = Router(notFoundHandler: _verboten)
    ..get('/api/v1/schluessel/selbst', _selbst)
    ..get('/api/v1/schluessel/alben', _alben)
    ..get('/api/v1/schluessel/aufnahmen', _aufnahmen)
    ..get('/api/v1/schluessel/kennzahlen', _kennzahlen)
    ..get('/api/v1/aufnahmen/<id>/<art>', _datei)
    ..get('/api/v1/rahmen/zufall', (Request r) => _rahmenbild(r))
    ..get(
      '/api/v1/rahmen/rueckblick',
      (Request r) => _rahmenbild(r, rueckblick: true),
    )
    ..put('/api/v1/sofort', _hochladen);

  /// Der Schlüssel aus `Authorization` – `null`, wenn die Anfrage keinen
  /// trägt (dann geht sie zur gewöhnlichen Anmeldung).
  static String? geheimnisAus(Request anfrage) {
    final kopf = anfrage.headers['authorization']?.trim();
    if (kopf == null) return null;
    final teile = kopf.split(RegExp(r'\s+'));
    if (teile.length != 2) return null;
    const praefix = Apischluesseldienst.praefix;
    switch (teile[0].toLowerCase()) {
      case 'bearer':
        return teile[1].startsWith(praefix) ? teile[1] : null;
      case 'basic':
        final String text;
        try {
          text = utf8.decode(base64.decode(teile[1]));
        } on FormatException {
          return null;
        }
        // Als Passwort; manche Geräte haben nur ein Feld für den Namen.
        final i = text.indexOf(':');
        final name = i < 0 ? text : text.substring(0, i);
        final passwort = i < 0 ? '' : text.substring(i + 1);
        if (passwort.startsWith(praefix)) return passwort;
        if (name.startsWith(praefix)) return name;
        return null;
    }
    return null;
  }

  /// Fängt Anfragen mit einem Schlüssel ab (vor `anmeldungNoetig`).
  Middleware get zugang =>
      (weiter) => (anfrage) async {
        final geheimnis = geheimnisAus(anfrage);
        if (geheimnis == null) return weiter(anfrage);
        final adresse = absender.von(anfrage);
        if (bremse.wartezeit(adresse) case final warte?) {
          return _json(
            {'fehler': 'Zu viele unbekannte Schlüssel. Bitte warten.'},
            status: 429,
            kopf: {'retry-after': '${warte.inSeconds + 1}'},
          );
        }
        final s = _dienst.pruefe(geheimnis, adresse);
        final konto = s == null ? null : konten.konto(s.konto);
        if (s == null || konto == null) {
          bremse.fehlschlag(adresse);
          _melde(
            'unbekannt|$adresse',
            'Unbekannter API-Schlüssel von $adresse',
          );
          return _nichtAngemeldet('Unbekannter Schlüssel.');
        }
        if (s.abgelaufen(_uhr())) {
          _melde(
            'abgelaufen|${s.id}',
            'Abgelaufener API-Schlüssel „${s.name}“ von $adresse',
          );
          return _nichtAngemeldet('Der Schlüssel ist abgelaufen.');
        }
        final laufend = _laufend[s.id] ?? 0;
        if (laufend >= gleichzeitig) {
          return _json(
            {'fehler': 'pv_anfrage_grenze'},
            status: 503,
            kopf: {'retry-after': '1'},
          );
        }
        _laufend[s.id] = laufend + 1;
        try {
          return await _wege(
            imNamenVon(anfrage, konto).change(context: {_schluesselKontext: s}),
          );
        } finally {
          final rest = (_laufend[s.id] ?? 1) - 1;
          if (rest <= 0) {
            _laufend.remove(s.id);
          } else {
            _laufend[s.id] = rest;
          }
        }
      };

  static Apischluessel _von(Request r) =>
      r.context[_schluesselKontext]! as Apischluessel;

  static Response _nichtAngemeldet(String fehler) => _json(
    {'fehler': fehler},
    status: 401,
    kopf: {'www-authenticate': 'Bearer'},
  );

  /// Einmal je zehn Minuten und Anlass ins Protokoll – ein Rahmen, der
  /// alle zehn Sekunden fragt, schriebe es sonst voll.
  void _melde(String anlass, String text) {
    final jetzt = _uhr();
    final zuletzt = _gemeldet[anlass];
    if (zuletzt != null &&
        jetzt.difference(zuletzt) < const Duration(minutes: 10)) {
      return;
    }
    if (_gemeldet.length >= 1000) _gemeldet.clear();
    _gemeldet[anlass] = jetzt;
    protokoll(text);
  }

  Response _verboten(Request r, [String? recht]) {
    final s = _von(r);
    _melde(
      '${s.id}|${recht ?? r.url.path}',
      'API-Schlüssel „${s.name}“: ${r.method} /${r.url.path} verweigert'
          '${recht == null ? '' : ' (ohne Recht „$recht“)'}',
    );
    return _json({'fehler': 'Dieser Schlüssel darf das nicht.'}, status: 403);
  }

  // --- Wege für Schlüssel ------------------------------------------------

  /// `GET /api/v1/schluessel/selbst` – was dieser Schlüssel darf.
  Response _selbst(Request r) =>
      _json({'schluessel': _von(r).alsJson(_uhr())..remove('adresse')});

  /// `GET /api/v1/schluessel/alben` – die Alben, die er sieht.
  Future<Response> _alben(Request r) async {
    final s = _von(r);
    if (!s.lesen) return _verboten(r, 'lesen');
    final db = (await bibliotheken.fuer(s.konto)).bibliothek.db;
    final anzahlen = await db.albumAnzahlen();
    final erlaubt = s.alben?.toSet();
    return _json({
      'alben': [
        for (final a in await db.alleAlben())
          if (erlaubt == null || erlaubt.contains(a.id))
            {'id': a.id, 'name': a.name, 'anzahl': anzahlen[a.id] ?? 0},
      ],
    });
  }

  /// `GET /api/v1/schluessel/aufnahmen?album=&nach=&anzahl=` – die
  /// Aufnahmen, die neuesten zuerst, in Zeilen wie die Zeitleiste. Ohne
  /// `album` die Zeitleiste (ein Schlüssel für einzelne Alben: alle seine
  /// Alben); `weiter` ist das `nach` der nächsten Seite.
  Future<Response> _aufnahmen(Request r) async {
    final s = _von(r);
    if (!s.lesen) return _verboten(r, 'lesen');
    final q = r.url.queryParameters;
    final anzahl = (int.tryParse(q['anzahl'] ?? '') ?? 100).clamp(1, 500);
    final ab = max(0, int.tryParse(q['nach'] ?? '') ?? 0);
    final db = (await bibliotheken.fuer(s.konto)).bibliothek.db;
    final alben = await _bereichAlben(r, s, db);
    if (alben is Response) return alben;
    final liste = alben as List<String>?;
    if (liste != null && liste.isEmpty) {
      return _json({'aufnahmen': const <Object>[], 'weiter': null});
    }
    final wo = liste == null
        ? zeitleisteSichtbar
        : '$rasterSichtbar AND ${_inAlben(liste.length)}';
    final zeilen = await db
        .customSelect(
          'SELECT $rasterSpalten FROM assets WHERE $wo '
          'ORDER BY coalesce(datum_von,file_created_at) DESC, id DESC '
          'LIMIT ? OFFSET ?',
          variables: [
            for (final a in liste ?? const <String>[]) Variable<String>(a),
            Variable<int>(anzahl),
            Variable<int>(ab),
          ],
          readsFrom: {db.assets, db.albumAssets},
        )
        .get();
    return _json({
      'aufnahmen': [
        for (final z in zeilen) zeileAlsJson(Rasterzeile.ausZeile(z)),
      ],
      'weiter': zeilen.length < anzahl ? null : '${ab + zeilen.length}',
    });
  }

  /// `GET /api/v1/schluessel/kennzahlen` – wie viel in der Bibliothek
  /// steckt, für eine Startseite (#682): dieselben Zahlen wie Statistik,
  /// Reisen und Länder in der App. Nur Anzahlen, keine Namen; gesperrte
  /// Aufnahmen und der Papierkorb zählen nicht.
  Future<Response> _kennzahlen(Request r) async {
    final s = _von(r);
    if (!s.kennzahlen) return _verboten(r, 'kennzahlen');
    final db = (await bibliotheken.fuer(s.konto)).bibliothek.db;
    final statistik = await db.loadLibraryStats();
    final laender = await ortsuebersicht(db);
    return _json({
      'fotos': statistik.imageCount,
      'videos': statistik.videoCount,
      'reisen': (await db.alleReisen()).length,
      'laender': laender.length,
      'staedte': laender.fold<int>(0, (n, l) => n + l.staedte.length),
      'bytes': statistik.totalSizeBytes,
    });
  }

  /// `GET /api/v1/aufnahmen/<id>/<art>` – dieselbe Auslieferung wie für
  /// ein Gerät; für einen Schlüssel nur zum Bilderrahmen nur Bilder und
  /// ohne Ort.
  Future<Response> _datei(Request r, String id, String art) async {
    final s = _von(r);
    if (!s.lesen && !s.rahmen) return _verboten(r, 'lesen');
    if (!(s.lesen ? _lesenArten : _rahmenArten).contains(art)) {
      return _verboten(r, s.lesen ? null : 'lesen');
    }
    final bereich = await bibliotheken.fuer(s.konto);
    final db = bereich.bibliothek.db;
    final a = await db.assetById(id);
    if (a == null || !await _sichtbar(db, s, a)) {
      return Response.notFound(null);
    }
    return datei(r, bereich, a, art, ohneOrt: !s.lesen);
  }

  /// `GET /api/v1/rahmen/zufall` und `…/rueckblick` – ein Bild für einen
  /// Bilderrahmen oder eine Kamera in Home Assistant, ohne Ort:
  ///
  /// - `album`: nur aus diesem Album (eines, das der Schlüssel sieht).
  /// - `art`: `ansicht` (Vorgabe), `vorschau`, `miniatur` oder `voll`.
  /// - `wechsel`: Sekunden. Innerhalb eines Zeitfensters kommt dasselbe
  ///   Bild – wer alle zehn Sekunden fragt, sieht trotzdem nur alle fünf
  ///   Minuten ein neues. Ohne: bei jeder Anfrage ein anderes.
  /// - `format=json`: statt des Bildes, welches es ist (Kennung, Datum,
  ///   Beschreibung, Adresse des Bildes).
  ///
  /// Nur Fotos, nichts aus Archiv, Papierkorb oder gesperrtem Ordner. Der
  /// Rückblick nimmt, was an diesem Tag in früheren Jahren entstand, sonst
  /// in diesem Monat (wie die Erinnerungen), und ohne beides ein
  /// Zufallsbild.
  Future<Response> _rahmenbild(Request r, {bool rueckblick = false}) async {
    final s = _von(r);
    if (!s.rahmen) return _verboten(r, 'rahmen');
    final q = r.url.queryParameters;
    final art = q['art'] ?? 'ansicht';
    if (!_rahmenArten.contains(art)) {
      return _json({'fehler': 'art: ${_rahmenArten.join(', ')}'}, status: 400);
    }
    final wechsel = q['wechsel'] == null ? null : int.tryParse(q['wechsel']!);
    if (q['wechsel'] != null &&
        (wechsel == null || wechsel < 1 || wechsel > 7 * 86400)) {
      return _json({'fehler': 'wechsel: Sekunden'}, status: 400);
    }
    final bereich = await bibliotheken.fuer(s.konto);
    final db = bereich.bibliothek.db;
    final alben = await _bereichAlben(r, s, db);
    if (alben is Response) return alben;
    final liste = alben as List<String>?;
    final jetzt = _uhr();
    // Dasselbe Bild im selben Fenster – je Schlüssel, Album und Art des
    // Bildes, damit zwei Rahmen mit verschiedenen Alben nicht im Takt
    // springen.
    final saat = wechsel == null
        ? null
        : '${s.id}|${q['album'] ?? ''}|$rueckblick|'
              '${jetzt.millisecondsSinceEpoch ~/ (wechsel * 1000)}';
    AssetData? a;
    int? jahreHer;
    if (rueckblick && (liste == null || liste.isNotEmpty)) {
      final heute = jetzt.toLocal();
      for (final holen in [db.assetsOnThisDay, db.assetsInDiesemMonat]) {
        final treffer = await _nurIn(db, [
          for (final x in await holen(heute))
            if (x.type == 'IMAGE' && !x.isArchived) x,
        ], liste);
        if (treffer.isEmpty) continue;
        a = treffer[_wahl(treffer.length, saat)];
        jahreHer = heute.year - a.fileCreatedAt.toLocal().year;
        break;
      }
    }
    a ??= await _zufaellig(db, liste, saat);
    if (a == null) return _json({'fehler': 'Keine Fotos.'}, status: 404);
    if (q['format'] == 'json') {
      final b = a.description?.trim();
      return _json({
        'id': a.id,
        'aufgenommen': a.fileCreatedAt.toIso8601String(),
        'jahreHer': ?jahreHer,
        if (b != null && b.isNotEmpty) 'beschreibung': b,
        'breite': ?a.widthPx,
        'hoehe': ?a.heightPx,
        'bild': '/api/v1/aufnahmen/${a.id}/$art',
      });
    }
    final antwort = await datei(r, bereich, a, art, ohneOrt: true);
    // Dieselbe Adresse, jedes Mal ein anderes Bild: nichts aufheben.
    return antwort.change(
      headers: {'cache-control': 'no-store', 'pv-aufnahme': a.id},
    );
  }

  /// `PUT /api/v1/sofort?name=…` – wie vom Telefon (`Hochladen
  /// .inEinemStueck`); die Aufnahme kommt danach ins Album des Schlüssels.
  Future<Response> _hochladen(Request r) async {
    final s = _von(r);
    final album = s.hochladen;
    if (album == null) return _verboten(r, 'hochladen');
    final b = (await bibliotheken.fuer(s.konto)).bibliothek;
    if (!await b.db.albumVorhanden(album)) {
      return _json({
        'fehler': 'Das Album des Schlüssels gibt es nicht mehr.',
      }, status: 409);
    }
    final antwort = await innen(r);
    if (antwort.statusCode != 201) return antwort;
    final d = (jsonDecode(await antwort.readAsString()) as Map)
        .cast<String, Object?>();
    final aufnahme = d['aufnahme'];
    if (aufnahme is! String) return _json(d, status: 201);
    // Lag sie schon gesperrt oder im Papierkorb, kommt sie nicht ins Album
    // – und der Schlüssel erfährt ihre Kennung nicht (wie bei Beiträgen).
    if (await b.verborgen(aufnahme)) {
      return _json({
        'fehler': 'Diese Datei lässt sich nicht hochladen.',
      }, status: 409);
    }
    // Als Befehl wie jede Änderung am Album: So erfahren es die Geräte.
    await b.db.fuehreAus(
      AlbumFuellen(album, [await b.db.sichtbareFassung(aufnahme)]),
    );
    return _json({...d, 'album': album}, status: 201);
  }

  // --- Hilfen -------------------------------------------------------------

  /// Die Alben, auf die sich die Anfrage beschränkt: `album` aus der
  /// Adresse (nur eines, das der Schlüssel sieht), sonst seine; `null`
  /// heisst die ganze Bibliothek. Eine [Response], wenn es so nicht geht.
  Future<Object?> _bereichAlben(
    Request r,
    Apischluessel s,
    AppDatabase db,
  ) async {
    final album = r.url.queryParameters['album'];
    if (album == null) return s.alben;
    if (s.alben != null && !s.alben!.contains(album)) {
      return _verboten(r, 'album');
    }
    if (!await db.albumVorhanden(album)) {
      return _json({'fehler': 'Unbekanntes Album.'}, status: 404);
    }
    return [album];
  }

  static String _inAlben(int anzahl) =>
      'id IN (SELECT asset_id FROM album_assets WHERE album_id IN '
      '(${List.filled(anzahl, '?').join(', ')}))';

  /// Ob der Schlüssel [a] sehen darf: nichts Gesperrtes, nichts aus dem
  /// Papierkorb und mit Alben nur, was darin liegt – oder dessen Partner
  /// (das Video eines Live Photos), wie bei geteilten Alben.
  Future<bool> _sichtbar(AppDatabase db, Apischluessel s, AssetData a) async {
    if (a.isLocked || a.isTrashed) return false;
    final alben = s.alben;
    if (alben == null) return true;
    if (alben.isEmpty) return false;
    final kandidaten = [a.id, ?a.linkedAssetId];
    final drin = await (db.select(
      db.albumAssets,
    )..where((t) => t.albumId.isIn(alben) & t.assetId.isIn(kandidaten))).get();
    return drin.isNotEmpty;
  }

  /// [liste] ohne alles, was in keinem der [alben] liegt.
  Future<List<AssetData>> _nurIn(
    AppDatabase db,
    List<AssetData> liste,
    List<String>? alben,
  ) async {
    if (alben == null || liste.isEmpty) return liste;
    final drin = {
      for (final z
          in await (db.select(db.albumAssets)..where(
                (t) =>
                    t.albumId.isIn(alben) &
                    t.assetId.isIn([for (final a in liste) a.id]),
              ))
              .get())
        z.assetId,
    };
    return [
      for (final a in liste)
        if (drin.contains(a.id)) a,
    ];
  }

  /// Ein Foto der Zeitleiste, in [alben] (`null`: überall) – gezählt und
  /// dann eines an zufälliger Stelle, statt alle Kennungen zu lesen.
  Future<AssetData?> _zufaellig(
    AppDatabase db,
    List<String>? alben,
    String? saat,
  ) async {
    if (alben != null && alben.isEmpty) return null;
    final wo =
        "$zeitleisteSichtbar AND type = 'IMAGE'"
        '${alben == null ? '' : ' AND ${_inAlben(alben.length)}'}';
    final werte = [
      for (final a in alben ?? const <String>[]) Variable<String>(a),
    ];
    final n =
        (await db
                .customSelect(
                  'SELECT count(*) AS n FROM assets WHERE $wo',
                  variables: werte,
                  readsFrom: {db.assets, db.albumAssets},
                )
                .getSingle())
            .read<int>('n');
    if (n == 0) return null;
    final id =
        (await db
                .customSelect(
                  'SELECT id FROM assets WHERE $wo ORDER BY id LIMIT 1 OFFSET ?',
                  variables: [...werte, Variable<int>(_wahl(n, saat))],
                  readsFrom: {db.assets, db.albumAssets},
                )
                .getSingle())
            .read<String>('id');
    return db.assetById(id);
  }

  static final _zufall = Random();

  /// Eine Stelle unter [anzahl]: aus [saat] immer dieselbe, sonst zufällig.
  static int _wahl(int anzahl, String? saat) {
    if (saat == null) return _zufall.nextInt(anzahl);
    final h = sha256.convert(utf8.encode(saat)).toString();
    return int.parse(h.substring(0, 12), radix: 16) % anzahl;
  }

  // --- Verwaltung (mit der Anmeldung eines Geräts) ------------------------

  /// `GET /api/v1/konto/schluessel`
  Response liste(Request r) => _json({
    'schluessel': [
      for (final s in _dienst.liste(kontoVon(r).id)) s.alsJson(_uhr()),
    ],
    'hoechstens': Apischluesseldienst.hoechstens,
  });

  /// `POST /api/v1/konto/schluessel` mit `{name, lesen?, rahmen?,
  /// kennzahlen?, hochladen?: albumId, alben?: [albumId] | null, ablauf?: ISO-Zeit}` →
  /// 201 `{schluessel, geheimnis}`. Das Geheimnis steht nur in dieser
  /// Antwort.
  Future<Response> anlegen(Request r) async {
    final Object? k;
    try {
      k = jsonDecode(await r.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    if (k is! Map) return _json({'fehler': 'kein Objekt'}, status: 400);
    final name = k['name'];
    final lesen = k['lesen'] ?? false;
    final rahmen = k['rahmen'] ?? false;
    final kennzahlen = k['kennzahlen'] ?? false;
    final hochladen = k['hochladen'];
    final alben = k['alben'];
    final ablauf = k['ablauf'];
    if (name is! String ||
        lesen is! bool ||
        rahmen is! bool ||
        kennzahlen is! bool ||
        (hochladen != null && hochladen is! String) ||
        (alben != null && (alben is! List || alben.any((a) => a is! String))) ||
        (ablauf != null && ablauf is! String)) {
      return _json({'fehler': 'Angaben unvollständig.'}, status: 400);
    }
    final bis = ablauf == null ? null : DateTime.tryParse(ablauf as String);
    if (ablauf != null && bis == null) {
      return _json({'fehler': 'ablauf: ISO-Zeit'}, status: 400);
    }
    final konto = kontoVon(r);
    final db = (await bibliotheken.fuer(konto.id)).bibliothek.db;
    final vorhanden = {for (final a in await db.alleAlben()) a.id};
    // Nur zum Hochladen oder für Kennzahlen gilt keine Auswahl.
    final auswahl = !lesen && !rahmen ? null : (alben as List?)?.cast<String>();
    if (auswahl != null && auswahl.isEmpty) {
      return _json({'fehler': 'Keine Alben gewählt.'}, status: 400);
    }
    if ((auswahl ?? const <String>[]).any((a) => !vorhanden.contains(a)) ||
        (hochladen != null && !vorhanden.contains(hochladen))) {
      return _json({'fehler': 'Unbekanntes Album.'}, status: 400);
    }
    final ({Apischluessel schluessel, String geheimnis}) neu;
    try {
      neu = _dienst.lege(
        konto.id,
        name: name,
        lesen: lesen,
        rahmen: rahmen,
        kennzahlen: kennzahlen,
        hochladen: hochladen as String?,
        alben: auswahl,
        ablauf: bis,
      );
    } on ArgumentError catch (f) {
      return _json({'fehler': '${f.message}'}, status: 400);
    } on StateError catch (f) {
      return _json({'fehler': f.message}, status: 409);
    }
    final s = neu.schluessel;
    protokoll(
      'API-Schlüssel „${s.name}“ für „${konto.name}“ angelegt: '
      '${[if (s.lesen) 'lesen', if (s.rahmen) 'Bilderrahmen', if (s.kennzahlen) 'Kennzahlen', if (s.hochladen != null) 'hochladen'].join(', ')}'
      '${s.alben == null ? '' : ', ${s.alben!.length} Alben'}',
    );
    return _json({
      'schluessel': s.alsJson(_uhr()),
      'geheimnis': neu.geheimnis,
    }, status: 201);
  }

  /// `DELETE /api/v1/konto/schluessel/<id>` – gilt sofort nicht mehr.
  Response widerrufen(Request r, String id) {
    final konto = kontoVon(r);
    final s = _dienst.liste(konto.id).where((x) => x.id == id).firstOrNull;
    if (s == null || !_dienst.widerrufe(konto.id, id)) {
      return _json({'fehler': 'unbekannt'}, status: 404);
    }
    protokoll('API-Schlüssel „${s.name}“ von „${konto.name}“ widerrufen');
    return _json(const <String, Object?>{});
  }
}
