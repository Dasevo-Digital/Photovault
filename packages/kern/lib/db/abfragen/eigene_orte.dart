part of '../database.dart';

/// Eigene Orte mit Radius und Privatzonen (#542). Ob ein Foto in einem Ort
/// liegt, entscheidet `services/eigene_orte.dart`; hier wird nur gelesen
/// und – über die Befehle `EigenenOrtSpeichern`/`EigenenOrtLoeschen` –
/// geschrieben.
extension EigeneOrteAbfragen on AppDatabase {
  Stream<List<EigenerOrtData>> watchEigeneOrte() =>
      (select(
            eigeneOrte,
          )..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))]))
          .watch();

  Future<List<EigenerOrtData>> alleEigenenOrte() => (select(
    eigeneOrte,
  )..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))])).get();

  Future<EigenerOrtData?> eigenerOrt(String id) =>
      (select(eigeneOrte)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Legt [ort] an oder ändert ihn. Trägt er „Zuhause“, verliert jeder
  /// andere Ort das Zeichen – es gibt nur einen Wohnort.
  Future<void> speichereEigenenOrt(EigeneOrteCompanion ort) =>
      transaction(() async {
        if (ort.zuhause.present && ort.zuhause.value) {
          await (update(eigeneOrte)..where(
                (t) => t.zuhause.equals(true) & t.id.equals(ort.id.value).not(),
              ))
              .write(const EigeneOrteCompanion(zuhause: Value(false)));
        }
        await into(eigeneOrte).insertOnConflictUpdate(ort);
      });

  Future<void> loescheEigenenOrt(String id) =>
      (delete(eigeneOrte)..where((t) => t.id.equals(id))).go();

  /// Die Privatzonen dieser Bibliothek – einmal geladen für viele Fragen.
  Future<Privatzonen> privatzonen() async => Privatzonen(
    await (select(eigeneOrte)..where((t) => t.privatzone.equals(true))).get(),
  );

  /// Ob der Ort von [a] beim Weitergeben wegfallen muss, weil das Foto in
  /// einer Privatzone liegt. Eine Videohälfte ohne eigene Koordinate fragt
  /// nach dem Foto, zu dem sie gehört – sie entstand an derselben Stelle.
  Future<bool> inPrivatzone(AssetData a, {Privatzonen? zonen}) async {
    final z = zonen ?? await privatzonen();
    if (z.leer) return false;
    if (z.enthaelt(a.latitude, a.longitude)) return true;
    if (a.latitude == null && a.linkedAssetId != null) {
      final partner = await (select(
        assets,
      )..where((t) => t.id.equals(a.linkedAssetId!))).getSingleOrNull();
      return partner != null && z.enthaelt(partner.latitude, partner.longitude);
    }
    return false;
  }

  /// Die Kennungen der Aufnahmen in [ort] – auch Gesperrtes und
  /// Papierkorb; wer zeigt, filtert selbst (die Suche tut es).
  ///
  /// SQL grenzt mit dem Rechteck um den Kreis ein ([ortsumriss]),
  /// entschieden wird mit [liegtImOrt] – dieselbe Rechnung wie überall.
  Future<List<String>> aufnahmenImEigenenOrt(EigenerOrtData ort) async {
    final u = ortsumriss(ort);
    final q = selectOnly(assets)
      ..addColumns([assets.id, assets.latitude, assets.longitude])
      ..where(
        assets.latitude.isBetweenValues(u.breiteMin, u.breiteMax) &
            assets.longitude.isBetweenValues(u.laengeMin, u.laengeMax),
      );
    return [
      for (final z in await q.get())
        if (liegtImOrt(ort, z.read(assets.latitude), z.read(assets.longitude)))
          z.read(assets.id)!,
    ];
  }

  /// Für die Suche ([SearchFilters.eigenerOrtId]): die Kennungen im Ort,
  /// `null` ohne Filter. Ein gelöschter Ort findet nichts – eine gemerkte
  /// Suche nach ihm soll nicht stillschweigend die ganze Bibliothek zeigen.
  Future<List<String>?> _imEigenenOrt(SearchFilters filters) async {
    final id = filters.eigenerOrtId;
    if (id == null) return null;
    final ort = await eigenerOrt(id);
    return ort == null ? const [] : aufnahmenImEigenenOrt(ort);
  }
}
