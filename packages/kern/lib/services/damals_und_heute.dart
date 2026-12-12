/// **Damals und heute** (#613): Fotos vom selben Ort aus anderen Jahren.
///
/// Wer an einen Ort zurückkehrt, steht oft fast an derselben Stelle wie
/// vor zehn Jahren – vor demselben Haus, auf derselben Brücke. Die
/// Bibliothek weiss das, sobald beide Fotos eine Koordinate tragen. Hier
/// werden sie gefunden; nebeneinander zeigt sie die Vergleichsansicht.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart';

import '../db/database.dart';
import 'clip_service.dart';
import 'reverse_geocoder.dart';

/// Wie nah zwei Aufnahmen beieinander liegen müssen. Achtzig Meter: Das
/// GPS eines Telefons irrt in der Stadt um Dutzende Meter, und „derselbe
/// Platz“ ist kein Punkt.
const damalsUmkreisM = 80.0;

/// Wie viele Jahre dazwischen liegen müssen, damit es ein „damals“ ist.
const damalsMindestJahre = 5;

/// Höchstens so viele Fotos werden verglichen – an einem viel besuchten
/// Ort (dem eigenen Garten) wären es sonst tausende.
const damalsHoechstens = 200;

/// Ein Foto vom selben Ort aus einem anderen Jahr.
typedef DamalsFund = ({
  AssetData asset,
  double meter,
  int jahre,

  /// Wie ähnlich das Bild ist (CLIP), falls für beide ein Vektor da ist –
  /// derselbe Blick zählt mehr als derselbe Ort.
  double? aehnlichkeit,
});

/// Die Fotos vom Ort von [a], mindestens [mindestJahre] früher oder
/// später aufgenommen. Die ähnlichsten zuerst, ohne Vektoren die nächsten.
/// Papierkorb und Gesperrtes bleiben draussen.
///
/// Ohne [mitAehnlichkeit] werden keine Vektoren gelesen – fürs Zählen im
/// Infoblatt, das bei jedem Foto aufgeht.
Future<List<DamalsFund>> damalsUndHeute(
  AppDatabase db,
  AssetData a, {
  double umkreisM = damalsUmkreisM,
  int mindestJahre = damalsMindestJahre,
  bool mitAehnlichkeit = true,
}) async {
  final b = a.latitude, l = a.longitude;
  if (b == null || l == null) return const [];
  final dB = umkreisM / 111195 * 1.001;
  final cos = math.cos(b * math.pi / 180).abs();
  final dL = cos < 1e-6 ? 360.0 : dB / cos;
  final kandidaten =
      await (db.select(db.assets)..where(
            (t) =>
                t.id.equals(a.id).not() &
                t.type.equals('VIDEO').not() &
                t.isTrashed.equals(false) &
                t.isLocked.equals(false) &
                t.latitude.isBetweenValues(b - dB, b + dB) &
                t.longitude.isBetweenValues(l - dL, l + dL),
          ))
          .get();
  final jahr = a.anzeigeDatum.year;
  final funde = <({AssetData asset, double meter, int jahre})>[];
  for (final k in kandidaten) {
    final jahre = (k.anzeigeDatum.year - jahr).abs();
    if (jahre < mindestJahre) continue;
    final m =
        ReverseGeocoder.haversineKm(b, l, k.latitude!, k.longitude!) * 1000;
    if (m <= umkreisM) funde.add((asset: k, meter: m, jahre: jahre));
  }
  if (funde.isEmpty) return const [];
  funde.sort((x, y) => x.meter.compareTo(y.meter));
  final auswahl = funde.take(damalsHoechstens).toList();

  final eigener = mitAehnlichkeit ? await db.embeddingForAsset(a.id) : null;
  final aehnlich = <String, double>{};
  if (eigener != null) {
    final vektoren = <String, Float32List>{};
    for (final f in auswahl) {
      if (await db.embeddingForAsset(f.asset.id) case final v?) {
        vektoren[f.asset.id] = v;
      }
    }
    for (final e in ClipService.rankBySimilarity(
      eigener,
      vektoren,
      topK: vektoren.length,
    )) {
      aehnlich[e.key] = e.value;
    }
  }
  final ergebnis = [
    for (final f in auswahl)
      (
        asset: f.asset,
        meter: f.meter,
        jahre: f.jahre,
        aehnlichkeit: aehnlich[f.asset.id],
      ),
  ];
  ergebnis.sort((x, y) {
    final ax = x.aehnlichkeit, ay = y.aehnlichkeit;
    if (ax != null && ay != null && ax != ay) return ay.compareTo(ax);
    if ((ax == null) != (ay == null)) return ax == null ? 1 : -1;
    return x.meter.compareTo(y.meter);
  });
  return ergebnis;
}
