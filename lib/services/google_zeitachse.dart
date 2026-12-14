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
///
/// **Gross ist hier wörtlich (#617).** Eine Records.json hat oft einige
/// hundert MB. Als Text gelesen und mit `jsonDecode` zu einem Baum aus
/// Maps gemacht, belegte sie mehrere GB – und das Dekodieren fror die App
/// ein. Deshalb wird die Datei gestreamt zerlegt ([liesZeitachseDatei]),
/// jede Ortung schon beim Lesen auf drei Zahlen eingedampft
/// ([_auslesen]), und heraus kommt eine [Zeitspur] statt einer Liste von
/// Records.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

/// Die Spur aus der Datei unter [pfad], wie das Verorten sie braucht: eine
/// Google-Zeitachse, wenn sie auf `.json` endet, sonst GPX.
///
/// Liest und zerlegt selbst, damit ein Isolat nur den Pfad bekommt und
/// nicht den Inhalt (#617) – vorher wurde die Datei in der Oberfläche
/// gelesen und der ganze Text ins Isolat kopiert. Wirft [GpxFehler] wie
/// [liesGpxDatei], [liesGpx] und [liesZeitachse].
Future<Zeitspur> liesSpurdatei(String pfad) async =>
    pfad.toLowerCase().endsWith('.json')
    ? await liesZeitachseDatei(pfad)
    : Zeitspur.aus(liesGpx(await liesGpxDatei(pfad)));

/// Liest eine Zeitachse aus der Datei unter [pfad] – gestreamt: Weder der
/// ganze Text noch der ganze Baum liegen je im Speicher (#617).
///
/// Läuft in der Oberfläche zu lange; gedacht für ein Isolat. Wirft
/// [GpxFehler] wie [liesZeitachse], dazu [GpxAbbruch.unlesbar], wenn die
/// Datei fehlt, nicht zu lesen ist oder kein UTF-8 enthält.
Future<Zeitspur> liesZeitachseDatei(String pfad) async {
  final Object? json;
  try {
    // UTF-8 und JSON in einem Durchgang: Der Parser liest die Bytes
    // stückweise, ohne erst einen String daraus zu machen.
    json = await File(
      pfad,
    ).openRead().transform(utf8.decoder.fuse(_zerleger)).single;
  } on FormatException {
    throw const GpxFehler(GpxAbbruch.unlesbar);
  } on FileSystemException {
    throw const GpxFehler(GpxAbbruch.unlesbar);
  }
  return _zeitspur(json);
}

/// Liest eine Zeitachse aus [inhalt] (JSON). Wirft [GpxFehler] mit
/// [GpxAbbruch.unlesbar], wenn es kein JSON ist, und mit
/// [GpxAbbruch.leer], wenn keine der drei Gestalten Punkte hergibt.
///
/// Für eine Datei [liesZeitachseDatei] – dieselbe Auswertung, aber ohne
/// den ganzen Text im Speicher.
Zeitspur liesZeitachse(String inhalt) {
  final Object? json;
  try {
    json = _zerleger.convert(inhalt);
  } on FormatException {
    throw const GpxFehler(GpxAbbruch.unlesbar);
  }
  return _zeitspur(json);
}

const _zerleger = JsonDecoder(_auslesen);

/// Die Schlüssel, die [_zeitspur] überhaupt liest. Alles andere – in einer
/// Records.json die Aktivitäten und WLAN-Scans je Ortung, im Export vom
/// Telefon die `wifiScan`s der `rawSignals` – verwirft [_auslesen], sobald
/// es gelesen ist.
///
/// **Wer in [_zeitspur] einen Schlüssel neu liest, trägt ihn hier ein**,
/// sonst kommt dort nur `null` an.
const _gelesen = {
  'locations',
  'timestamp',
  'timestampMs',
  'latitudeE7',
  'longitudeE7',
  'timelineObjects',
  'placeVisit',
  'duration',
  'location',
  'startTimestamp',
  'startTimestampMs',
  'endTimestamp',
  'endTimestampMs',
  'activitySegment',
  'startLocation',
  'endLocation',
  'simplifiedRawPath',
  'points',
  'latE7',
  'lngE7',
  'semanticSegments',
  'rawSignals',
  'position',
  'LatLng',
  'latLng',
  'startTime',
  'endTime',
  'timelinePath',
  'point',
  'time',
  'durationMinutesOffsetFromStartTime',
  'visit',
  'topCandidate',
  'placeLocation',
  'activity',
  'start',
  'end',
};

/// Läuft für jeden Wert, sobald der Parser ihn fertig hat – von innen nach
/// aussen, also bevor das Objekt darum herum entsteht. Was hier
/// zurückkommt, steht an seiner Stelle im Baum.
///
/// * Werte unter Schlüsseln, die [_zeitspur] nie liest, werden `null`.
/// * Eine Ortung aus Records.json (ein Listeneintrag mit `latitudeE7` und
///   `longitudeE7`) wird gleich zu einer [_Ortung] aus drei Zahlen – oder
///   zu `null`, wenn sie keinen Punkt hergibt. Von Millionen solcher Maps
///   lebt so immer nur die gerade gelesene.
Object? _auslesen(Object? schluessel, Object? wert) {
  if (schluessel is String) return _gelesen.contains(schluessel) ? wert : null;
  if (schluessel is int && wert is Map && _nurOrtung(wert)) {
    return _ortung(
      _zeit(wert['timestamp']) ?? _zeitMs(wert['timestampMs']),
      _e7(wert['latitudeE7'], wert['longitudeE7']),
    );
  }
  return wert;
}

/// Ob [m] eine Ortung aus Records.json ist **und nichts anderes**: Gäbe
/// derselbe Eintrag an anderer Stelle des Baums etwas her – als Weg, als
/// Aufenthalt, als Punkt eines Pfads –, bleibt er eine Map. So ändert das
/// Eindampfen nichts daran, welche Punkte herauskommen, ganz gleich, wo
/// der Eintrag steht.
bool _nurOrtung(Map m) =>
    m['latitudeE7'] is num &&
    m['longitudeE7'] is num &&
    m['placeVisit'] is! Map &&
    m['activitySegment'] is! Map &&
    !(m['latE7'] is num && m['lngE7'] is num) &&
    m['position'] is! Map &&
    m['point'] is! String &&
    m['timelinePath'] is! List &&
    m['visit'] is! Map &&
    m['activity'] is! Map;

/// Ein Punkt der Zeitachse in drei Zahlen – statt einer Map mit einem
/// Dutzend Einträgen.
final class _Ortung {
  const _Ortung(this.zeit, this.breite, this.laenge);

  /// Mikrosekunden seit 1970, UTC.
  final int zeit;
  final double breite;
  final double laenge;
}

/// Die Ortung zu [zeit] und [ort] – `null`, wenn eins fehlt oder der Ort
/// nicht auf der Erde liegt.
_Ortung? _ortung(DateTime? zeit, ({double breite, double laenge})? ort) {
  if (zeit == null || ort == null) return null;
  if (ort.breite.abs() > 90 || ort.laenge.abs() > 180) return null;
  return _Ortung(zeit.microsecondsSinceEpoch, ort.breite, ort.laenge);
}

/// Die Punkte aus dem (schon eingedampften) Baum, nach der Zeit geordnet.
Zeitspur _zeitspur(Object? json) {
  final punkte = _Spalten();
  void dazu(DateTime? zeit, ({double breite, double laenge})? ort) {
    if (_ortung(zeit, ort) case final o?) punkte.add(o);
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
    // Records.json – die Ortungen hat [_auslesen] schon beim Lesen
    // eingedampft; eine Map steht nur noch da, wo sie auch anders gelesen
    // werden könnte.
    if (json['locations'] case final List orte) {
      for (final l in orte) {
        if (l is _Ortung) {
          punkte.add(l);
        } else if (l is Map) {
          dazu(
            _zeit(l['timestamp']) ?? _zeitMs(l['timestampMs']),
            _e7(l['latitudeE7'], l['longitudeE7']),
          );
        }
      }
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
  if (punkte.length == 0) throw const GpxFehler(GpxAbbruch.leer);
  return punkte.geordnet();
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

/// Millisekunden seit 1970. Ausserhalb dessen, was [DateTime] fasst
/// (±10⁸ Tage), ist es keine Zeit – vorher warf das einen RangeError, und
/// der Kreisel blieb stehen.
DateTime? _zeitMs(Object? wert) => switch (int.tryParse('$wert')) {
  final ms? when wert != null && ms.abs() <= _hoechsteMs =>
    DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
  _ => null,
};

const _hoechsteMs = 8640000000000000;

({double breite, double laenge})? _e7(Object? breite, Object? laenge) =>
    breite is num && laenge is num
    ? (breite: breite / 1e7, laenge: laenge / 1e7)
    : null;

final _gradmuster = RegExp(
  r'^(?:geo:)?\s*(-?\d+(?:\.\d+)?)°?\s*,\s*(-?\d+(?:\.\d+)?)°?\s*$',
);

/// „48.1234567°, 11.1234567°“ (Android) oder „geo:48.12,11.12“ (iPhone).
({double breite, double laenge})? _gradtext(Object? wert) {
  if (wert is! String) return null;
  final m = _gradmuster.firstMatch(wert.trim());
  if (m == null) return null;
  return (breite: double.parse(m[1]!), laenge: double.parse(m[2]!));
}

/// Zeit, Breite und Länge in wachsenden Zahlenreihen – statt einer Liste
/// von Records, die bei Millionen Punkten selbst schon zu gross wäre.
class _Spalten {
  var _zeiten = Int64List(1024);
  var _breiten = Float64List(1024);
  var _laengen = Float64List(1024);
  var length = 0;

  void add(_Ortung o) {
    if (length == _zeiten.length) {
      final platz = length * 2;
      _zeiten = Int64List(platz)..setRange(0, length, _zeiten);
      _breiten = Float64List(platz)..setRange(0, length, _breiten);
      _laengen = Float64List(platz)..setRange(0, length, _laengen);
    }
    _zeiten[length] = o.zeit;
    _breiten[length] = o.breite;
    _laengen[length] = o.laenge;
    length++;
  }

  /// Die Punkte nach der Zeit geordnet.
  ///
  /// Geordnet wird eine Liste von Stellen, mit `List.sort` und demselben
  /// Vergleich wie früher die Liste der Punkte. `List.sort` ist nicht
  /// stabil, aber bei gleicher Eingabe und gleichen Vergleichen kommt
  /// dieselbe Folge heraus – so stehen auch Punkte mit gleicher Zeit da,
  /// wo sie vorher standen, und zu dieser Zeit gilt derselbe Ort.
  Zeitspur geordnet() {
    final z = _zeiten;
    final folge = [for (var i = 0; i < length; i++) i]
      ..sort((a, b) => z[a].compareTo(z[b]));
    final zeiten = Int64List(length);
    final breiten = Float64List(length);
    final laengen = Float64List(length);
    for (var i = 0; i < length; i++) {
      final j = folge[i];
      zeiten[i] = z[j];
      breiten[i] = _breiten[j];
      laengen[i] = _laengen[j];
    }
    return Zeitspur(zeiten, breiten, laengen);
  }
}
