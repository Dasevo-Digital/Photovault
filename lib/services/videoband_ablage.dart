/// **Ein zerlegtes Videoband ablegen (#762):** das Band selbst, jede Szene
/// als eigene Aufnahme mit ihrem Datum, und beides so verbunden, dass man
/// vom einen zum anderen findet.
///
/// Alles geht über den gewöhnlichen Import und über Befehle – ohne Server
/// in diese Bibliothek, verbunden über das Hochladen und die Warteschlange
/// zum Server. Abgleich, Sicherung und die anderen Geräte sehen die Szenen
/// deshalb wie jede andere Aufnahme.
///
/// **Das Band bleibt bitgleich:** Es wird importiert wie es ist (oder, liegt
/// es schon in der Bibliothek, dort gefunden), geschnitten wird nur aus
/// ihm heraus in neue Dateien.
///
/// **Archiv oder Stapel.** Ein Stapel zeigt nur sein Titelbild – in
/// Zeitleiste, Rückblicken und bei Personen fehlten die übrigen Mitglieder
/// (siehe `_isPrimaryGridEntry` im Kern). Lägen die Szenen mit dem Band in
/// einem Stapel, stünde wieder nur ein Bild für das ganze Band da, und das
/// Zerlegen wäre umsonst. Deshalb ist die Vorgabe [Bandablage.archiv]: Die
/// Szenen stehen einzeln an ihrem Tag, das Band liegt im Archiv (ausserhalb
/// der Zeitleiste, aber in Suche und Alben), und ein Album mit dem Namen
/// des Bandes hält Band und Szenen zusammen. Wer das Band lieber als eine
/// Kachel sieht, wählt [Bandablage.stapel]: ein Variantenstapel mit dem
/// Band als Hauptbild.
library;

import 'dart:io';

import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:kern/db/database.dart';
import 'package:kern/services/pruefsumme.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../state/library_state.dart';

/// Wohin das Band nach dem Zerlegen kommt – siehe oben.
enum Bandablage { archiv, stapel }

/// Eine Szene, die eine Aufnahme werden soll.
class Szenenauftrag {
  const Szenenauftrag({
    required this.start,
    required this.ende,
    this.zeitpunkt,
    this.datierung,
  });

  final double start;
  final double ende;

  /// Die Aufnahmezeit auf die Sekunde (aus dem DV-Band).
  final DateTime? zeitpunkt;

  /// Ein ungefähres Datum („um 1994“) oder ein Tag ohne Uhrzeit.
  final AufnahmeDatierung? datierung;
}

/// Was beim Ablegen herauskam.
class Bandergebnis {
  String? bandId;

  /// Die Szenen, die jetzt in der Bibliothek liegen – neu oder schon da.
  final szenen = <String>[];

  /// Wie viele Szenen neu hereinkamen, schon da waren oder fehlen.
  int neu = 0;
  int duplikate = 0;
  int fehler = 0;

  /// Kennung des Albums ([Bandablage.archiv]) oder des Stapels.
  String? gruppe;
}

/// Schneidet eine Szene nach `zielOhneEndung` + Endung und gibt den Pfad
/// zurück (im Betrieb `schneideSzene`).
typedef Szenenschnitt =
    Future<String?> Function(double start, double ende, String zielOhneEndung);

/// Das Band konnte nicht in die Bibliothek; [grund] ist, was der Import
/// meldete.
class BandNichtAbgelegt implements Exception {
  const BandNichtAbgelegt(this.grund);

  final Object? grund;

  @override
  String toString() => 'pv_videoband_band: $grund';
}

/// Legt das Band [bandPfad] und seine [szenen] ab.
///
/// Szenen ohne eigenes Datum bekommen [vorgabe] (das ungefähre Datum des
/// ganzen Bandes), sonst das Datum einer Nachbarszene oder des Bandes,
/// ausdrücklich als geschätzt.
/// Jede Szene wird für sich geschnitten, importiert und gleich wieder
/// gelöscht: So liegt nie mehr als eine Szene doppelt auf der Platte – bei
/// drei Stunden DV wären es sonst 40 GB.
Future<Bandergebnis> legeBandAb(
  LibraryState library, {
  required String bandPfad,
  required List<Szenenauftrag> szenen,
  required Szenenschnitt schneide,
  Bandablage ablage = Bandablage.archiv,
  AufnahmeDatierung? vorgabe,
  String? beschreibung,
  void Function(int fertig, int gesamt)? fortschritt,
}) async {
  final ergebnis = Bandergebnis();
  final gesamt = szenen.length + 2;
  fortschritt?.call(0, gesamt);
  final band = await _importiere(library, bandPfad);
  if (band.id == null) throw BandNichtAbgelegt(band.grund);
  final bandId = ergebnis.bandId = band.id!;
  fortschritt?.call(1, gesamt);

  final stamm = p.basenameWithoutExtension(bandPfad);
  DateTime? bandGeaendert;
  try {
    bandGeaendert = await File(bandPfad).lastModified();
  } catch (_) {}
  final temp = await Directory.systemTemp.createTemp('pv_videoband_');
  final abgelegt = <(String, Szenenauftrag)>[];
  try {
    for (var i = 0; i < szenen.length; i++) {
      final s = szenen[i];
      final name = '${stamm}_Szene_${(i + 1).toString().padLeft(3, '0')}';
      String? pfad;
      try {
        pfad = await schneide(s.start, s.ende, p.join(temp.path, name));
      } catch (_) {
        pfad = null;
      }
      if (pfad == null) {
        ergebnis.fehler++;
      } else {
        // Das Änderungsdatum des Bandes: Wo nichts anderes gilt, setzt der
        // Import (und verbunden der Server) daraus das Datum – nicht aus
        // dem Augenblick des Schneidens.
        if (bandGeaendert != null) {
          try {
            await File(pfad).setLastModified(bandGeaendert);
          } catch (_) {}
        }
        final r = await _importiere(library, pfad);
        if (r.neu) ergebnis.neu++;
        if (r.duplikat) ergebnis.duplikate++;
        if (r.id == null) ergebnis.fehler++;
        if (r.id case final id? when id != bandId) abgelegt.add((id, s));
        try {
          await File(pfad).delete();
        } catch (_) {}
      }
      fortschritt?.call(i + 2, gesamt);
    }
  } finally {
    try {
      await temp.delete(recursive: true);
    } catch (_) {}
  }

  // Je Szene, was feststeht: die Zeit aus dem Band, eine Datierung (von
  // Hand, aus der Einblendung oder die Vorgabe des Bandes) – oder nichts.
  final bekannt = <DateTime?>[];
  final daten = <({String id, DateTime zeitpunkt, bool geschaetzt})>[];
  final datierungen = <(String, AufnahmeDatierung)>[];
  for (final (id, s) in abgelegt) {
    final d = s.datierung ?? (s.zeitpunkt == null ? vorgabe : null);
    if (s.datierung == null && s.zeitpunkt != null) {
      daten.add((id: id, zeitpunkt: s.zeitpunkt!, geschaetzt: false));
      bekannt.add(s.zeitpunkt);
    } else if (d != null) {
      final mitte = mitteDer(d);
      daten.add((id: id, zeitpunkt: mitte, geschaetzt: true));
      datierungen.add((id, d));
      bekannt.add(mitte);
    } else {
      bekannt.add(null);
    }
  }
  // Ohne alles: neben die vorige Szene, die ein Datum hat (ein Band läuft
  // in der Reihenfolge der Aufnahmen), sonst neben die nächste, sonst ans
  // Datum des Bandes – immer als geschätzt, ohne Datierung.
  final bandDatum = (await library.db.assetById(bandId))?.fileCreatedAt;
  for (var i = 0; i < abgelegt.length; i++) {
    if (bekannt[i] != null) continue;
    final nachbar =
        bekannt.take(i).lastWhere((z) => z != null, orElse: () => null) ??
        bekannt.skip(i + 1).firstWhere((z) => z != null, orElse: () => null) ??
        bandDatum;
    if (nachbar != null) {
      daten.add((id: abgelegt[i].$1, zeitpunkt: nachbar, geschaetzt: true));
    }
  }
  // Ein neu angelegtes Band steht beim Datum seiner ersten Aufnahme statt
  // bei dem des Digitalisierens; eins, das schon da war, behält seins.
  final erstes = bekannt.firstWhere((z) => z != null, orElse: () => null);
  if (band.neu && erstes != null) {
    daten.add((id: bandId, zeitpunkt: erstes, geschaetzt: true));
  }
  if (daten.isNotEmpty) await library.uebernimmAufnahmedaten(daten);
  for (final (id, d) in datierungen) {
    await library.db.fuehreAus(DatierungSetzen([id], d));
  }

  final szenenIds = {for (final (id, _) in abgelegt) id}.toList();
  ergebnis.szenen.addAll(szenenIds);
  final text = beschreibung?.trim() ?? '';
  if (text.isNotEmpty) {
    await library.db.fuehreAus(
      BeschreibungSetzen([bandId, ...szenenIds], text),
    );
  }
  if (szenenIds.isNotEmpty) {
    switch (ablage) {
      case Bandablage.archiv:
        await library.db.fuehreAus(ArchivSetzen([bandId], true));
        final schon = (await library.db.alleAlben())
            .where((a) => a.name == stamm)
            .firstOrNull;
        final albumId = schon?.id ?? const Uuid().v4();
        if (schon == null) {
          await library.db.fuehreAus(
            AlbumAnlegen(albumId, stamm, DateTime.now()),
          );
        }
        await library.db.fuehreAus(
          AlbumFuellen(albumId, [bandId, ...szenenIds]),
        );
        ergebnis.gruppe = albumId;
      case Bandablage.stapel:
        final kennung = const Uuid().v4();
        await library.db.fuehreAus(
          VariantenBilden(kennung, [bandId, ...szenenIds], bandId),
        );
        ergebnis.gruppe = variantenstapelId(kennung);
    }
  }
  fortschritt?.call(gesamt, gesamt);
  return ergebnis;
}

/// Der Aufnahmezeitpunkt, der zu einer Datierung gehört: mittags in der
/// Mitte des Bereichs – „1994“ also am 2. Juli. Die Datei kommt so in den
/// Ordner des Datums, und sortiert wird sie wie eine Schätzung des Jahres
/// (`JahrSchaetzen`); wie genau das Datum ist, sagt die Datierung.
DateTime mitteDer(AufnahmeDatierung d) {
  final mitte = d.von.add(d.bis.difference(d.von) ~/ 2);
  return DateTime(mitte.year, mitte.month, mitte.day, 12);
}

/// Importiert [pfad] und gibt die Aufnahme zurück – auch, wenn sie schon
/// in der Bibliothek lag (dann über die Prüfsumme gefunden).
Future<({String? id, bool neu, bool duplikat, Object? grund})> _importiere(
  LibraryState library,
  String pfad,
) async {
  String? id;
  Object? grund;
  var neu = false, duplikat = false;
  await for (final stand in library.importFiles([pfad])) {
    if (stand.assetId case final kennung?) {
      id = kennung;
      neu = true;
    } else if (stand.duplikat) {
      duplikat = true;
      final summe = stand.pruefsumme ?? await pruefsummeDerDatei(pfad);
      final schon =
          await (library.db.select(library.db.assets)..where(
                (t) => t.checksum.equals(summe) & t.isTrashed.equals(false),
              ))
              .getSingleOrNull();
      id = schon?.id;
      // Dieselben Bytes liegen nur noch im Papierkorb.
      if (id == null) grund = const FormatException('pv_videoband_papierkorb');
    } else if (stand.gescheitert) {
      grund = stand.grund;
    }
  }
  return (id: id, neu: neu, duplikat: duplikat, grund: grund);
}
