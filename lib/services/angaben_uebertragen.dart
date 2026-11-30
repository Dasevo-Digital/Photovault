import 'package:flutter/foundation.dart';
import 'package:kern/db/database.dart';

import '../state/library_state.dart';

/// Was sich von einem Foto auf andere übertragen lässt (#511, angeregt von
/// digiKam 9.3).
enum Angabe {
  bewertung,
  farbe,
  favorit,
  schlagwoerter,
  beschreibung,
  datum,
  ort,
}

/// Die Angaben eines Fotos, festgehalten im Moment des Kopierens.
///
/// Ein Schnappschuss und kein Verweis auf die Aufnahme: Wer kopiert, danach
/// am Quellfoto weiterarbeitet und dann einfügt, erwartet das, was er beim
/// Kopieren gesehen hat – so verhält sich jede Zwischenablage.
@immutable
class KopierteAngaben {
  const KopierteAngaben({
    required this.quelleId,
    required this.dateiname,
    required this.bewertung,
    required this.farbe,
    required this.favorit,
    required this.schlagwoerter,
    required this.beschreibung,
    required this.zeitpunkt,
    required this.breite,
    required this.laenge,
    required this.land,
    required this.region,
    required this.stadt,
  });

  final String quelleId;
  final String dateiname;
  final int bewertung;
  final String? farbe;
  final bool favorit;

  /// Nur die von Hand vergebenen. Was die Bilderkennung an einem Foto sah,
  /// gilt nicht für ein anderes; dort vergibt sie es selbst.
  final List<String> schlagwoerter;
  final String? beschreibung;
  final DateTime zeitpunkt;
  final double? breite;
  final double? laenge;
  final String? land;
  final String? region;
  final String? stadt;

  bool get hatOrt => breite != null && laenge != null;

  static Future<KopierteAngaben?> von(AppDatabase db, String assetId) async {
    final a = await db.assetById(assetId);
    if (a == null) return null;
    final text = a.description?.trim();
    return KopierteAngaben(
      quelleId: a.id,
      dateiname: a.originalFileName,
      bewertung: a.rating,
      farbe: a.colorLabel,
      favorit: a.isFavorite,
      schlagwoerter: await db.handSchlagwoerter(a.id),
      beschreibung: text == null || text.isEmpty ? null : text,
      zeitpunkt: a.fileCreatedAt,
      breite: a.latitude,
      laenge: a.longitude,
      land: a.locationCountry,
      region: a.locationState,
      stadt: a.locationCity,
    );
  }

  /// Was es überhaupt zu übertragen gibt.
  ///
  /// Bewertung, Farbe und Favorit immer: „keine Sterne“ ist auch eine
  /// Angabe, und genau die will übertragen, wer einen Stapel zurücksetzt.
  /// Schlagwörter, Beschreibung und Ort nur, wenn das Foto welche hat –
  /// übertragen hiesse hier sonst löschen, und das wäre eine andere Aktion.
  Set<Angabe> get verfuegbar => {
    Angabe.bewertung,
    Angabe.farbe,
    Angabe.favorit,
    if (schlagwoerter.isNotEmpty) Angabe.schlagwoerter,
    if (beschreibung != null) Angabe.beschreibung,
    Angabe.datum,
    if (hatOrt) Angabe.ort,
  };

  /// Was der Dialog vorab ankreuzt: alles Verfügbare ausser dem Datum.
  /// Allen Fotos denselben Zeitpunkt zu geben ist selten gewollt und
  /// verschiebt ohne Server die Dateien in einen anderen Monatsordner.
  Set<Angabe> get vorauswahl => verfuegbar.difference({Angabe.datum});
}

/// Überträgt [auswahl] von [angaben] auf [ziele] und liefert, was
/// „Rückgängig“ ausführt.
///
/// Gemerkt wird je Foto, wie bei allen Stapelaktionen der Auswahlleiste:
/// Von 200 Fotos hatten vorher vielleicht 30 schon fünf Sterne, und die
/// müssen nach „Rückgängig“ wieder fünf haben, nicht null.
///
/// Schlagwörter kommen **hinzu**; was die Ziele schon tragen, bleibt.
/// Bewertung, Farbe, Favorit, Beschreibung, Datum und Ort werden ersetzt.
Future<Future<void> Function()> uebertrageAngaben(
  LibraryState library,
  KopierteAngaben angaben,
  List<String> ziele,
  Set<Angabe> auswahl,
) async {
  final db = library.db;
  final schritte = <Future<void> Function()>[];
  final vorher = await db.assetsByIds(ziele);

  final markierungen = {
    Angabe.bewertung,
    Angabe.farbe,
    Angabe.favorit,
  }.intersection(auswahl);
  if (markierungen.isNotEmpty) {
    final alt = await db.markierungen(ziele);
    await db.fuehreAus(
      MarkierungenSetzen({
        for (final MapEntry(key: id, value: m) in alt.entries)
          id: (
            favorit: markierungen.contains(Angabe.favorit)
                ? angaben.favorit
                : m.favorit,
            bewertung: markierungen.contains(Angabe.bewertung)
                ? angaben.bewertung
                : m.bewertung,
            farbe: markierungen.contains(Angabe.farbe)
                ? angaben.farbe
                : m.farbe,
          ),
      }),
    );
    schritte.add(() => db.fuehreAus(MarkierungenSetzen(alt)));
  }

  if (auswahl.contains(Angabe.schlagwoerter)) {
    for (final name in angaben.schlagwoerter) {
      final schon = await db.tragenSchlagwort(ziele, name);
      final neu = [
        for (final id in ziele)
          if (!schon.contains(id)) id,
      ];
      if (neu.isEmpty) continue;
      await db.fuehreAus(SchlagwortAnheften(neu, name));
      schritte.add(() => db.fuehreAus(SchlagwortAbnehmen(neu, name)));
    }
  }

  final beschreibung = angaben.beschreibung;
  if (auswahl.contains(Angabe.beschreibung) && beschreibung != null) {
    await db.fuehreAus(BeschreibungSetzen(ziele, beschreibung));
    final nachText = <String, List<String>>{};
    for (final a in vorher) {
      (nachText[a.description ?? ''] ??= []).add(a.id);
    }
    schritte.add(() async {
      for (final MapEntry(key: text, value: ids) in nachText.entries) {
        await db.fuehreAus(BeschreibungSetzen(ids, text));
      }
    });
  }

  if (auswahl.contains(Angabe.datum)) {
    await library.setzeAufnahmedatumVonHand(ziele, angaben.zeitpunkt);
    final alt = [
      for (final a in vorher)
        (id: a.id, zeitpunkt: a.fileCreatedAt, geschaetzt: a.datumGeschaetzt),
    ];
    schritte.add(() => library.uebernimmAufnahmedaten(alt));
  }

  if (auswahl.contains(Angabe.ort) && angaben.hatOrt) {
    // Mit den Namen des Quellfotos in einem Befehl: kein zweites
    // Nachschlagen, und verbunden kommt beides beim Server an.
    await db.fuehreAus(
      OrtSetzen(
        ziele,
        angaben.breite,
        angaben.laenge,
        land: angaben.land,
        region: angaben.region,
        stadt: angaben.stadt,
      ),
    );
    schritte.add(() => stelleOrteWiederHer(db, vorher));
  }

  return () async {
    for (final schritt in schritte.reversed) {
      await schritt();
    }
  };
}

/// Setzt Koordinaten und Ortsnamen von [vorher] wieder ein – je Gruppe
/// gleicher Werte ein Befehl, nicht je Foto einer.
///
/// [OrtSetzen] leert die Namen und schreibt sie nur, wenn eine Stadt da
/// ist. So kommt auch „Koordinate ohne Namen“ genau so zurück, wie es war.
Future<void> stelleOrteWiederHer(AppDatabase db, List<AssetData> vorher) async {
  final gruppen =
      <
        ({
          double? breite,
          double? laenge,
          String? land,
          String? region,
          String? stadt,
        }),
        List<String>
      >{};
  for (final a in vorher) {
    final ort = (
      breite: a.latitude,
      laenge: a.longitude,
      land: a.locationCountry,
      region: a.locationState,
      stadt: a.locationCity,
    );
    (gruppen[ort] ??= []).add(a.id);
  }
  for (final MapEntry(key: o, value: ids) in gruppen.entries) {
    await db.fuehreAus(
      OrtSetzen(
        ids,
        o.breite,
        o.laenge,
        land: o.land,
        region: o.region,
        stadt: o.stadt,
      ),
    );
  }
}
