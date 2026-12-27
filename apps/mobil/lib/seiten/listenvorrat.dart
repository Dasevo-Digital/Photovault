import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:kern/db/listenangaben.dart';

/// Die [Listenangaben] der Liste, je Kennung vorgehalten und erst geholt,
/// wenn eine Zeile sie zeigt (#653).
///
/// **Warum.** Die Zeitleiste als Liste holte bei jeder neuen Liste die
/// Angaben **aller** Aufnahmen – bei 150.000 Fotos 300 Abfragen zu je 500
/// Kennungen –, auch wenn nur ein Bildschirm voll zu sehen war. Eine neue
/// Liste kommt bei jeder Änderung an der Tabelle: während einer Sicherung
/// oder eines Abgleichs immer wieder.
///
/// **Wie.** Eine Zeile fragt mit [fuer] nach ihren Angaben. Was fehlt,
/// sammelt der Vorrat bis zum Ende des Bildes und holt es in einer Abfrage;
/// danach meldet er sich, und die Zeilen zeichnen neu. Nach einer neuen
/// Liste ([neueListe]) gelten die vorgehaltenen Angaben als alt: Sie
/// bleiben zu sehen, werden aber nur für die Zeilen neu geholt, die
/// gerade gebaut werden. Was am Rand der Liste nie gezeigt wird, kostet
/// nichts.
class Listenvorrat extends ChangeNotifier {
  /// Holt mit [hole] (in der App `db.listenangaben`).
  Listenvorrat(Future<Map<String, Listenangaben>> Function(List<String>) hole)
    : _hole = hole;

  /// Fest vorgegebene Angaben, die nie nachgeholt werden – für Tests und
  /// Listen, die ihre Angaben schon in der Hand halten.
  Listenvorrat.fest(Map<String, Listenangaben> angaben)
    : _hole = null,
      _bekannt = {...angaben};

  final Future<Map<String, Listenangaben>> Function(List<String>)? _hole;
  Map<String, Listenangaben> _bekannt = {};

  /// Für welchen Stand jede Angabe geholt wurde (siehe [neueListe]).
  final _stand = <String, int>{};
  var _aktuell = 0;

  final _offen = <String>{};
  final _unterwegs = <String>{};
  Timer? _uhr;
  var _zu = false;
  Object? _liste;

  /// Die Angaben zu [id], sofern schon da – sonst `null`. Fehlen sie oder
  /// sind sie alt, holt der Vorrat sie gleich nach dem Bild.
  Listenangaben? fuer(String id) {
    final a = _bekannt[id];
    if (_hole != null &&
        _stand[id] != _aktuell &&
        !_unterwegs.contains(id) &&
        !_zu) {
      _offen.add(id);
      _uhr ??= Timer(Duration.zero, _holeOffene);
    }
    return a;
  }

  /// Eine neue Liste ist da – erkannt an ihrer Identität: Was vorgehalten
  /// ist, könnte sich geändert haben. Meldet sich nicht (läuft im Bau).
  void neueListe(Object liste) {
    if (identical(liste, _liste)) return;
    final erste = _liste == null;
    _liste = liste;
    if (!erste) _aktuell++;
  }

  Future<void> _holeOffene() async {
    _uhr = null;
    final hole = _hole;
    if (_zu || hole == null || _offen.isEmpty) return;
    final ids = _offen.toList();
    _offen.clear();
    final stand = _aktuell;
    _unterwegs.addAll(ids);
    try {
      final a = await hole(ids);
      if (_zu) return;
      for (final id in ids) {
        // Ohne Treffer (nur auf dem Telefon, von Partnern): leer, damit
        // die Zeile nicht bei jedem Bau wieder fragt.
        _bekannt[id] = a[id] ?? const Listenangaben();
        _stand[id] = stand;
      }
      notifyListeners();
    } on Object catch (f) {
      // Die Zeilen bleiben ohne Angaben; der nächste Bau fragt wieder.
      debugPrint('Listenangaben: $f');
    } finally {
      _unterwegs.removeAll(ids);
    }
  }

  @override
  void dispose() {
    _zu = true;
    _uhr?.cancel();
    super.dispose();
  }
}
