part of '../database.dart';

/// Alben, Schlagwörter und Textsuche.
extension AlbenAbfragen on AppDatabase {
  // -----------------------------------------------------------------------
  // Alben
  // -----------------------------------------------------------------------

  /// Alle Alben – die von Hand verschobenen nach ihrer Stelle, danach die
  /// übrigen, das neueste zuerst (#542). Ohne verschobene Alben ist das
  /// die Reihenfolge bis Schema 104. Ordner teilt die Oberfläche selbst ab.
  Stream<List<AlbumData>> watchAlbums() =>
      (select(albums)..orderBy(_albenFolge)).watch();

  /// Dieselbe Liste einmalig – für einen Dialog, der sie nur kurz braucht.
  Future<List<AlbumData>> alleAlben() =>
      (select(albums)..orderBy(_albenFolge)).get();

  static final _albenFolge = <OrderingTerm Function($AlbumsTable)>[
    (t) => OrderingTerm.asc(t.position.isNull()),
    (t) => OrderingTerm.asc(t.position),
    (t) => OrderingTerm.desc(t.createdAt),
  ];

  Future<void> createAlbum(AlbumsCompanion album) => into(albums).insert(album);

  /// Ob es das Album [albumId] gibt – für Regeln und Kameravorgaben, deren
  /// Zielalbum inzwischen gelöscht sein kann (IMP-024).
  Future<bool> albumVorhanden(String albumId) async =>
      await (select(
        albums,
      )..where((t) => t.id.equals(albumId))).getSingleOrNull() !=
      null;

  Future<void> addAssetsToAlbum(String albumId, List<String> assetIds) async {
    await batch((b) {
      b.insertAllOnConflictUpdate(
        albumAssets,
        assetIds.map(
          (id) => AlbumAssetsCompanion.insert(albumId: albumId, assetId: id),
        ),
      );
    });
  }

  /// Setzt das Titelbild eines Albums – `null` nimmt die Wahl zurück.
  ///
  /// Die Spalte gab es seit jeher, gelesen und geschrieben hat sie
  /// niemand: Ein Album war in der Übersicht ein Symbol und ein Name.
  Future<void> setzeAlbumTitelbild(String albumId, String? assetId) =>
      (update(albums)..where((t) => t.id.equals(albumId))).write(
        AlbumsCompanion(coverAssetId: Value(assetId)),
      );

  /// Das Bild, mit dem ein Album in der Übersicht steht.
  ///
  /// Erst das gewählte Titelbild; ist keines gewählt – oder liegt das
  /// gewählte inzwischen im Papierkorb, ist gesperrt oder gar nicht mehr
  /// im Album –, die neueste Aufnahme darin. `null` nur bei einem leeren
  /// Album. Ein Titelbild, das aus dem Album entfernt wurde, würde sonst
  /// weiter dafür werben.
  /// Die Aufnahmen eines Albums einmalig – für die Weboberfläche, die
  /// keine Kopie hält (siehe [watchAlbumAssets]).
  ///
  /// In der Reihenfolge, die das Album trägt (`albums.sortierung`, #542):
  /// So zeigen Rechner, Telefon, Browser, geteilte Alben und Freigabe-Links
  /// dieselbe – auch die von Hand gezogene.
  Future<List<AssetData>> albumAufnahmen(String albumId) async {
    final album = await albumMitKennung(albumId);
    return (select(assets).join([
            innerJoin(albumAssets, albumAssets.assetId.equalsExp(assets.id)),
          ])
          ..where(albumAssets.albumId.equals(albumId))
          ..where(assets.isTrashed.equals(false))
          ..where(assets.isLocked.equals(false))
          ..where(_isPrimaryGridEntry(assets))
          ..orderBy(_albumSortierterme(album?.sortierung)))
        .map((r) => r.readTable(assets))
        .get();
  }

  /// Dieselbe Sichtbarkeit für begrenzte Abfragen, ohne alle Albumfotos
  /// oder deren Kennungen erst in den Arbeitsspeicher zu laden.
  Expression<bool> sichtbareAufnahmeImAlbum(String albumId) =>
      assets.id.isInQuery(
        selectOnly(albumAssets)
          ..addColumns([albumAssets.assetId])
          ..where(albumAssets.albumId.equals(albumId)),
      ) &
      assets.isTrashed.equals(false) &
      assets.isLocked.equals(false) &
      _isPrimaryGridEntry(assets);

  /// Wie viele sichtbare Aufnahmen jedes Album hat, nach Kennung.
  ///
  /// CROSS JOIN legt die Reihenfolge fest: von den Einträgen der Alben zu den
  /// Aufnahmen. Sonst geht der Planer alle Aufnahmen durch.
  Future<Map<String, int>> albumAnzahlen() async {
    final zeilen = await customSelect(
      'SELECT aa.album_id AS album, count(*) AS n FROM album_assets aa '
      'CROSS JOIN assets a ON a.id = aa.asset_id '
      'WHERE a.is_trashed = 0 AND a.is_locked = 0 GROUP BY aa.album_id',
      readsFrom: {albumAssets, assets},
    ).get();
    return {for (final z in zeilen) z.read<String>('album'): z.read<int>('n')};
  }

  /// Das Titelbild jedes der [alben], in einem Rutsch: dasselbe wie
  /// [albumTitelbild], das je Album zwei Abfragen braucht.
  Future<Map<String, String>> albumTitelbilder(List<AlbumData> alben) async {
    final neueste = await customSelect(
      'SELECT aa.album_id AS album, a.id AS id, max(a.file_created_at) '
      'FROM album_assets aa CROSS JOIN assets a ON a.id = aa.asset_id '
      'WHERE a.is_trashed = 0 AND a.is_locked = 0 GROUP BY aa.album_id',
      readsFrom: {albumAssets, assets},
    ).get();
    final titel = {
      for (final z in neueste) z.read<String>('album'): z.read<String>('id'),
    };
    final gewaehlt = {for (final a in alben) a.id: ?a.coverAssetId};
    for (final stueck in inStuecken(gewaehlt.values.toSet())) {
      final q =
          select(assets).join([
            innerJoin(albumAssets, albumAssets.assetId.equalsExp(assets.id)),
          ])..where(
            assets.id.isIn(stueck) &
                assets.isTrashed.equals(false) &
                assets.isLocked.equals(false),
          );
      for (final z in await q.get()) {
        final album = z.readTable(albumAssets).albumId;
        final bild = z.readTable(assets).id;
        if (gewaehlt[album] == bild) titel[album] = bild;
      }
    }
    return titel;
  }

  Future<AssetData?> albumTitelbild(AlbumData album) async {
    final gewaehlt = album.coverAssetId;
    if (gewaehlt != null) {
      final treffer =
          await (select(assets).join([
                innerJoin(
                  albumAssets,
                  albumAssets.assetId.equalsExp(assets.id),
                ),
              ])..where(
                albumAssets.albumId.equals(album.id) &
                    assets.id.equals(gewaehlt) &
                    assets.isTrashed.equals(false) &
                    assets.isLocked.equals(false),
              ))
              .getSingleOrNull();
      final zeile = treffer?.readTableOrNull(assets);
      if (zeile != null) return zeile;
    }
    final erste =
        await (select(assets).join([
                innerJoin(
                  albumAssets,
                  albumAssets.assetId.equalsExp(assets.id),
                ),
              ])
              ..where(
                albumAssets.albumId.equals(album.id) &
                    assets.isTrashed.equals(false) &
                    assets.isLocked.equals(false),
              )
              ..orderBy([OrderingTerm.desc(assets.fileCreatedAt)])
              ..limit(1))
            .getSingleOrNull();
    return erste?.readTableOrNull(assets);
  }

  Future<void> removeAssetFromAlbum(String albumId, String assetId) => (delete(
    albumAssets,
  )..where((t) => t.albumId.equals(albumId) & t.assetId.equals(assetId))).go();

  /// [albumAufnahmen] als Strom. Auch die Tabelle der Alben zählt: Wer
  /// die Sortierung umstellt, ändert keine Zeile in `album_assets`.
  Stream<List<AssetData>> watchAlbumAssets(String albumId) => _gedrosselt(
    () => _Nachgefragt(() => albumAufnahmen(albumId)),
    TableUpdateQuery.allOf([
      TableUpdateQuery.onTable(assets),
      TableUpdateQuery.onTable(albumAssets),
      TableUpdateQuery.onTable(albums),
    ]),
  );

  /// Einmalige (nicht-reaktive) Variante von [watchAlbumAssets], u.a. für den
  /// Metadaten-Export beim Backup und die Album-Vorschau im Erkunden-Tab –
  /// deshalb ebenfalls ohne gelöschte/gesperrte Assets, analog zu
  /// [watchAlbumAssets].
  Future<List<AssetData>> assetsInAlbumOnce(String albumId) async {
    final query =
        select(assets).join([
          innerJoin(albumAssets, albumAssets.assetId.equalsExp(assets.id)),
        ])..where(
          albumAssets.albumId.equals(albumId) &
              assets.isTrashed.equals(false) &
              assets.isLocked.equals(false) &
              _isPrimaryGridEntry(assets),
        );
    final rows = await query.get();
    return rows.map((r) => r.readTable(assets)).toList();
  }

  // -----------------------------------------------------------------------
  // Tags & Textsuche
  // -----------------------------------------------------------------------

  Future<String> ensureTag(String name) async {
    final existing = await (select(
      tags,
    )..where((t) => t.name.equals(name))).getSingleOrNull();
    if (existing != null) return existing.id;
    final id = schlagwortKennung(name);
    await into(tags).insert(TagsCompanion.insert(id: id, name: name));
    return id;
  }

  /// Hängt ein Schlagwort an ein Foto.
  ///
  /// **Hand schlägt KI, nie andersherum** (siehe [Tagquelle]). Wer einen
  /// Begriff selbst vergibt, übernimmt ihn damit – auch wenn ihn zuvor die
  /// Bilderkennung vorgeschlagen hatte; die Zeile wird zu `hand` und bleibt
  /// beim Sperren stehen. Läuft umgekehrt die Bilderkennung über einen
  /// Begriff, den der Nutzer schon selbst vergeben hat, lässt sie ihn in
  /// Ruhe: Sie darf eine Handvergabe nicht zu ihrer eigenen erklären und
  /// sie damit löschbar machen.
  /// Benennt das Schlagwort [tagId] um (#273), an allen Aufnahmen
  /// zugleich. Die Kennung bleibt – Kameravorgaben, Regeln und intelligente
  /// Alben zeigen über sie auf das Schlagwort.
  ///
  /// Trägt schon ein anderes Schlagwort den Namen, wirft es
  /// `pv_schlagwort_vorhanden`: Zusammenlegen wäre etwas anderes und
  /// änderte Kennungen. Steht der alte Name im Vokabular der
  /// Bilderkennung, zieht er mit – sonst brächte ihr nächster Lauf ihn als
  /// neues Schlagwort zurück.
  Future<void> renameTag(String tagId, String name) => transaction(() async {
    final neu = name.trim();
    if (neu.isEmpty) throw ArgumentError.value(name, 'name');
    final tag = await (select(
      tags,
    )..where((t) => t.id.equals(tagId))).getSingleOrNull();
    if (tag == null || tag.name == neu) return;
    final anderes = await (select(
      tags,
    )..where((t) => t.name.equals(neu))).getSingleOrNull();
    if (anderes != null) throw StateError('pv_schlagwort_vorhanden');
    await (update(
      tags,
    )..where((t) => t.id.equals(tagId))).write(TagsCompanion(name: Value(neu)));
    final begriff = await (select(
      aiTagVocabulary,
    )..where((v) => v.term.equals(tag.name))).getSingleOrNull();
    if (begriff == null) return;
    final schon = await (select(
      aiTagVocabulary,
    )..where((v) => v.term.equals(neu))).getSingleOrNull();
    if (schon != null) {
      await (delete(
        aiTagVocabulary,
      )..where((v) => v.id.equals(begriff.id))).go();
    } else {
      await (update(aiTagVocabulary)..where((v) => v.id.equals(begriff.id)))
          .write(AiTagVocabularyCompanion(term: Value(neu)));
    }
  });

  Future<void> tagAsset(
    String assetId,
    String tagName, {
    String quelle = Tagquelle.hand,
  }) async {
    final tagId = await ensureTag(tagName);
    if (quelle == Tagquelle.ki) {
      // `insertOnConflictUpdate` würde eine vorhandene Handvergabe
      // überschreiben – hier ist genau das der Fehler.
      await into(assetTags).insert(
        AssetTagsCompanion.insert(
          assetId: assetId,
          tagId: tagId,
          quelle: const Value(Tagquelle.ki),
        ),
        mode: InsertMode.insertOrIgnore,
      );
      return;
    }
    await into(assetTags).insertOnConflictUpdate(
      AssetTagsCompanion.insert(
        assetId: assetId,
        tagId: tagId,
        quelle: Value(quelle),
      ),
    );
  }

  /// Hängt denselben Tag an mehrere Assets. Der Tag wird einmal angelegt
  /// (statt je Foto nachgeschlagen), die Zuordnungen gehen als ein Stapel
  /// in einer Transaktion hinaus.
  Future<void> tagAssetsBulk(List<String> assetIds, String tagName) async {
    final tagId = await ensureTag(tagName);
    await batch(
      (b) => b.insertAllOnConflictUpdate(assetTags, [
        for (final id in assetIds)
          // Die Quelle ausdrücklich: Ohne sie liess das Überschreiben eine
          // Vergabe der Bilderkennung stehen, und der Nutzer hatte das
          // Schlagwort von Hand vergeben, ohne es zu übernehmen – beim
          // Sperren wäre es mit den KI-Schlagwörtern verschwunden. Dieselbe
          // Regel wie in [tagAsset]: Hand schlägt KI.
          AssetTagsCompanion.insert(
            assetId: id,
            tagId: tagId,
            quelle: const Value(Tagquelle.hand),
          ),
      ]),
    );
  }

  /// Wie viele Schlagwörter die Bilderkennung vergeben hat.
  ///
  /// Für die Rückfrage vor dem Zurücknehmen: Eine Zahl zu nennen ist der
  /// Unterschied zwischen einer Warnung und einer Behauptung.
  Future<int> kiTagAnzahl() async {
    final zeile = await customSelect(
      'SELECT COUNT(*) AS anzahl FROM asset_tags WHERE quelle = ?',
      variables: const [Variable<String>(Tagquelle.ki)],
      readsFrom: {assetTags},
    ).getSingle();
    return zeile.read<int>('anzahl');
  }

  /// Nimmt **alle** von der Bilderkennung vergebenen Schlagwörter zurück.
  ///
  /// **Von Hand vergebene bleiben unangetastet** – das ist der ganze Grund,
  /// warum in `asset_tags` seit Schema 56 die Herkunft steht (siehe
  /// [Tagquelle]). Wer einen Begriff selbst vergeben hat, hat ihn damit
  /// übernommen; die Zeile steht auf `hand` und fällt hier nicht mit.
  ///
  /// Zusätzlich wird der Vermerk „schon durchgesehen" an den Aufnahmen
  /// gelöscht. Ohne ihn bliebe die Bibliothek nach dem Zurücknehmen leer:
  /// Die Bilderkennung überspringt jede Aufnahme, die den Vermerk trägt,
  /// und würde die Schlagwörter deshalb nie neu vergeben.
  ///
  /// Schlagwörter, die erst dadurch an keiner Aufnahme mehr hängen,
  /// werden mit entfernt – sonst bliebe die Auswahlliste in der Suche voll
  /// von Begriffen ohne ein einziges Foto. **Nur diese:** Früher fiel
  /// jedes Schlagwort ohne Foto, auch ein von Hand angelegtes, das nur
  /// eine Automatisierungsregel als Ziel nutzte; die Regel verwies danach
  /// auf eine Kennung ohne Schlagwort.
  Future<int> nimmKiTagsZurueck() async {
    return transaction(() async {
      final anzahl = await kiTagAnzahl();
      final betroffen = await customSelect(
        'SELECT DISTINCT tag_id FROM asset_tags WHERE quelle = ?',
        variables: const [Variable<String>(Tagquelle.ki)],
        readsFrom: {assetTags},
      ).map((z) => z.read<String>('tag_id')).get();
      await (delete(
        assetTags,
      )..where((t) => t.quelle.equals(Tagquelle.ki))).go();
      await customUpdate(
        'UPDATE assets SET ai_tags_scanned = 0',
        updates: {assets},
        updateKind: UpdateKind.update,
      );
      await _loescheUnbenutzteSchlagwoerter(betroffen);
      return anzahl;
    });
  }

  /// Löscht von [kandidaten] die Schlagwörter, die nichts mehr verwendet:
  /// kein Foto, keine Automatisierungsregel, keine Kameravorgabe.
  ///
  /// Nur Kandidaten, nie die ganze Tabelle: Ein von Hand angelegtes
  /// Schlagwort ohne Foto ist ein gültiger Zustand und kein Rest.
  Future<void> _loescheUnbenutzteSchlagwoerter(
    Iterable<String> kandidaten,
  ) async {
    final alle = kandidaten.toSet().toList();
    // In Stücken, damit eine lange Liste nicht an der Grenze für
    // Platzhalter in einer Anweisung scheitert.
    for (var i = 0; i < alle.length; i += 500) {
      final stueck = alle.sublist(i, math.min(i + 500, alle.length));
      await (delete(tags)..where(
            (t) =>
                t.id.isIn(stueck) &
                notExistsQuery(
                  select(assetTags)..where((a) => a.tagId.equalsExp(t.id)),
                ) &
                notExistsQuery(
                  select(automationRuleTags)
                    ..where((r) => r.tagId.equalsExp(t.id)),
                ) &
                notExistsQuery(
                  select(cameraPresetTags)
                    ..where((c) => c.tagId.equalsExp(t.id)),
                ),
          ))
          .go();
    }
  }

  Future<void> untagAsset(String assetId, String tagId) => (delete(
    assetTags,
  )..where((t) => t.assetId.equals(assetId) & t.tagId.equals(tagId))).go();

  /// Alle Tags der Bibliothek – für die Mehrfachauswahl im
  /// Suchoptionen-Panel.
  Stream<List<TagData>> watchAllTags() =>
      (select(tags)..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();

  /// Die von Hand vergebenen Schlagwörter einer Aufnahme, nach Namen
  /// geordnet – ohne die der Bilderkennung ([Tagquelle.ki]). Für
  /// „Angaben übertragen“: Was die Bilderkennung an einem Foto sah, gilt
  /// nicht für ein anderes, und sie vergibt es dort selbst.
  Future<List<String>> handSchlagwoerter(String assetId) async {
    final abfrage =
        select(
            tags,
          ).join([innerJoin(assetTags, assetTags.tagId.equalsExp(tags.id))])
          ..where(
            assetTags.assetId.equals(assetId) &
                assetTags.quelle.equals(Tagquelle.hand),
          )
          ..orderBy([OrderingTerm.asc(tags.name)]);
    return [for (final z in await abfrage.get()) z.readTable(tags).name];
  }

  /// Dasselbe als einmalige Abfrage.
  ///
  /// Ein `watch(...).first` sieht danach aus, als täte es dasselbe, tut es
  /// aber nicht: Es hängt einen Beobachter an die Tabelle, lässt bei
  /// Abbruch einen Zeitgeber zurück und wirft in einer frisch angelegten
  /// Datenbank „Bad state: No element". Dieselbe Lehre wie bei
  /// [alleAufnahmen].
  /// Von Hand (oder durch eigene Regeln) vergebene Schlagwörter je
  /// Aufnahme – ohne Papierkorb und gesperrten Ordner. Der Stoff für die
  /// Schlagwort-Vorschläge aus ähnlichen Fotos (#601); was die
  /// Bilderkennung vergeben hat, schlägt sie selbst vor.
  Future<Map<String, List<String>>> handSchlagwoerterJeAufnahme() async {
    final zeilen = await customSelect(
      'SELECT at.asset_id AS a, at.tag_id AS t FROM asset_tags at '
      'JOIN assets ON assets.id = at.asset_id '
      'WHERE at.quelle = ? AND assets.is_trashed = 0 AND assets.is_locked = 0',
      variables: [const Variable<String>(Tagquelle.hand)],
      readsFrom: {assetTags, assets},
    ).get();
    final je = <String, List<String>>{};
    for (final z in zeilen) {
      (je[z.read<String>('a')] ??= []).add(z.read<String>('t'));
    }
    return je;
  }

  Future<List<TagData>> alleTags() =>
      (select(tags)..orderBy([(t) => OrderingTerm.asc(t.name)])).get();

  /// Direkte Tag-Zuordnung per ID statt per Name (anders als [tagAsset], das
  /// den Tag bei Bedarf erst per Name anlegt) – für das Anwenden eines
  /// Kamera-Presets, dessen Tags bereits als IDs gespeichert sind, ohne
  /// zusätzlichen Namens-Lookup.
  Future<void> tagAssetById(String assetId, String tagId) =>
      into(assetTags).insertOnConflictUpdate(
        AssetTagsCompanion.insert(assetId: assetId, tagId: tagId),
      );
}
