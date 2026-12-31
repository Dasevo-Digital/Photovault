import 'dart:convert';

import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/zuletzt.dart';
import 'package:shelf/shelf.dart';

import 'albumteilungen.dart';
import 'anmeldung_api.dart';
import 'bibliotheken.dart';
import 'freigaben.dart';
import 'heikel_api.dart' show kennungenImLink;
import 'zeilen_json.dart';

Response _json(Object? daten, {int status = 200}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
  },
);

/// „Zuletzt bearbeitet“ und „Zuletzt geteilt“ (#764) – für den Browser,
/// der keine Kopie der Bibliothek hat, und (geteilt) für Rechner und
/// Telefon, die von Links und Albumteilungen nichts wissen.
///
/// „Zuletzt angesehen“ gibt es hier nicht: Das merkt sich jedes Gerät
/// selbst, der Browser im `localStorage` (siehe `kern/services/zuletzt.dart`).
class Zuletztapi {
  Zuletztapi({
    required this.bibliotheken,
    required this.freigaben,
    required this.teilungen,
  });

  final Bibliotheken bibliotheken;
  final Freigabedienst freigaben;
  final Albumteilungen teilungen;

  Future<AppDatabase> _db(Request r) async =>
      (await bibliotheken.fuer(kontoVon(r).id)).bibliothek.db;

  /// `?anzahl=`, höchstens [zuletztGrenze].
  static int _anzahl(Request r) =>
      (int.tryParse(r.url.queryParameters['anzahl'] ?? '') ?? zuletztGrenze)
          .clamp(1, zuletztGrenze);

  /// Die Zeilen zu [eintraege] in deren Reihenfolge, jede mit `wann`.
  static Future<List<Map<String, Object?>>> _zeilen(
    AppDatabase db,
    List<Verlaufseintrag> eintraege,
  ) async {
    final wann = {for (final e in eintraege) e.id: e.wann};
    return [
      for (final a in await db.aufnahmenDesVerlaufs(eintraege))
        {
          ...zeileAlsJson(Rasterzeile.aus(a)),
          'wann': wann[a.id]!.toUtc().toIso8601String(),
        },
    ];
  }

  /// `GET /api/v1/zuletzt/bearbeitet` → `{aufnahmen}`, neueste Bearbeitung
  /// zuerst ([Zuletztabfragen.zuletztBearbeitet]).
  Future<Response> bearbeitet(Request r) async {
    final db = await _db(r);
    return _json({
      'aufnahmen': await _zeilen(
        db,
        await db.zuletztBearbeitet(grenze: _anzahl(r)),
      ),
    });
  }

  /// `GET /api/v1/zuletzt/geteilt` → `{aufnahmen}`: was das Konto über
  /// eigene Links und an andere Konten geteilt hat, das zuletzt geteilte
  /// zuerst.
  ///
  /// Ein Link oder eine Teilung zählt mit dem Zeitpunkt, zu dem sie
  /// angelegt wurde – auch für Fotos, die später ins geteilte Album kamen;
  /// einen eigenen Zeitpunkt dafür gibt es nicht. Ein Link zeigt dabei,
  /// was er gerade zeigt ([kennungenImLink]): ohne Weggelassenes (#727).
  Future<Response> geteilt(Request r) async {
    final konto = kontoVon(r).id;
    final db = await _db(r);
    final grenze = _anzahl(r);
    final quellen = <List<Verlaufseintrag>>[];
    final imAlbum = <String, List<String>>{};
    Future<List<String>> album(String id) async => imAlbum[id] ??= [
      for (final z
          in await (db.selectOnly(db.assets)
                ..addColumns([db.assets.id])
                ..where(db.sichtbareAufnahmeImAlbum(id))
                ..limit(grenze))
              .get())
        z.read(db.assets.id)!,
    ];
    for (final f in freigaben.ohneLinkVon(konto)) {
      quellen.add([
        for (final id in (await kennungenImLink(f, db)).take(grenze))
          Verlaufseintrag(id, f.angelegt),
      ]);
    }
    for (final t in teilungen.vonBesitzer(konto)) {
      quellen.add([
        for (final id in await album(t.album)) Verlaufseintrag(id, t.angelegt),
      ]);
    }
    return _json({
      'aufnahmen': await _zeilen(db, mischeVerlaeufe(quellen, grenze: grenze)),
    });
  }
}
