part of '../database.dart';

/// Aktivitäten.
extension AktivitaetenAbfragen on AppDatabase {
  // ---------------------------------------------------------------
  // Aktivitäten. Dieselbe Bauart wie die Reisen darüber – bis auf die
  // eine Stelle, an der sie sich unterscheiden: `reiseId` darf leer
  // bleiben.

  /// Alle Aktivitäten, jüngste zuerst.
  Future<List<AktivitaetenData>> alleAktivitaeten() =>
      (select(aktivitaeten)..orderBy([(t) => OrderingTerm.desc(t.von)])).get();

  /// Dasselbe als Strom – für Übersichten, die sich selbst nachführen
  /// sollen (Erkunden). Gegenstück zu [watchReisen].
  Stream<List<AktivitaetenData>> watchAktivitaeten() => (select(
    aktivitaeten,
  )..orderBy([(t) => OrderingTerm.desc(t.von)])).watch();

  Future<AktivitaetenData?> aktivitaet(String id) =>
      (select(aktivitaeten)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Die Aktivitäten einer Reise, chronologisch **aufsteigend**.
  ///
  /// Anders als die Liste der Reisen: Innerhalb einer Reise liest man
  /// vorwärts – erster Tag zuerst –, wie die Tageskapitel daneben.
  Future<List<AktivitaetenData>> aktivitaetenDerReise(String reiseId) =>
      (select(aktivitaeten)
            ..where((t) => t.reiseId.equals(reiseId))
            ..orderBy([(t) => OrderingTerm.asc(t.von)]))
          .get();

  /// Aktivitäten, die zu keiner Reise gehören – jüngste zuerst.
  Future<List<AktivitaetenData>> aktivitaetenOhneReise() =>
      (select(aktivitaeten)
            ..where((t) => t.reiseId.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.von)]))
          .get();

  /// Legt eine bestätigte Aktivität samt ihren Aufnahmen an – in einer
  /// Transaktion, aus demselben Grund wie bei [reiseAnlegen].
  Future<void> aktivitaetAnlegen(
    Insertable<AktivitaetenData> neue,
    List<String> assetIds,
  ) => transaction(() async {
    await into(aktivitaeten).insert(neue);
    await batch(
      (b) => b.insertAll(aktivitaetAufnahmen, [
        for (final id in assetIds)
          AktivitaetAufnahmenCompanion.insert(
            aktivitaetId: _textSpalte(neue, 'id'),
            assetId: id,
          ),
      ]),
    );
  });

  Future<void> aktivitaetLoeschen(String id) => transaction(() async {
    await (delete(
      aktivitaetAufnahmen,
    )..where((t) => t.aktivitaetId.equals(id))).go();
    await (delete(aktivitaeten)..where((t) => t.id.equals(id))).go();
  });

  Future<void> aktivitaetAendern(
    String id,
    Insertable<AktivitaetenData> aenderung,
  ) => (update(aktivitaeten)..where((t) => t.id.equals(id))).write(aenderung);

  /// Die Aufnahmen einer Aktivität, chronologisch. Gelöschte und
  /// gesperrte fallen heraus – siehe die Regel über [aufnahmenDerReise].
  Future<List<AssetData>> aufnahmenDerAktivitaet(String aktivitaetId) async {
    final abfrage =
        select(assets).join([
            innerJoin(
              aktivitaetAufnahmen,
              aktivitaetAufnahmen.assetId.equalsExp(assets.id),
            ),
          ])
          ..where(
            aktivitaetAufnahmen.aktivitaetId.equals(aktivitaetId) &
                assets.isTrashed.equals(false) &
                assets.isLocked.equals(false),
          )
          ..orderBy([OrderingTerm.asc(assets.fileCreatedAt)]);
    return [for (final z in await abfrage.get()) z.readTable(assets)];
  }

  /// Wie viele sichtbare Aufnahmen jede Aktivität hat, nach Kennung – wie
  /// [reiseAnzahlen], in einer Abfrage für alle.
  Future<Map<String, int>> aktivitaetAnzahlen() async {
    final n = aktivitaetAufnahmen.assetId.count();
    final q =
        selectOnly(aktivitaetAufnahmen).join([
            innerJoin(assets, assets.id.equalsExp(aktivitaetAufnahmen.assetId)),
          ])
          ..addColumns([aktivitaetAufnahmen.aktivitaetId, n])
          ..where(
            assets.isTrashed.equals(false) & assets.isLocked.equals(false),
          )
          ..groupBy([aktivitaetAufnahmen.aktivitaetId]);
    return {
      for (final z in await q.get())
        z.read(aktivitaetAufnahmen.aktivitaetId)!: z.read(n)!,
    };
  }

  /// Nur die erste Aufnahme – für das Vorschaubild in der Liste. Eigene
  /// Abfrage mit `LIMIT 1`, aus demselben Grund wie
  /// [ersteAufnahmeDerReise].
  Future<AssetData?> ersteAufnahmeDerAktivitaet(String aktivitaetId) async {
    // **CROSS JOIN legt die Reihenfolge fest.** Mit einem gewöhnlichen
    // Join nahm SQLite den Datumsindex über ALLE Aufnahmen und fragte für
    // jede nach, ob sie dazugehört – bis zur ersten, die passte. Für eine
    // Aktivität vom letzten Sommer waren das fast alle 8700 Aufnahmen der
    // Bibliothek, gut 2 ms je Karte. Erst die Zuordnungen, dann die
    // wenigen Aufnahmen dazu: ein Bruchteil davon.
    final zeile = await customSelect(
      'SELECT a.id AS id FROM aktivitaet_aufnahmen x CROSS JOIN assets a '
      'ON a.id = x.asset_id '
      'WHERE x.aktivitaet_id = ? AND a.is_trashed = 0 AND a.is_locked = 0 '
      'ORDER BY a.file_created_at ASC LIMIT 1',
      variables: [Variable.withString(aktivitaetId)],
      readsFrom: {assets, aktivitaetAufnahmen},
    ).getSingleOrNull();
    return zeile == null ? null : assetById(zeile.read<String>('id'));
  }

  /// Die Aufnahmen eines Zeitraums – für eine von Hand angelegte Reise
  /// oder Aktivität.
  ///
  /// **Der Zeitraum ist die ganze Eingabe.** Zugeordnet wird in dieser App
  /// über die Fotos und nicht über den Kalender; wer eine Reise von Hand
  /// anlegt, nennt deshalb ihren Zeitraum, und die Bilder darin kommen
  /// mit. Ein Auswahlraster für einzelne Fotos wäre der zweite Schritt,
  /// nicht der erste.
  ///
  /// [bis] ist einschliessend gemeint: Wer den 14. Juni als letzten Tag
  /// nennt, meint auch das Foto von 23:50 Uhr.
  /// Wie viele Aufnahmen im Zeitraum liegen – als Zahl, nicht als Liste.
  ///
  /// Der Zeitraum-Dialog zeigt beim Verschieben der Daten eine Zahl an.
  /// Er holte dafür bisher die vollen Zeilen und nahm deren `length` –
  /// bei einem weiten Zeitraum die halbe Bibliothek für eine einzige
  /// Ziffer, und das bei jeder Änderung.
  Future<int> zahlImZeitraum(DateTime von, DateTime bis) async {
    final zaehler = assets.id.count();
    final abfrage = selectOnly(assets)
      ..addColumns([zaehler])
      ..where(
        assets.isTrashed.equals(false) &
            assets.isLocked.equals(false) &
            _imZeitraum(assets, von, bis) &
            _isPrimaryGridEntry(assets),
      );
    return (await abfrage.getSingle()).read(zaehler)!;
  }

  /// Dieselbe Menge wie [aufnahmenImZeitraum] als schmale Rasterzeilen.
  Future<List<Rasterzeile>> rasterzeilenImZeitraum(
    DateTime von,
    DateTime bis,
  ) async {
    // Dieselbe Bedingung wie [_imZeitraum], hier als Text.
    final anfang = DateTime(von.year, von.month, von.day);
    final ende = DateTime(bis.year, bis.month, bis.day + 1);
    final anfangUtc = DateTime.utc(von.year, von.month, von.day);
    final endeUtc = DateTime.utc(bis.year, bis.month, bis.day + 1);
    return (await customSelect(
      'SELECT $rasterSpalten FROM assets WHERE $rasterSichtbar '
      'AND coalesce(datum_von,file_created_at) >= ? '
      'AND coalesce(datum_von,file_created_at) < ? '
      'AND ((datum_von IS NULL AND file_created_at >= ? '
      'AND file_created_at < ?) OR (datum_von >= ? AND datum_von < ?)) '
      'ORDER BY coalesce(datum_von,file_created_at) ASC',
      variables: [
        Variable.withDateTime(anfang.isBefore(anfangUtc) ? anfang : anfangUtc),
        Variable.withDateTime(ende.isAfter(endeUtc) ? ende : endeUtc),
        Variable.withDateTime(anfang),
        Variable.withDateTime(ende),
        Variable.withDateTime(anfangUtc),
        Variable.withDateTime(endeUtc),
      ],
      readsFrom: {assets},
    ).get()).map(Rasterzeile.ausZeile).toList();
  }

  /// Ob eine Aufnahme keine Collage dieser App ist – erkannt an ihrem
  /// Namen, den `collageDateiname` (collage.dart) vergibt: „Collage
  /// JJJJ-MM-TT 12345.jpg“. Ein eigenes Merkmal am Asset bräuchte einen
  /// Schemaschritt; der Name steht seit der ersten Collage (#301) so da und
  /// übersteht Sicherung und Wiederherstellung.
  ///
  /// Für den Jahresrückblick (#693): Eine Collage zeigt Fotos, die schon
  /// zählen. Mitgezählt erhöhte jede Fassung die Zahlen des Jahres, und die
  /// Jahrescollage am 31.12. konnte selbst Monatsbestes werden – Kapitel im
  /// Film, Vorschau der Karte, Feld der nächsten Collage.
  Expression<bool> _keineCollage($AssetsTable t) =>
      t.originalFileName.like('Collage ____-__-__ %.jpg').not();

  /// Die Personen, die zwischen [von] und [bis] am häufigsten auf Fotos
  /// sind, mit der Zahl der Aufnahmen – für den Jahresrückblick.
  ///
  /// Gezählt werden Aufnahmen, nicht Gesichter: Wer auf einem Gruppenbild
  /// zweimal erkannt wurde, war trotzdem nur einmal dabei. Gezählt wird,
  /// was die Zeitleiste zeigt ([_inZeitleiste]): Ein archiviertes Foto
  /// zählt so wenig mit wie in den Zahlen des Jahres (#691), eine Collage
  /// ebenso wenig ([_keineCollage]).
  Future<List<({PersonData person, int anzahl})>> personenImZeitraum(
    DateTime von,
    DateTime bis, {
    int hoechstens = 8,
    bool erinnerung = false,
  }) async {
    final anzahl = faces.assetId.count(distinct: true);
    final query =
        selectOnly(
            faces,
          ).join([innerJoin(assets, assets.id.equalsExp(faces.assetId))])
          ..addColumns([faces.personId, anzahl])
          ..where(
            faces.personId.isNotNull() &
                assets.isTrashed.equals(false) &
                assets.isLocked.equals(false) &
                _imZeitraum(assets, von, bis) &
                _inZeitleiste(assets) &
                _keineCollage(assets),
          )
          ..groupBy([faces.personId])
          ..orderBy([OrderingTerm.desc(anzahl)])
          ..limit(hoechstens);
    if (erinnerung) query.where(await erinnerungsBedingung());
    final zeilen = await query.get();
    final ids = [for (final z in zeilen) z.read(faces.personId)!];
    if (ids.isEmpty) return const [];
    final personen = {
      for (final p in await (select(
        people,
      )..where((t) => t.id.isIn(ids))).get())
        p.id: p,
    };
    return [
      for (final z in zeilen)
        if (personen[z.read(faces.personId)] case final p?)
          (person: p, anzahl: z.read(anzahl) ?? 0),
    ];
  }

  /// Mit [erinnerung] nach den Regeln der Erinnerungen: der
  /// Erinnerungsfilter und nichts aus dem Archiv (#304, #691). Ohne – für
  /// Reisen und Aktivitäten – zählt auch Archiviertes.
  Future<List<AssetData>> aufnahmenImZeitraum(
    DateTime von,
    DateTime bis, {
    bool erinnerung = false,
  }) async {
    final filter = erinnerung
        ? await erinnerungsBedingung()
        : const Constant(true);
    return (select(assets)
          ..where(
            (t) =>
                filter &
                t.isTrashed.equals(false) &
                t.isLocked.equals(false) &
                _imZeitraum(t, von, bis) &
                (erinnerung ? _inZeitleiste(t) : _isPrimaryGridEntry(t)),
          )
          ..orderBy([
            (t) => OrderingTerm.asc(coalesce([t.datumVon, t.fileCreatedAt])),
          ]))
        .get();
  }

  /// Dieselbe Menge wie [aufnahmenImZeitraum], aber nur mit den Spalten,
  /// die der Jahresrückblick braucht (#684, #686).
  ///
  /// Die Karte zum Jahresende lädt beim Start der Oberflächen, und der
  /// Vergleich zum Vorjahr braucht ein zweites Jahr: Volle Zeilen wären für
  /// ein Jahr mit einigen tausend Aufnahmen ein Vielfaches an Daten, von
  /// denen hier zehn Spalten zählen. Die Fotos für Auswahl, Film und
  /// Collage holt [assetsByIds] danach einzeln.
  ///
  /// **Was die Zeitleiste zeigt** ([_inZeitleiste]): Archiviertes zählt
  /// nicht mit und kommt in keine Auswahl (#691). Archivieren nimmt ein
  /// Foto aus Zeitleiste und Erinnerungen (#304); ein archivierter Beleg
  /// als Monatsbestes stünde über die Collage sonst wieder in der
  /// Zeitleiste, und die Zahl des Jahres wiche vom Kalender ab
  /// ([assetCountsByYear]).
  ///
  /// **Ohne die Collagen der App** ([_keineCollage], #693): Sie zeigen Fotos,
  /// die schon zählen. Darin – und nur darin – weicht die Zahl vom Kalender
  /// ab, der die Collage in der Zeitleiste zeigt.
  Future<List<Jahresaufnahme>> jahresaufnahmenImZeitraum(
    DateTime von,
    DateTime bis, {
    bool erinnerung = false,
  }) async {
    final filter = erinnerung
        ? await erinnerungsBedingung()
        : const Constant(true);
    final a = assets;
    final abfrage = selectOnly(a)
      ..addColumns([
        a.id,
        a.type,
        a.isFavorite,
        a.rating,
        a.sharpnessScore,
        a.locationCountry,
        a.locationCity,
        a.datumGeschaetzt,
        a.datumGenauigkeit,
        a.fileCreatedAt,
        a.datumVon,
      ])
      ..where(
        filter &
            a.isTrashed.equals(false) &
            a.isLocked.equals(false) &
            _imZeitraum(a, von, bis) &
            _inZeitleiste(a) &
            _keineCollage(a),
      );
    return [
      for (final z in await abfrage.get())
        _jahresaufnahme(
          id: z.read(a.id)!,
          type: z.read(a.type)!,
          favorit: z.read(a.isFavorite) ?? false,
          bewertung: z.read(a.rating) ?? 0,
          schaerfe: z.read(a.sharpnessScore),
          land: z.read(a.locationCountry),
          ort: z.read(a.locationCity),
          geschaetzt: z.read(a.datumGeschaetzt) ?? false,
          genauigkeit: z.read(a.datumGenauigkeit),
          dateidatum: z.read(a.fileCreatedAt)!,
          datumVon: z.read(a.datumVon),
        ),
    ];
  }

  static Jahresaufnahme _jahresaufnahme({
    required String id,
    required String type,
    required bool favorit,
    required int bewertung,
    required double? schaerfe,
    required String? land,
    required String? ort,
    required bool geschaetzt,
    required String? genauigkeit,
    required DateTime dateidatum,
    required DateTime? datumVon,
  }) => (
    id: id,
    // Wie die Zeitleiste: datiert nach der Datierung (#481), wie
    // [AssetData.anzeigeDatum].
    wann: datumVon == null ? dateidatum : kalenderAnker(datumVon),
    video: type == 'VIDEO',
    favorit: favorit,
    bewertung: bewertung,
    schaerfe: schaerfe,
    land: land,
    ort: ort,
    datumGeraten: geschaetzt,
    monatOffen: const {'jahr', 'zeitraum'}.contains(genauigkeit),
    tagOffen: const {'monat', 'jahr', 'zeitraum'}.contains(genauigkeit),
  );

  /// Die Länder und Orte aller Aufnahmen vor dem Jahr [jahr] – für „zum
  /// ersten Mal in …“ im Jahresrückblick (#686).
  ///
  /// Ohne Erinnerungsfilter und mit geratenen Daten: Hier geht es nur
  /// darum, eine Behauptung *nicht* aufzustellen. Wer Italien 2019 aus den
  /// Rückblicken ausgenommen hat, war trotzdem schon dort. Gesperrte und
  /// gelöschte Aufnahmen zählen nicht, wie überall im Rückblick.
  Future<({Set<String> laender, Set<Ortsangabe> orte})> orteVorJahr(
    int jahr,
  ) async {
    final a = assets;
    final abfrage = selectOnly(a, distinct: true)
      ..addColumns([a.locationCountry, a.locationCity])
      ..where(
        a.isTrashed.equals(false) &
            a.isLocked.equals(false) &
            (a.locationCountry.isNotNull() | a.locationCity.isNotNull()) &
            ((a.datumVon.isNull() &
                    a.fileCreatedAt.isSmallerThanValue(DateTime(jahr))) |
                a.datumVon.isSmallerThanValue(DateTime.utc(jahr))),
      );
    final laender = <String>{};
    final orte = <Ortsangabe>{};
    for (final z in await abfrage.get()) {
      final land = switch (z.read(a.locationCountry)) {
        final l? when l.isNotEmpty => l,
        _ => null,
      };
      if (land != null) laender.add(land);
      if (z.read(a.locationCity) case final ort? when ort.isNotEmpty) {
        orte.add((land: land, ort: ort));
      }
    }
    return (laender: laender, orte: orte);
  }

  Future<Set<String>> zugeordneteAktivitaetsAufnahmen() async => {
    for (final z in await select(aktivitaetAufnahmen).get()) z.assetId,
  };

  /// Die Kennungen, die WIRKLICH zu dieser Aktivität gespeichert sind.
  ///
  /// **Warum das nicht dasselbe ist wie [aufnahmenDerAktivitaet].** Jene
  /// Abfrage liefert, was sich *zeigen* lässt: Aufnahmen im Papierkorb
  /// und gesperrte bleiben draussen. Wer aus ihrem Ergebnis die
  /// Ausgangsmenge für den Auswahlbildschirm baut, hat die
  /// verschwiegenen Zuordnungen schon verloren – und weil dort beim
  /// Sichern die Tabelle geleert und neu geschrieben wird
  /// ([setzeAufnahmenDerAktivitaet]), verschwinden sie endgültig, ohne
  /// dass jemand etwas angetippt hätte.
  ///
  /// Für „was gehört dazu" ist deshalb diese Abfrage die richtige und
  /// jene die falsche. Sie liest die Zuordnungstabelle selbst und
  /// verbindet sich mit nichts.
  Future<Set<String>> zuordnungenDerAktivitaet(String aktivitaetId) async => {
    for (final z in await (select(
      aktivitaetAufnahmen,
    )..where((t) => t.aktivitaetId.equals(aktivitaetId))).get())
      z.assetId,
  };

  /// Wie [zuordnungenDerAktivitaet], nur eine Tabelle weiter.
  Future<Set<String>> zuordnungenDerReise(String reiseId) async => {
    for (final z in await (select(
      reiseAufnahmen,
    )..where((t) => t.reiseId.equals(reiseId))).get())
      z.assetId,
  };

  /// Die selbst eingetragenen Arten: was in der Spalte steht und keine
  /// mitgelieferte Art ist.
  ///
  /// **Abgeleitet und nicht in einer eigenen Tabelle.** Eine Art
  /// existiert, solange eine Aktivität sie trägt – so kann keine Liste
  /// mit Namen volllaufen, die niemand mehr benutzt, und es braucht
  /// weder einen Schemaschritt noch ein Aufräumen. Der Preis: Wer die
  /// letzte Aktivität einer eigenen Art umträgt, verliert den Namen aus
  /// der Auswahl. Er steht danach genau so wieder da, wie er
  /// hineingekommen ist – als Eingabe.
  Future<List<String>> eigeneAktivitaetsarten() async {
    final zeilen = await customSelect(
      'SELECT DISTINCT art FROM aktivitaeten ORDER BY art',
      readsFrom: {aktivitaeten},
    ).get();
    return [
      for (final z in zeilen)
        if (!istBekannteArt(z.read<String>('art'))) z.read<String>('art'),
    ];
  }

  /// Setzt die Aufnahmen einer Aktivität auf genau [assetIds].
  ///
  /// **Setzen und nicht einzeln hinzufügen/entfernen.** Der Bildschirm
  /// zeigt eine Auswahl und gibt eine Auswahl zurück; die Unterschiede
  /// dazwischen sind Sache dieser Zeile und nicht die des Aufrufers.
  /// Zwei getrennte Aufrufe wären ausserdem zwei Gelegenheiten, dass
  /// dazwischen etwas schiefgeht.
  ///
  /// Führt danach den Zeitraum nach: `von`/`bis` sind aus den Aufnahmen
  /// abgeleitet und trotzdem gespeichert (damit die Liste sortieren kann,
  /// ohne für jede Zeile ihre Aufnahmen nachzuschlagen) – ohne diese
  /// Zeile stünde nach dem Bearbeiten ein Zeitraum da, den keine
  /// Aufnahme mehr belegt.
  Future<void> setzeAufnahmenDerAktivitaet(
    String aktivitaetId,
    Set<String> assetIds,
  ) => transaction(() async {
    await (delete(
      aktivitaetAufnahmen,
    )..where((t) => t.aktivitaetId.equals(aktivitaetId))).go();
    await batch(
      (b) => b.insertAll(aktivitaetAufnahmen, [
        for (final id in assetIds)
          AktivitaetAufnahmenCompanion.insert(
            aktivitaetId: aktivitaetId,
            assetId: id,
          ),
      ]),
    );
    final zeitraum = await _zeitraumVon(assetIds);
    if (zeitraum != null) {
      await (update(
        aktivitaeten,
      )..where((t) => t.id.equals(aktivitaetId))).write(
        AktivitaetenCompanion(
          von: Value(zeitraum.von),
          bis: Value(zeitraum.bis),
        ),
      );
    }
  });

  /// Setzt die Aufnahmen einer Reise auf genau [assetIds] – wie
  /// [setzeAufnahmenDerAktivitaet], nur eine Tabelle weiter.
  Future<void> setzeAufnahmenDerReise(String reiseId, Set<String> assetIds) =>
      transaction(() async {
        await (delete(
          reiseAufnahmen,
        )..where((t) => t.reiseId.equals(reiseId))).go();
        await batch(
          (b) => b.insertAll(reiseAufnahmen, [
            for (final id in assetIds)
              ReiseAufnahmenCompanion.insert(reiseId: reiseId, assetId: id),
          ]),
        );
        final zeitraum = await _zeitraumVon(assetIds);
        if (zeitraum != null) {
          await (update(reisen)..where((t) => t.id.equals(reiseId))).write(
            ReisenCompanion(von: Value(zeitraum.von), bis: Value(zeitraum.bis)),
          );
        }
      });

  /// Erste und letzte Aufnahmezeit einer Menge – `null` bei einer leeren
  /// Menge.
  ///
  /// Dann bleibt der bisherige Zeitraum stehen: Eine Reise ohne Bilder
  /// hat keinen belegten Zeitraum, und „1970" wäre eine Behauptung. Sie
  /// steht dann eben mit ihrem alten Datum in der Liste, bis wieder etwas
  /// darin liegt.
  Future<({DateTime von, DateTime bis})?> _zeitraumVon(
    Set<String> assetIds,
  ) async {
    if (assetIds.isEmpty) return null;
    final zeiten =
        await (select(assets)
              ..where((t) => t.id.isIn(assetIds))
              ..orderBy([(t) => OrderingTerm.asc(t.fileCreatedAt)]))
            .get();
    if (zeiten.isEmpty) return null;
    return (von: zeiten.first.fileCreatedAt, bis: zeiten.last.fileCreatedAt);
  }

  /// Welche Aufnahme zu welcher Reise gehört – für die Zuordnung einer
  /// Aktivität (siehe `reiseFuerAktivitaet`).
  /// Wie viele Aufnahmen je Reise – eine Abfrage für alle.
  ///
  /// Als Zahl und nicht als Liste: Gebraucht wird sie dort, wo man
  /// entscheidet, welche Reisen zusammengehören, und dafür genügt die
  /// Ziffer. (Siehe die Papierkorb-Kennzahl der Runde vom 31.08.: Zwei
  /// Stellen zogen 618 volle Zeilen, um deren Länge zu zeigen.)
  Future<Map<String, int>> aufnahmenzahlJeReise() async {
    final zeilen = await customSelect(
      'SELECT reise_id, count(*) AS n FROM reise_aufnahmen GROUP BY reise_id',
      readsFrom: {reiseAufnahmen},
    ).get();
    return {
      for (final z in zeilen) z.read<String>('reise_id'): z.read<int>('n'),
    };
  }

  /// Setzt die Art einer Reise (siehe [Reiseart]).
  Future<void> setzeReiseart(String id, String art) => (update(
    reisen,
  )..where((t) => t.id.equals(id))).write(ReisenCompanion(art: Value(art)));

  Future<Map<String, String>> reiseJeAufnahme() async => {
    for (final z in await select(reiseAufnahmen).get()) z.assetId: z.reiseId,
  };
}
