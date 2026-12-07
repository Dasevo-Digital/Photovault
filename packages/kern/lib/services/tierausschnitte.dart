import 'dart:typed_data';

import '../berechne.dart';
import '../db/database.dart';
import 'asset_display_path.dart';
import 'bild_lesen.dart';
import 'jpeg_ohne_angaben.dart';
import 'storage_paths.dart';
import 'tiererkennung.dart';
import 'tresorreihe.dart';

/// Zeichnet die Ausschnitte der Tierfunde nach, deren Datei fehlt (#542) –
/// nach dem Zurückholen einer Sicherung, wie die Gesichtsausschnitte
/// (siehe `zeichneAusschnitteNeu`). Gesichert werden nur die Originale;
/// ohne diesen Schritt kämen die Namen der Tiere zurück, ihre Seite wäre
/// aber eine Wand aus leeren Kacheln.
///
/// Es wird nicht neu erkannt, nur aus Kasten und Bild nachgeschnitten.
/// Gibt zurück, wie viele Ausschnitte entstanden.
Future<int> zeichneTierausschnitteNach(
  AppDatabase db,
  StoragePaths paths,
) async {
  final nachAufnahme = <String, List<TierfundData>>{};
  for (final f in await db.select(db.tierfunde).get()) {
    final pfad = f.ausschnitt;
    if (pfad == null || await paths.absolute(pfad).exists()) continue;
    nachAufnahme.putIfAbsent(f.assetId, () => []).add(f);
  }
  var neu = 0;
  for (final MapEntry(key: id, value: funde) in nachAufnahme.entries) {
    final asset = await db.assetById(id);
    if (asset == null || asset.isLocked) continue;
    final Uint8List bytes;
    try {
      bytes = await (await paths.bereit(lesbarerPfad(asset))).readAsBytes();
    } catch (_) {
      continue;
    }
    final bild = await berechne(decodeImageBytes, bytes);
    if (bild == null) continue;
    // In der Tresorreihe und nur, solange die Aufnahme offen ist – sonst
    // läge ein Ausschnitt im Klartext neben einem gesperrten Foto.
    neu += await inTresorreihe(paths, () async {
      final jetzt = await db.assetById(id);
      if (jetzt == null || jetzt.isLocked) return 0;
      var n = 0;
      for (final f in funde) {
        final box = Tierbox(
          Tierart.ausName(f.art) ?? Tierart.hund,
          f.sicherheit,
          f.boxX,
          f.boxY,
          f.boxW,
          f.boxH,
        );
        final datei = paths.absolute(f.ausschnitt!);
        await datei.parent.create(recursive: true);
        await datei.writeAsBytes(
          jpegOhneAngaben(
            tierausschnittZumAblegen(tierAusschnitt(bild, box)),
            quality: 85,
          ),
        );
        n++;
      }
      return n;
    });
  }
  return neu;
}
