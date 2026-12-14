/// **Damals und heute** (#613): Fotos vom selben Ort aus anderen Jahren.
///
/// Wer an einen Ort zurückkehrt, steht oft fast an derselben Stelle wie
/// vor zehn Jahren – vor demselben Haus, auf derselben Brücke. Die
/// Bibliothek weiss das, sobald beide Fotos eine Koordinate tragen. Hier
/// werden sie gefunden; nebeneinander zeigt sie die Vergleichsansicht.
library;

import 'dart:math' as math;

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

/// Wie viele Fotos es vom Ort von [a] aus anderen Jahren gibt – fürs
/// Infoblatt, das bei jedem Foto aufgeht. Liest nur Kennung, Ort und
/// Datum, keine ganzen Zeilen (#617).
Future<int> damalsAnzahl(
  AppDatabase db,
  AssetData a, {
  double umkreisM = damalsUmkreisM,
  int mindestJahre = damalsMindestJahre,
}) async => (await _imUmkreis(db, a, umkreisM, mindestJahre)).length;

/// Die Fotos vom Ort von [a], mindestens [mindestJahre] früher oder
/// später aufgenommen. Die ähnlichsten zuerst, ohne Vektoren die nächsten.
/// Papierkorb und Gesperrtes bleiben draussen.
///
/// Ohne [mitAehnlichkeit] werden keine Vektoren gelesen.
Future<List<DamalsFund>> damalsUndHeute(
  AppDatabase db,
  AssetData a, {
  double umkreisM = damalsUmkreisM,
  int mindestJahre = damalsMindestJahre,
  bool mitAehnlichkeit = true,
}) async {
  final funde = await _imUmkreis(db, a, umkreisM, mindestJahre);
  if (funde.isEmpty) return const [];
  funde.sort((x, y) => x.meter.compareTo(y.meter));
  final gewaehlt = funde.take(damalsHoechstens).toList();
  final zeilen = {
    for (final z in await db.assetsByIds([for (final f in gewaehlt) f.id]))
      z.id: z,
  };
  final auswahl = [
    for (final f in gewaehlt)
      if (zeilen[f.id] case final asset?)
        (asset: asset, meter: f.meter, jahre: f.jahre),
  ];

  final eigener = mitAehnlichkeit ? await db.embeddingForAsset(a.id) : null;
  final aehnlich = <String, double>{};
  if (eigener != null) {
    final vektoren = await db.einbettungenFuer([
      for (final f in auswahl) f.asset.id,
    ]);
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

/// Kennung, Abstand und Jahresabstand der Fotos im Umkreis – nur die
/// Spalten, die dafür nötig sind.
Future<List<({String id, double meter, int jahre})>> _imUmkreis(
  AppDatabase db,
  AssetData a,
  double umkreisM,
  int mindestJahre,
) async {
  final b = a.latitude, l = a.longitude;
  if (b == null || l == null) return [];
  final dB = umkreisM / 111195 * 1.001;
  final cos = math.cos(b * math.pi / 180).abs();
  final dL = cos < 1e-6 ? 360.0 : dB / cos;
  final t = db.assets;
  final abfrage = db.selectOnly(t)
    ..addColumns([t.id, t.latitude, t.longitude, t.datumVon, t.fileCreatedAt])
    ..where(
      t.id.equals(a.id).not() &
          t.type.equals('VIDEO').not() &
          t.isTrashed.equals(false) &
          t.isLocked.equals(false) &
          t.latitude.isBetweenValues(b - dB, b + dB) &
          t.longitude.isBetweenValues(l - dL, l + dL),
    );
  final jahr = a.anzeigeDatum.year;
  final funde = <({String id, double meter, int jahre})>[];
  for (final z in await abfrage.get()) {
    final von = z.read(t.datumVon);
    final datum = von == null ? z.read(t.fileCreatedAt)! : kalenderAnker(von);
    final jahre = (datum.year - jahr).abs();
    if (jahre < mindestJahre) continue;
    final m =
        ReverseGeocoder.haversineKm(
          b,
          l,
          z.read(t.latitude)!,
          z.read(t.longitude)!,
        ) *
        1000;
    if (m <= umkreisM) funde.add((id: z.read(t.id)!, meter: m, jahre: jahre));
  }
  return funde;
}
