part of '../database.dart';

/// Gipfel, Hütten und Aussichtspunkte für Fotos (#606).
///
/// Die Punkte holt die Landschaft einer Tour aus OpenStreetMap und behält
/// sie (siehe [EinstellungenAbfragen.wanderpunkteFuer]). Bisher sah man sie
/// nur dort, als Schilder über dem Gelände. Hier werden sie für die Fotos
/// gelesen: „Brocken“ im Infoblatt eines Gipfelfotos, und die Suche nach
/// „Brocken“ findet es. **Es wird nichts nachgefragt** – was keine Tour
/// je geholt hat, steht nicht in der Tabelle, und ein Foto fragt
/// Overpass nicht, wo es aufgenommen wurde.
extension WanderpunktAbfragen on AppDatabase {
  /// Wie nah ein Foto einem Punkt sein muss, um nach ihm zu heissen.
  /// Dreihundert Meter: Auf einem Gipfel steht man selten genau am
  /// Kreuz, und das GPS eines Telefons irrt am Berg um Dutzende Meter;
  /// weiter weg ist es ein Foto vom Hang, nicht vom Gipfel.
  static const wanderpunktUmkreisM = 300.0;

  /// Wegweiser zählen nicht: Ihr Name ist meist der einer Kreuzung
  /// („Ilsefälle 1 km“) und kein Ort, an dem man gewesen ist. Die Nummer
  /// ist die von `Wanderart.wegweiser` (services/wanderobjekte.dart).
  static const _wegweiserNr = 7;

  /// Der nächste benannte Punkt im [wanderpunktUmkreisM] um die Stelle,
  /// samt Abstand in Metern; `null`, wenn keiner da ist.
  Future<({WanderpunkteData punkt, double meter})?> naechsterWanderpunkt(
    double breite,
    double laenge, {
    double umkreisM = wanderpunktUmkreisM,
  }) async {
    final k = _kasten(breite, laenge, umkreisM);
    final punkte =
        await (select(wanderpunkte)..where(
              (t) =>
                  t.name.isNotNull() &
                  t.artNr.equals(_wegweiserNr).not() &
                  t.breite.isBetweenValues(k.sued, k.nord) &
                  t.laenge.isBetweenValues(k.west, k.ost),
            ))
            .get();
    ({WanderpunkteData punkt, double meter})? bester;
    for (final w in punkte) {
      final m =
          ReverseGeocoder.haversineKm(breite, laenge, w.breite, w.laenge) *
          1000;
      if (m <= umkreisM && (bester == null || m < bester.meter)) {
        bester = (punkt: w, meter: m);
      }
    }
    return bester;
  }

  /// Die benannten Punkte (ohne Wegweiser) – für die Textsuche.
  Future<List<WanderpunkteData>> benannteWanderpunkte() =>
      (select(wanderpunkte)..where(
            (t) => t.name.isNotNull() & t.artNr.equals(_wegweiserNr).not(),
          ))
          .get();

  /// Die Fotos im Umkreis von [w].
  Future<List<String>> aufnahmenAmWanderpunkt(
    WanderpunkteData w, {
    double umkreisM = wanderpunktUmkreisM,
  }) async {
    final k = _kasten(w.breite, w.laenge, umkreisM);
    final q = selectOnly(assets)
      ..addColumns([assets.id, assets.latitude, assets.longitude])
      ..where(
        assets.latitude.isBetweenValues(k.sued, k.nord) &
            assets.longitude.isBetweenValues(k.west, k.ost),
      );
    return [
      for (final z in await q.get())
        if (ReverseGeocoder.haversineKm(
                  w.breite,
                  w.laenge,
                  z.read(assets.latitude)!,
                  z.read(assets.longitude)!,
                ) *
                1000 <=
            umkreisM)
          z.read(assets.id)!,
    ];
  }

  static ({double sued, double nord, double west, double ost}) _kasten(
    double breite,
    double laenge,
    double meter,
  ) {
    final dB = meter / 111195 * 1.001;
    final cos = math.cos(breite * math.pi / 180).abs();
    final dL = cos < 1e-6 ? 360.0 : dB / cos;
    return (
      sued: breite - dB,
      nord: breite + dB,
      west: laenge - dL,
      ost: laenge + dL,
    );
  }
}
