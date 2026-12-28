import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart'
    show BooleanExpressionOperators, ComparableExpr, Variable;
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:shelf/shelf.dart';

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

  /// Der Tag von [ms] in der Ortszeit des Servers, `JJJJ-MM-TT`.
  static String _tag(int ms) {
    final t = DateTime.fromMillisecondsSinceEpoch(ms);
    String zwei(int n) => n.toString().padLeft(2, '0');
    return '${t.year.toString().padLeft(4, '0')}-${zwei(t.month)}-'
        '${zwei(t.day)}';
  }

  /// Hält fest, was gerade in [album] liegt (siehe [Neuigkeiten.beobachte]),
  /// und gibt die Zeit dieses Blicks.
  Future<int> _beobachte(AppDatabase db, String besitzer, String album) async {
    final zeilen = await db
        .customSelect(
          'SELECT aa.asset_id AS id, a.imported_at AS importiert '
          'FROM album_assets aa JOIN assets a ON a.id = aa.asset_id '
          'WHERE aa.album_id = ?',
          variables: [Variable<String>(album)],
          readsFrom: {db.albumAssets, db.assets},
        )
        .get();
    return _neu.beobachte(besitzer, album, {
      for (final z in zeilen)
        z.read<String>('id'): _ms(z.read<DateTime>('importiert')),
    });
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
        _teilungen.entferneAlbum(t.besitzer, t.album);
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
  ) async {
    final beobachtet = <String>{};
    for (final (t, db, album) in await _offene(ich, jetzt)) {
      if (beobachtet.add('${t.besitzer}/${t.album}')) {
        await _beobachte(db, t.besitzer, t.album);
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

  /// Bibliotheken, die [ich] sehen darf (#293).
  Future<void> _partner(
    String ich,
    Map<String, int> staende,
    List<_Quelle> quellen,
  ) async {
    for (final f in _teilungen.freigabenMit(ich)) {
      final besitzer = konten.konto(f.besitzer);
      if (besitzer == null) continue;
      final db = (await bibliotheken.fuer(f.besitzer)).bibliothek.db;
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
        // Was seit dem letzten Blick in die Bibliothek kam – nach der Zeit
        // des Imports, nicht der Aufnahme.
        final zeilen = await db
            .customSelect(
              'SELECT id, imported_at FROM assets '
              'WHERE $zeitleisteSichtbar${bed.sql} AND imported_at > ? '
              'ORDER BY imported_at DESC, id DESC LIMIT ?',
              variables: [
                ...bed.werte,
                Variable<DateTime>(DateTime.fromMillisecondsSinceEpoch(b)),
                const Variable<int>(hoechstensFotos),
              ],
              readsFrom: {db.assets, db.faces},
            )
            .get();
        final ids = [for (final z in zeilen) z.read<String>('id')];
        final von = _teilungen.beitragende(f.besitzer, ids);
        for (final z in zeilen) {
          final id = z.read<String>('id');
          if (von[id]?.konto == ich) continue;
          q.ereignisse.add(
            _Ereignis(
              _ms(z.read<DateTime>('imported_at')),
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

  /// `{karten: [...], orte: {Ort: neue Fotos}}` – je Ort und Tag eine
  /// Karte, die jüngste zuerst.
  Future<Response> liste(Request r) async {
    final ich = kontoVon(r).id;
    final jetzt = DateTime.now();
    // Stände zu Teilungen und Freigaben, die es nicht mehr gibt, gehen.
    _neu.raeumeAuf(
      ich,
      const ['geteilt:', 'partner:'],
      {
        for (final t in _teilungen.mitKonto(ich))
          if (t.empfaenger == ich) 'geteilt:${t.id}',
        for (final f in _teilungen.freigabenMit(ich)) 'partner:${f.besitzer}',
      },
    );
    final staende = _neu.staende(ich);
    final quellen = <_Quelle>[];
    await _geteilte(ich, staende, jetzt, quellen);
    await _partner(ich, staende, quellen);
    await _eigene(ich, staende, quellen);

    final karten = <(int, Map<String, Object?>, _Quelle, List<String>)>[];
    final orte = <String, int>{};
    for (final q in quellen) {
      final jeTag = <String, List<_Ereignis>>{};
      for (final e in q.ereignisse) {
        (jeTag[_tag(e.zeit)] ??= []).add(e);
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
    });
  }

  /// `{orte: [...]}` → 204; der Ort `*` heisst: alles gesehen. Orte, die
  /// nicht zu diesem Konto gehören, gehen still unter – sie verraten so
  /// auch nichts.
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
    if (orte.contains(Neuigkeiten.alles)) {
      // Erst ansehen, was in den geteilten Alben liegt – sonst gälte, was
      // vor diesem Blick hineinkam, danach als neu.
      int? bis;
      for (final (t, db, album) in await _offene(ich, jetzt)) {
        final blick = await _beobachte(db, t.besitzer, album.id);
        bis = bis == null ? blick : min(bis, blick);
      }
      _neu.allesGesehen(ich, bis: bis);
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
        if (!t.verschlossen(jetzt)) {
          final db = (await bibliotheken.fuer(t.besitzer)).bibliothek.db;
          bis[ort] = await _beobachte(db, t.besitzer, t.album);
        }
        gueltig.add(ort);
      } else if (ort.startsWith('partner:')) {
        if (_teilungen.partnerfreigabe(ort.substring(8), ich) != null) {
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
    _neu.gesehen(ich, gueltig, bis: bis);
    return Response(204);
  }
}
