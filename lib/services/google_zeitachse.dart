/// **Fotos aus der Google-Maps-Zeitachse verorten** (#603).
///
/// Wer Google Maps den Standortverlauf führen liess, hat eine Spur über
/// Jahre – genauer, als eine Kamera ohne GPS je sein wird. Exportiert
/// wird sie als JSON, nicht als GPX, und in drei Gestalten, je nachdem,
/// wann und wo man sie geholt hat:
///
/// * **Takeout bis 2024, `Records.json`** – rohe Ortungen:
///   `locations[]` mit `latitudeE7`, `longitudeE7`, `timestamp` (früher
///   `timestampMs`).
/// * **Takeout, „Semantic Location History“** – je Monat eine Datei mit
///   `timelineObjects[]`: Aufenthalte (`placeVisit`) mit Ort und Dauer,
///   Wege (`activitySegment`) mit Anfang, Ende und vereinfachter Spur.
/// * **Export vom Telefon (seit 2024)** – `semanticSegments[]` mit
///   `timelinePath` (Punkte als „48.1°, 11.5°“), `visit` und `activity`,
///   dazu `rawSignals`. Das iPhone schreibt dasselbe als Liste, die Punkte
///   als `geo:48.1,11.5` und die Zeiten der Spur als Minuten nach Beginn.
///
/// Heraus kommt eine Spur wie aus einer GPX-Datei; das Zuordnen ist
/// dasselbe (gpx.dart).
library;

import 'dart:convert';

import 'gpx.dart';

/// Ein Aufenthalt wird als Folge von Punkten am selben Ort geschrieben,
/// alle so viele Minuten: Das Zuordnen rechnet nicht über Lücken von mehr
/// als einer halben Stunde ([gpxHoechsteLuecke]), und wer drei Stunden im
/// Museum war, war die ganze Zeit dort.
const Duration zeitachseAufenthaltsschritt = Duration(minutes: 20);

/// Länger als einen Tag dauert kein Aufenthalt, den man so füllen sollte –
/// eine Woche „zu Hause“ wären sonst fünfhundert Punkte, und Fotos ohne
/// Ort sind dort selten die Frage.
const Duration zeitachseLaengsterAufenthalt = Duration(hours: 24);

/// Liest eine Zeitachse aus [inhalt] (JSON). Wirft [GpxFehler] mit
/// [GpxAbbruch.unlesbar], wenn es kein JSON ist, und mit
/// [GpxAbbruch.leer], wenn keine der drei Gestalten Punkte hergibt.
List<Spurpunkt> liesZeitachse(String inhalt) {
  final Object? json;
  try {
    json = jsonDecode(inhalt);
  } on FormatException {
    throw const GpxFehler(GpxAbbruch.unlesbar);
  }
  final punkte = <Spurpunkt>[];
  void dazu(DateTime? zeit, ({double breite, double laenge})? ort) {
    if (zeit == null || ort == null) return;
    if (ort.breite.abs() > 90 || ort.laenge.abs() > 180) return;
    punkte.add((
      zeit: zeit.toUtc(),
      breite: ort.breite,
      laenge: ort.laenge,
      hoehe: null,
    ));
  }

  void aufenthalt(
    DateTime? von,
    DateTime? bis,
    ({double breite, double laenge})? ort,
  ) {
    if (von == null || ort == null) return;
    var ende = bis ?? von;
    if (ende.difference(von) > zeitachseLaengsterAufenthalt) {
      ende = von.add(zeitachseLaengsterAufenthalt);
    }
    for (
      var z = von;
      z.isBefore(ende);
      z = z.add(zeitachseAufenthaltsschritt)
    ) {
      dazu(z, ort);
    }
    dazu(ende, ort);
  }

  if (json is Map) {
    // Records.json
    for (final l in _liste(json['locations'])) {
      dazu(
        _zeit(l['timestamp']) ?? _zeitMs(l['timestampMs']),
        _e7(l['latitudeE7'], l['longitudeE7']),
      );
    }
    // Semantic Location History
    for (final o in _liste(json['timelineObjects'])) {
      if (o['placeVisit'] case final Map v) {
        final dauer = v['duration'];
        final ort = v['location'];
        aufenthalt(
          _zeit(dauer is Map ? dauer['startTimestamp'] : null) ??
              _zeitMs(dauer is Map ? dauer['startTimestampMs'] : null),
          _zeit(dauer is Map ? dauer['endTimestamp'] : null) ??
              _zeitMs(dauer is Map ? dauer['endTimestampMs'] : null),
          ort is Map ? _e7(ort['latitudeE7'], ort['longitudeE7']) : null,
        );
      }
      if (o['activitySegment'] case final Map s) {
        final dauer = s['duration'];
        final start = s['startLocation'], ende = s['endLocation'];
        dazu(
          _zeit(dauer is Map ? dauer['startTimestamp'] : null),
          start is Map ? _e7(start['latitudeE7'], start['longitudeE7']) : null,
        );
        dazu(
          _zeit(dauer is Map ? dauer['endTimestamp'] : null),
          ende is Map ? _e7(ende['latitudeE7'], ende['longitudeE7']) : null,
        );
        final pfad = s['simplifiedRawPath'];
        for (final p in _liste(pfad is Map ? pfad['points'] : null)) {
          dazu(
            _zeit(p['timestamp']) ?? _zeitMs(p['timestampMs']),
            _e7(p['latE7'], p['lngE7']),
          );
        }
      }
    }
    // Export vom Telefon (Android)
    _segmente(_liste(json['semanticSegments']), dazu, aufenthalt);
    for (final r in _liste(json['rawSignals'])) {
      if (r['position'] case final Map p) {
        dazu(_zeit(p['timestamp']), _gradtext(p['LatLng'] ?? p['latLng']));
      }
    }
  } else if (json is List) {
    // Export vom iPhone
    _segmente(_liste(json), dazu, aufenthalt);
  }
  if (punkte.isEmpty) throw const GpxFehler(GpxAbbruch.leer);
  punkte.sort((a, b) => a.zeit.compareTo(b.zeit));
  return punkte;
}

void _segmente(
  Iterable<Map> segmente,
  void Function(DateTime?, ({double breite, double laenge})?) dazu,
  void Function(DateTime?, DateTime?, ({double breite, double laenge})?)
  aufenthalt,
) {
  for (final s in segmente) {
    final von = _zeit(s['startTime']);
    final bis = _zeit(s['endTime']);
    for (final p in _liste(s['timelinePath'])) {
      final ort = _gradtext(p['point']);
      final zeit =
          _zeit(p['time']) ??
          switch (num.tryParse('${p['durationMinutesOffsetFromStartTime']}')) {
            final m? when von != null => von.add(
              Duration(seconds: (m * 60).round()),
            ),
            _ => null,
          };
      dazu(zeit, ort);
    }
    if (s['visit'] case final Map v) {
      final kandidat = v['topCandidate'];
      final ort = kandidat is Map ? kandidat['placeLocation'] : null;
      aufenthalt(
        von,
        bis,
        ort is Map ? _gradtext(ort['latLng']) : _gradtext(ort),
      );
    }
    if (s['activity'] case final Map a) {
      final start = a['start'], ende = a['end'];
      dazu(von, start is Map ? _gradtext(start['latLng']) : _gradtext(start));
      dazu(bis, ende is Map ? _gradtext(ende['latLng']) : _gradtext(ende));
    }
  }
}

Iterable<Map> _liste(Object? wert) =>
    wert is List ? wert.whereType<Map>() : const <Map>[];

DateTime? _zeit(Object? wert) =>
    wert is String ? DateTime.tryParse(wert)?.toUtc() : null;

DateTime? _zeitMs(Object? wert) => switch (int.tryParse('$wert')) {
  final ms? when wert != null => DateTime.fromMillisecondsSinceEpoch(
    ms,
    isUtc: true,
  ),
  _ => null,
};

({double breite, double laenge})? _e7(Object? breite, Object? laenge) =>
    breite is num && laenge is num
    ? (breite: breite / 1e7, laenge: laenge / 1e7)
    : null;

/// „48.1234567°, 11.1234567°“ (Android) oder „geo:48.12,11.12“ (iPhone).
({double breite, double laenge})? _gradtext(Object? wert) {
  if (wert is! String) return null;
  final m = RegExp(
    r'^(?:geo:)?\s*(-?\d+(?:\.\d+)?)°?\s*,\s*(-?\d+(?:\.\d+)?)°?\s*$',
  ).firstMatch(wert.trim());
  if (m == null) return null;
  return (breite: double.parse(m[1]!), laenge: double.parse(m[2]!));
}
