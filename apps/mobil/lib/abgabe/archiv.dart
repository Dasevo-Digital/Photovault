import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart' show EigenerOrtData;
import 'package:kern/services/eigene_orte.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'anfrage.dart';

/// Eine Aufnahme, wie die Listen des Servers sie nennen (`zeileAlsJson`).
@immutable
class Abgabezeile {
  const Abgabezeile({
    required this.id,
    required this.name,
    this.video = false,
    this.stand = '',
    this.miniatur = true,
    this.ort,
    this.dauer,
  });

  /// Aus einer Zeile des Servers; `null`, wenn sie nicht taugt.
  static Abgabezeile? aus(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    if (id is! String || id.isEmpty) return null;
    final ort = j['ort'];
    final breite = ort is Map ? ort['breite'] : null;
    final laenge = ort is Map ? ort['laenge'] : null;
    return Abgabezeile(
      id: id,
      name: '${j['name'] ?? ''}',
      video: j['art'] == 'video',
      stand: '${j['stand'] ?? ''}',
      miniatur: j['miniatur'] != false,
      ort: breite is num && laenge is num
          ? (breite: breite.toDouble(), laenge: laenge.toDouble())
          : null,
      dauer: (j['dauer'] as num?)?.toDouble(),
    );
  }

  final String id;

  /// Der Dateiname des Originals.
  final String name;
  final bool video;

  /// Welche Fassung die Kachel zeigt (`bildstand` des Servers).
  final String stand;

  /// Ob der Server eine Miniatur hat.
  final bool miniatur;

  /// Wo sie aufgenommen wurde; `null` ohne Ort.
  final ({double breite, double laenge})? ort;

  /// Bei Videos die Länge in Sekunden.
  final double? dauer;

  /// Die Miniatur beim Server.
  String get miniaturpfad =>
      'api/v1/aufnahmen/${Uri.encodeComponent(id)}/miniatur';
}

/// Eine Seite einer Liste und wie es weitergeht (`null`: zu Ende).
typedef Archivseite = ({List<Abgabezeile> zeilen, String? weiter});

/// Ein Album mit Anzahl und Titelbild.
typedef Archivalbum = ({String id, String name, int anzahl, String? titelbild});

/// Das Archiv beim Server, so schlank, wie die Auswahl es braucht (#761):
/// die Zeitleiste, die Favoriten, die Alben und die Suche – dieselben Wege
/// wie die Weboberfläche, die auch keine Kopie hält.
///
/// **Nicht aus der Kopie.** Die Auswahl läuft in einer eigenen Engine,
/// womöglich neben der offenen App. Die Kopie dort zu öffnen hiesse einen
/// zweiten Schreiber an ihrer Datenbank (drift pflegt beim Öffnen Indizes
/// und Statistik) neben Abgleich und Sicherung. Die Dateien kommen ohnehin
/// vom Server.
///
/// **Gesperrtes nie.** Der Server lässt gesperrte Aufnahmen und den
/// Papierkorb in jeder dieser Listen weg (`rasterSichtbar`) und gibt ihre
/// Dateien nicht heraus. Fotos von Partnern in der Zeitleiste (`konto`)
/// bleiben aussen vor: Ihre Dateien gehören einer anderen Bibliothek.
class Archiv {
  /// Mit [bereit] wartet die erste Frage darauf – etwa auf die Prüfung,
  /// ob das Telefon im Heimnetz ist (#699). Sonst ginge sie an die Adresse
  /// von aussen, die von daheim oft nicht antwortet.
  Archiv(this.verbindung, this.anfrage, {this._bereit});

  final Serververbindung verbindung;
  final Abgabeanfrage anfrage;
  final Future<void>? _bereit;

  Future<Serververbindung> get _v async {
    if (_bereit case final b?) await b;
    return verbindung;
  }

  /// Je Seite – genug für einige Bildschirme Kacheln.
  static const seite = 150;

  List<Abgabezeile> _zeilen(Object? liste) => [
    if (liste is List)
      for (final j in liste)
        if (!(j is Map && j.containsKey('konto')))
          if (Abgabezeile.aus(j) case final z?)
            if (anfrage.passt(video: z.video)) z,
  ];

  Future<Archivseite> _aufnahmen(String? nach, {bool favoriten = false}) async {
    final d = await (await _v).hole(
      'api/v1/aufnahmen',
      parameter: {
        'anzahl': '$seite',
        if (favoriten) 'favoriten': '1',
        'nach': ?nach,
      },
    );
    return (zeilen: _zeilen(d['aufnahmen']), weiter: d['weiter'] as String?);
  }

  /// Die Zeitleiste, das Neueste zuerst.
  Future<Archivseite> zuletzt([String? nach]) => _aufnahmen(nach);

  /// Die Favoriten, das Neueste zuerst.
  Future<Archivseite> favoriten([String? nach]) =>
      _aufnahmen(nach, favoriten: true);

  /// Die Alben in ihrer Reihenfolge – ohne leere.
  Future<List<Archivalbum>> alben() async {
    final d = await (await _v).hole('api/v1/alben');
    return [
      for (final a in (d['alben'] as List?) ?? const [])
        if (a is Map && a['id'] is String && (a['anzahl'] as num? ?? 0) > 0)
          (
            id: a['id'] as String,
            name: '${a['name'] ?? ''}',
            anzahl: (a['anzahl'] as num).toInt(),
            titelbild: a['titelbild'] as String?,
          ),
    ];
  }

  /// Die Aufnahmen eines Albums in seiner Reihenfolge – auf einmal, wie der
  /// Server sie schickt.
  Future<Archivseite> album(String id) async {
    final d = await (await _v).hole('api/v1/alben/${Uri.encodeComponent(id)}');
    return (zeilen: _zeilen(d['aufnahmen']), weiter: null);
  }

  /// Sucht [text] nach Bildinhalt ([inhalt]) oder im Text. Der Server
  /// schickt alle Kennungen und die Zeilen der ersten Seite; [weiter]
  /// gibt die Stelle für [suchtreffer].
  ///
  /// Ohne Modell für die Bildsuche (404) sucht er im Text – wie die App
  /// ([inhaltGeht] sagt dann `false`).
  Future<({Archivseite seite, List<String> kennungen, bool inhaltGeht})> suche(
    String text, {
    required bool inhalt,
  }) async {
    final v = await _v;
    Future<Map<String, Object?>> frage(bool nachInhalt) => v.hole(
      'api/v1/suche',
      parameter: {
        'text': text,
        'modus': nachInhalt ? 'inhalt' : 'text',
        // Nur eine der beiden Arten gefragt: Der Server filtert gleich.
        if (anfrage.bilder != anfrage.videos)
          'art': anfrage.bilder ? 'bild' : 'video',
        'anzahl': '$seite',
      },
    );
    var inhaltGeht = true;
    Map<String, Object?> d;
    try {
      d = await frage(inhalt);
    } on Serverfehler catch (f) {
      if (!inhalt || f.status != 404) rethrow;
      inhaltGeht = false;
      d = await frage(false);
    }
    final kennungen = [
      for (final k in (d['kennungen'] as List?) ?? const [])
        if (k is String) k,
    ];
    final erste = (d['aufnahmen'] as List?) ?? const [];
    return (
      seite: (
        zeilen: _zeilen(erste),
        weiter: kennungen.length > erste.length ? '${erste.length}' : null,
      ),
      kennungen: kennungen,
      inhaltGeht: inhaltGeht,
    );
  }

  /// Die nächste Seite einer Suche: die Zeilen zu [kennungen] ab [ab], in
  /// deren Reihenfolge.
  Future<Archivseite> suchtreffer(List<String> kennungen, String ab) async {
    final von = int.tryParse(ab) ?? kennungen.length;
    final stueck = kennungen.skip(von).take(seite).toList();
    if (stueck.isEmpty) return (zeilen: const <Abgabezeile>[], weiter: null);
    final d = await (await _v).schicke('api/v1/aufnahmen/liste', {
      'ids': stueck,
    });
    final nachId = {for (final z in _zeilen(d['aufnahmen'])) z.id: z};
    final bis = von + stueck.length;
    return (
      zeilen: [for (final id in stueck) ?nachId[id]],
      weiter: bis < kennungen.length ? '$bis' : null,
    );
  }
}

/// Die Privatzonen aus der Kopie der Bibliothek in [ordner] (#542) – nur
/// gelesen, an drift vorbei: Die Auswahl öffnet die Kopie nicht (siehe
/// [Archiv]), aber ob ein Original den Ort mitnehmen darf, steht nur dort.
/// `null`, wenn sie sich nicht lesen lassen; dann gilt jedes Foto mit Ort
/// als eines aus einer Zone ([Abgabefassung]).
Future<Privatzonen?> privatzonenAusKopie(Directory ordner) async {
  final datei = File(p.join(ordner.path, 'library.sqlite'));
  if (!await datei.exists()) return null;
  try {
    final db = sqlite3.open(datei.path, mode: OpenMode.readOnly);
    try {
      db.execute('PRAGMA busy_timeout = 5000');
      return Privatzonen([
        for (final z in db.select(
          'SELECT id, name, breite, laenge, radius_m FROM eigene_orte '
          'WHERE privatzone = 1',
        ))
          EigenerOrtData(
            id: z['id'] as String,
            name: z['name'] as String,
            breite: (z['breite'] as num).toDouble(),
            laenge: (z['laenge'] as num).toDouble(),
            radiusM: (z['radius_m'] as num).toDouble(),
            privatzone: true,
            zuhause: false,
            angelegtAm: DateTime.fromMillisecondsSinceEpoch(0),
          ),
      ]);
    } finally {
      db.close();
    }
  } on Object catch (f) {
    debugPrint('Privatzonen für die Auswahl nicht gelesen: $f');
    return null;
  }
}

/// Was für eine Aufnahme hinausgeht.
enum Abgabefassung {
  /// Ein Foto als JPEG vom Server, mit der Bearbeitung, ohne Ort.
  jpeg,

  /// Ein Video als MP4 vom Server (`abspielbar`), ohne Metadaten.
  mp4,

  /// Das Original, wie es aufgenommen wurde.
  original,

  /// Das Original eines Fotos aus einer Privatzone ohne Ort (`ohneort`).
  originalOhneOrt,

  /// Ein Video aus einer Privatzone im Original: Sein Ort lässt sich nicht
  /// entfernen, es bleibt liegen – wie beim Teilen (#542).
  auslassen,
}

/// Was für [z] hinausgeht – mit [original] das Original, sonst die
/// Fassung ohne Ort (die Vorgabe).
///
/// Ein Original darf seinen Ort nur mitnehmen, wenn er in keiner der
/// [zonen] liegt. Sind sie unbekannt (`null`), gilt jedes mit Ort als eines
/// aus einer Zone: lieber ohne Ort als mit dem falschen.
Abgabefassung abgabefassung(
  Abgabezeile z, {
  required bool original,
  required Privatzonen? zonen,
}) {
  if (!original) return z.video ? Abgabefassung.mp4 : Abgabefassung.jpeg;
  final ort = z.ort;
  if (ort == null) return Abgabefassung.original;
  final inZone = zonen == null || zonen.enthaelt(ort.breite, ort.laenge);
  if (!inZone) return Abgabefassung.original;
  return z.video ? Abgabefassung.auslassen : Abgabefassung.originalOhneOrt;
}
