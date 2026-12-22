part of '../database.dart';

/// Der Zeitpunkt, den ein auf [jahr] geschätztes Foto bekommt – siehe
/// [EinbettungsAbfragen.setzeGeschaetztesJahr].
DateTime jahresmitte(int jahr) => DateTime(jahr, 7, 1, 12);

/// Ob ein Scanner das Foto geschrieben hat, erkannt am Gerät: „scan“ oder
/// „perfection“ im Modell, oder Epson (siehe
/// [EinbettungsAbfragen.datierungskandidaten]). Seine Aufnahmezeit ist
/// dann der Tag des Scannens, nicht der Aufnahme.
bool vomScanner(String? hersteller, String? modell) {
  final m = modell?.toLowerCase() ?? '';
  return m.contains('scan') ||
      m.contains('perfection') ||
      (hersteller?.toLowerCase().contains('epson') ?? false);
}

/// [vomScanner] als Bedingung einer Abfrage – ohne Gerät falsch, nicht
/// NULL, damit auch `.not()` darauf greift.
Expression<bool> vomScannerAusdruck($AssetsTable t) {
  final modell = coalesce([t.cameraModel.lower(), const Constant('')]);
  final hersteller = coalesce([t.cameraMake.lower(), const Constant('')]);
  return modell.like('%scan%') |
      modell.like('%perfection%') |
      hersteller.like('%epson%');
}

/// CLIP-Bildeinbettungen für die Suche.
extension EinbettungsAbfragen on AppDatabase {
  // -----------------------------------------------------------------------
  // CLIP-Bild-Embeddings (KI-Suche)
  // -----------------------------------------------------------------------

  Future<void> saveEmbedding(String assetId, Float32List vector) async {
    await into(imageEmbeddings).insertOnConflictUpdate(
      ImageEmbeddingsCompanion.insert(
        assetId: assetId,
        vector: blobFromEmbeddingFloats(vector),
      ),
    );
    _embeddingsGeneration++;
    _einbettungsZugaenge++;
    _neueEinbettungen.add(assetId);
    _vorratBild.merke(assetId);
  }

  /// Welche Aufnahmen seit dem letzten Aufruf eine Bildeinbettung bekommen
  /// haben – und vergisst sie. Daran prüft die Auswertung nach ihrem Lauf,
  /// ob eine neue Datei eine Messenger-Kopie ist oder das Original einer
  /// schon vorhandenen (#513). Gleich, wer die Einbettung gerechnet hat:
  /// dieser Rechner, der Server oder ein Rechner für den Server.
  Set<String> nimmNeueEinbettungen() {
    final neu = Set.of(_neueEinbettungen);
    _neueEinbettungen.clear();
    return neu;
  }

  /// Einzelnes gespeichertes CLIP-Embedding (falls vorhanden) – für das
  /// automatische KI-Tagging, das das beim Import ohnehin berechnete
  /// Bild-Embedding wiederverwendet, statt das Bild erneut zu dekodieren.
  Future<Float32List?> embeddingForAsset(String assetId) async {
    final row = await (select(
      imageEmbeddings,
    )..where((t) => t.assetId.equals(assetId))).getSingleOrNull();
    if (row == null) return null;
    return floatsFromEmbeddingBlob(row.vector);
  }

  /// Fotos, deren Aufnahmezeit nur geraten ist ([Assets.datumGeschaetzt]),
  /// oder die ein Scanner geschrieben hat, samt ihrem Bildvektor – der
  /// Stoff für `schaetzeDatierung`.
  ///
  /// **Scans zählen mit.** Ein Flachbettscanner schreibt EXIF wie eine
  /// Kamera, und als Aufnahmezeit steht dort der Tag des Scannens. Das
  /// Datum ist dann nicht geraten, aber genauso falsch – und genau diese
  /// Fotos sind die alten. Erkannt am Gerät: „scan“ im Modell (CanoScan,
  /// ScanSnap, OpticFilm-Scanner tragen es) oder Epson, das bis auf eine
  /// Messsucherkamera von 2004 nur Scanner baut.
  ///
  /// Nur die mit Vektor: Ohne ihn gibt es nichts zu schätzen, und das
  /// Bild dafür eigens zu öffnen hiesse, die Bildsuche ein zweites Mal
  /// zu rechnen.
  ///
  /// Ohne die Messenger-Kopien hinter ihrem Original (#513): Ihnen fehlt
  /// das Datum, weil der Messenger es gestrichen hat, und das Original
  /// darüber hat es.
  Future<List<({AssetData asset, Float32List vektor})>>
  datierungskandidaten() async {
    final zeilen =
        await (select(assets).join([
                innerJoin(
                  imageEmbeddings,
                  imageEmbeddings.assetId.equalsExp(assets.id),
                ),
              ])
              ..where(
                assets.type.equals('IMAGE') &
                    assets.isLocked.equals(false) &
                    assets.isTrashed.equals(false) &
                    (assets.stackId.isNull() |
                        assets.isStackCover.equals(true) |
                        assets.stackId.like('$kopienstapelPraefix%').not()) &
                    (assets.datumGeschaetzt.equals(true) |
                        vomScannerAusdruck(assets)),
              )
              ..orderBy([OrderingTerm.asc(assets.fileCreatedAt)]))
            .get();
    return [
      for (final z in zeilen)
        (
          asset: z.readTable(assets),
          vektor: floatsFromEmbeddingBlob(z.readTable(imageEmbeddings).vector),
        ),
    ];
  }

  /// Setzt die Aufnahmezeit auf die Mitte von [jahr] – und lässt sie als
  /// geschätzt markiert, denn das ist sie weiterhin.
  ///
  /// Der 1. Juli statt des 1. Januar: Ein Foto „um 1965" an den Neujahrstag
  /// zu legen, behauptet einen Tag, den niemand kennt, und es fiele in
  /// jeden Jahresrückblick auf genau diesen Tag.
  Future<void> setzeGeschaetztesJahr(String assetId, int jahr) async {
    final d = AufnahmeDatierung.jahr(jahr);
    await (update(assets)..where((t) => t.id.equals(assetId))).write(
      AssetsCompanion(
        // Der bisherige Zeitstempelvertrag bleibt für Ablage/alte Sicherungen.
        fileCreatedAt: Value(jahresmitte(jahr)),
        datumVon: Value(d.von),
        datumBis: Value(d.bis),
        datumGenauigkeit: Value(d.genauigkeit.name),
        datumQuelle: Value(d.quelle.name),
        datumHinweis: const Value(null),
        datumGeschaetzt: const Value(true),
        datumGeprueft: const Value(true),
      ),
    );
  }

  /// Fotos ohne CLIP-Embedding – z.B. weil sie importiert wurden, bevor das
  /// CLIP-Modell installiert war (Embeddings werden sonst automatisch beim
  /// Import berechnet). Für das nachträgliche Berechnen in den Werkzeugen.
  /// [alle] nimmt auch Fotos mit, die schon ein Embedding haben – nötig,
  /// wenn sich die Bildvorverarbeitung geändert hat: Ein Vektor aus einem
  /// gestauchten Bild und einer aus einem mittig zugeschnittenen lassen
  /// sich nicht sinnvoll gegeneinander rechnen (siehe `_aufClipGroesse` in
  /// clip_service.dart).
  Future<List<AssetData>> assetsForEmbeddingBackfill({
    bool alle = false,
  }) async {
    final query =
        select(assets).join([
          leftOuterJoin(
            imageEmbeddings,
            imageEmbeddings.assetId.equalsExp(assets.id),
          ),
        ])..where(
          _auswertbar(assets) &
              assets.isTrashed.equals(false) &
              // Gesperrte Fotos ausgenommen, siehe [assetsForOcrBackfill]: Ein
              // CLIP-Embedding beschreibt den Bildinhalt und ist damit ebenso
              // wenig für die unverschlüsselte Datenbank gedacht.
              assets.isLocked.equals(false) &
              (alle ? const Constant(true) : imageEmbeddings.assetId.isNull()),
        );
    final rows = await query.get();
    return rows.map((r) => r.readTable(assets)).toList();
  }

  /// Zählvariante von [assetsForEmbeddingBackfill], siehe [countLocationBackfill].
  Future<int> countEmbeddingBackfill() async {
    final countExpr = assets.id.count();
    final query =
        selectOnly(assets).join([
            leftOuterJoin(
              imageEmbeddings,
              imageEmbeddings.assetId.equalsExp(assets.id),
            ),
          ])
          ..addColumns([countExpr])
          ..where(
            _auswertbar(assets) &
                assets.isTrashed.equals(false) &
                assets.isLocked.equals(false) &
                imageEmbeddings.assetId.isNull(),
          );
    final row = await query.getSingle();
    return row.read<int>(countExpr) ?? 0;
  }

  /// Bild-Assets, die für automatisches KI-Tagging infrage kommen (nicht
  /// gelöscht/gesperrt – gesperrte Fotos werden bewusst nicht verarbeitet,
  /// solange sie versteckt sind).
  ///
  /// Bei [onlyUntagged] nur Fotos, die noch nie durch die Verschlagwortung
  /// gelaufen sind ([Assets.aiTagsScanned]) UND noch kein Schlagwort der
  /// Bilderkennung tragen ([_ohneKiSchlagwort]). Das Flag ist dabei das
  /// entscheidende Kriterium: Ein Foto, zu dem CLIP keinen passenden
  /// Begriff gefunden hat, bleibt für immer ohne Tags und wäre ohne das
  /// Flag bei jedem Lauf erneut Kandidat – siehe dort.
  ///
  /// Wer stattdessen "Alle" wählt, ergänzt passende KI-Tags auch bei
  /// bereits getaggten Fotos, ohne vorhandene (auch manuelle) Tags zu
  /// entfernen.
  Future<List<AssetData>> assetsForAiTagging({
    required bool onlyUntagged,
  }) async {
    if (!onlyUntagged) {
      return (select(assets)..where(
            (t) =>
                _auswertbar(t) &
                t.isTrashed.equals(false) &
                t.isLocked.equals(false),
          ))
          .get();
    }
    return (select(assets)..where((_) => _offenFuerKiSchlagwoerter())).get();
  }

  /// Muss für [assetsForAiTagging] und [countAiTagging] deckungsgleich
  /// bleiben, sonst zeigt die Aufgabenübersicht Wartende an, die keine
  /// sind.
  Expression<bool> _offenFuerKiSchlagwoerter() =>
      _auswertbar(assets) &
      assets.isTrashed.equals(false) &
      assets.isLocked.equals(false) &
      assets.aiTagsScanned.equals(false) &
      _ohneKiSchlagwort();

  /// Trägt das Foto noch kein Schlagwort der Bilderkennung?
  ///
  /// Früher hiess die Bedingung „gar kein Schlagwort“. Ein Foto, das vor
  /// der Auswertung von Hand eines bekam, erhielt damit nie KI-Schlagwörter,
  /// und nach „KI-Schlagwörter zurücknehmen“ galten Fotos mit einem von
  /// Hand vergebenen Begriff nicht wieder als offen, obwohl ihr Vermerk
  /// zurückgesetzt war. Gemeint war nur: Wer schon KI-Schlagwörter hat,
  /// braucht keinen zweiten Durchgang.
  Expression<bool> _ohneKiSchlagwort() => notExistsQuery(
    select(assetTags)..where(
      (t) => t.assetId.equalsExp(assets.id) & t.quelle.equals(Tagquelle.ki),
    ),
  );

  /// Vermerkt, dass ein Foto die Verschlagwortung durchlaufen hat –
  /// unabhängig davon, ob dabei Tags heraussprangen.
  Future<void> markAiTagsScanned(List<String> assetIds) =>
      transaction(() async {
        for (final stueck in inStuecken(assetIds)) {
          await (update(assets)..where((t) => t.id.isIn(stueck))).write(
            const AssetsCompanion(aiTagsScanned: Value(true)),
          );
        }
      });

  /// Zählvariante von [assetsForAiTagging], siehe [countLocationBackfill].
  Future<int> countAiTagging({required bool onlyUntagged}) async {
    if (!onlyUntagged) {
      return _countWhere(
        _auswertbar(assets) &
            assets.isTrashed.equals(false) &
            assets.isLocked.equals(false),
      );
    }
    return _countWhere(_offenFuerKiSchlagwoerter());
  }

  /// Lädt alle gespeicherten Embeddings (assetId -> Vektor) für die
  /// Brute-Force-Ähnlichkeitssuche im ClipService (KI-Suche & Duplikate).
  /// Über einen Join gegen Assets gefiltert, damit gelöschte oder gesperrte
  /// Fotos dort nicht auftauchen können.
  /// **Nur die zwei Spalten, die gebraucht werden.**
  ///
  /// Ein `join` in drift holt **jede Spalte jeder beteiligten Tabelle** und
  /// baut daraus Zeilenobjekte. Hier hing an jeder der 7475 Einbettungen
  /// eine vollständige Aufnahme mit 56 Spalten, die niemand ansieht. An der
  /// gewachsenen Bibliothek gemessen: **105 ms gegen 19,3 ms**, dasselbe
  /// Ergebnis.
  ///
  /// Der Verbund selbst bleibt – er ist die Bedingung („nicht im
  /// Papierkorb, nicht gesperrt"), nicht die Auskunft. Und `rawData` statt
  /// `read(spalte)`, aus demselben Grund wie in [assetsOnThisDay]: Der
  /// bequeme Weg schlägt jede Spalte über ihren Typ-Umsetzer nach.
  /// Videos, bei denen noch nicht nach weiteren Standbildern gesehen
  /// wurde (siehe [Assets.videobilderGeprueft]).
  ///
  /// Ohne Papierkorb und ohne Tresor, wie ueberall bei der Auswertung:
  /// Was im Bildinhalt steckt, hat in der unverschluesselten Datenbank
  /// nichts zu suchen.
  Expression<bool> _videobilderOffen(bool alle) =>
      assets.type.equals('VIDEO') &
      assets.isTrashed.equals(false) &
      assets.isLocked.equals(false) &
      (alle
          ? const CustomExpression<bool>('1')
          : assets.videobilderGeprueft.equals(false));

  Future<List<AssetData>> assetsFuerVideobilder({bool alle = false}) =>
      (select(assets)..where((_) => _videobilderOffen(alle))).get();

  /// Zaehlvariante von [assetsFuerVideobilder], siehe [countLocationBackfill].
  Future<int> countVideobilder({bool alle = false}) =>
      _countWhere(_videobilderOffen(alle));

  /// Nur die Videos, bei denen der zweite Blick etwas bringt: die ab
  /// [videoZweitblickAb].
  ///
  /// [countVideobilder] zaehlt alle 429 Videos der Produktivbibliothek,
  /// obwohl [videostandbildstellen] fuer 210 davon eine leere Liste
  /// liefert – bei einem Live-Photo-Fetzen von zwei Sekunden ist das eine
  /// vorhandene Standbild das ganze Video. Auf dem Gesundheitsbildschirm
  /// steht deshalb die kleinere, ehrliche Zahl (**219**).
  Future<int> countVideoZweitblick() => _countWhere(
    _videobilderOffen(false) &
        assets.durationSeconds.isBiggerOrEqualValue(
          videoZweitblickAb.inSeconds.toDouble(),
        ),
  );

  /// Schreibt die Einbettungen der zusaetzlichen Standbilder eines Videos
  /// – **die alten fallen dabei weg**.
  ///
  /// Ein zweiter Lauf ueber dasselbe Video soll es ersetzen und nicht
  /// verdoppeln; die Stellen koennen sich mit der Laufzeit aendern.
  Future<void> setzeVideoeinbettungen(
    String assetId,
    List<({double stelle, Uint8List vector})> bilder,
  ) async {
    await transaction(() async {
      await (delete(
        videoeinbettungen,
      )..where((t) => t.assetId.equals(assetId))).go();
      for (final b in bilder) {
        await into(videoeinbettungen).insert(
          VideoeinbettungenCompanion.insert(
            assetId: assetId,
            stelle: (b.stelle * 1000).round(),
            vector: b.vector,
          ),
        );
      }
      await (update(assets)..where((t) => t.id.equals(assetId))).write(
        const AssetsCompanion(videobilderGeprueft: Value(true)),
      );
    });
    _embeddingsGeneration++;
    _einbettungsZugaenge++;
    _vorratVideo.merke(assetId);
  }

  /// Merkt „nachgesehen" fuer Videos, bei denen nichts zu holen war –
  /// zu kurz, oder das Standbild liess sich nicht greifen.
  ///
  /// In Portionen (siehe [inStuecken]): Die Stufe vermerkt alle zu kurzen
  /// Videos am Ende in einem Zug, und mit jedem Live Photo ist eines
  /// dabei. Ab 32767 nahm SQLite die Anweisung nicht an, die Stufe
  /// scheiterte und begann beim nächsten Lauf von vorn.
  Future<void> markVideobilderGeprueft(List<String> assetIds) =>
      transaction(() async {
        for (final stueck in inStuecken(assetIds)) {
          await (update(assets)..where((t) => t.id.isIn(stueck))).write(
            const AssetsCompanion(videobilderGeprueft: Value(true)),
          );
        }
      });

  /// Die zusaetzlichen Einbettungen, nach Aufnahme gebuendelt – fuer die
  /// Suche, und nur fuer sie (siehe [Videoeinbettungen]).
  Future<Map<String, List<Float32List>>> alleVideoeinbettungen() async {
    final query =
        selectOnly(videoeinbettungen).join([
            innerJoin(assets, assets.id.equalsExp(videoeinbettungen.assetId)),
          ])
          ..addColumns([videoeinbettungen.assetId, videoeinbettungen.vector])
          ..where(
            assets.isTrashed.equals(false) & assets.isLocked.equals(false),
          );
    final out = <String, List<Float32List>>{};
    for (final z in await query.get()) {
      out
          .putIfAbsent(
            z.rawData.read<String>('videoeinbettungen.asset_id'),
            () => [],
          )
          .add(
            floatsFromEmbeddingBlob(
              z.rawData.read<Uint8List>('videoeinbettungen.vector'),
            ),
          );
    }
    return out;
  }

  /// Die Bildvektoren genau dieser Aufnahmen, eine Abfrage je Stück –
  /// statt [embeddingForAsset] in einer Schleife (#617).
  Future<Map<String, Float32List>> einbettungenFuer(List<String> ids) async {
    final out = <String, Float32List>{};
    for (final stueck in inStuecken(ids)) {
      final zeilen = await (select(
        imageEmbeddings,
      )..where((t) => t.assetId.isIn(stueck))).get();
      for (final z in zeilen) {
        out[z.assetId] = floatsFromEmbeddingBlob(z.vector);
      }
    }
    return out;
  }

  /// Wie [allEmbeddings], aber nur für [ids] – die Ergänzung des Vorrats
  /// (#645). Dieselbe Bedingung: nicht im Papierkorb, nicht gesperrt.
  Future<Map<String, Float32List>> _sichtbareEinbettungenFuer(
    Set<String> ids,
  ) async {
    final out = <String, Float32List>{};
    for (final stueck in inStuecken(ids)) {
      final query =
          selectOnly(imageEmbeddings).join([
              innerJoin(assets, assets.id.equalsExp(imageEmbeddings.assetId)),
            ])
            ..addColumns([imageEmbeddings.assetId, imageEmbeddings.vector])
            ..where(
              imageEmbeddings.assetId.isIn(stueck) &
                  assets.isTrashed.equals(false) &
                  assets.isLocked.equals(false),
            );
      for (final z in await query.get()) {
        out[z.read(imageEmbeddings.assetId)!] = floatsFromEmbeddingBlob(
          z.read(imageEmbeddings.vector)!,
        );
      }
    }
    return out;
  }

  /// Wie [alleVideoeinbettungen], aber nur für [ids] (#645).
  Future<Map<String, List<Float32List>>> _sichtbareVideoeinbettungenFuer(
    Set<String> ids,
  ) async {
    final out = <String, List<Float32List>>{};
    for (final stueck in inStuecken(ids)) {
      final query =
          selectOnly(videoeinbettungen).join([
              innerJoin(assets, assets.id.equalsExp(videoeinbettungen.assetId)),
            ])
            ..addColumns([videoeinbettungen.assetId, videoeinbettungen.vector])
            ..where(
              videoeinbettungen.assetId.isIn(stueck) &
                  assets.isTrashed.equals(false) &
                  assets.isLocked.equals(false),
            );
      for (final z in await query.get()) {
        out
            .putIfAbsent(z.read(videoeinbettungen.assetId)!, () => [])
            .add(floatsFromEmbeddingBlob(z.read(videoeinbettungen.vector)!));
      }
    }
    return out;
  }

  /// Die Aufnahmen mit Einbettung, die die Suche auch ohne jeden Filter
  /// nicht liefert ([searchAssetIds]): im Papierkorb, gesperrt, der Film
  /// eines Live Photos, ein Stapelmitglied unter seinem Titelbild.
  ///
  /// Für die Inhaltssuche ohne Filter (#645): Sie prüfte jeden Kandidaten
  /// gegen alle sichtbaren Kennungen – bei 200.000 Fotos eine Menge von
  /// 200.000 Texten je Suche. Diese hier ist klein.
  Future<Set<String>> ausserhalbDerSuche() async {
    final mitBild = selectOnly(imageEmbeddings)
      ..addColumns([imageEmbeddings.assetId]);
    final mitVideo = selectOnly(videoeinbettungen, distinct: true)
      ..addColumns([videoeinbettungen.assetId]);
    final query = selectOnly(assets)
      ..addColumns([assets.id])
      ..where(
        (assets.isTrashed.equals(false) &
                    assets.isLocked.equals(false) &
                    _isPrimaryGridEntry(assets))
                .not() &
            (assets.id.isInQuery(mitBild) | assets.id.isInQuery(mitVideo)),
      );
    return {for (final z in await query.get()) z.read(assets.id)!};
  }

  Future<Map<String, Float32List>> allEmbeddings() async {
    final query =
        selectOnly(imageEmbeddings).join([
            innerJoin(assets, assets.id.equalsExp(imageEmbeddings.assetId)),
          ])
          ..addColumns([imageEmbeddings.assetId, imageEmbeddings.vector])
          ..where(
            assets.isTrashed.equals(false) & assets.isLocked.equals(false),
          );
    final out = <String, Float32List>{};
    for (final z in await query.get()) {
      out[z.rawData.read<String>(
        'image_embeddings.asset_id',
      )] = floatsFromEmbeddingBlob(
        z.rawData.read<Uint8List>('image_embeddings.vector'),
      );
    }
    return out;
  }
}
