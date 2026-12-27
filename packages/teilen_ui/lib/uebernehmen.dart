import 'package:flutter/material.dart';
import 'package:kern/abgleich/verbindung.dart';

import 'geteilte_alben.dart';

/// Was beim Übernehmen in die eigene Bibliothek herauskam (#700).
class Uebernahme {
  var neu = 0;

  /// Lag schon da: dieselbe Datei oder schon aus derselben Quelle.
  var schonDa = 0;

  /// Videos, deren Fassung ohne Ort noch entsteht – später noch einmal.
  var wartet = 0;
  var fehler = 0;
  var voll = false;
}

/// Je Anfrage so viele – der Server nimmt höchstens 50. Wenige, damit
/// eine Anfrage mit grossen Videos nicht an ihre Frist stösst.
const _jeAnfrage = 10;

/// Übernimmt [ids] aus [album] (einem geteilten Album oder der Bibliothek
/// eines Partners) in die eigene Bibliothek (#700). Der Server kopiert das
/// Original samt Aufnahmezeit und Beschreibung, den Ort nur mit
/// Ortsfreigabe; die Kopie kommt über den Abgleich auf die Geräte.
Future<Uebernahme> uebernimm(
  Serververbindung verbindung,
  GeteiltesAlbum album,
  List<String> ids,
) async {
  final u = Uebernahme();
  for (var i = 0; i < ids.length && !u.voll; i += _jeAnfrage) {
    final teil = ids.sublist(i, (i + _jeAnfrage).clamp(0, ids.length));
    final Map<String, Object?> d;
    try {
      d = await verbindung.schicke(album.uebernehmenPfad, {
        'aufnahmen': teil,
      }, zeitlimit: const Duration(minutes: 10));
    } on Serverfehler catch (e) {
      if (e.status == 507) {
        u.voll = true;
        break;
      }
      rethrow;
    }
    for (final e in (d['ergebnisse'] as List? ?? const [])) {
      switch (e is Map ? e['ausgang'] : null) {
        case 'imported':
          u.neu++;
        case 'duplicateSkipped' || 'schonDa':
          u.schonDa++;
        case 'wartet':
          u.wartet++;
        case 'voll':
          u.voll = true;
        default:
          u.fehler++;
      }
    }
  }
  return u;
}

/// [uebernimm] mit einer Meldung, wie es ausging.
Future<void> uebernimmMitMeldung(
  BuildContext context,
  Serververbindung verbindung,
  GeteiltesAlbum album,
  List<String> ids,
) async {
  final t = teilenTexte(context);
  final bote = ScaffoldMessenger.of(context);
  bote.showSnackBar(SnackBar(content: Text(t.uebernehmenLaeuft)));
  String text;
  try {
    final u = await uebernimm(verbindung, album, ids);
    text = [
      if (u.neu > 0) t.uebernommen(u.neu),
      if (u.schonDa > 0) t.uebernommenSchonDa(u.schonDa),
      if (u.wartet > 0) t.uebernehmenWartet(u.wartet),
      if (u.voll) t.uebernehmenVoll,
      if (u.fehler > 0) t.uebernehmenFehler(u.fehler),
    ].join(' · ');
  } on Object {
    text = t.geteiltOffline;
  }
  bote
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
