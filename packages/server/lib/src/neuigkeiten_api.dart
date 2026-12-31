import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart'
    show BooleanExpressionOperators, ComparableExpr, Variable;
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import 'albumregeln.dart' show freigabeBedingung;
import 'albumsicht.dart';
import 'albumteilungen.dart';
import 'anmeldung_api.dart';
import 'bibliotheken.dart';
import 'konten/kontodienst.dart';
import 'neuigkeiten.dart';
import 'teilung_api.dart' show partnerzeilen;
import 'zeilen_json.dart' show bildstand;

Response _json(Object? daten, {int status = 200}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
  },
);

/// Was an einem Ort geschah.
enum _Art { geteilt, foto, beitrag, kommentar, gefaellt, beschriftung }

class _Ereignis {
  const _Ereignis(
    this.zeit,
    this.art, {
    this.von,
    this.bilder = const [],
    this.text,
    this.anzahl = 1,
  });

  /// Millisekunden.
  final int zeit;
  final _Art art;
  final String? von;
  final List<String> bilder;
  final String? text;

  /// Bei [_Art.geteilt]: wie viele Fotos auf einmal dazukamen.
  final int anzahl;
}

/// Ein Ort mit dem, was dort neu ist.
class _Quelle {
  _Quelle({
    required this.ort,
    required this.art,
    required this.ziel,
    required this.name,
    required this.db,
    this.besitzer,
    this.zeitkapsel = false,
  });

  final String ort;

  /// `geteilt`, `partner` oder `album`.
  final String art;

  /// Die Teilung, das Konto oder das eigene Album.
  final String ziel;
  final String name;
  final String? besitzer;
  final AppDatabase db;

  /// Ob das Album eine Zeitkapsel war, die seit dem letzten Blick aufging.
  final bool zeitkapsel;
  final ereignisse = <_Ereignis>[];
}

/// Neues von der Familie (#721): `GET /api/v1/neuigkeiten` sammelt, was
/// seit dem letzten Blick neu ist – in Alben, die andere mit diesem Konto
/// teilen, in Bibliotheken, die es sehen darf, und in seinen eigenen
/// Alben, in denen andere etwas tun. `POST /api/v1/neuigkeiten/gesehen`
/// markiert Orte als gesehen.
///
/// **Nur, was das Konto heute sehen darf.** Jede Abfrage geht von den
/// Teilungen und Freigaben aus, die jetzt gelten: Ein entzogenes Album
/// fehlt, eine verschlossene Zeitkapsel (#612) ebenso, und von den Fotos
/// nur, was sichtbar darin liegt (nichts Gesperrtes, nichts aus dem
/// Papierkorb) bzw. was die Freigabe zeigt.
class Neuigkeitenapi {
  Neuigkeitenapi({required this.konten, required this.bibliotheken});

  final Kontodienst konten;
  final Bibliotheken bibliotheken;

  /// So viele Karten höchstens, so viele Bilder je Karte.
  static const hoechstensKarten = 100;
  static const bilderJeKarte = 4;

  /// So lang darf der Kommentar auf einer Karte sein.
  static const kommentarHoechstens = 200;

  /// So viele neue Fotos einer Bibliothek werden höchstens gezählt.
  static const hoechstensFotos = 5000;

  Neuigkeiten get _neu => konten.neuigkeiten;
  Albumteilungen get _teilungen => konten.albumteilungen;

  int _ms(DateTime t) => t.millisecondsSinceEpoch;

  /// So weit liegt eine Ortszeit höchstens von UTC (UTC−12 bis UTC+14), in
  /// Minuten.
  static const hoechstensVersatz = 14 * 60;

  /// Der Tag von [ms], `JJJJ-MM-TT` – in der Ortszeit der App, die
  /// [versatz] Minuten vor UTC liegt, ohne ihn (eine App von vorher) in der
  /// des Servers.
  static String _tag(int ms, int? versatz) {
    final t = versatz == null
        ? DateTime.fromMillisecondsSinceEpoch(ms)
        : DateTime.fromMillisecondsSinceEpoch(
            ms,
            isUtc: true,
          ).add(Duration(minutes: versatz));
    String zwei(int n) => n.toString().padLeft(2, '0');
    return '${t.year.toString().padLeft(4, '0')}-${zwei(t.month)}-'
        '${zwei(t.day)}';
  }

  /// Die jüngste Änderung an den Fotos von [album]: die höchste Nummer im
  /// Protokoll der Bibliothek (`pv_aenderungen`) unter den Zeilen von
  /// `album_assets` mit diesem Album. Jedes Foto, das kommt oder geht,
  /// schreibt dort eine neue, höhere hin; der Index auf Tabelle und
  /// Schlüssel (`["album","aufnahme"]`) hält die Suche kurz.
  static Future<int> _marke(AppDatabase db, String album) async {
    // `["album",` – so beginnt der Schlüssel jeder Zeile des Albums; `-`
    // folgt in der Sortierung auf `,`.
    const vorn = 'substr(json_array(?1), 1, length(json_array(?1)) - 1)';
    final z = await db
        .customSelect(
          'SELECT coalesce(max(seq), 0) AS m FROM pv_aenderungen '
          "WHERE tabelle = 'album_assets' "
          "AND schluessel >= $vorn || ',' AND schluessel < $vorn || '-'",
          variables: [Variable<String>(album)],
        )
        .getSingle();
    return z.read<int>('m');
  }

  /// Die jüngste Änderung an den Aufnahmen der Bibliothek: die höchste
  /// Nummer im Protokoll unter den Zeilen von `assets`. Jede Aufnahme, die
  /// beim Server ankommt oder geht, schreibt dort eine neue, höhere hin –
  /// wie bei [_marke] für ein Album.
  static Future<int> _bibliotheksmarke(AppDatabase db) async =>
      (await db
              .customSelect(
                'SELECT coalesce(max(seq), 0) AS m FROM pv_aenderungen '
                "WHERE tabelle = 'assets'",
              )
              .getSingle())
          .read<int>('m');

  /// Hält fest, was gerade in [album] liegt (siehe [Neuigkeiten.beobachte]),
  /// und gibt die Zeit dieses Blicks. Hat sich an seinen Fotos seit dem
  /// letzten Blick nichts geändert ([_marke]), liest es sie nicht und
  /// schreibt nichts. [Neuigkeiten.bibliothek] meint die ganze Bibliothek
  /// von [besitzer] (#747).
  ///
  /// Ohne [schreiben] schreibt es auch sonst nicht und gibt den letzten
  /// Blick, der gilt (siehe [_blick]).
  Future<int> _beobachte(
    AppDatabase db,
    String besitzer,
    String album, {
    bool schreiben = true,
  }) async {
    final ganz = album == Neuigkeiten.bibliothek;
    final marke = ganz ? await _bibliotheksmarke(db) : await _marke(db, album);
    if (_neu.unveraendert(besitzer, album, marke) case final blick?) {
      return blick;
    }
    if (!schreiben) return _neu.letzterBlick(besitzer, album);
    final zeilen =
        await (ganz
                ? db.customSelect(
                    'SELECT id, imported_at AS importiert FROM assets',
                    readsFrom: {db.assets},
                  )
                : db.customSelect(
                    'SELECT aa.asset_id AS id, a.imported_at AS importiert '
                    'FROM album_assets aa JOIN assets a ON a.id = aa.asset_id '
                    'WHERE aa.album_id = ?',
                    variables: [Variable<String>(album)],
                    readsFrom: {db.albumAssets, db.assets},
                  ))
            .get();
    return _neu.beobachte(besitzer, album, {
      for (final z in zeilen)
        z.read<String>('id'): _ms(z.read<DateTime>('importiert')),
    }, marke: marke);
  }

  /// Ob [e] heisst: Ein anderer hält `server.sqlite` gerade zum Schreiben
  /// fest (`SQLITE_BUSY`, `SQLITE_LOCKED`) – länger, als die Datenbank
  /// wartet (`busy_timeout`).
  static bool _gesperrt(Object e) =>
      e is SqliteException && (e.resultCode == 5 || e.resultCode == 6);

  /// Der Blick von `GET` auf [album]: wie [_beobachte], aber eine Sperre
  /// macht aus der Abfrage keinen Fehler. Dann gilt der letzte Blick, der
  /// noch stand – was danach kam, zeigt die nächste Abfrage –, und weitere
  /// Alben dieser Abfrage warten nicht noch einmal auf die Sperre
  /// ([abruf]).
  Future<int> _blick(
    _Abruf abruf,
    AppDatabase db,
    String besitzer,
    String album,
  ) async {
    try {
      return await _beobachte(db, besitzer, album, schreiben: !abruf.gesperrt);
    } on Object catch (e) {
      if (!_gesperrt(e)) rethrow;
      abruf.gesperrt = true;
      return _neu.letzterBlick(besitzer, album);
    }
  }

  /// Sieht in die geteilten Alben und die einem Partner gezeigten
  /// Bibliotheken, auf die noch nie jemand sah (siehe
  /// [Neuigkeiten.ungesehen]) – beim Start des Servers. Ihr erster Blick
  /// nimmt alles darin als alt; fiele er erst, wenn jemand die Neuigkeiten
  /// öffnet, gälte auch, was seit dem Start hineinkam, als alt, sobald es
  /// vorher importiert war. Gibt zurück, wie viele es waren.
  ///
  /// Den Eingang einer Bibliothek, die niemand mehr sieht, vergisst es.
  Future<int> beobachteUngesehene() async {
    _neu.vergissBibliothekenOhnePartner();
    var n = 0;
    for (final (besitzer, album) in _neu.ungesehen()) {
      if (konten.konto(besitzer) == null) continue;
      final db = (await bibliotheken.fuer(besitzer)).bibliothek.db;
      if (album != Neuigkeiten.bibliothek &&
          await db.albumMitKennung(album) == null) {
        continue;
      }
      await _beobachte(db, besitzer, album);
      n++;
    }
    return n;
  }

  /// Die neuesten sichtbaren Aufnahmen in [album], höchstens [n].
  Future<List<String>> _neuesteImAlbum(
    AppDatabase db,
    String album,
    int n,
  ) async => [
    for (final z
        in await db
            .customSelect(
              'SELECT id FROM assets WHERE id IN (SELECT asset_id FROM '
              'album_assets WHERE album_id = ?) AND $rasterSichtbar '
              'ORDER BY coalesce(datum_von, file_created_at) DESC, id DESC '
              'LIMIT ?',
              variables: [Variable<String>(album), Variable<int>(n)],
              readsFrom: {db.assets, db.albumAssets},
            )
            .get())
      z.read<String>('id'),
  ];

  /// Die Teilungen an [ich], die gerade offen sind, mit Bibliothek und
  /// Album. Ein Album, das es nicht mehr gibt, nimmt seine Teilung mit.
  Future<List<(Albumteilung, AppDatabase, AlbumData)>> _offene(
    String ich,
    DateTime jetzt,
  ) async {
    final alben = <String, Map<String, AlbumData>>{};
    final liste = <(Albumteilung, AppDatabase, AlbumData)>[];
    for (final t in _teilungen.mitKonto(ich)) {
      if (t.empfaenger != ich || t.verschlossen(jetzt)) continue;
      final db = (await bibliotheken.fuer(t.besitzer)).bibliothek.db;
      final vonBesitzer = alben[t.besitzer] ??= {
        for (final a in await db.alleAlben()) a.id: a,
      };
      final album = vonBesitzer[t.album];
      if (album == null) {
        // Aufräumen darf warten, wenn gerade ein anderer schreibt.
        try {
          _teilungen.entferneAlbum(t.besitzer, t.album);
        } on Object catch (e) {
          if (!_gesperrt(e)) rethrow;
        }
        continue;
      }
      liste.add((t, db, album));
    }
    return liste;
  }

  /// Alben, die andere mit [ich] teilen.
  Future<void> _geteilte(
    String ich,
    Map<String, int> staende,
    DateTime jetzt,
    List<_Quelle> quellen,
    _Abruf abruf,
  ) async {
    final beobachtet = <String>{};
    for (final (t, db, album) in await _offene(ich, jetzt)) {
      if (beobachtet.add('${t.besitzer}/${t.album}')) {
        abruf.bis(await _blick(abruf, db, t.besitzer, t.album));
      }
      final ort = 'geteilt:${t.id}';
      final b = Neuigkeiten.stand(staende, ort);
      final besitzer = konten.konto(t.besitzer)?.name ?? '';
      final kapsel = t.freiAb;
      final q = _Quelle(
        ort: ort,
        art: 'geteilt',
        ziel: t.id,
        name: album.name,
        besitzer: besitzer,
        db: db,
        zeitkapsel: kapsel != null && _ms(kapsel) > b,
      );
      // Seit wann das Konto das Album sieht: seit der Teilung, bei einer
      // Zeitkapsel seit ihrem Tag.
      final offenSeit = max(_ms(t.angelegt), kapsel == null ? 0 : _ms(kapsel));
      if (offenSeit > b) {
        // Neu geteilt, oder die Zeitkapsel ging auf: das ganze Album.
        q.ereignisse.add(
          _Ereignis(
            offenSeit,
            _Art.geteilt,
            von: besitzer,
            bilder: await _neuesteImAlbum(db, album.id, bilderJeKarte),
            anzahl: await db.sichtbareAnzahl(album.id),
          ),
        );
      } else {
        final eingang = _neu.eingang(t.besitzer, album.id, nach: b);
        final sichtbar = await db.sichtbarIn(album.id, eingang.keys);
        final von = _teilungen.beitragende(t.besitzer, sichtbar);
        for (final id in sichtbar) {
          final v = von[id];
          // Was das Konto selbst beitrug, ist für es nicht neu.
          if (v != null && v.konto == ich) continue;
          q.ereignisse.add(
            _Ereignis(
              eingang[id]!,
              v == null ? _Art.foto : _Art.beitrag,
              von: v?.name ?? besitzer,
              bilder: [id],
            ),
          );
        }
      }
      final ab = max(b, offenSeit);
      final kommentare = _neu.kommentareSeit(
        t.besitzer,
        album.id,
        nach: ab,
        ausser: ich,
      );
      final gefaellt = _neu.gefaelltSeit(
        t.besitzer,
        album.id,
        nach: ab,
        ausser: ich,
      );
      final drin = await db.sichtbarIn(album.id, {
        for (final k in kommentare) ?k.aufnahme,
        for (final g in gefaellt) g.aufnahme,
      });
      for (final k in kommentare) {
        if (k.aufnahme case final a? when !drin.contains(a)) continue;
        q.ereignisse.add(
          _Ereignis(
            k.angelegt,
            _Art.kommentar,
            von: k.name,
            text: k.text,
            bilder: [?k.aufnahme],
          ),
        );
      }
      // „Gefällt mir“ nur auf dem, was dieses Konto beigetragen hat.
      final meine = _teilungen.beitragende(t.besitzer, {
        for (final g in gefaellt) g.aufnahme,
      });
      for (final g in gefaellt) {
        if (!drin.contains(g.aufnahme) || meine[g.aufnahme]?.konto != ich) {
          continue;
        }
        q.ereignisse.add(
          _Ereignis(
            g.angelegt,
            _Art.gefaellt,
            von: konten.konto(g.von)?.name,
            bilder: [g.aufnahme],
          ),
        );
      }
      quellen.add(q);
    }
  }

  /// Von [eingang] (Kennung → seit) die Aufnahmen, die die Freigabe mit
  /// [bed] in der Zeitleiste zeigt – die zuletzt angekommenen zuerst,
  /// höchstens [hoechstensFotos].
  Future<List<String>> _freigegeben(
    AppDatabase db,
    ({String sql, List<Variable<Object>> werte}) bed,
    Map<String, int> eingang,
  ) async {
    final reihe = eingang.keys.toList()
      ..sort((a, b) {
        final c = eingang[b]!.compareTo(eingang[a]!);
        return c != 0 ? c : b.compareTo(a);
      });
    final treffer = <String>[];
    for (
      var i = 0;
      i < reihe.length && treffer.length < hoechstensFotos;
      i += 500
    ) {
      final teil = reihe.sublist(i, min(i + 500, reihe.length));
      final drin = {
        for (final z
            in await db
                .customSelect(
                  'SELECT id FROM assets WHERE id IN '
                  '(${List.filled(teil.length, '?').join(', ')}) '
                  'AND $zeitleisteSichtbar${bed.sql}',
                  variables: [
                    for (final id in teil) Variable<String>(id),
                    ...bed.werte,
                  ],
                  readsFrom: {db.assets, db.faces},
                )
                .get())
          z.read<String>('id'),
      };
      treffer.addAll(teil.where(drin.contains));
    }
    return treffer.take(hoechstensFotos).toList();
  }

  /// Bibliotheken, die [ich] sehen darf (#293).
  Future<void> _partner(
    String ich,
    Map<String, int> staende,
    List<_Quelle> quellen,
    _Abruf abruf,
  ) async {
    for (final f in _teilungen.freigabenMit(ich)) {
      final besitzer = konten.konto(f.besitzer);
      if (besitzer == null) continue;
      final db = (await bibliotheken.fuer(f.besitzer)).bibliothek.db;
      abruf.bis(await _blick(abruf, db, f.besitzer, Neuigkeiten.bibliothek));
      final ort = 'partner:${f.besitzer}';
      final b = Neuigkeiten.stand(staende, ort);
      final q = _Quelle(
        ort: ort,
        art: 'partner',
        ziel: f.besitzer,
        name: besitzer.name,
        besitzer: besitzer.name,
        db: db,
      );
      final bed = freigabeBedingung(ab: f.ab, personen: f.personen);
      if (_ms(f.angelegt) > b) {
        final n = await db
            .customSelect(
              'SELECT count(*) AS n FROM assets '
              'WHERE $zeitleisteSichtbar${bed.sql}',
              variables: bed.werte,
              readsFrom: {db.assets, db.faces},
            )
            .getSingle();
        q.ereignisse.add(
          _Ereignis(
            _ms(f.angelegt),
            _Art.geteilt,
            von: besitzer.name,
            bilder: [
              for (final z in await partnerzeilen(db, f, anzahl: bilderJeKarte))
                z.id,
            ],
            anzahl: n.read<int>('n'),
          ),
        );
      } else {
        // Was seit dem letzten Blick in die Bibliothek kam – nach der
        // Ankunft beim Server (siehe [_beobachte]), nicht nach der Zeit des
        // Imports: Ein Gerät, das lange nicht abglich, bringt Fotos mit
        // alter Importzeit (#747).
        final eingang = _neu.eingang(
          f.besitzer,
          Neuigkeiten.bibliothek,
          nach: b,
        );
        final ids = await _freigegeben(db, bed, eingang);
        final von = _teilungen.beitragende(f.besitzer, ids);
        for (final id in ids) {
          if (von[id]?.konto == ich) continue;
          q.ereignisse.add(
            _Ereignis(
              eingang[id]!,
              _Art.foto,
              von: besitzer.name,
              bilder: [id],
            ),
          );
        }
      }
      quellen.add(q);
    }
  }

  /// Die eigenen Alben: was andere beitrugen, kommentierten, gut fanden
  /// und beschriften wollen.
  Future<void> _eigene(
    String ich,
    Map<String, int> staende,
    List<_Quelle> quellen,
  ) async {
    final db = (await bibliotheken.fuer(ich)).bibliothek.db;
    // Älter als der Stand für alles ist nichts neu: Jeder eigene Stand
    // entstand danach.
    final ab = staende[Neuigkeiten.alles] ?? 0;
    final e = _neu.inEigenen(ich, nach: ab);
    final v = db.beschriftungsvorschlaege;
    final vorschlaege =
        await (db.select(v)..where(
              (t) =>
                  t.von.equals(ich).not() &
                  t.zustand.equals('offen') &
                  t.angelegt.isBiggerThanValue(
                    DateTime.fromMillisecondsSinceEpoch(ab),
                  ),
            ))
            .get();
    if (e.beitraege.isEmpty &&
        e.kommentare.isEmpty &&
        e.gefaellt.isEmpty &&
        vorschlaege.isEmpty) {
      return;
    }
    final alben = {for (final a in await db.alleAlben()) a.id: a};
    final je = <String, List<(_Ereignis, String?)>>{};
    void dazu(String album, _Ereignis ereignis, String? aufnahme) {
      if (ereignis.zeit <= Neuigkeiten.stand(staende, 'album:$album')) return;
      (je[album] ??= []).add((ereignis, aufnahme));
    }

    for (final b in e.beitraege) {
      dazu(
        b.album,
        _Ereignis(b.angelegt, _Art.beitrag, von: b.name, bilder: [b.aufnahme]),
        b.aufnahme,
      );
    }
    for (final k in e.kommentare) {
      dazu(
        k.album,
        _Ereignis(
          k.angelegt,
          _Art.kommentar,
          von: k.name,
          text: k.text,
          bilder: [?k.aufnahme],
        ),
        k.aufnahme,
      );
    }
    for (final g in e.gefaellt) {
      dazu(
        g.album,
        _Ereignis(
          g.angelegt,
          _Art.gefaellt,
          von: konten.konto(g.von)?.name,
          bilder: [g.aufnahme],
        ),
        g.aufnahme,
      );
    }
    for (final s in vorschlaege) {
      dazu(
        s.albumId,
        _Ereignis(
          _ms(s.angelegt),
          _Art.beschriftung,
          von: s.vonName,
          bilder: [s.assetId],
        ),
        s.assetId,
      );
    }
    for (final MapEntry(key: id, value: liste) in je.entries) {
      final album = alben[id];
      if (album == null) continue;
      final drin = await db.sichtbarIn(id, {for (final (_, a) in liste) ?a});
      final q = _Quelle(
        ort: 'album:$id',
        art: 'album',
        ziel: id,
        name: album.name,
        db: db,
      );
      for (final (ereignis, aufnahme) in liste) {
        if (aufnahme != null && !drin.contains(aufnahme)) continue;
        q.ereignisse.add(ereignis);
      }
      if (q.ereignisse.isNotEmpty) quellen.add(q);
    }
  }

  /// `{karten: [...], orte: {Ort: neue Fotos}, stand: …}` – je Ort und Tag
  /// eine Karte, die jüngste zuerst. Der Tag ist der in der Ortszeit der
  /// App: `?versatz=` sagt, wie viele Minuten sie vor UTC liegt (Berlin im
  /// Winter: 60). Ohne ihn gilt die des Servers.
  ///
  /// `stand` schickt die App zurück, wenn sie Orte als gesehen markiert
  /// ([gesehen]): Alles, was diese Abfrage zeigt, liegt davor, und alles,
  /// was danach kommt, dahinter – auch, was zwischen dieser Abfrage und dem
  /// Markieren kam. Sonst markierte „Alles gesehen“ auch das, was die App
  /// nie zeigte.
  ///
  /// Schreiben muss die Abfrage nur, wenn sich in einem geteilten Album
  /// etwas tat (siehe [_beobachte]); hält ein anderer `server.sqlite`
  /// gerade fest, antwortet sie trotzdem.
  Future<Response> liste(Request r) async {
    final ich = kontoVon(r).id;
    final roh = r.url.queryParameters['versatz'];
    final versatz = roh == null ? null : int.tryParse(roh);
    if (roh != null && (versatz == null || versatz.abs() > hoechstensVersatz)) {
      return _json({'fehler': 'versatz ungültig'}, status: 400);
    }
    final jetzt = DateTime.now();
    final abruf = _Abruf(_ms(jetzt));
    // Stände zu Teilungen und Freigaben, die es nicht mehr gibt, gehen.
    try {
      _neu.raeumeAuf(
        ich,
        const ['geteilt:', 'partner:'],
        {
          for (final t in _teilungen.mitKonto(ich))
            if (t.empfaenger == ich) 'geteilt:${t.id}',
          for (final f in _teilungen.freigabenMit(ich)) 'partner:${f.besitzer}',
        },
      );
    } on Object catch (e) {
      if (!_gesperrt(e)) rethrow;
    }
    final staende = _neu.staende(ich);
    final quellen = <_Quelle>[];
    await _geteilte(ich, staende, jetzt, quellen, abruf);
    await _partner(ich, staende, quellen, abruf);
    await _eigene(ich, staende, quellen);

    final karten = <(int, Map<String, Object?>, _Quelle, List<String>)>[];
    final orte = <String, int>{};
    for (final q in quellen) {
      final jeTag = <String, List<_Ereignis>>{};
      for (final e in q.ereignisse) {
        (jeTag[_tag(e.zeit, versatz)] ??= []).add(e);
      }
      for (final MapEntry(key: tag, value: liste) in jeTag.entries) {
        liste.sort((a, b) => b.zeit.compareTo(a.zeit));
        int zaehle(_Art art) => liste.where((e) => e.art == art).length;
        final fotos = liste
            .where(
              (e) =>
                  e.art == _Art.geteilt ||
                  e.art == _Art.foto ||
                  e.art == _Art.beitrag,
            )
            .fold(0, (n, e) => n + e.anzahl);
        if (fotos > 0) orte[q.ort] = (orte[q.ort] ?? 0) + fotos;
        final geteilt = liste.any((e) => e.art == _Art.geteilt);
        final kommentar = liste
            .where((e) => e.art == _Art.kommentar)
            .firstOrNull;
        final bilder = {
          for (final e in liste) ...e.bilder,
        }.take(bilderJeKarte).toList();
        final text = kommentar?.text;
        karten.add((
          liste.first.zeit,
          {
            'id': '${q.ort}@$tag',
            'ort': q.ort,
            'art': q.art,
            'ziel': q.ziel,
            'name': q.name,
            'besitzer': ?q.besitzer,
            'tag': tag,
            'zuletzt': DateTime.fromMillisecondsSinceEpoch(
              liste.first.zeit,
            ).toUtc().toIso8601String(),
            'fotos': fotos,
            'beitraege': zaehle(_Art.beitrag),
            'kommentare': zaehle(_Art.kommentar),
            'gefaellt': zaehle(_Art.gefaellt),
            'beschriftungen': zaehle(_Art.beschriftung),
            'neuGeteilt': geteilt && !q.zeitkapsel,
            'zeitkapsel': geteilt && q.zeitkapsel,
            'von': [
              for (final e in liste) ?e.von,
            ].where((n) => n.isNotEmpty).toSet().toList(),
            if (kommentar != null && text != null)
              'kommentar': {
                'name': kommentar.von ?? '',
                'text': text.length > kommentarHoechstens
                    ? '${text.substring(0, kommentarHoechstens)}…'
                    : text,
              },
          },
          q,
          bilder,
        ));
      }
    }
    karten.sort((a, b) => b.$1.compareTo(a.$1));
    final gezeigt = karten.take(hoechstensKarten).toList();
    // Der Stand jedes Bildes, je Bibliothek einmal gefragt.
    final staendeJe = <AppDatabase, Map<String, String>>{};
    final jeDb = <AppDatabase, Set<String>>{};
    for (final (_, _, q, bilder) in gezeigt) {
      (jeDb[q.db] ??= {}).addAll(bilder);
    }
    for (final MapEntry(key: db, value: ids) in jeDb.entries) {
      staendeJe[db] = {
        for (final a in await db.assetsByIds(ids.toList()))
          a.id: bildstand(Rasterzeile.aus(a)),
      };
    }
    return _json({
      'karten': [
        for (final (_, karte, q, bilder) in gezeigt)
          {
            ...karte,
            'bilder': [
              for (final id in bilder)
                if (staendeJe[q.db]?[id] case final stand?)
                  {'id': id, 'stand': stand},
            ],
          },
      ],
      'orte': orte,
      'stand': '${abruf.stand}',
    });
  }

  /// `{orte: [...], stand: …}` → 204; der Ort `*` heisst: alles gesehen.
  /// `stand` ist der aus der Abfrage, die die Orte zeigte (siehe [liste]);
  /// bis dahin gelten sie als gesehen. Ohne ihn (eine App von vorher) bis
  /// zu einem Blick in die geteilten Alben jetzt. Orte, die nicht zu diesem
  /// Konto gehören, gehen still unter – sie verraten so auch nichts.
  Future<Response> gesehen(Request r) async {
    final Object? k;
    try {
      k = jsonDecode(await r.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    final ich = kontoVon(r).id;
    final jetzt = DateTime.now();
    final orte = k is Map ? k['orte'] : null;
    if (orte is! List ||
        orte.length > Neuigkeiten.hoechstensOrte ||
        orte.any((o) => o is! String)) {
      return _json({'fehler': 'orte fehlt'}, status: 400);
    }
    final roh = k is Map ? k['stand'] : null;
    var stand = roh is String ? int.tryParse(roh) : null;
    if ((roh != null && stand == null) || (stand != null && stand < 0)) {
      return _json({'fehler': 'stand ungültig'}, status: 400);
    }
    // Einen Stand nach jetzt kann es nur geben, wenn die Uhr des Servers
    // zurückging: dann wie ohne.
    if (stand != null && stand >= _ms(jetzt)) stand = null;
    if (orte.contains(Neuigkeiten.alles)) {
      if (stand != null) {
        _neu.allesGesehen(ich, stand: stand);
      } else {
        // Erst ansehen, was in den geteilten Alben liegt – sonst gälte,
        // was vor diesem Blick hineinkam, danach als neu.
        int? bis;
        for (final (t, db, album) in await _offene(ich, jetzt)) {
          final blick = await _beobachte(db, t.besitzer, album.id);
          bis = bis == null ? blick : min(bis, blick);
        }
        for (final f in _teilungen.freigabenMit(ich)) {
          if (konten.konto(f.besitzer) == null) continue;
          final db = (await bibliotheken.fuer(f.besitzer)).bibliothek.db;
          final blick = await _beobachte(
            db,
            f.besitzer,
            Neuigkeiten.bibliothek,
          );
          bis = bis == null ? blick : min(bis, blick);
        }
        _neu.allesGesehen(ich, bis: bis);
      }
      for (final n in _teilungen.neueBeitraege(ich)) {
        _teilungen.beitraegeGesehen(ich, n.album);
      }
      return Response(204);
    }
    final gueltig = <String>{};
    final bis = <String, int>{};
    AppDatabase? eigene;
    for (final ort in orte.cast<String>().toSet()) {
      if (ort.startsWith('geteilt:')) {
        final t = _teilungen.eine(ort.substring(8), ich);
        if (t == null || t.empfaenger != ich) continue;
        if (stand == null && !t.verschlossen(jetzt)) {
          final db = (await bibliotheken.fuer(t.besitzer)).bibliothek.db;
          bis[ort] = await _beobachte(db, t.besitzer, t.album);
        }
        gueltig.add(ort);
      } else if (ort.startsWith('partner:')) {
        final besitzer = ort.substring(8);
        if (_teilungen.partnerfreigabe(besitzer, ich) != null) {
          if (stand == null && konten.konto(besitzer) != null) {
            final db = (await bibliotheken.fuer(besitzer)).bibliothek.db;
            bis[ort] = await _beobachte(db, besitzer, Neuigkeiten.bibliothek);
          }
          gueltig.add(ort);
        }
      } else if (ort.startsWith('album:')) {
        final album = ort.substring(6);
        eigene ??= (await bibliotheken.fuer(ich)).bibliothek.db;
        if (await eigene.albumMitKennung(album) == null) continue;
        _teilungen.beitraegeGesehen(ich, album);
        gueltig.add(ort);
      }
    }
    _neu.gesehen(ich, gueltig, bis: bis, stand: stand);
    return Response(204);
  }
}

/// Was eine Abfrage von [Neuigkeitenapi.liste] unterwegs sammelt.
class _Abruf {
  _Abruf(this.stand);

  /// Bis wann die Abfrage alles kennt: ihr Beginn, oder ein früherer Blick
  /// in ein Album, wenn sie dort nicht hinsehen konnte.
  int stand;

  /// Ob `server.sqlite` in dieser Abfrage schon einmal gesperrt war.
  bool gesperrt = false;

  void bis(int blick) => stand = min(stand, blick);
}
