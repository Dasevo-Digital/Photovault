part of '../database.dart';

/// Was die Tiersuche über eine Aufnahme wissen muss: die Aufnahme und,
/// falls vorhanden, ihre Bildeinbettung (für die Vorauswahl, siehe
/// `Tierschranke`).
typedef Tiersuchkandidat = ({AssetData asset, Float32List? bildvektor});

/// Tiere und ihre Funde (#542) – wie [PersonenAbfragen] für Personen,
/// nur ohne Stammbaum und ohne lernende Schwelle.
extension TierAbfragen on AppDatabase {
  /// Unter dieser Art steht in [Ergebnisherkunft], dass eine Aufnahme nach
  /// Tieren durchsucht ist – auch wenn keines darauf war.
  ///
  /// Die Herkunft statt einer Spalte an [Assets]: Sie hält ohnehin je
  /// Aufnahme und Auswertung fest, womit gerechnet wurde, wird mit der
  /// Aufnahme gelöscht und gleicht sich mit dem Server ab. Eine neue
  /// Spalte an der grössten Tabelle hätte dasselbe ein zweites Mal
  /// gesagt.
  static const tiereGesucht = 'tiere';

  // ---------------------------------------------------------------------
  // Lesen
  // ---------------------------------------------------------------------

  /// Wie `_nurAlsFilterAufnahme` bei den Gesichtern: Die Aufnahme filtert
  /// nur, gelesen wird allein der Fund – ohne `useColumns: false` käme je
  /// Fund die ganze Fotozeile mit (#650).
  Join get _tierfundNurAlsFilterAufnahme => innerJoin(
    assets,
    assets.id.equalsExp(tierfunde.assetId),
    useColumns: false,
  );

  Future<List<TierData>> alleTiere() =>
      (select(tiere)..orderBy([(t) => OrderingTerm.asc(t.name)])).get();

  Stream<List<TierData>> watchTiere() =>
      (select(tiere)..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();

  Future<TierData?> tierMitKennung(String id) =>
      (select(tiere)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Auf wie vielen sichtbaren Aufnahmen jedes Tier zu sehen ist.
  Future<Map<String, int>> tierAnzahlen() async {
    final n = tierfunde.assetId.count(distinct: true);
    final q =
        selectOnly(
            tierfunde,
          ).join([innerJoin(assets, assets.id.equalsExp(tierfunde.assetId))])
          ..addColumns([tierfunde.tierId, n])
          ..where(
            tierfunde.tierId.isNotNull() &
                assets.isTrashed.equals(false) &
                assets.isLocked.equals(false),
          )
          ..groupBy([tierfunde.tierId]);
    return {
      for (final z in await q.get()) z.read(tierfunde.tierId)!: z.read(n)!,
    };
  }

  /// Die benannten Tiere auf [assetId], jedes einmal.
  Future<List<TierData>> tiereAufAufnahme(String assetId) async {
    final zeilen =
        await (select(tiere).join([
                // Der Fund filtert nur; seine Spalten samt Einbettung
                // braucht hier niemand (#650).
                innerJoin(
                  tierfunde,
                  tierfunde.tierId.equalsExp(tiere.id),
                  useColumns: false,
                ),
              ])
              ..where(tierfunde.assetId.equals(assetId))
              ..orderBy([OrderingTerm.asc(tiere.name)]))
            .get();
    final gesehen = <String>{};
    return [
      for (final z in zeilen)
        if (gesehen.add(z.readTable(tiere).id)) z.readTable(tiere),
    ];
  }

  /// Alle Funde auf [assetId], benannt oder nicht.
  Future<List<TierfundData>> tierfundeAufAufnahme(String assetId) =>
      (select(tierfunde)..where((t) => t.assetId.equals(assetId))).get();

  /// Die Funde, die zur Durchsicht stehen: nicht beiseitegelegt, auf einer
  /// sichtbaren Aufnahme (wie [unassignedFaces] – ein Ausschnitt aus dem
  /// gesperrten Ordner darf nicht beiläufig auftauchen). Benannte und
  /// unbenannte zusammen: Die Vorschläge rechnen aus den benannten die
  /// Kerne, für die unbenannten.
  Future<List<TierfundData>> sichtbareTierfunde() async {
    final zeilen =
        await (select(tierfunde).join([_tierfundNurAlsFilterAufnahme])..where(
              tierfunde.beiseite.equals(false) &
                  assets.isTrashed.equals(false) &
                  assets.isLocked.equals(false),
            ))
            .get();
    return [for (final z in zeilen) z.readTable(tierfunde)];
  }

  /// Die beiseitegelegten Funde – zum Zurückholen.
  Future<List<TierfundData>> beiseitegelegteTierfunde() async {
    final zeilen =
        await (select(tierfunde).join([_tierfundNurAlsFilterAufnahme])..where(
              tierfunde.beiseite.equals(true) &
                  assets.isTrashed.equals(false) &
                  assets.isLocked.equals(false),
            ))
            .get();
    return [for (final z in zeilen) z.readTable(tierfunde)];
  }

  /// Die Aufnahmen, auf denen [tierId] zu sehen ist – als Unterabfrage für
  /// die Suche (siehe `SearchFilters.tierIds`).
  BaseSelectStatement _fotosVonTier(String tierId) => selectOnly(tierfunde)
    ..addColumns([tierfunde.assetId])
    ..where(tierfunde.tierId.equals(tierId));

  /// Die Aufnahmen, die noch nach Tieren zu durchsuchen sind – mit ihrer
  /// Bildeinbettung, wo es eine gibt.
  ///
  /// Dieselbe Auswahl wie bei den Gesichtern (siehe [assetsForFaceScan]):
  /// auswertbar, weder im Papierkorb noch gesperrt, ohne die Videohälfte
  /// eines Live Photos.
  ///
  /// Mit [nur] bloss diese, soweit sie noch offen sind – für das seitenweise
  /// Laden (#596, siehe [kennungenFuerTiersuche]).
  Future<List<Tiersuchkandidat>> aufnahmenFuerTiersuche({
    List<String>? nur,
  }) async {
    final h = ergebnisherkunft;
    final zeilen =
        await (select(assets).join([
                leftOuterJoin(
                  imageEmbeddings,
                  imageEmbeddings.assetId.equalsExp(assets.id),
                ),
              ])
              ..where(
                _offenFuerTiersuche(h) &
                    (nur == null ? const Constant(true) : assets.id.isIn(nur)),
              )
              ..orderBy([
                OrderingTerm.desc(assets.fileCreatedAt),
                OrderingTerm.desc(assets.id),
              ]))
            .get();
    return [
      for (final z in zeilen)
        (
          asset: z.readTable(assets),
          bildvektor: switch (z.readTableOrNull(imageEmbeddings)) {
            final e? => floatsFromEmbeddingBlob(e.vector),
            null => null,
          },
        ),
    ];
  }

  /// Nur die Kennungen der offenen Aufnahmen, jüngste zuerst (#596). Die
  /// Tiersuche lädt danach Seite für Seite: Bis 3.84 kamen alle Kandidaten
  /// samt ganzer Zeile und Bildeinbettung auf einmal – bei 50 000 Fotos
  /// über 100 MB, bevor das erste Tier gesucht war.
  Future<List<String>> kennungenFuerTiersuche() async {
    final h = ergebnisherkunft;
    final zeilen =
        await (selectOnly(assets)
              ..addColumns([assets.id])
              ..where(_offenFuerTiersuche(h))
              ..orderBy([
                OrderingTerm.desc(assets.fileCreatedAt),
                OrderingTerm.desc(assets.id),
              ]))
            .get();
    return [for (final z in zeilen) z.read(assets.id)!];
  }

  Expression<bool> _offenFuerTiersuche($ErgebnisherkunftTable h) =>
      _auswertbar(assets) &
      assets.isTrashed.equals(false) &
      assets.isLocked.equals(false) &
      _keineLivePhotoVideohaelfte(assets) &
      assets.id.isNotInQuery(
        selectOnly(h)
          ..addColumns([h.assetId])
          ..where(h.art.equals(tiereGesucht)),
      );

  /// Zählvariante von [aufnahmenFuerTiersuche].
  Future<int> offeneTiersuche() async {
    final h = ergebnisherkunft;
    final n = assets.id.count();
    final z =
        await (selectOnly(assets)
              ..addColumns([n])
              ..where(
                _auswertbar(assets) &
                    assets.isTrashed.equals(false) &
                    assets.isLocked.equals(false) &
                    _keineLivePhotoVideohaelfte(assets) &
                    assets.id.isNotInQuery(
                      selectOnly(h)
                        ..addColumns([h.assetId])
                        ..where(h.art.equals(tiereGesucht)),
                    ),
              ))
            .getSingle();
    return z.read(n) ?? 0;
  }

  Future<bool> tierGibtEs(String tierId) async =>
      await (selectOnly(tiere)
            ..addColumns([tiere.id])
            ..where(tiere.id.equals(tierId)))
          .getSingleOrNull() !=
      null;

  // ---------------------------------------------------------------------
  // Ergebnisse der Tiersuche
  // ---------------------------------------------------------------------

  /// Trägt die Funde einer Aufnahme ein. Die Ausschnitte liegen schon auf
  /// der Platte (siehe `Auswertungen.backfillTiere`).
  ///
  /// Wo schon ein Fund steht – benannt oder beiseitegelegt –, kommt keiner
  /// dazu; die Prüfung macht der Aufrufer über [tierfundeAufAufnahme].
  Future<void> legeTierfundeAn(List<TierfundeCompanion> funde) async {
    if (funde.isEmpty) return;
    await batch((b) => b.insertAll(tierfunde, funde));
  }

  /// Löscht die unbenannten, nicht beiseitegelegten Funde von [assetId] und
  /// gibt die Pfade ihrer Ausschnitte zurück – für „alle erneut
  /// durchsuchen“.
  Future<List<String>> loescheOffeneTierfunde(String assetId) async {
    final weg =
        await (select(tierfunde)..where(
              (t) =>
                  t.assetId.equals(assetId) &
                  t.tierId.isNull() &
                  t.beiseite.equals(false),
            ))
            .get();
    if (weg.isEmpty) return const [];
    await (delete(
      tierfunde,
    )..where((t) => t.id.isIn([for (final f in weg) f.id]))).go();
    return [
      for (final f in weg)
        if (f.ausschnitt != null) f.ausschnitt!,
    ];
  }

  // ---------------------------------------------------------------------
  // Änderungen durch den Nutzer (nur über die Befehle in befehle/tiere.dart)
  // ---------------------------------------------------------------------

  Future<void> tierAnlegen(String id, String name, {String? art}) => into(
    tiere,
  ).insert(TiereCompanion.insert(id: id, name: name, art: Value(art)));

  Future<void> tierUmbenennen(String id, String name) => (update(
    tiere,
  )..where((t) => t.id.equals(id))).write(TiereCompanion(name: Value(name)));

  /// Ordnet [fundIds] dem Tier [tierId] zu. Wer einen beiseitegelegten
  /// Fund benennt, holt ihn damit zurück; ohne Profilbild bekommt das Tier
  /// den Ausschnitt des ersten.
  Future<void> tierfundeZuordnen(List<String> fundIds, String tierId) async {
    if (fundIds.isEmpty) return;
    if (!await tierGibtEs(tierId)) throw StateError('pv_tier_fehlt');
    await transaction(() async {
      await (update(tierfunde)..where((t) => t.id.isIn(fundIds))).write(
        TierfundeCompanion(tierId: Value(tierId), beiseite: const Value(false)),
      );
      final tier = await tierMitKennung(tierId);
      if (tier != null && tier.titelbild == null) {
        final mitBild =
            await (select(tierfunde)
                  ..where((t) => t.id.isIn(fundIds) & t.ausschnitt.isNotNull())
                  ..limit(1))
                .getSingleOrNull();
        if (mitBild != null) {
          await tierTitelbildSetzen(tierId, mitBild.ausschnitt!);
        }
      }
    });
  }

  /// Nimmt [fundIds] den Namen wieder ab.
  Future<void> tierfundeLoesen(List<String> fundIds) async {
    if (fundIds.isEmpty) return;
    await (update(tierfunde)..where((t) => t.id.isIn(fundIds))).write(
      const TierfundeCompanion(tierId: Value(null)),
    );
  }

  /// Legt Funde beiseite oder holt sie zurück. Beiseite heisst auch: ohne
  /// Namen.
  Future<void> tierfundeBeiseitelegen(
    List<String> fundIds,
    bool beiseite,
  ) async {
    if (fundIds.isEmpty) return;
    await (update(tierfunde)..where((t) => t.id.isIn(fundIds))).write(
      TierfundeCompanion(
        beiseite: Value(beiseite),
        tierId: beiseite ? const Value(null) : const Value.absent(),
      ),
    );
  }

  Future<void> tierTitelbildSetzen(String tierId, String? ausschnitt) =>
      (update(tiere)..where((t) => t.id.equals(tierId))).write(
        TiereCompanion(titelbild: Value(ausschnitt)),
      );

  /// [entfernen] ist dasselbe Tier wie [behalten]: Seine Funde gehen
  /// hinüber, seine Zeile geht. Art und Profilbild bleiben die von
  /// [behalten], wo es welche hat.
  Future<void> tiereZusammenfuehren({
    required String behalten,
    required String entfernen,
  }) async {
    if (behalten == entfernen) return;
    await transaction(() async {
      final bleibt = await tierMitKennung(behalten);
      final geht = await tierMitKennung(entfernen);
      if (bleibt == null) throw StateError('pv_tier_fehlt');
      await (update(tierfunde)..where((t) => t.tierId.equals(entfernen))).write(
        TierfundeCompanion(tierId: Value(behalten)),
      );
      if (geht != null) {
        await (update(tiere)..where((t) => t.id.equals(behalten))).write(
          TiereCompanion(
            art: bleibt.art == null ? Value(geht.art) : const Value.absent(),
            titelbild: bleibt.titelbild == null
                ? Value(geht.titelbild)
                : const Value.absent(),
          ),
        );
      }
      await (delete(tiere)..where((t) => t.id.equals(entfernen))).go();
    });
  }

  /// Löscht das Tier; seine Funde bleiben unbenannt stehen.
  Future<void> tierLoeschen(String tierId) => transaction(() async {
    await (update(tierfunde)..where((t) => t.tierId.equals(tierId))).write(
      const TierfundeCompanion(tierId: Value(null)),
    );
    await (delete(tiere)..where((t) => t.id.equals(tierId))).go();
  });

  /// Hängt Profilbilder um, die auf einen Ausschnitt aus einem gerade
  /// gesperrten oder gleich gelöschten Foto zeigen – wie
  /// [verlegeProfilbilderVon] für Personen. Ersatz kommt nie aus
  /// [assetIds] selbst: Beim Löschen sind sie in diesem Moment weder
  /// gesperrt noch im Papierkorb.
  Future<int> verlegeTierbilderVon(List<String> assetIds) async {
    final betroffen = await (select(
      tierfunde,
    )..where((t) => t.assetId.isIn(assetIds) & t.ausschnitt.isNotNull())).get();
    final pfade = [for (final f in betroffen) f.ausschnitt!];
    if (pfade.isEmpty) return 0;
    final liste = await (select(
      tiere,
    )..where((t) => t.titelbild.isIn(pfade))).get();
    for (final tier in liste) {
      final ersatz =
          await (select(tierfunde).join([_tierfundNurAlsFilterAufnahme])
                ..where(
                  tierfunde.tierId.equals(tier.id) &
                      tierfunde.ausschnitt.isNotNull() &
                      tierfunde.assetId.isNotIn(assetIds) &
                      assets.isLocked.equals(false) &
                      assets.isTrashed.equals(false),
                )
                ..limit(1))
              .get();
      await tierTitelbildSetzen(
        tier.id,
        ersatz.isEmpty ? null : ersatz.first.readTable(tierfunde).ausschnitt,
      );
    }
    return liste.length;
  }
}
