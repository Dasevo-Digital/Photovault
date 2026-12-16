import '../db/database.dart';
import '../services/reverse_geocoder.dart';
import 'fortschritt.dart';

/// Trägt die ausgeschriebenen Ortsnamen (Land, Region, Ort) für Aufnahmen
/// nach, die eine Koordinate haben, aber noch kein Land
/// ([AppDatabase.assetsForLocationNameBackfill]).
///
/// Am Rechner ist das ein Werkzeug (Werkzeuge → Ort), am Server ein Teil
/// jedes Auswertungslaufs (#629): Dort kommen Koordinaten auch ohne Namen
/// an – von Geräten ohne Ortsverzeichnis, von älteren Rechnern, aus der
/// Fotokammer –, und eine verbundene Kopie darf sie nicht selbst
/// nachtragen. Was das Verzeichnis nicht auflöst, bleibt ohne Namen und
/// wird beim nächsten Mal wieder versucht.
Stream<ImportProgress> trageOrtsnamenNach(
  AppDatabase db,
  ReverseGeocoder geo,
) async* {
  final assets = await db.assetsForLocationNameBackfill();
  var done = 0;
  yield ImportProgress(0, assets.length);

  // Blockweise schreiben statt je Foto einzeln.
  //
  // Diese Stufe ist die einzige der Nachträge, bei der die eigentliche
  // Arbeit im Hauptspeicher stattfindet – kein Dateizugriff, kein Modell,
  // nur ein Nachschlagen im Ortsraster. Damit wird das Schreiben zum
  // Kostentreiber: Für 5000 Fotos gemessen 2131 ms einzeln gegen 139 ms in
  // Blöcken, bei 359 ms für die Auflösungen selbst.
  //
  // Blöcke statt einer einzigen grossen Transaktion, damit der
  // Fortschrittsbalken weiterläuft und ein Abbruch nicht alles verwirft.
  const blockGroesse = 200;
  var block = <({String id, GeoLookupResult treffer})>[];

  Future<void> blockSchreiben() async {
    if (block.isEmpty) return;
    final zuSchreiben = block;
    block = [];
    await db.transaction(() async {
      for (final e in zuSchreiben) {
        await db.setLocationNames(
          e.id,
          country: e.treffer.country,
          state: e.treffer.state,
          city: e.treffer.city,
        );
      }
    });
  }

  for (final asset in assets) {
    final result = geo.lookup(asset.latitude!, asset.longitude!);
    if (result != null) block.add((id: asset.id, treffer: result));
    if (block.length >= blockGroesse) await blockSchreiben();
    done++;
    yield ImportProgress(
      done,
      assets.length,
      currentFile: asset.originalFileName,
    );
  }
  await blockSchreiben();
}
