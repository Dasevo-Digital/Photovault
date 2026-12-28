part of '../database.dart';

/// Die Bildbeschreibung der KI in einer Sprache (#541): mit [deutsch] die
/// übersetzte Fassung, sonst das englische Original – und fehlt die
/// gewünschte, die andere. `null`, wenn es keine gibt.
String? kiBeschreibungIn(AssetData a, {required bool deutsch}) {
  String? sauber(String? s) => s == null || s.trim().isEmpty ? null : s.trim();
  final de = sauber(a.aiCaptionDe), en = sauber(a.aiCaption);
  return deutsch ? de ?? en : en ?? de;
}

/// Was die Auswahlleiste auf einmal ändert, Papierkorb und Ausnahmen der Duplikatsuche.
extension AuswahlAbfragen on AppDatabase {
  // ---- Rückgängig für die Auswahlleiste -------------------------------
  //
  // Jede Stapelaktion merkt sich vorher, was sie ändert, und stellt es auf
  // Wunsch wieder her (siehe widgets/stapel_rueckgaengig.dart). Gemerkt
  // wird je Foto, nicht ein gemeinsamer Wert: Von 200 markierten Fotos
  // hatten vorher vielleicht 30 schon fünf Sterne.

  /// Favorit, Bewertung und Farbe je Foto, wie sie jetzt sind.
  Future<Map<String, ({bool favorit, int bewertung, String? farbe})>>
  markierungen(List<String> assetIds) async => {
    for (final a in await (select(
      assets,
    )..where((t) => t.id.isIn(assetIds))).get())
      a.id: (favorit: a.isFavorite, bewertung: a.rating, farbe: a.colorLabel),
  };

  /// Stellt [vorher] wieder her – gruppiert nach Wert, also so viele
  /// Schreibvorgänge, wie es verschiedene Werte gab, nicht je Foto einen.
  Future<void> setzeMarkierungen(
    Map<String, ({bool favorit, int bewertung, String? farbe})> vorher,
  ) => transaction(() async {
    final nach =
        <({bool favorit, int bewertung, String? farbe}), List<String>>{};
    for (final MapEntry(key: id, value: m) in vorher.entries) {
      (nach[m] ??= []).add(id);
    }
    for (final MapEntry(key: m, value: ids) in nach.entries) {
      await (update(assets)..where((t) => t.id.isIn(ids))).write(
        AssetsCompanion(
          isFavorite: Value(m.favorit),
          rating: Value(m.bewertung),
          colorLabel: Value(m.farbe),
        ),
      );
    }
  });

  /// Welche von [assetIds] das Schlagwort [tagName] schon tragen.
  Future<Set<String>> tragenSchlagwort(
    List<String> assetIds,
    String tagName,
  ) async {
    final tag = await (select(
      tags,
    )..where((t) => t.name.equals(tagName))).getSingleOrNull();
    if (tag == null) return const {};
    return {
      for (final z in await (select(
        assetTags,
      )..where((t) => t.tagId.equals(tag.id) & t.assetId.isIn(assetIds))).get())
        z.assetId,
    };
  }

  /// Nimmt das Schlagwort [tagName] von [assetIds] wieder ab. Verwendet
  /// es danach nichts mehr, verschwindet es ganz – es war erst eben
  /// angelegt worden. Nutzt es eine Regel oder Kameravorgabe, bleibt es
  /// (siehe [_loescheUnbenutzteSchlagwoerter]).
  Future<void> nimmSchlagwortAb(List<String> assetIds, String tagName) =>
      transaction(() async {
        final tag = await (select(
          tags,
        )..where((t) => t.name.equals(tagName))).getSingleOrNull();
        if (tag == null) return;
        await (delete(assetTags)
              ..where((t) => t.tagId.equals(tag.id) & t.assetId.isIn(assetIds)))
            .go();
        await _loescheUnbenutzteSchlagwoerter([tag.id]);
      });

  /// Welche von [assetIds] schon im Album [albumId] liegen.
  Future<Set<String>> imAlbum(String albumId, List<String> assetIds) async => {
    for (final z
        in await (select(albumAssets)..where(
              (t) => t.albumId.equals(albumId) & t.assetId.isIn(assetIds),
            ))
            .get())
      z.assetId,
  };

  /// Nimmt [assetIds] aus dem Album [albumId]; mit [albumLoeschen] auch das
  /// Album selbst – wenn es erst für diese Aktion angelegt wurde.
  ///
  /// In Stücken wie [moveToTrash]: Das Album nimmt seit #536 die ganze
  /// Auswahl in einem Befehl heraus, und mehr als 32.766 Kennungen nähme
  /// SQLite in einem `IN (…)` nicht.
  Future<void> nimmAusAlbum(
    String albumId,
    List<String> assetIds, {
    bool albumLoeschen = false,
  }) => transaction(() async {
    for (final stueck in inStuecken(assetIds)) {
      await (delete(
        albumAssets,
      )..where((t) => t.albumId.equals(albumId) & t.assetId.isIn(stueck))).go();
    }
    if (albumLoeschen) {
      await (delete(albumAssets)..where((t) => t.albumId.equals(albumId))).go();
      await (delete(albums)..where((t) => t.id.equals(albumId))).go();
    }
  });

  /// Setzt dieselbe Beschreibung für mehrere Assets auf einmal (Auswahlleiste
  /// "Metadaten bearbeiten") – überschreibt, statt anzuhängen.
  Future<void> setDescriptionBulk(List<String> assetIds, String description) =>
      (update(assets)..where((t) => t.id.isIn(assetIds))).write(
        AssetsCompanion(description: Value(description)),
      );

  /// Übernimmt bei [assetIds] die Bildbeschreibung der KI als eigene
  /// Beschreibung – nur dort, wo noch keine steht (#541). Liefert, wie viele
  /// eine bekamen.
  ///
  /// Nur die eigene Beschreibung geht in XMP, Export, Fotobuch und
  /// Sicherung; die der KI blieb bis hierher in der Datenbank. Vorhandene
  /// Texte bleiben unangetastet, auch ein leerer Text ändert nichts daran,
  /// dass das Feld als leer gilt. Gesperrte Aufnahmen bleiben aussen vor:
  /// Ihr Klartext gehört in den Tresor, nicht in die Spalte.
  ///
  /// [deutsch] wählt die Fassung (siehe [kiBeschreibungIn]) – die der
  /// Oberfläche, auf der übernommen wurde, damit jede Kopie der Bibliothek
  /// dasselbe Ergebnis hat.
  Future<int> uebernimmKiBeschreibungen(
    List<String> assetIds, {
    required bool deutsch,
  }) => transaction(() async {
    var n = 0;
    for (final teil in inStuecken(assetIds)) {
      final zeilen =
          await (select(assets)..where(
                (t) =>
                    t.id.isIn(teil) &
                    t.isLocked.equals(false) &
                    (t.description.isNull() | t.description.trim().equals('')),
              ))
              .get();
      for (final a in zeilen) {
        final text = kiBeschreibungIn(a, deutsch: deutsch);
        if (text == null) continue;
        await (update(assets)..where((t) => t.id.equals(a.id))).write(
          AssetsCompanion(description: Value(text)),
        );
        n++;
      }
    }
    return n;
  });

  /// Setzt denselben Zeitpunkt für mehrere Assets auf einmal – bewusst kein
  /// relatives Verschieben (jedes Foto würde sonst seinen ursprünglichen
  /// Abstand zu den anderen behalten müssen), sondern ein einfaches
  /// "alle auf diesen einen Zeitpunkt setzen" für die Auswahlleiste.
  /// **Schreibt nur die Spalte.** Wer ein Datum auf Wunsch des Menschen
  /// ändert, muss über [LibraryState.setzeAufnahmedatumVonHand] gehen: Das
  /// Datum bestimmt den Ablageort, und die Datei muss mitgehen. Hier
  /// stehenzubleiben hinterliess an der echten Bibliothek 1102 Aufnahmen,
  /// deren Ordner etwas anderes behauptet als ihre Zeile. Ein Prüfstand
  /// hält die Bildschirme davon fern (siehe
  /// `datum_setzen_verschiebt_test.dart`); für Prüfstände selbst ist der
  /// kurze Weg hier richtig.
  Future<void> setFileCreatedAtBulk(
    List<String> assetIds,
    DateTime fileCreatedAt,
  ) => (update(assets)..where((t) => t.id.isIn(assetIds))).write(
    AssetsCompanion(
      fileCreatedAt: Value(fileCreatedAt),
      // Wie bei [setAufnahmezeitpunkt]: Ein gesetztes Datum ist kein
      // geratenes mehr.
      datumGeschaetzt: const Value(false),
    ),
  );

  /// Siehe [setLocation] – auch hier fallen die alten Ortsnamen mit.
  /// Setzt Land, Region und Ort für viele Aufnahmen auf **denselben**
  /// Wert – in einer einzigen Anweisung.
  ///
  /// **Warum nicht in einer Schleife.** Genau das stand vorher in
  /// [LibraryState.setzeOrtVonHand]: je Aufnahme ein eigenes UPDATE, und
  /// jedes ist für SQLite eine eigene Übertragung samt Sichern auf die
  /// Platte. An einer Datei gemessen
  /// (`tool/messe_sammelaenderung_test.dart`), 500 Aufnahmen:
  ///
  /// ```
  /// je Aufnahme ein UPDATE   163 ms
  /// eine Klammer darum         24 ms
  /// eine einzige Anweisung      2 ms
  /// ```
  ///
  /// Und der wichtigere Grund ist gar nicht die Zeit: Eine Schleife
  /// hinterlässt, wenn sie in der Mitte scheitert, die eine Hälfte der
  /// Fotos am neuen Ort und die andere am alten. Eine Anweisung tut das
  /// nicht.
  Future<void> setLocationNamesBulk(
    List<String> assetIds, {
    String? country,
    String? state,
    required String city,
  }) => (update(assets)..where((t) => t.id.isIn(assetIds))).write(
    AssetsCompanion(
      locationCountry: Value(country),
      locationState: Value(state),
      locationCity: Value(city),
    ),
  );

  Future<void> setLocationBulk(
    List<String> assetIds,
    double? latitude,
    double? longitude,
  ) => (update(assets)..where((t) => t.id.isIn(assetIds))).write(
    AssetsCompanion(
      latitude: Value(latitude),
      longitude: Value(longitude),
      locationCountry: const Value(null),
      locationState: const Value(null),
      locationCity: const Value(null),
      // Wie bei [setLocation]: Von Hand gesetzt ist keine Vermutung mehr.
      ortGeerbt: const Value(false),
    ),
  );

  /// Legt [assetIds] in den Papierkorb – **mit allem, was ohne sie
  /// unsichtbar würde** (#254, siehe [zugehoerige]).
  ///
  /// Bis 3.49.8 ging nur, was übergeben wurde. Das Raster zeigt aber keine
  /// Videohälften von Live Photos und von einem Stapel nur das Titelbild:
  /// Lag die Hauptversion im Papierkorb, standen die übrigen Mitglieder
  /// weder dort noch sonst irgendwo, und nach dem Leeren blieben sie für
  /// immer verborgen. Seit 3.49.7 betraf das jedes bearbeitete Foto, denn
  /// dessen Original liegt als Variante dahinter.
  ///
  /// [aktion] und [zeit] bringt der Befehl mit ([InDenPapierkorb]), damit
  /// Gerät und Server dieselben schreiben (#395).
  Future<void> moveToTrash(
    List<String> assetIds, {
    String? aktion,
    DateTime? zeit,
  }) => transaction(() async {
    final alle = await zugehoerige(assetIds);
    // Was schon im Papierkorb liegt, behält Zeitpunkt und Aktion: An der
    // Aktion erkennt das Zurückholen, was zusammen ging (#389).
    final jetzt = zeit ?? DateTime.now();
    aktion ??= const Uuid().v4();
    for (final stueck in inStuecken(alle)) {
      await (update(
        assets,
      )..where((t) => t.id.isIn(stueck) & t.isTrashed.equals(false))).write(
        AssetsCompanion(
          isTrashed: const Value(true),
          trashedAt: Value(jetzt),
          papierkorbAktion: Value(aktion),
        ),
      );
    }
    await sichtbaresTitelbild(await _stapelVon(alle));
    _embeddingsGeneration++;
  });

  /// Was mit [assetIds] gehen oder zurückkommen muss (#254): die
  /// Partner von Live Photos in beiden Richtungen und, wenn die
  /// Hauptversion eines **Variantenstapels** dabei ist, alle seine
  /// Varianten – samt deren Live-Photo-Partnern.
  ///
  /// Eine **Serie** geht nicht mit: Ihre Bilder sind verschiedene
  /// Aufnahmen, und wer das beste löscht, will die anderen behalten. Dort
  /// rückt ein anderes Mitglied als Titelbild nach ([sichtbaresTitelbild]).
  ///
  /// Ohne [varianten] nur die Live-Photo-Partner – für das Zurückholen,
  /// das die Varianten selbst auswählt.
  Future<Set<String>> zugehoerige(
    List<String> assetIds, {
    bool varianten = true,
  }) async {
    final ergebnis = {...assetIds};
    if (ergebnis.isEmpty) return ergebnis;
    final erst = await assetsByIds(ergebnis.toList());
    final stapel = {
      if (varianten)
        for (final a in erst)
          if (a.isStackCover && istVariantenstapel(a.stackId)) a.stackId!,
    };
    for (final stueck in inStuecken(stapel)) {
      final mitglieder = selectOnly(assets)
        ..addColumns([assets.id])
        ..where(assets.stackId.isIn(stueck));
      ergebnis.addAll([
        for (final z in await mitglieder.get()) z.read(assets.id)!,
      ]);
    }
    // Die Menge wächst unterwegs; gefragt wird einmal nach dem Stand von hier.
    for (final stueck in inStuecken(ergebnis.toList())) {
      final partner = selectOnly(assets)
        ..addColumns([assets.id, assets.linkedAssetId])
        ..where(assets.id.isIn(stueck) | assets.linkedAssetId.isIn(stueck));
      for (final z in await partner.get()) {
        ergebnis.add(z.read(assets.id)!);
        if (z.read(assets.linkedAssetId) case final p?) ergebnis.add(p);
      }
    }
    return ergebnis;
  }

  Future<Set<String>> _stapelVon(Set<String> ids) async {
    final stapel = <String>{};
    for (final stueck in inStuecken(ids)) {
      final q = selectOnly(assets, distinct: true)
        ..addColumns([assets.stackId])
        ..where(assets.id.isIn(stueck) & assets.stackId.isNotNull());
      stapel.addAll([for (final z in await q.get()) z.read(assets.stackId)!]);
    }
    return stapel;
  }

  /// Sorgt dafür, dass jeder der [stapel] ein sichtbares Titelbild hat,
  /// solange er sichtbare Mitglieder hat (#254).
  ///
  /// Ein Stapelmitglied erscheint nur über sein Titelbild. Liegt das im
  /// Papierkorb, ist es gesperrt oder gibt es nicht mehr, rückt das
  /// früheste sichtbare Mitglied nach. Gibt zurück, wie viele Stapel ein
  /// neues Titelbild bekamen.
  Future<int> sichtbaresTitelbild(Iterable<String> stapel) async {
    var neu = 0;
    for (final s in stapel) {
      final mitglieder = await assetsInStack(s);
      bool sichtbar(AssetData a) => !a.isTrashed && !a.isLocked;
      if (mitglieder.any((a) => a.isStackCover && sichtbar(a))) continue;
      final kandidaten = mitglieder.where(sichtbar).toList()
        ..sort((a, b) {
          final z = a.fileCreatedAt.compareTo(b.fileCreatedAt);
          return z != 0 ? z : a.id.compareTo(b.id);
        });
      if (kandidaten.isEmpty) continue;
      await setStackCover(s, kandidaten.first.id);
      neu++;
    }
    return neu;
  }

  /// Bringt in Ordnung, was vor 3.49.9 unsichtbar zurückblieb (#254):
  /// Videohälften von Live Photos, deren Foto im Papierkorb liegt oder
  /// endgültig gelöscht ist, kommen in den Papierkorb; Varianten, deren
  /// Hauptversion im Papierkorb liegt, ebenso; jeder andere Stapel ohne
  /// sichtbares Titelbild bekommt eines. Gefahrlos bei jedem Start: Ist
  /// alles in Ordnung, schreibt es nichts. Gibt zurück, wie viele
  /// Aufnahmen wieder zu sehen oder im Papierkorb sind.
  Future<int> repariereVerdeckteZugehoerige() => transaction(() async {
    var anzahl = 0;
    // In den Papierkorb, mit Zeit und Aktion dessen, dem es folgt.
    Future<int> folge(List<QueryRow> zeilen) async {
      for (final z in zeilen) {
        final am = z.read<int?>('am');
        await (update(
          assets,
        )..where((t) => t.id.equals(z.read<String>('id')))).write(
          AssetsCompanion(
            isTrashed: const Value(true),
            trashedAt: Value(
              am == null
                  ? DateTime.now()
                  : DateTime.fromMillisecondsSinceEpoch(am * 1000),
            ),
            papierkorbAktion: Value(z.read<String?>('aktion')),
          ),
        );
      }
      return zeilen.length;
    }

    // Bis nichts mehr folgt (#389): Nimmt der zweite Schritt das Foto einer
    // Live-Photo-Variante mit, muss dessen Video danach auch noch gehen –
    // bis 3.67.2 erst beim nächsten Start. Ein Aufruf repariert vollständig.
    for (var runde = 0; runde < 8; runde++) {
      // Live Photos: das Video folgt seinem Foto in den Papierkorb.
      final videos = await folge(
        await customSelect(
          'SELECT v.id AS id, f.trashed_at AS am, '
          'f.papierkorb_aktion AS aktion, f.id IS NULL AS weg '
          'FROM assets v LEFT JOIN assets f ON f.id = v.linked_asset_id '
          "WHERE v.type = 'VIDEO' AND v.linked_asset_id IS NOT NULL "
          'AND +v.is_trashed = 0 AND (f.id IS NULL OR f.is_trashed = 1)',
          readsFrom: {assets},
        ).get(),
      );
      // Varianten hinter einer Hauptversion im Papierkorb gehen mit.
      final varianten = await folge(
        await customSelect(
          'SELECT m.id AS id, c.trashed_at AS am, '
          'c.papierkorb_aktion AS aktion FROM assets m '
          'JOIN assets c ON c.stack_id = m.stack_id AND c.is_stack_cover = 1 '
          "WHERE m.stack_id IS NOT NULL AND m.stack_id LIKE 'variante:%' "
          'AND m.is_stack_cover = 0 AND +m.is_trashed = 0 AND +c.is_trashed = 1',
          readsFrom: {assets},
        ).get(),
      );
      anzahl += videos + varianten;
      if (videos + varianten == 0) break;
    }
    // Was danach noch ohne sichtbares Titelbild dasteht: Serien, gesperrte
    // oder gelöschte Hauptversionen.
    final ohne = await customSelect(
      // Gruppiert statt je Mitglied gefragt: Das Öffnen einer Bibliothek mit
      // 100.000 Fotos hing sonst rund 30 Sekunden an dieser Abfrage.
      'SELECT stack_id AS s FROM assets WHERE stack_id IS NOT NULL '
      'GROUP BY stack_id '
      'HAVING max(is_trashed = 0 AND is_locked = 0) = 1 '
      'AND max(is_stack_cover = 1 AND is_trashed = 0 AND is_locked = 0) = 0',
      readsFrom: {assets},
    ).get();
    anzahl += await sichtbaresTitelbild([
      for (final z in ohne) z.read<String>('s'),
    ]);
    if (anzahl > 0) _embeddingsGeneration++;
    return anzahl;
  });

  /// Führt die Metadaten ähnlicher Aufnahmen auf [behaltenId] zusammen und
  /// verschiebt die übrigen Dateien anschließend in den Papierkorb.
  ///
  /// Der Pixelinhalt wird nie verändert. Tags und Albumzuordnungen werden
  /// vereinigt; Favorit und höchste Sterne bleiben erhalten. Bei gleicher
  /// Beschreibung würde ein Anhängen nur Dubletten erzeugen, bei
  /// unterschiedlichen entscheidet [beschreibungenVerbinden], ob beide
  /// lesbar bleiben sollen. Die ganze Operation ist eine Transaktion, damit
  /// nie eine halbe Metadatenübernahme neben noch sichtbaren Kopien steht.
  ///
  /// [aktion] und [zeit] gehen an [moveToTrash] (siehe dort).
  Future<void> fuehreDuplikateZusammen({
    required String behaltenId,
    required List<String> duplikatIds,
    bool beschreibungenVerbinden = true,
    String? aktion,
    DateTime? zeit,
  }) => transaction(() async {
    final ids = await _uebertrageAngaben(
      behaltenId,
      duplikatIds,
      beschreibungenVerbinden: beschreibungenVerbinden,
    );
    if (ids.isNotEmpty) await moveToTrash(ids, aktion: aktion, zeit: zeit);
  });

  /// Bringt Schlagwörter, Alben, Favorit, Sterne, Farbe und Beschreibung
  /// der übrigen [von] auf [behaltenId]. Gibt die übrigen zurück; leer, wenn
  /// es sie nicht gibt.
  ///
  /// Mit [verschieben] verlieren die übrigen, was sie abgegeben haben: ihre
  /// Alben, eigenen Schlagwörter, Favorit, Sterne, Farbe und die übernommene
  /// Beschreibung. Für Stapel, deren verdeckte Mitglieder bleiben – die
  /// Angaben gehören dort der sichtbaren Fassung, und nichts soll beim
  /// nächsten Stapeln wiederkommen, was jemand oben entfernt hat. Schlagwörter
  /// der Auswertung bleiben; sie beschreiben das Bild, nicht eine Wahl.
  Future<List<String>> _uebertrageAngaben(
    String behaltenId,
    List<String> von, {
    required bool beschreibungenVerbinden,
    bool verschieben = false,
  }) => transaction(() async {
    final ids = von.where((id) => id != behaltenId).toSet().toList();
    if (ids.isEmpty) {
      return const <String>[];
    }
    final behalten = await assetById(behaltenId);
    if (behalten == null) {
      throw ArgumentError.value(behaltenId, 'behaltenId');
    }
    final kopien = await (select(assets)..where((t) => t.id.isIn(ids))).get();
    if (kopien.isEmpty) {
      return const <String>[];
    }

    var favorit = behalten.isFavorite;
    var bewertung = behalten.rating;
    var farbe = behalten.colorLabel;
    final eigene = behalten.description?.trim() ?? '';
    final beschreibungen = <String>{if (eigene.isNotEmpty) eigene};
    for (final kopie in kopien) {
      favorit = favorit || kopie.isFavorite;
      if (kopie.rating > bewertung) bewertung = kopie.rating;
      farbe ??= kopie.colorLabel;
      final text = kopie.description?.trim() ?? '';
      // Steht der Text schon als Absatz in der eigenen Beschreibung, kommt
      // er nicht ein zweites Mal dazu. Das macht den Befehl wiederholbar:
      // Der Abgleich wendet unbestätigte Befehle erneut an, und eine
      // Kopie im Papierkorb trägt ihre Beschreibung weiter – vorher stand
      // sie danach doppelt da.
      if (text.isNotEmpty && !'\n\n$eigene\n\n'.contains('\n\n$text\n\n')) {
        beschreibungen.add(text);
      }
    }

    for (final id in ids) {
      final tagsDerKopie = await (select(
        assetTags,
      )..where((t) => t.assetId.equals(id))).get();
      final albenDerKopie = await (select(
        albumAssets,
      )..where((t) => t.assetId.equals(id))).get();
      for (final tag in tagsDerKopie) {
        if (tag.quelle == Tagquelle.hand) {
          // Hand schlägt KI – dieselbe Regel wie in [tagAsset].
          await into(assetTags).insertOnConflictUpdate(
            AssetTagsCompanion.insert(
              assetId: behaltenId,
              tagId: tag.tagId,
              quelle: const Value(Tagquelle.hand),
            ),
          );
        } else {
          await into(assetTags).insert(
            AssetTagsCompanion.insert(
              assetId: behaltenId,
              tagId: tag.tagId,
              quelle: Value(tag.quelle),
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
      }
      for (final album in albenDerKopie) {
        await into(albumAssets).insert(
          AlbumAssetsCompanion.insert(
            albumId: album.albumId,
            assetId: behaltenId,
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
    }

    final beschreibung = beschreibungen.isEmpty
        ? null
        : beschreibungenVerbinden
        ? beschreibungen.join('\n\n')
        : beschreibungen.first;
    if (verschieben) {
      await (delete(albumAssets)..where((t) => t.assetId.isIn(ids))).go();
      await (delete(assetTags)..where(
            (t) => t.assetId.isIn(ids) & t.quelle.equals(Tagquelle.hand),
          ))
          .go();
      for (final kopie in kopien) {
        final text = kopie.description?.trim();
        final abgegeben =
            text != null && text.isNotEmpty && text == beschreibung;
        if (!kopie.isFavorite &&
            kopie.rating == 0 &&
            kopie.colorLabel == null &&
            !abgegeben) {
          continue;
        }
        await (update(assets)..where((t) => t.id.equals(kopie.id))).write(
          AssetsCompanion(
            isFavorite: const Value(false),
            rating: const Value(0),
            colorLabel: const Value(null),
            description: abgegeben ? const Value(null) : const Value.absent(),
          ),
        );
      }
    }
    await (update(assets)..where((t) => t.id.equals(behaltenId))).write(
      AssetsCompanion(
        isFavorite: Value(favorit),
        rating: Value(bewertung),
        colorLabel: Value(farbe),
        description: Value(beschreibung),
      ),
    );
    return ids;
  });

  /// Holt [assetIds] zurück, mit denselben Zugehörigen wie
  /// [moveToTrash] (#254).
  ///
  /// Bei einem Variantenstapel, dessen Hauptversion im Papierkorb liegt,
  /// kommen Hauptversion und alles mit, was in derselben Löschaktion mit
  /// ihr ging – auch wenn nur eine verdeckte Variante angetippt wurde: Ohne
  /// ihre Hauptversion bliebe sie unsichtbar. Eine Variante, die schon
  /// vorher für sich gelöscht wurde, bleibt, wo sie ist.
  Future<void> restoreFromTrash(List<String> assetIds) => transaction(() async {
    final ids = {...assetIds};
    for (final s in await _stapelVon(ids)) {
      if (!istVariantenstapel(s)) continue;
      final mitglieder = await assetsInStack(s);
      final titel = mitglieder.where((m) => m.isStackCover).firstOrNull;
      if (titel == null || !titel.isTrashed) continue;
      // Zusammen ging, was dieselbe Aktion trägt (#389). Vor Schema 98
      // Gelöschtes hat keine; dort bleibt nur der Zeitpunkt.
      final aktion = titel.papierkorbAktion;
      ids.addAll([
        for (final m in mitglieder)
          if (m.isTrashed &&
              (aktion != null
                  ? m.papierkorbAktion == aktion
                  : m.papierkorbAktion == null &&
                        m.trashedAt == titel.trashedAt))
            m.id,
      ]);
    }
    final alle = await zugehoerige(ids.toList(), varianten: false);
    for (final stueck in inStuecken(alle)) {
      await (update(assets)..where((t) => t.id.isIn(stueck))).write(
        const AssetsCompanion(
          isTrashed: Value(false),
          trashedAt: Value(null),
          papierkorbAktion: Value(null),
        ),
      );
    }
    await sichtbaresTitelbild(await _stapelVon(alle));
    _embeddingsGeneration++;
  });

  /// Löscht die Datenbankzeile endgültig, samt allem, was an ihr hängt.
  /// Das eigentliche Löschen der Dateien übernimmt StoragePaths.
  ///
  /// SQLite prüft die Fremdschlüssel hier nicht (kein `foreign_keys`), es
  /// räumt also nichts von selbst ab. Bis 3.67 blieben Gesichter,
  /// Album-, Schlagwort-, Reise- und Aktivitätszuordnungen, Einbettungen,
  /// Entwicklungsangaben und Masken einer gelöschten Aufnahme als Zeilen
  /// ohne Foto liegen: Personen zählten Gesichter weg geworfener Fotos,
  /// Titelbilder zeigten auf nichts, und jede Zeile ging mit dem Abgleich
  /// auf alle Geräte.
  Future<void> deleteAssetRows(List<String> assetIds) => transaction(() async {
    for (final stueck in inStuecken(assetIds)) {
      // Gesichter über [loescheGesichter]: Zeigt ein Profilbild auf einen
      // ihrer Ausschnitte, übernimmt ein anderes Gesicht der Person.
      final gesichter =
          await (selectOnly(faces)
                ..addColumns([faces.id])
                ..where(faces.assetId.isIn(stueck)))
              .map((z) => z.read(faces.id)!)
              .get();
      if (gesichter.isNotEmpty) await loescheGesichter(gesichter);
      // Tierfunde wie Gesichter; ein Profilbild, das auf einen ihrer
      // Ausschnitte zeigt, bekommt ein anderes (#542).
      await verlegeTierbilderVon(stueck);
      await (delete(tierfunde)..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(
        developVariantFiles,
      )..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(
        developVariants,
      )..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(albumAssets)..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(assetTags)..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(reiseAufnahmen)..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(
        aktivitaetAufnahmen,
      )..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(
        imageEmbeddings,
      )..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(
        videoeinbettungen,
      )..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(
        verworfeneDokumente,
      )..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(
        aufraeumBehalten,
      )..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(
        trotzdemGeteilt,
      )..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(
        freigabeAusnahmen,
      )..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(
        beschriftungsvorschlaege,
      )..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(
        developSettings,
      )..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(developHistory)..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(developMasks)..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(videoTrims)..where((t) => t.assetId.isIn(stueck))).go();
      await (delete(restoreJobs)..where((t) => t.assetId.isIn(stueck))).go();
      // Verweise auf die Aufnahme leeren, statt ins Leere zu zeigen.
      await (update(albums)..where((t) => t.coverAssetId.isIn(stueck))).write(
        const AlbumsCompanion(coverAssetId: Value(null)),
      );
      await (update(reisen)..where((t) => t.titelbildAssetId.isIn(stueck)))
          .write(const ReisenCompanion(titelbildAssetId: Value(null)));
      await (update(assets)..where((t) => t.linkedAssetId.isIn(stueck))).write(
        const AssetsCompanion(linkedAssetId: Value(null)),
      );
      await (delete(assets)..where((t) => t.id.isIn(stueck))).go();
      // Ausnahmen der Duplikatsuche mit wegräumen. Sie würden sonst als
      // Zeilen ohne Foto liegen bleiben und niemandem mehr auffallen – ein
      // Paar, dessen eine Hälfte es nicht mehr gibt, kann nie wieder wirken.
      await (delete(
        duplikatAusnahmen,
      )..where((t) => t.assetA.isIn(stueck) | t.assetB.isIn(stueck))).go();
      await (delete(
        ergebnisherkunft,
      )..where((t) => t.assetId.isIn(stueck))).go();
    }
    _embeddingsGeneration++;
  });

  /// Räumt Zeilen weg, deren Aufnahme es nicht mehr gibt – Reste aus der
  /// Zeit, als [deleteAssetRows] sie liegen liess. Läuft beim endgültigen
  /// Löschen mit ([leerePapierkorb]); danach gibt es keine neuen mehr.
  Future<void> raeumeVerwaisteZeilen() => transaction(() async {
    final vorhanden = selectOnly(assets)..addColumns([assets.id]);
    final gesichter =
        await (selectOnly(faces)
              ..addColumns([faces.id])
              ..where(faces.assetId.isNotInQuery(vorhanden)))
            .map((z) => z.read(faces.id)!)
            .get();
    if (gesichter.isNotEmpty) await loescheGesichter(gesichter);
    await (delete(
      tierfunde,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      albumAssets,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      assetTags,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      reiseAufnahmen,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      aktivitaetAufnahmen,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      imageEmbeddings,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      videoeinbettungen,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      verworfeneDokumente,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      aufraeumBehalten,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      trotzdemGeteilt,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      freigabeAusnahmen,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      beschriftungsvorschlaege,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      developSettings,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      developHistory,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      developMasks,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      videoTrims,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (delete(
      restoreJobs,
    )..where((t) => t.assetId.isNotInQuery(vorhanden))).go();
    await (update(albums)..where(
          (t) =>
              t.coverAssetId.isNotNull() &
              t.coverAssetId.isNotInQuery(vorhanden),
        ))
        .write(const AlbumsCompanion(coverAssetId: Value(null)));
    await (update(reisen)..where(
          (t) =>
              t.titelbildAssetId.isNotNull() &
              t.titelbildAssetId.isNotInQuery(vorhanden),
        ))
        .write(const ReisenCompanion(titelbildAssetId: Value(null)));
  });

  // --- Ausnahmen der Duplikatsuche --------------------------------------

  /// Alle Ausnahmen als Schlüsselmenge für [findDuplicateGroups].
  ///
  /// Nicht `duplikatAusnahmen()` – so heisst bereits die von drift erzeugte
  /// Tabelle, und eine Methode gleichen Namens verdeckt sie im ganzen
  /// Klassenrumpf.
  Future<Set<String>> duplikatAusnahmeSchluessel() async {
    final zeilen = await select(duplikatAusnahmen).get();
    return {for (final z in zeilen) duplikatPaarSchluessel(z.assetA, z.assetB)};
  }

  Future<int> zaehleDuplikatAusnahmen() async {
    final zaehler = duplikatAusnahmen.assetA.count();
    final zeile = await (selectOnly(
      duplikatAusnahmen,
    )..addColumns([zaehler])).getSingle();
    return zeile.read(zaehler) ?? 0;
  }

  /// Nimmt alle Paare innerhalb von [assetIds] von der Duplikatsuche aus –
  /// also eine ganze Gruppe auf einmal.
  ///
  /// Alle Paare und nicht nur ein Merkmal an der Gruppe: Gruppen entstehen
  /// bei jedem Lauf neu und hängen an der eingestellten Schwelle; eine
  /// gespeicherte Gruppen-Kennung wäre beim nächsten Regler-Ruck wertlos.
  Future<void> ignoriereDuplikatgruppe(List<String> assetIds) async {
    if (assetIds.length < 2) return;
    final jetzt = DateTime.now();
    await batch((b) {
      for (var i = 0; i < assetIds.length; i++) {
        for (var j = i + 1; j < assetIds.length; j++) {
          final a = assetIds[i], c = assetIds[j];
          final klein = a.compareTo(c) <= 0 ? a : c;
          final gross = a.compareTo(c) <= 0 ? c : a;
          b.insert(
            duplikatAusnahmen,
            DuplikatAusnahmenCompanion.insert(
              assetA: klein,
              assetB: gross,
              angelegtAm: jetzt,
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
      }
    });
  }

  /// Nimmt die Ausnahmen einer einzelnen Gruppe zurück – für das
  /// „Rückgängig" direkt nach dem Ausblenden.
  Future<void> hebeDuplikatgruppeAuf(List<String> assetIds) async {
    if (assetIds.length < 2) return;
    await batch((b) {
      for (var i = 0; i < assetIds.length; i++) {
        for (var j = i + 1; j < assetIds.length; j++) {
          final a = assetIds[i], c = assetIds[j];
          final klein = a.compareTo(c) <= 0 ? a : c;
          final gross = a.compareTo(c) <= 0 ? c : a;
          b.deleteWhere(
            duplikatAusnahmen,
            ($DuplikatAusnahmenTable t) =>
                t.assetA.equals(klein) & t.assetB.equals(gross),
          );
        }
      }
    });
  }

  /// Hebt alle Ausnahmen wieder auf – der Weg zurück, wenn zu viel
  /// ausgeblendet wurde.
  Future<int> loescheDuplikatAusnahmen() => delete(duplikatAusnahmen).go();
}

/// Was im Papierkorb liegt, in zwei Zahlen – siehe
/// [AppDatabase.watchPapierkorbUmfang].
class Papierkorbumfang {
  const Papierkorbumfang({required this.anzahl, required this.bytes});

  final int anzahl;
  final int bytes;

  bool get istLeer => anzahl == 0;

  @override
  bool operator ==(Object other) =>
      other is Papierkorbumfang &&
      other.anzahl == anzahl &&
      other.bytes == bytes;

  @override
  int get hashCode => Object.hash(anzahl, bytes);
}
