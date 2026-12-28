part of '../database.dart';

/// Entscheidungen zu heiklen Fotos beim Teilen (#727) – siehe
/// `services/heikle_fotos.dart`.
extension HeikelAbfragen on AppDatabase {
  /// Welche von [ids] trotz des Hinweises geteilt werden dürfen.
  Future<Set<String>> trotzdemGeteilteUnter(Iterable<String> ids) async {
    final aus = <String>{};
    for (final stueck in inStuecken(ids.toSet())) {
      final zeilen =
          await (selectOnly(trotzdemGeteilt)
                ..addColumns([trotzdemGeteilt.assetId])
                ..where(trotzdemGeteilt.assetId.isIn(stueck)))
              .get();
      for (final z in zeilen) {
        aus.add(z.read(trotzdemGeteilt.assetId)!);
      }
    }
    return aus;
  }

  /// Merkt [ids] als „trotzdem teilen“ – nur über den Befehl
  /// [TrotzdemTeilen]. Eine schon gemerkte Aufnahme behält ihren Tag.
  Future<void> merkeTrotzdemGeteilt(Iterable<String> ids, DateTime am) =>
      batch((b) {
        for (final id in ids.toSet()) {
          b.insert(
            trotzdemGeteilt,
            TrotzdemGeteiltCompanion.insert(assetId: id, am: am),
            mode: InsertMode.insertOrIgnore,
          );
        }
      });

  /// Was aus dem Link [freigabe] weggelassen ist (nur auf dem Server).
  Future<Set<String>> freigabeAusnahmenVon(String freigabe) async => {
    for (final z in await (select(
      freigabeAusnahmen,
    )..where((t) => t.freigabe.equals(freigabe))).get())
      z.assetId,
  };

  /// Lässt [ids] aus dem Link [freigabe] weg.
  Future<void> lasseAusFreigabeWeg(String freigabe, Iterable<String> ids) =>
      batch((b) {
        for (final id in ids.toSet()) {
          b.insert(
            freigabeAusnahmen,
            FreigabeAusnahmenCompanion.insert(freigabe: freigabe, assetId: id),
            mode: InsertMode.insertOrIgnore,
          );
        }
      });

  /// Vergisst, was aus dem Link [freigabe] weggelassen war – wenn er
  /// gelöscht wird.
  Future<void> vergissFreigabeAusnahmen(String freigabe) => (delete(
    freigabeAusnahmen,
  )..where((t) => t.freigabe.equals(freigabe))).go();
}
