import 'dart:convert';

import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/heikle_fotos.dart';
import 'package:shelf/shelf.dart';

import 'anmeldung_api.dart';
import 'bibliothek.dart';
import 'bibliotheken.dart';
import 'freigaben.dart';
import 'zeilen_json.dart';

Response _json(Object? daten, {int status = 200}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
  },
);

/// Woher der Server die Prüfung einer Bibliothek nimmt – in Tests eine mit
/// erfundenen Vektoren.
typedef Heikelquelle = Future<Heikelpruefung?> Function(Bibliothek b);

/// Die Prüfung mit dem Textmodell der Bildsuche, das alle Bibliotheken
/// des Servers teilen; `null` ohne Modell.
Future<Heikelpruefung?> heikelpruefungDerBibliothek(Bibliothek b) =>
    heikelpruefungMit(b.modelle.clipTextHalter);

/// Was aus dem Link [f] weggelassen ist (#727) – für beide Arten: Bei einem
/// Album fehlt es in dem, was der Link beim Aufruf zeigt; bei einer
/// Auswahl, die schon besteht, ebenso.
Future<Set<String>> ausnahmenVon(Freigabe f, AppDatabase db) =>
    db.freigabeAusnahmenVon(f.id);

/// Die Kennungen, die der Link [f] gerade zeigt: das Album oder die
/// Auswahl, ohne Gesperrtes, Papierkorb und [ausnahmenVon].
Future<List<String>> kennungenImLink(Freigabe f, AppDatabase db) async {
  final ohne = await ausnahmenVon(f, db);
  final album = f.album;
  if (album != null) {
    final q = db.selectOnly(db.assets)
      ..addColumns([db.assets.id])
      ..where(db.sichtbareAufnahmeImAlbum(album));
    return [
      for (final z in await q.get())
        if (!ohne.contains(z.read(db.assets.id))) z.read(db.assets.id)!,
    ];
  }
  return [
    for (final id in f.aufnahmen!)
      if (!ohne.contains(id)) id,
  ];
}

/// Heikle Fotos vor dem Teilen (#727) – geprüft hier, wo Bildvektoren und
/// Textmodell liegen. Browser, Telefon und Widgets haben kein Textmodell;
/// sie fragen, bevor sie einen Link anlegen oder eine Quelle zeigen.
///
/// **Nur ein Hinweis.** Der Server legt jeden Link an, den man ihm
/// schickt; ob vorher gefragt wurde, entscheidet die App. Eine ältere App
/// fragt nicht und teilt wie bisher.
class Heikelapi {
  Heikelapi(this.bibliotheken, this.freigaben, {Heikelquelle? pruefung})
    : pruefung = pruefung ?? heikelpruefungDerBibliothek;

  final Bibliotheken bibliotheken;
  final Freigabedienst freigaben;
  final Heikelquelle pruefung;

  /// Höchstens so viele Kennungen in einer Anfrage – so viele wie in einer
  /// Auswahl.
  static const hoechstens = Freigabedienst.hoechstensAufnahmen;

  /// `{ids}`, `{album}`, `{person}` oder `{freigabe}` → `{geprueft,
  /// aufnahmen}`: die Aufnahmen darunter, bei denen vor dem Teilen gefragt
  /// wird ([heikleUnter]), als Zeilen wie im Raster.
  ///
  /// `geprueft: false` ohne Textmodell – dann ist `aufnahmen` leer, und die
  /// App teilt ohne Frage, wie vor #727.
  Future<Response> pruefe(Request r) async {
    final Object? k;
    try {
      k = jsonDecode(await r.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    if (k is! Map) return _json({'fehler': 'kein JSON'}, status: 400);
    final konto = kontoVon(r).id;
    final b = (await bibliotheken.fuer(konto)).bibliothek;
    final db = b.db;
    final List<String> ids;
    if (k['ids'] case final List liste) {
      if (liste.length > hoechstens) {
        return _json({'fehler': 'zu viele Aufnahmen'}, status: 400);
      }
      ids = [for (final x in liste) '$x'];
    } else if (k['album'] case final String album) {
      final q = db.selectOnly(db.assets)
        ..addColumns([db.assets.id])
        ..where(db.sichtbareAufnahmeImAlbum(album));
      ids = [for (final z in await q.get()) z.read(db.assets.id)!];
    } else if (k['person'] case final String person) {
      ids = [
        for (final a in await db.assetsFuerPersonen([person])) a.id,
      ];
    } else if (k['freigabe'] case final String id) {
      final f = freigaben.ohneLinkVon(konto).where((x) => x.id == id);
      if (f.isEmpty) return _json({'fehler': 'unbekannt'}, status: 404);
      ids = await kennungenImLink(f.first, db);
    } else {
      return _json({
        'fehler': 'ids, album, person oder freigabe fehlt',
      }, status: 400);
    }
    final p = await pruefung(b);
    if (p == null) return _json({'geprueft': false, 'aufnahmen': const []});
    final heikel = await heikleUnter(db, ids, p);
    final zeilen = {for (final a in await db.assetsByIds(heikel)) a.id: a};
    return _json({
      'geprueft': true,
      'aufnahmen': [
        for (final id in heikel)
          if (zeilen[id] case final a?) zeileAlsJson(Rasterzeile.aus(a)),
      ],
    });
  }
}
