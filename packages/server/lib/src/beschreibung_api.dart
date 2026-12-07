import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:kern/db/database.dart';
import 'package:shelf/shelf.dart';

import 'anmeldung_api.dart';
import 'bibliotheken.dart';

Response _json(Object? daten, {int status = 200}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Die Sprache der Oberfläche aus `?sprache=` – Deutsch, wenn nichts
/// anderes gesagt wird (wie `angaben`).
String spracheVon(Request anfrage) =>
    anfrage.url.queryParameters['sprache'] == 'en' ? 'en' : 'de';

/// Die KI-Beschreibung von [a] in [sprache]: auf Deutsch die übersetzte
/// Fassung, solange es sie noch nicht gibt die englische – so, wie der
/// Betrachter sie zeigt. `null`, wenn es keine gibt.
String? kiBeschreibungIn(AssetData a, String sprache) {
  final text = sprache == 'de' ? (a.aiCaptionDe ?? a.aiCaption) : a.aiCaption;
  final t = text?.trim();
  return t == null || t.isEmpty ? null : t;
}

/// Die eigene Beschreibung und die der Bildanalyse, für den Browser.
///
/// - Der Betrachter sagt einem Bildschirmleser, was auf dem Foto ist
///   (#537): die eigene Beschreibung, sonst die KI-Beschreibung. Dafür
///   genügen zwei Felder; `angaben` läse dazu Gesichter, Alben und das
///   Datum aus der Datei.
/// - „KI-Beschreibung übernehmen, wo noch keine Beschreibung steht“ für
///   eine Auswahl (#541). Nur die eigene Beschreibung geht in XMP, Export,
///   Fotobuch und Sicherung; die der Analyse bisher nie.
class Beschreibungsapi {
  Beschreibungsapi(this.bibliotheken);

  final Bibliotheken bibliotheken;

  /// Höchstens so viele Aufnahmen je Auftrag.
  static const hoechstens = 5000;

  /// `GET /api/v1/aufnahmen/<id>/beschreibungen?sprache=` →
  /// `{beschreibung, kiBeschreibung}`.
  Future<Response> beide(Request anfrage, String id) async {
    final db = (await bibliotheken.fuer(kontoVon(anfrage).id)).bibliothek.db;
    final a = await db.assetById(id);
    if (a == null || a.isLocked) {
      return _json({'fehler': 'unbekannt'}, status: 404);
    }
    final eigen = a.description?.trim();
    return _json({
      'beschreibung': eigen == null || eigen.isEmpty ? null : eigen,
      'kiBeschreibung': kiBeschreibungIn(a, spracheVon(anfrage)),
    });
  }

  /// `POST /api/v1/aufnahmen/ki-beschreibungen` mit `{ids, sprache?}`:
  /// Jede Aufnahme ohne eigene Beschreibung bekommt ihre KI-Beschreibung
  /// in [sprache] als eigene – mit `beschreibungSetzen` je Aufnahme, wie
  /// ein Gerät sie setzen würde, damit es jedes Gerät erfährt. Was schon
  /// eine eigene trägt, bleibt, wie es ist.
  ///
  /// → `{uebernommen: [{id, beschreibung}], vorhanden, ohne}`: `vorhanden`
  /// hatten schon eine, `ohne` haben (noch) keine KI-Beschreibung oder gibt
  /// es nicht.
  Future<Response> uebernehmen(Request anfrage) async {
    final Object? k;
    try {
      k = jsonDecode(await anfrage.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    final ids = k is Map ? k['ids'] : null;
    if (ids is! List ||
        ids.isEmpty ||
        ids.length > hoechstens ||
        ids.any((i) => i is! String)) {
      return _json({'fehler': 'ids'}, status: 400);
    }
    final sprache = k is Map && k['sprache'] == 'en' ? 'en' : 'de';
    final db = (await bibliotheken.fuer(kontoVon(anfrage).id)).bibliothek.db;
    final uebernommen = <Map<String, Object?>>[];
    var vorhanden = 0, ohne = 0;
    final liste = ids.cast<String>().toSet().toList();
    for (var i = 0; i < liste.length; i += 500) {
      final teil = liste.sublist(i, (i + 500).clamp(0, liste.length));
      // In einer Transaktion: Was zwischen Lesen und Schreiben eine eigene
      // Beschreibung bekommt, überschreibt das hier nicht.
      await db.transaction(() async {
        final zeilen = await (db.select(
          db.assets,
        )..where((t) => t.id.isIn(teil) & t.isLocked.equals(false))).get();
        ohne += teil.length - zeilen.length;
        for (final a in zeilen) {
          if ((a.description ?? '').trim().isNotEmpty) {
            vorhanden++;
            continue;
          }
          final text = kiBeschreibungIn(a, sprache);
          if (text == null) {
            ohne++;
            continue;
          }
          await db.fuehreAus(BeschreibungSetzen([a.id], text));
          uebernommen.add({'id': a.id, 'beschreibung': text});
        }
      });
    }
    return _json({
      'uebernommen': uebernommen,
      'vorhanden': vorhanden,
      'ohne': ohne,
    });
  }
}
