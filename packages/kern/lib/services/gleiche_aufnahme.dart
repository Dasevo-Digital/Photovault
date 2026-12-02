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

/// Die Aufnahme, die an Stelle von [doppel] blieb, als es als Doppel in den
/// Papierkorb ging (#517): dieselben Angaben, dasselbe Bild, weder im
/// Papierkorb noch gesperrt. `null`, wenn es keine gibt.
///
/// Das Telefon kennt die Kennung seines Uploads. Bearbeitet man das Foto
/// später in der Fotos-App, nennt es diese Kennung – auch wenn sie
/// inzwischen ein aufgeräumtes Doppel ist.
Future<AssetData?> behalteneAufnahmeZu(
  AppDatabase db,
  StoragePaths pfade,
  AssetData doppel,
) async {
  final miniatur = doppel.thumbnailRelativePath;
  if (miniatur == null) return null;
  final kandidaten = await db.aufnahmenMitGleichenAngaben(
    name: doppel.originalFileName,
    type: doppel.type,
    dateiformat: doppel.dateiformat,
    fileCreatedAt: doppel.fileCreatedAt,
    kamera: doppel.cameraMake,
    modell: doppel.cameraModel,
    breite: doppel.widthPx,
    hoehe: doppel.heightPx,
    ausser: doppel.id,
  );
  for (final a in kandidaten) {
    // Die im Papierkorb kommen zuletzt.
    if (a.isTrashed) break;
    final andere = a.thumbnailRelativePath;
    if (a.isLocked || andere == null) continue;
    if (await zeigenDasselbe(
      pfade.absolute(miniatur),
      pfade.absolute(andere),
    )) {
      return a;
    }
  }
  return null;
}

/// Was mit einem Doppel aus der Sicherung geschieht.
enum Doppelweg {
  /// Es steht allein: in den Papierkorb, seine Angaben an die Aufnahme,
  /// die bleibt.
  papierkorb,

  /// Es liegt in einem Stapel (#517): Die Aufnahme, die bleibt, nimmt dort
  /// seinen Platz ein, und es geht in den Papierkorb. Führte es den Stapel
  /// an, wird sie Titelbild. So steht etwa ein JPEG, das mit einem älteren
  /// RAW gestapelt wurde, nicht zweimal in der Bibliothek, und eine
  /// Bearbeitung vom Telefon nicht ohne ihr Original.
  platzImStapel,

  /// Es führt einen gewöhnlichen Variantenstapel an, meist als Bearbeitung
  /// vom Telefon, die kaum etwas ändert (#517). Eine Bearbeitung ist kein
  /// Doppel: Sie bleibt, und die Aufnahme legt sich als Original dahinter.
  hinterDasDoppel,
}

/// Ein Doppel aus der Sicherung: [doppel] kam später als [behalten] und
/// ist dieselbe Aufnahme; [weg] sagt, was mit beiden geschieht.
typedef Sicherungsdoppel = ({
  AssetData behalten,
  AssetData doppel,
  Doppelweg weg,
});

/// Was [findeSicherungsdoppel] gefunden hat. [uebersprungen] bleiben, wie
/// sie sind: Die Aufnahme, die bliebe, liegt selbst in einem anderen
/// Stapel, oder sie liegt im Papierkorb, und das Doppel führt einen Stapel
/// an, dessen übrige Fassungen bleiben sollen.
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
///
/// Die Reihenfolge der Liste ist die, in der [raeumeDoppelAuf] sie
/// abarbeiten muss: Was in einen Stapel wandert, ändert die Lage der
/// späteren.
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

  // Erst die Doppel, die verdeckt in einem Stapel liegen, dann die übrigen:
  // Liegt hinter einer Bearbeitung vom Telefon das Original als Doppel,
  // nimmt die Aufnahme, die bleibt, zuerst dessen Platz ein. Danach liegt
  // sie mit der Bearbeitung im selben Stapel, und die ist kein Doppel mehr.
  bool verdeckt(String id) {
    final a = nachId[id];
    return a != null && a.stackId != null && !a.isStackCover;
  }

  final reihe = [
    ...kandidaten.keys.where(verdeckt),
    ...kandidaten.keys.where((id) => !verdeckt(id)),
  ];

  // Wo jede Aufnahme liegt, nachdem die früheren Schritte getan sind.
  final stapelVon = <String, String?>{
    for (final a in nachId.values) a.id: a.stackId,
  };
  final doppel = <Sicherungsdoppel>[];
  final uebersprungen = <Sicherungsdoppel>[];
  final weg = <String>{};
  for (final neuId in reihe) {
    final neu = nachId[neuId];
    final miniatur = neu?.thumbnailRelativePath;
    if (neu == null || miniatur == null || weg.contains(neuId)) continue;
    for (final altId in kandidaten[neuId]!) {
      final alt = nachId[altId];
      final andere = alt?.thumbnailRelativePath;
      if (alt == null || andere == null || weg.contains(altId)) continue;
      final stapel = stapelVon[neuId];
      if (stapel != null && stapel == stapelVon[altId]) continue;
      if (!await zeigenDasselbe(
        pfade.absolute(miniatur),
        pfade.absolute(andere),
      )) {
        continue;
      }
      Sicherungsdoppel paar(Doppelweg w) =>
          (behalten: alt, doppel: neu, weg: w);
      if (stapel == null) {
        doppel.add(paar(Doppelweg.papierkorb));
        weg.add(neuId);
      } else if (alt.isTrashed) {
        // Geht das Doppel in den Papierkorb, nimmt es als Hauptversion
        // eines Variantenstapels dessen übrige Fassungen mit.
        final mitglieder = await db.assetsInStack(stapel);
        if (neu.isStackCover &&
            mitglieder.any(
              (m) => m.id != neuId && m.id != altId && !m.isTrashed,
            )) {
          uebersprungen.add(paar(Doppelweg.papierkorb));
        } else {
          doppel.add(paar(Doppelweg.papierkorb));
          weg.add(neuId);
        }
      } else if (stapelVon[altId] != null) {
        uebersprungen.add(paar(Doppelweg.platzImStapel));
      } else if (!neu.isStackCover ||
          istSchalterstapel(stapel) ||
          !istVariantenstapel(stapel)) {
        // Verdeckt hinter einem Titelbild, oder Titelbild eines Stapels
        // aus Formaten, Messenger-Kopien oder einer Serie: lauter Fassungen
        // derselben Aufnahme oder verschiedene Aufnahmen, keine
        // Bearbeitung.
        doppel.add(paar(Doppelweg.platzImStapel));
        weg.add(neuId);
        stapelVon[altId] = stapel;
      } else {
        doppel.add(paar(Doppelweg.hinterDasDoppel));
        stapelVon[altId] = stapel;
      }
      break;
    }
  }
  return (doppel: doppel, uebersprungen: uebersprungen);
}

/// Räumt ein Doppel aus [findeSicherungsdoppel] auf. Nur über Befehle, die
/// jede Kopie der Bibliothek schon kennt: Die verbundenen Geräte erfahren
/// es über den Abgleich, auch in älteren Fassungen.
Future<void> raeumeDoppelAuf(AppDatabase db, Sicherungsdoppel d) async {
  final behalten = d.behalten.id, doppel = d.doppel.id;
  switch (d.weg) {
    case Doppelweg.papierkorb:
      await db.fuehreAus(
        DuplikateZusammenfuehren(behaltenId: behalten, duplikatIds: [doppel]),
      );
    case Doppelweg.platzImStapel:
      final jetzt = await db.assetById(doppel);
      final stapel = jetzt?.stackId;
      if (jetzt == null || stapel == null) return;
      final titel = jetzt.isStackCover
          ? behalten
          : (await db.assetsInStack(
                  stapel,
                )).where((m) => m.isStackCover).firstOrNull?.id ??
                behalten;
      await _legeInStapel(db, behalten, stapel, titel: titel);
      // Das Doppel ist jetzt verdeckt und geht allein; Titelbild eines
      // Variantenstapels nähme es die übrigen Fassungen mit.
      await db.fuehreAus(
        DuplikateZusammenfuehren(behaltenId: titel, duplikatIds: [doppel]),
      );
    case Doppelweg.hinterDasDoppel:
      final stapel = (await db.assetById(doppel))?.stackId;
      if (stapel == null) return;
      await _legeInStapel(db, behalten, stapel, titel: doppel);
  }
}

/// Legt [aufnahme] in den Stapel [stapel]; [titel] ist danach dessen
/// Titelbild. Favorit, Sterne, Farbe, Alben und Schlagwörter der Aufnahme
/// gehen dabei auf das Titelbild über, wie beim Wechsel der Hauptversion
/// ([AppDatabase.setStackCover]): Gezeigt wird nur das Titelbild, und das
/// Foto verschwände sonst aus seinen Alben.
Future<void> _legeInStapel(
  AppDatabase db,
  String aufnahme,
  String stapel, {
  required String titel,
}) async {
  final mitglieder = await db.assetsInStack(stapel);
  final bisher =
      mitglieder.where((m) => m.isStackCover).firstOrNull?.id ?? titel;
  final ids = [
    for (final m in mitglieder) m.id,
    if (!mitglieder.any((m) => m.id == aufnahme)) aufnahme,
  ];
  await db.fuehreAus(
    istVariantenstapel(stapel)
        ? VariantenBilden(
            stapel.substring(variantenstapelPraefix.length),
            ids,
            bisher,
          )
        : SerieBilden(stapel, ids, bisher),
  );
  // Über die Aufnahme als Titelbild: Erst nimmt sie die Angaben des
  // bisherigen auf, dann gibt sie alle an [titel] weiter.
  await db.fuehreAus(VariantenHauptbildSetzen(stapel, aufnahme));
  if (titel != aufnahme) {
    await db.fuehreAus(VariantenHauptbildSetzen(stapel, titel));
  }
}
