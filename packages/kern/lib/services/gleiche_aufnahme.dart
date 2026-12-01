import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Variable;
import 'package:image/image.dart' as img;

import '../berechne.dart';
import '../db/database.dart';
import '../protokoll.dart';
import 'storage_paths.dart';

/// Ob eine Datei aus der Kamerarolle schon als dieselbe Aufnahme in der
/// Bibliothek liegt, obwohl ihre Bytes andere sind (#516) – und das
/// Aufräumen der Doppel, die vorher so hereinkamen.
///
/// Die Angaben vergleicht [GleicheAufnahme.aufnahmenMitGleichenAngaben].
/// Hier kommt die Probe am Bild dazu: Beide Miniaturen müssen dasselbe
/// zeigen ([zeigenDasselbe]). Die Miniaturen entstehen auf demselben Weg
/// aus denselben Bilddaten; bei echten Doppeln sind sie gleich. Eine
/// Bearbeitung mit demselben Namen und denselben Massen, etwa ein Export
/// mit anderer Belichtung, fällt dagegen durch.

/// Seitenlänge des Farbabdrucks.
const farbabdruckSeite = 32;

/// Bis zu dieser mittleren Abweichung je Farbwert (von 0 bis 1) zeigen
/// zwei Miniaturen dasselbe Bild.
///
/// Doppel aus der Sicherung haben dieselben Bilddaten und damit dieselbe
/// Miniatur; der Abstand ist 0. Der Spielraum fängt nur Rundungen ab,
/// etwa ein PNG, das mit anderer Kompression ankam. Schon eine leichte
/// Belichtungskorrektur liegt deutlich darüber.
const gleichesBildAbstand = 0.01;

/// Der Farbabdruck eines Bildes: [farbabdruckSeite]² Punkte, je Rot, Grün
/// und Blau als Mittel der Fläche, von 0 bis 1.
Float32List farbabdruck(img.Image bild) {
  const n = farbabdruckSeite;
  final klein = img.copyResize(
    bild,
    width: n,
    height: n,
    interpolation: img.Interpolation.average,
  );
  final werte = Float32List(n * n * 3);
  var i = 0;
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      final p = klein.getPixel(x, y);
      werte[i++] = p.rNormalized.toDouble();
      werte[i++] = p.gNormalized.toDouble();
      werte[i++] = p.bNormalized.toDouble();
    }
  }
  return werte;
}

/// Die mittlere Abweichung zweier Farbabdrücke; unendlich, wenn sie nicht
/// zusammenpassen.
double farbabstand(Float32List a, Float32List b) {
  if (a.length != b.length || a.isEmpty) return double.infinity;
  var summe = 0.0;
  for (var i = 0; i < a.length; i++) {
    summe += (a[i] - b[i]).abs();
  }
  return summe / a.length;
}

Future<Float32List?> _farbabdruckAusDatei(String pfad) async {
  final bild = await img.decodeImageFile(pfad);
  return bild == null ? null : farbabdruck(bild);
}

/// Ob die Bilddateien [a] und [b] dasselbe zeigen ([gleichesBildAbstand]).
/// Gerechnet in einem eigenen Isolate; eine fehlende oder unlesbare Datei
/// zeigt nichts.
Future<bool> zeigenDasselbe(File a, File b) async {
  if (!await a.exists() || !await b.exists()) return false;
  try {
    final x = await berechne(_farbabdruckAusDatei, a.path);
    if (x == null) return false;
    final y = await berechne(_farbabdruckAusDatei, b.path);
    return y != null && farbabstand(x, y) <= gleichesBildAbstand;
  } on Object catch (e) {
    protokoll('Bildvergleich ${a.path} / ${b.path} gescheitert: $e');
    return false;
  }
}

/// Die Aufnahme, die eine eben eingelesene Datei aus der Kamerarolle
/// schon ist: dieselben Angaben, und ihre Miniatur zeigt dasselbe wie
/// [miniatur]. `null`, wenn es keine gibt.
Future<String?> gleicheAufnahmeWie(
  AppDatabase db,
  StoragePaths pfade, {
  required String name,
  required String type,
  required String? dateiformat,
  required DateTime fileCreatedAt,
  required String? kamera,
  required String? modell,
  required int? breite,
  required int? hoehe,
  required File miniatur,
}) async {
  final kandidaten = await db.aufnahmenMitGleichenAngaben(
    name: name,
    type: type,
    dateiformat: dateiformat,
    fileCreatedAt: fileCreatedAt,
    kamera: kamera,
    modell: modell,
    breite: breite,
    hoehe: hoehe,
  );
  for (final a in kandidaten) {
    final andere = a.thumbnailRelativePath;
    if (andere == null) continue;
    if (await zeigenDasselbe(miniatur, pfade.absolute(andere))) return a.id;
  }
  return null;
}

/// Ein Doppel aus der Sicherung: [doppel] kam später als [behalten] und
/// ist dieselbe Aufnahme.
typedef Sicherungsdoppel = ({AssetData behalten, AssetData doppel});

/// Was [findeSicherungsdoppel] gefunden hat. [uebersprungen] sind Doppel,
/// die einen Stapel anführen – sie bleiben, damit der Stapel nicht ohne
/// Titel dasteht.
typedef Sicherungsdoppelfund = ({
  List<Sicherungsdoppel> doppel,
  List<Sicherungsdoppel> uebersprungen,
});

/// Doppel, die vor #516 aus der Kamerarolle hereinkamen: zu jeder Aufnahme
/// (mit [seit] nur zu denen, die seitdem dazukamen) eine ältere mit
/// denselben Angaben, die dasselbe Bild zeigt und nicht im selben Stapel
/// liegt. Gesperrte Aufnahmen und
/// solche im Papierkorb bleiben aussen vor; behalten wird die älteste
/// passende, auch wenn sie im Papierkorb liegt – dann wollte sie jemand
/// loswerden, und ihr Doppel gehört ebenfalls dorthin.
Future<Sicherungsdoppelfund> findeSicherungsdoppel(
  AppDatabase db,
  StoragePaths pfade, {
  DateTime? seit,
}) async {
  final zeilen = await db
      .customSelect(
        'SELECT n.id AS neu, o.id AS alt FROM assets n JOIN assets o '
        'ON o.original_file_name = n.original_file_name COLLATE NOCASE '
        'AND o.type = n.type '
        "AND coalesce(o.dateiformat, '') = coalesce(n.dateiformat, '') "
        'AND o.file_created_at = n.file_created_at '
        "AND coalesce(o.camera_make, '') = coalesce(n.camera_make, '') "
        "AND coalesce(o.camera_model, '') = coalesce(n.camera_model, '') "
        'AND o.width_px = n.width_px AND o.height_px = n.height_px '
        'AND (o.imported_at < n.imported_at '
        'OR (o.imported_at = n.imported_at AND o.rowid < n.rowid)) '
        // Im selben Stapel liegt etwa das Original hinter einer
        // Bearbeitung, die kaum etwas ändert – gewollt, kein Doppel.
        'AND (n.stack_id IS NULL OR o.stack_id IS NULL '
        'OR n.stack_id <> o.stack_id) '
        'WHERE n.is_trashed = 0 AND n.is_locked = 0 AND o.is_locked = 0 '
        'AND n.width_px IS NOT NULL AND n.imported_at >= ? '
        'ORDER BY n.imported_at, n.rowid, o.is_trashed, o.imported_at, '
        'o.rowid',
        variables: [
          Variable<DateTime>(seit ?? DateTime.fromMillisecondsSinceEpoch(0)),
        ],
        readsFrom: {db.assets},
      )
      .get();
  final kandidaten = <String, List<String>>{};
  for (final z in zeilen) {
    (kandidaten[z.read<String>('neu')] ??= []).add(z.read<String>('alt'));
  }
  final ids = {
    for (final MapEntry(:key, :value) in kandidaten.entries) ...[key, ...value],
  };
  final nachId = {for (final a in await db.assetsByIds(ids.toList())) a.id: a};

  final doppel = <Sicherungsdoppel>[];
  final uebersprungen = <Sicherungsdoppel>[];
  final weg = <String>{};
  for (final MapEntry(key: neuId, value: alte) in kandidaten.entries) {
    final neu = nachId[neuId];
    final miniatur = neu?.thumbnailRelativePath;
    if (neu == null || miniatur == null) continue;
    for (final altId in alte) {
      final alt = nachId[altId];
      final andere = alt?.thumbnailRelativePath;
      if (alt == null || andere == null || weg.contains(altId)) continue;
      if (!await zeigenDasselbe(
        pfade.absolute(miniatur),
        pfade.absolute(andere),
      )) {
        continue;
      }
      final paar = (behalten: alt, doppel: neu);
      if (neu.stackId != null &&
          neu.isStackCover &&
          (await db.assetsInStack(
            neu.stackId!,
          )).any((m) => m.id != neu.id && m.id != alt.id && !m.isTrashed)) {
        uebersprungen.add(paar);
      } else {
        doppel.add(paar);
        weg.add(neuId);
      }
      break;
    }
  }
  return (doppel: doppel, uebersprungen: uebersprungen);
}
