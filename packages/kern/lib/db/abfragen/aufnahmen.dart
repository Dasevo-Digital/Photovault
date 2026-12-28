part of '../database.dart';

/// Aufnahmen, Zeitleiste und die Datenströme, die einen Schwall aushalten.
extension AufnahmenAbfragen on AppDatabase {
  Expression<bool> _kalenderjahr(Assets t, int jahr) =>
      _imZeitraum(t, DateTime(jahr), DateTime(jahr, 12, 31));

  /// Ob eine Aufnahme zwischen den Kalendertagen [von] und [bis] (beide
  /// eingeschlossen) entstand: ohne Datierung nach der Ortszeit von
  /// `file_created_at`, mit Datierung nach ihrem Anfang `datum_von`, einem
  /// Kalendertag in UTC. So ordnen Zeitleiste, Kalender und Statistik die
  /// Aufnahme ein; Jahresrückblick, Reisen und Aktivitäten zählten einen
  /// auf 1985 datierten Scan dagegen im Jahr seines Dateidatums (#481).
  Expression<bool> _imZeitraum(Assets t, DateTime von, DateTime bis) {
    final anfang = DateTime(von.year, von.month, von.day);
    final ende = DateTime(bis.year, bis.month, bis.day + 1);
    final anfangUtc = DateTime.utc(von.year, von.month, von.day);
    final endeUtc = DateTime.utc(bis.year, bis.month, bis.day + 1);
    return _kalendergrenze(t, [anfang, anfangUtc], [ende, endeUtc]) &
        ((t.datumVon.isNull() &
                t.fileCreatedAt.isBiggerOrEqualValue(anfang) &
                t.fileCreatedAt.isSmallerThanValue(ende)) |
            (t.datumVon.isBiggerOrEqualValue(anfangUtc) &
                t.datumVon.isSmallerThanValue(endeUtc)));
  }

  Expression<bool> _kalendermonat(Assets t, int jahr, int monat) {
    if (monat == 0) {
      return _kalenderjahr(t, jahr) &
          t.datumGenauigkeit.isIn(['jahr', 'zeitraum']);
    }
    return _kalendergrenze(
          t,
          [DateTime(jahr, monat), DateTime.utc(jahr, monat)],
          [DateTime(jahr, monat + 1), DateTime.utc(jahr, monat + 1)],
        ) &
        ((t.datumVon.isNull() &
                t.fileCreatedAt.isBiggerOrEqualValue(DateTime(jahr, monat)) &
                t.fileCreatedAt.isSmallerThanValue(DateTime(jahr, monat + 1))) |
            (t.datumVon.isBiggerOrEqualValue(DateTime.utc(jahr, monat)) &
                t.datumVon.isSmallerThanValue(DateTime.utc(jahr, monat + 1)) &
                t.datumGenauigkeit.isNotIn(['jahr', 'zeitraum'])));
  }

  /// Eine grobe Grenze auf `coalesce(datum_von, file_created_at)`, die
  /// Spalte von `idx_assets_kalender`: vom früheren der beiden Anfänge
  /// (Ortszeit und UTC) bis zum späteren der beiden Enden.
  ///
  /// Die genaue Bedingung ist ein ODER über zwei Spalten – Ortszeit für
  /// `file_created_at`, UTC für `datum_von` –, und die liess sich nicht als
  /// Bereich im Index suchen: Seit der Datierung lief jedes Titelbild eines
  /// älteren Jahres fast den ganzen Index samt Zeilenzugriffen ab. Die
  /// Grenze trifft eine Obermenge; das ODER bleibt als Restfilter.
  Expression<bool> _kalendergrenze(
    Assets t,
    List<DateTime> anfaenge,
    List<DateTime> enden,
  ) {
    final datum = coalesce([t.datumVon, t.fileCreatedAt]);
    final von = anfaenge.reduce((a, b) => a.isBefore(b) ? a : b);
    final bis = enden.reduce((a, b) => a.isAfter(b) ? a : b);
    return datum.isBiggerOrEqualValue(von) & datum.isSmallerThanValue(bis);
  }

  Future<AssetData?> assetById(String id) =>
      (select(assets)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Prüft anhand der Prüfsumme, ob eine Datei bereits importiert wurde
  /// (Duplikaterkennung beim Import).
  Future<bool> checksumExists(String checksum) async {
    final row = await (select(
      assets,
    )..where((t) => t.checksum.equals(checksum))).getSingleOrNull();
    return row != null;
  }

  /// Ob eine Aufnahme mit genau [bytes] Bytes in der Bibliothek liegt –
  /// oder eine, deren Grösse nicht bekannt ist (0, aus der Zeit vor der
  /// Spalte). Nur wenn ja, kann eine Datei dieser Grösse eine Dublette
  /// sein; der Import hasht sie dann vor dem Kopieren (#536).
  ///
  /// Die beiden `IN (0, 1)` schränken nichts ein, öffnen aber den Index
  /// der Reihenfolge nach Grösse (`idx_assets_sortierung_groesse`), der mit
  /// diesen Spalten beginnt: acht Sprünge statt eines Durchlaufs.
  Future<bool> groesseVorhanden(int bytes) async => (await customSelect(
    'SELECT 1 FROM assets WHERE is_trashed IN (0, 1) '
    'AND is_locked IN (0, 1) AND file_size_bytes IN (?, 0) LIMIT 1',
    variables: [Variable<int>(bytes)],
    readsFrom: {assets},
  ).get()).isNotEmpty;

  /// "Eigenständig sichtbar" in Timeline/Kalender/Karte/Alben/Suche & Co.:
  /// weder das Video-Gegenstück eines Live-Photo-Paares (bleibt nur über das
  /// verknüpfte Foto sichtbar, siehe LivePhotoView) noch ein
  /// nicht-Titelbild-Mitglied eines Serien-Stapels (siehe createStack) –
  /// exakt dasselbe OR-Muster wie beim Live-Photo-Verstecken, nur einmal
  /// formuliert statt an jeder der rund ein Dutzend Fundstellen wiederholt.
  Expression<bool> _isPrimaryGridEntry($AssetsTable t) =>
      (t.type.equals('IMAGE') | t.linkedAssetId.isNull()) &
      (t.stackId.isNull() | t.isStackCover.equals(true));

  /// [_isPrimaryGridEntry] ohne das Archiv – für Zeitleiste, Monate, Jahre
  /// und Erinnerungen (#304), wie [zeitleisteSichtbar].
  Expression<bool> _inZeitleiste($AssetsTable t) =>
      _isPrimaryGridEntry(t) & t.isArchived.equals(false);

  /// Ein Datenstrom auf [bauen], der bei einem **Schwall** von Änderungen
  /// nicht jede einzelne nachrechnet.
  ///
  /// **Warum es das braucht.** Drift lässt eine `watch`-Abfrage bei jeder
  /// Änderung an einer beteiligten Tabelle neu laufen. Das ist richtig,
  /// solange Änderungen einzeln kommen — die Hintergrundaufgaben schreiben
  /// aber Zeile für Zeile, tausendfach hintereinander. An der gewachsenen
  /// Bibliothek gemessen, 200 einzelne Schreibvorgänge:
  ///
  /// ```
  /// ohne offene Zeitleiste                    0,5 s
  /// Zeitleiste offen, Ladefenster 600         3,7 s
  /// Zeitleiste offen, ganze Bibliothek       41,9 s
  /// ```
  ///
  /// Über 8000 Aufnahmen wären das aus einer halben Minute Schreibarbeit
  /// fast eine halbe Stunde — und die fällt im selben Faden an, in dem
  /// gezeichnet wird. Was da so teuer ist, sind nicht die Schreibvorgänge,
  /// sondern die 101 Neudurchläufe, die sie auslösen.
  ///
  /// **Die erste Antwort kommt trotzdem sofort.** Gedrosselt wird nur, was
  /// innerhalb von [drosselfenster] auf einen frischen Durchlauf folgt. Ein
  /// einzelner Handgriff — ein Herz gesetzt, ein Foto in den Papierkorb —
  /// wirkt also unverändert augenblicklich; erst der zweite Schreibvorgang
  /// in derselben Zehntelsekunde wartet. Eine Drosselung, die auch den
  /// ersten verzögerte, wäre an jeder einzelnen Stelle der Oberfläche zu
  /// spüren und hier nirgends nötig.
  Stream<List<D>> _gedrosselt<D>(
    Selectable<D> Function() bauen,
    TableUpdateQuery worauf, {
    Duration fenster = AppDatabase.drosselfenster,
  }) {
    late StreamController<List<D>> regler;
    StreamSubscription<void>? horcher;
    Timer? nachzuegler;
    var laeuft = false;
    var nochmal = false;
    DateTime? zuletzt;

    Future<void> frage() async {
      // Läuft schon eine Abfrage, wird die nächste einmal nachgeholt – aber
      // nur einmal. Ohne diese Klammer stapelten sich bei langsamen
      // Abfragen die Durchläufe genau dann, wenn es ohnehin eng ist.
      if (laeuft) {
        nochmal = true;
        return;
      }
      laeuft = true;
      zuletzt = DateTime.now();
      try {
        final zeilen = await bauen().get();
        if (!regler.isClosed) regler.add(zeilen);
      } catch (e, spur) {
        if (!regler.isClosed) regler.addError(e, spur);
      } finally {
        laeuft = false;
        if (nochmal) {
          nochmal = false;
          unawaited(frage());
        }
      }
    }

    void gemeldet() {
      // Ein Nachzügler ist schon bestellt – der holt alles mit ab.
      if (nachzuegler != null) return;
      final seit = zuletzt == null
          ? fenster
          : DateTime.now().difference(zuletzt!);
      if (seit >= fenster) {
        unawaited(frage());
      } else {
        nachzuegler = Timer(fenster - seit, () {
          nachzuegler = null;
          unawaited(frage());
        });
      }
    }

    regler = StreamController<List<D>>.broadcast(
      onListen: () {
        unawaited(frage());
        horcher = tableUpdates(worauf).listen((_) => gemeldet());
      },
      onCancel: () {
        nachzuegler?.cancel();
        nachzuegler = null;
        unawaited(horcher?.cancel());
        horcher = null;
      },
    );
    return regler.stream;
  }

  /// [limit] begrenzt auf die neuesten [limit] Fotos/Videos (per
  /// `idx_assets_sichtbar` indexgestützt, also auch bei sehr
  /// großen Bibliotheken ein günstiger Index-Walk statt eines vollständigen
  /// Tabellen-Scans). Ohne [limit] wird – wie bisher – die komplette
  /// Zeitleiste geliefert; TimelineScreen nutzt [limit] für ein wachsendes
  /// Ladefenster (siehe dort), damit weder bei jeder Mutation noch beim
  /// ersten Öffnen zwingend die GESAMTE Bibliothek aus der DB geladen und in
  /// Dart neu gruppiert werden muss.
  ///
  /// Die Favoriten zeigen auch, was im Archiv liegt; mit [archiv] nur das
  /// Archiv. Sonst ist es die Zeitleiste, und in der fehlt das Archiv.
  Stream<List<AssetData>> watchTimeline({
    bool favoritesOnly = false,
    bool archiv = false,
    bool ohneEmpfangene = false,
    int? limit,
    Rastersortierung sortierung = rastersortierungVorgabe,
  }) {
    final query = select(assets)
      ..where(
        (t) =>
            t.isTrashed.equals(false) &
            t.isLocked.equals(false) &
            _isPrimaryGridEntry(t),
      );
    if (archiv) {
      query.where((t) => t.isArchived.equals(true));
    } else if (favoritesOnly) {
      query.where((t) => t.isFavorite.equals(true));
    } else {
      query.where((t) => t.isArchived.equals(false));
      // Wie in [watchRasterzeilen] (#722).
      if (ohneEmpfangene) {
        query.where((_) => CustomExpression<bool>('NOT ${empfangenSql()}'));
      }
    }
    query.orderBy(_sortierterme(sortierung));
    if (limit != null) {
      query.limit(limit);
    }
    return _gedrosselt(() => query, TableUpdateQuery.onTable(assets));
  }

  /// [sortierungSql] als Abfragebauer-Fassung – fuer die Abfragen, die
  /// nicht als rohes SQL dastehen.
  ///
  /// Zwei Fassungen derselben Reihenfolge sind zwei Regeln, die
  /// auseinanderlaufen koennen; `sortierung_test.dart` haelt sie
  /// zusammen, indem es die erzeugte Abfrage gegen [sortierungSql]
  /// stellt.
  List<OrderingTerm Function($AssetsTable)> _sortierterme(Rastersortierung s) =>
      switch (s) {
        Rastersortierung.aufnahmeNeu => [
          (t) => OrderingTerm.desc(coalesce([t.datumVon, t.fileCreatedAt])),
        ],
        Rastersortierung.aufnahmeAlt => [
          (t) => OrderingTerm.asc(coalesce([t.datumVon, t.fileCreatedAt])),
        ],
        Rastersortierung.importNeu => [
          (t) => OrderingTerm.desc(t.importedAt),
          (t) => OrderingTerm.desc(coalesce([t.datumVon, t.fileCreatedAt])),
        ],
        Rastersortierung.name => [
          (t) => OrderingTerm.asc(t.originalFileName.collate(Collate.noCase)),
          (t) => OrderingTerm.desc(coalesce([t.datumVon, t.fileCreatedAt])),
        ],
        Rastersortierung.bewertung => [
          (t) => OrderingTerm.desc(t.rating),
          (t) => OrderingTerm.desc(coalesce([t.datumVon, t.fileCreatedAt])),
        ],
        Rastersortierung.groesse => [
          (t) => OrderingTerm.desc(t.fileSizeBytes),
          (t) => OrderingTerm.desc(coalesce([t.datumVon, t.fileCreatedAt])),
        ],
      };

  /// Dieselbe Auswahl wie [watchTimeline], aber **nur die Spalten, die
  /// ein Raster anfasst** – siehe [Rasterzeile] für die Messung.
  ///
  /// Als rohes SQL und nicht über den Abfragebauer: Der liefert immer
  /// die ganze Zeile samt Abbildung auf `AssetData`, und genau die
  /// beiden Posten sollen hier wegfallen. `readsFrom` sorgt dafür, dass
  /// der Strom trotzdem meldet, wenn sich an `assets` etwas ändert.
  ///
  /// [ohneEmpfangene] blendet in der Zeitleiste aus, was nicht aus einer
  /// Kamera kommt (#722, siehe `empfangenSql`) – nicht im Archiv und nicht
  /// unter den Favoriten, die man ausdrücklich aufschlägt.
  Stream<List<Rasterzeile>> watchRasterzeilen({
    bool favoritesOnly = false,
    bool archiv = false,
    bool ohneEmpfangene = false,
    int? limit,
    Rastersortierung sortierung = rastersortierungVorgabe,
  }) {
    final wo = StringBuffer(
      archiv || favoritesOnly ? rasterSichtbar : zeitleisteSichtbar,
    );
    if (archiv) {
      wo.write(' AND is_archived = 1');
    } else if (favoritesOnly) {
      wo.write(' AND is_favorite = 1');
    } else if (ohneEmpfangene) {
      wo.write(' AND NOT ${empfangenSql()}');
    }
    final grenze = limit == null ? '' : ' LIMIT $limit';
    return _gedrosselt(
      () => customSelect(
        'SELECT $rasterSpalten FROM assets WHERE $wo '
        'ORDER BY ${sortierungSql(sortierung)}$grenze',
        readsFrom: {assets},
      ).map(Rasterzeile.ausZeile),
      TableUpdateQuery.onTable(assets),
    );
  }

  /// Welche von [ids] die Zeitleiste ohne Empfangenes ausblendet (#722,
  /// siehe `empfangenSql`) – damit eine Auswahl keine Fotos behält, die
  /// gerade niemand sieht.
  Future<Set<String>> empfangeneUnter(Iterable<String> ids) async {
    final ergebnis = <String>{};
    for (final stueck in inStuecken(ids)) {
      final zeilen =
          await (selectOnly(assets)
                ..addColumns([assets.id])
                ..where(
                  assets.id.isIn(stueck) &
                      CustomExpression<bool>(empfangenSql()),
                ))
              .get();
      ergebnis.addAll([for (final z in zeilen) z.read(assets.id)!]);
    }
    return ergebnis;
  }

  /// Dieselbe Liste wie [watchTimeline], aber einmalig statt als Strom.
  ///
  /// Für Ansichten, die eine Auswahl treffen und danach fertig sind
  /// (siehe `AufnahmenWaehlenScreen`). Ein Strom wäre dort nicht nur
  /// unnötig, sondern lästig: Er hinterlässt beim Abbauen einen
  /// Zeitgeber, und die Liste unter der Hand zu ändern, während jemand
  /// Häkchen setzt, wäre ohnehin das Gegenteil von hilfreich.
  /// Dieselbe Menge wie [alleAufnahmen], aber als schmale Rasterzeilen.
  ///
  /// Der Fotowähler zeigt ein Raster und wandelt jede Zeile ohnehin in
  /// eine [Rasterzeile] um – die 56 Spalten davor waren an dieser
  /// Bibliothek 80 ms, die 20 gebrauchten sind 30.
  Future<List<Rasterzeile>> alleRasterzeilen() async => (await customSelect(
    'SELECT $rasterSpalten FROM assets WHERE $rasterSichtbar '
    'ORDER BY coalesce(datum_von,file_created_at) DESC',
    readsFrom: {assets},
  ).get()).map(Rasterzeile.ausZeile).toList();

  Future<List<AssetData>> alleAufnahmen() =>
      (select(assets)
            ..where(
              (t) =>
                  t.isTrashed.equals(false) &
                  t.isLocked.equals(false) &
                  _isPrimaryGridEntry(t),
            )
            ..orderBy([
              (t) => OrderingTerm.desc(coalesce([t.datumVon, t.fileCreatedAt])),
            ]))
          .get();

  /// Fotos/Videos genau eines Kalenderjahres – im Gegensatz zu
  /// `watchTimeline()` + Dart-seitigem Filtern (früheres Verhalten von
  /// YearDetailScreen) direkt als indexgestützte SQL-Bereichsabfrage, die bei
  /// großen Bibliotheken nicht erst alle anderen Jahre mitladen muss.
  Stream<List<AssetData>> watchTimelineForYear(int year) {
    final abfrage = select(assets)
      ..where(
        (t) =>
            t.isTrashed.equals(false) &
            t.isLocked.equals(false) &
            _inZeitleiste(t) &
            _kalenderjahr(t, year),
      )
      ..orderBy([
        (t) => OrderingTerm.desc(coalesce([t.datumVon, t.fileCreatedAt])),
      ]);
    return _gedrosselt(() => abfrage, TableUpdateQuery.onTable(assets));
  }

  /// Anzahl Fotos/Videos pro Kalenderjahr für die Jahresübersicht
  /// (CalendarScreen) – eine einzelne aggregierte SQL-Abfrage statt (wie
  /// zuvor) die komplette Zeitleiste zu laden und in Dart pro Jahr zu
  /// zählen. `strftime('%Y', ...)` arbeitet auf demselben, bereits über
  /// `idx_assets_sichtbar` indexierten Filter. Gezählt wird
  /// nach Ortszeit, siehe [_jahrAusdruck].
  Stream<Map<int, int>> watchAssetCountsByYear() =>
      _jahresabfrage().watch().map(_jahreszahlen);

  /// Dasselbe einmal statt fortlaufend – für die Statistik, die ohnehin
  /// nur auf Anfrage rechnet. (Ein `.first` auf dem Strom hielte in einem
  /// Widget-Test die Uhr an.)
  Future<Map<int, int>> assetCountsByYear() =>
      _jahresabfrage().get().then(_jahreszahlen);

  /// Jahr und Monat einer Aufnahme **in Ortszeit** – so, wie die
  /// Zeitleiste sie mit `toLocal()` bildet und [watchTimelineForYear] sie
  /// mit `DateTime(jahr)` abgrenzt.
  ///
  /// Ohne `'localtime'` rechnete `strftime` in UTC: In Mitteleuropa zählte
  /// ein Foto vom 1. Januar um 00:30 zum Vorjahr, westlich von Greenwich
  /// eines vom 31. Dezember um 23:30 zum Folgejahr. Gespeichert ist ein
  /// echter Zeitpunkt (EXIF-Zeiten als Ortszeit des importierenden
  /// Rechners gelesen, siehe docs/releases/v2.6.0.md), und SQLite und Dart
  /// fragen dafür dieselbe Zeitzone des Prozesses ab. Auf dem Server ist
  /// das dessen Zone – dieselbe, in der er `aufgenommen` ohne Versatz an
  /// Browser und Handy schickt, die dort die Tage der Zeitleiste daraus
  /// bilden.
  ///
  /// **Vor 1970 rechnet Dart.** Dort setzt SQLite ein Ersatzjahr ein
  /// (2000 + Jahr % 4) und übersieht die damalige Sommerzeit. Gegen
  /// `toLocal()` geprüft, jede Viertelstunde drei Stunden vor bis drei
  /// nach jeder Monatsgrenze 1900–2037 (Europe/Berlin, 41.400 Zeitpunkte):
  /// ab 1970 keine Abweichung, davor 1660 – eine Stunde an den
  /// Sommermonaten, und am 1. Januar 1941 und 1942, als die Sommerzeit
  /// den Winter durchlief, fiel Mitternacht ins Vorjahr. Diese Zeilen
  /// gruppiert die Abfrage deshalb nach ihrem Zeitstempel ([_vor1970]),
  /// und erst [_ortszeitZaehlung] ordnet sie zu. Alte Aufnahmen sind
  /// wenige, verschiedene Zeitstempel davon noch weniger.
  ///
  /// 'unixepoch' ist zwingend nötig: drift speichert DateTimeColumn
  /// standardmäßig als Unix-Timestamp (Sekunden) statt als ISO8601-Text –
  /// ohne den Modifier interpretiert SQLites strftime() die rohe Zahl als
  /// Julianisches Datum statt als Unix-Zeit und liefert NULL zurück.
  static const _jahrAusdruck = CustomExpression<String>(
    "CASE WHEN datum_von IS NOT NULL THEN strftime('%Y', datum_von, 'unixepoch') WHEN file_created_at >= 0 THEN "
    "strftime('%Y', file_created_at, 'unixepoch', 'localtime') END",
  );

  /// Wie [_jahrAusdruck], nur der Monat (`01`..`12`).
  static const _monatAusdruck = CustomExpression<String>(
    "CASE WHEN datum_von IS NOT NULL THEN CASE WHEN datum_genauigkeit IN ('jahr','zeitraum') THEN '00' ELSE strftime('%m', datum_von, 'unixepoch') END WHEN file_created_at >= 0 THEN "
    "strftime('%m', file_created_at, 'unixepoch', 'localtime') END",
  );

  /// Der Zeitstempel einer Aufnahme vor 1970, sonst `NULL` – siehe
  /// [_jahrAusdruck].
  static const _vor1970 = CustomExpression<int>(
    'CASE WHEN datum_von IS NULL AND file_created_at < 0 THEN file_created_at END',
  );

  /// Zählungen je Jahr oder Monat aus einer Abfrage, die nach [teil] und
  /// [_vor1970] gruppiert: die Zeilen ab 1970 tragen ihren Schlüssel aus
  /// SQL, die davor bekommen ihn von [ausDart].
  Map<int, int> _ortszeitZaehlung(
    List<TypedResult> zeilen,
    CustomExpression<String> teil,
    int Function(DateTime ortszeit) ausDart,
  ) {
    final zahlen = <int, int>{};
    for (final z in zeilen) {
      final text = z.read(teil);
      final schluessel = text != null
          ? int.parse(text)
          : ausDart(
              DateTime.fromMillisecondsSinceEpoch(z.read(_vor1970)! * 1000),
            );
      zahlen[schluessel] =
          (zahlen[schluessel] ?? 0) + z.read(assets.id.count())!;
    }
    return zahlen;
  }

  JoinedSelectStatement<HasResultSet, dynamic> _jahresabfrage() =>
      selectOnly(assets)
        ..addColumns([_jahrAusdruck, _vor1970, assets.id.count()])
        ..where(
          assets.isTrashed.equals(false) &
              assets.isLocked.equals(false) &
              _inZeitleiste(assets),
        )
        ..groupBy([_jahrAusdruck, _vor1970]);

  Map<int, int> _jahreszahlen(List<TypedResult> zeilen) =>
      _ortszeitZaehlung(zeilen, _jahrAusdruck, (d) => d.year);

  Future<int> _countWhere(Expression<bool> predicate) async {
    final countExpr = assets.id.count();
    final query = selectOnly(assets)
      ..addColumns([countExpr])
      ..where(predicate);
    final row = await query.getSingle();
    return row.read<int>(countExpr) ?? 0;
  }

  /// Gebündelte Kennzahlen für die Analyseseite (StatisticsScreen) – bewusst
  /// eine einzelne Momentaufnahme (`Future`, kein `Stream`) statt mehrerer
  /// reaktiver Einzel-Queries: die Seite selbst nutzt Pull-to-Refresh statt
  /// Live-Aktualisierung, da bei einer großen Bibliothek sonst nach jeder
  /// Mutation (z.B. Favorit toggeln) sämtliche Aggregate neu berechnet
  /// würden, obwohl sich für die Analyseseite selbst nichts geändert hat.
  Future<LibraryStats> loadLibraryStats() async {
    // Dieselbe Definition von "sichtbares Medium" wie in watchTimeline() &
    // Co.: nicht im Papierkorb, nicht gesperrt, und beim Live-Photo-Paar nur
    // das Foto zählen (das zugehörige Video wird sonst doppelt gezählt).
    final visible =
        assets.isTrashed.equals(false) &
        assets.isLocked.equals(false) &
        _isPrimaryGridEntry(assets);

    final results = await Future.wait([
      _countWhere(visible & assets.type.equals('IMAGE')),
      _countWhere(visible & assets.type.equals('VIDEO')),
      _countWhere(visible & assets.isFavorite.equals(true)),
      _countWhere(
        assets.isTrashed.equals(true) & assets.isLocked.equals(false),
      ),
      _countWhere(
        assets.isLocked.equals(true) & assets.isTrashed.equals(false),
      ),
      _loadTotalSizeBytes(),
      assetCountsByYear(),
      _loadCountsByMonth(visible),
      _loadTopCameras(visible),
    ]);

    return LibraryStats(
      imageCount: results[0] as int,
      videoCount: results[1] as int,
      favoriteCount: results[2] as int,
      trashedCount: results[3] as int,
      lockedCount: results[4] as int,
      totalSizeBytes: results[5] as int,
      countsByYear: results[6] as Map<int, int>,
      countsByMonth: results[7] as Map<int, int>,
      topCameras: results[8] as List<CameraStat>,
    );
  }

  /// Tatsächlich belegter Speicherplatz aller nicht gelöschten Dateien –
  /// bewusst OHNE den `visible`-Filter von [loadLibraryStats]: das
  /// zugehörige Video eines Live-Photo-Paares belegt real Speicherplatz auf
  /// der Festplatte, auch wenn es in der UI nicht als eigenes Element
  /// gezählt wird. Gesperrte Assets werden trotzdem ausgeschlossen, damit
  /// die Analyseseite (ohne PIN-Eingabe erreichbar) keine Information über
  /// den Inhalt des gesperrten Ordners preisgibt.
  Future<int> _loadTotalSizeBytes() async {
    final sumExpr = assets.fileSizeBytes.sum();
    final query = selectOnly(assets)
      ..addColumns([sumExpr])
      ..where(assets.isTrashed.equals(false) & assets.isLocked.equals(false));
    final row = await query.getSingle();
    return row.read<int>(sumExpr) ?? 0;
  }

  /// Anzahl Fotos/Videos je Kalendermonat (1-12), über alle Jahre summiert –
  /// zeigt saisonale Muster (z.B. mehr Fotos im Sommer/an Feiertagen).
  /// Nach Ortszeit, siehe [_jahrAusdruck].
  Future<Map<int, int>> _loadCountsByMonth(Expression<bool> visible) async {
    final query = selectOnly(assets)
      ..addColumns([_monatAusdruck, _vor1970, assets.id.count()])
      ..where(visible)
      ..groupBy([_monatAusdruck, _vor1970]);
    return _ortszeitZaehlung(await query.get(), _monatAusdruck, (d) => d.month);
  }

  /// Die [limit] häufigsten Kamera-Kombinationen (Hersteller + Modell) für
  /// die Analyseseite – schließt Fotos ganz ohne Kamerainformation
  /// (Screenshots, Scans, ...) bewusst NICHT aus, damit deren Anteil an der
  /// Bibliothek sichtbar wird.
  Future<List<CameraStat>> _loadTopCameras(
    Expression<bool> visible, {
    int limit = 12,
  }) async {
    final countExpr = assets.id.count();
    final query = selectOnly(assets)
      ..addColumns([assets.cameraMake, assets.cameraModel, countExpr])
      ..where(visible)
      ..groupBy([assets.cameraMake, assets.cameraModel])
      ..orderBy([OrderingTerm.desc(countExpr)])
      ..limit(limit);
    final rows = await query.get();
    return [
      for (final row in rows)
        CameraStat(
          make: row.read<String>(assets.cameraMake),
          model: row.read<String>(assets.cameraModel),
          count: row.read<int>(countExpr) ?? 0,
        ),
    ];
  }

  /// Position (0-basiert) eines Assets in der absteigend nach Datum
  /// sortierten Zeitleiste – wie viele andere (nicht Papierkorb/gesperrte)
  /// Assets neuer sind. Für TimelineScreen: bei "Foto in der Timeline
  /// anzeigen" (Kontextmenü der Vollbildansicht) muss das Ladefenster (siehe
  /// `watchTimeline(limit: ...)`) mindestens so weit geöffnet werden, dass
  /// das Zielfoto enthalten ist – auch wenn es weit "unten" in einer sehr
  /// großen Bibliothek liegt. Gibt `null` zurück, wenn das Asset nicht
  /// existiert.
  ///
  /// [ohneEmpfangene] zählt wie die Zeitleiste mit diesem Schalter (#722).
  Future<int?> timelineRankOfAsset(
    String assetId, {
    bool ohneEmpfangene = false,
  }) async {
    final asset = await assetById(assetId);
    if (asset == null) return null;
    final Expression<int> countExpr = assets.id.count();
    final JoinedSelectStatement<Assets, AssetData> query = selectOnly(assets)
      ..addColumns([countExpr])
      ..where(
        assets.isTrashed.equals(false) &
            assets.isLocked.equals(false) &
            _inZeitleiste(assets) &
            coalesce([
              assets.datumVon,
              assets.fileCreatedAt,
            ]).isBiggerThanValue(asset.datumVon ?? asset.fileCreatedAt),
      );
    if (ohneEmpfangene) {
      query.where(CustomExpression<bool>('NOT ${empfangenSql()}'));
    }
    final row = await query.getSingle();
    return row.read<int>(countExpr) ?? 0;
  }

  /// Anzahl Fotos/Videos je Monat **eines Jahres** – für die
  /// Monatsübersicht.
  ///
  /// Dieselbe Bauart wie [watchAssetCountsByYear], nur mit `%m` statt
  /// `%Y` und einer Bereichsgrenze davor. Die Grenze steht als
  /// gewöhnlicher Vergleich auf `coalesce(datum_von, file_created_at)`
  /// ([_kalendergrenze]) und nicht als `strftime`-Bedingung: So bleibt
  /// `idx_assets_kalender` nutzbar, während ein
  /// `strftime('%Y', …) = '2026'` ihn verwürfe.
  ///
  /// Der Schlüssel ist die Monatszahl 1..12. Die Grenzen sind Ortszeit,
  /// also auch die Monate ([_monatAusdruck]): In UTC gezählt, landete der
  /// 1. Januar um 00:30 innerhalb des Jahres im Dezember.
  Stream<Map<int, int>> watchAssetCountsByMonth(int jahr) {
    final query = selectOnly(assets)
      ..addColumns([_monatAusdruck, _vor1970, assets.id.count()])
      ..where(
        assets.isTrashed.equals(false) &
            assets.isLocked.equals(false) &
            _inZeitleiste(assets) &
            _kalenderjahr(assets, jahr),
      )
      ..groupBy([_monatAusdruck, _vor1970]);
    return query.watch().map(
      (rows) => _ortszeitZaehlung(rows, _monatAusdruck, (d) => d.month),
    );
  }

  /// [watchAssetCountsByMonth] als einmalige Abfrage – für den Kalender
  /// in Browser und Telefon (rueckblickseite.dart).
  Future<Map<int, int>> assetCountsByMonth(int jahr) =>
      watchAssetCountsByMonth(jahr).first;

  /// [watchTimelineForMonth] als einmalige Abfrage.
  Future<List<AssetData>> aufnahmenImMonat(
    int jahr,
    int monat, {
    bool ohneEmpfangene = false,
  }) =>
      watchTimelineForMonth(jahr, monat, ohneEmpfangene: ohneEmpfangene).first;

  /// Alle Aufnahmen eines Monats, neueste zuerst – wie
  /// [watchTimelineForYear], nur enger.
  ///
  /// [ohneEmpfangene] wie in [watchRasterzeilen]: Die Zeitleiste wählt
  /// über eine Monatsüberschrift sonst Fotos, die sie gar nicht zeigt
  /// (#722).
  Stream<List<AssetData>> watchTimelineForMonth(
    int jahr,
    int monat, {
    bool ohneEmpfangene = false,
  }) {
    final abfrage = select(assets)
      ..where(
        (t) =>
            t.isTrashed.equals(false) &
            t.isLocked.equals(false) &
            _inZeitleiste(t) &
            _kalendermonat(t, jahr, monat),
      );
    if (ohneEmpfangene) {
      abfrage.where((_) => CustomExpression<bool>('NOT ${empfangenSql()}'));
    }
    abfrage.orderBy([
      (t) => OrderingTerm.desc(coalesce([t.datumVon, t.fileCreatedAt])),
    ]);
    return _gedrosselt(() => abfrage, TableUpdateQuery.onTable(assets));
  }

  /// Titelbild eines Monats – neuestes Foto/Video darin.
  Future<AssetData?> newestAssetForMonth(int jahr, int monat) {
    return (select(assets)
          ..where(
            (t) =>
                t.isTrashed.equals(false) &
                t.isLocked.equals(false) &
                _inZeitleiste(t) &
                _kalendermonat(t, jahr, monat),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(coalesce([t.datumVon, t.fileCreatedAt])),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Neuestes Foto/Video eines Jahres als Titelbild für die Jahresübersicht
  /// (CalendarScreen) – dieselbe indexgestützte Bereichsabfrage wie
  /// [watchTimelineForYear], aber auf ein einzelnes Ergebnis begrenzt (pro
  /// Jahr wird dort nur ein Titelbild gebraucht, nicht die volle Liste).
  Future<AssetData?> newestAssetForYear(int year) {
    return (select(assets)
          ..where(
            (t) =>
                t.isTrashed.equals(false) &
                t.isLocked.equals(false) &
                _inZeitleiste(t) &
                _kalenderjahr(t, year),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(coalesce([t.datumVon, t.fileCreatedAt])),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Der normale, ungeschützte Papierkorb – gesperrte (verschlüsselte)
  /// Assets werden hier bewusst ausgeblendet (siehe [watchLockedTrash]):
  /// sonst könnte jeder ohne PIN ein gesperrtes Foto wiederherstellen oder
  /// sogar endgültig löschen, nur weil es zwischenzeitlich im Papierkorb
  /// liegt.
  /// Der Papierkorb einmalig – für die Weboberfläche.
  Future<List<AssetData>> papierkorb() =>
      (select(assets)
            ..where((t) => t.isTrashed.equals(true) & t.isLocked.equals(false))
            ..orderBy([(t) => OrderingTerm.desc(t.trashedAt)]))
          .get();

  Stream<List<AssetData>> watchTrash() {
    final abfrage = select(assets)
      ..where((t) => t.isTrashed.equals(true) & t.isLocked.equals(false))
      ..orderBy([(t) => OrderingTerm.desc(t.trashedAt)]);
    return _gedrosselt(() => abfrage, TableUpdateQuery.onTable(assets));
  }

  /// Wie viel im Papierkorb liegt – **ohne die Aufnahmen selbst zu holen**.
  ///
  /// Zwei Stellen zeigen nur diese Kennzahl an (die Papierkorbzeile im
  /// Erkunden-Bildschirm und die Papierkorb-Einstellung), und beide
  /// zogen dafür bisher jede Zeile des Papierkorbs mitsamt allen 56
  /// Spalten über die Isolate-Grenze. An der gewachsenen Bibliothek
  /// gemessen, 618 Aufnahmen im Papierkorb:
  ///
  /// ```
  /// watchTrash() - volle Zeilen   13,0 ms
  /// diese Zusammenfassung          0,3 ms
  /// ```
  ///
  /// Das zählt, weil der ganze Widgetbaum bei JEDER Meldung des
  /// Bibliothekszustands neu gebaut wird – in der Hintergrundanalyse
  /// zehnmal je Sekunde.
  Stream<Papierkorbumfang> watchPapierkorbUmfang() {
    final anzahl = assets.id.count();
    final bytes = assets.fileSizeBytes.sum();
    Selectable<Papierkorbumfang> bauen() {
      final abfrage = selectOnly(assets)
        ..addColumns([anzahl, bytes])
        ..where(assets.isTrashed.equals(true) & assets.isLocked.equals(false));
      return abfrage.map(
        (zeile) => Papierkorbumfang(
          anzahl: zeile.read(anzahl) ?? 0,
          bytes: zeile.read(bytes) ?? 0,
        ),
      );
    }

    // `_gedrosselt` liefert Listen; eine Zusammenfassung ist immer genau
    // eine Zeile.
    return _gedrosselt(bauen, TableUpdateQuery.onTable(assets)).map(
      (zeilen) => zeilen.isEmpty
          ? const Papierkorbumfang(anzahl: 0, bytes: 0)
          : zeilen.first,
    );
  }

  /// Eigener, PIN-geschützter Papierkorb für aus dem gesperrten Ordner
  /// gelöschte Fotos – nur über den gesperrten Ordner erreichbar (siehe
  /// LockedFolderScreen), damit "gelöscht" bei gesperrten Fotos denselben
  /// Schutz genießt wie "sichtbar".
  Stream<List<AssetData>> watchLockedTrash() {
    final abfrage = select(assets)
      ..where((t) => t.isTrashed.equals(true) & t.isLocked.equals(true))
      ..orderBy([(t) => OrderingTerm.desc(t.trashedAt)]);
    return _gedrosselt(() => abfrage, TableUpdateQuery.onTable(assets));
  }

  /// Legt [assetIds] ins Archiv oder holt sie heraus (#304).
  ///
  /// Bei einem Titelbild gilt das für den ganzen Stapel (#373): Man sieht
  /// nur das Titelbild und meint alles, was dahinter liegt. Markierte das
  /// Archivieren nur das Titelbild, kämen die verdeckten Fassungen beim
  /// Auflösen in die Zeitleiste (#372). Sonst behält jedes Mitglied seinen
  /// Stand: Wer von Hand ein archiviertes Foto über eines aus der Zeitleiste
  /// stapelt, bekommt beim Auflösen beide zurück, wo sie waren.
  Future<void> setzeArchiviert(List<String> assetIds, bool an) =>
      transaction(() async {
        for (final stueck in inStuecken(assetIds)) {
          final stapel = selectOnly(assets)
            ..addColumns([assets.stackId])
            ..where(
              assets.id.isIn(stueck) &
                  assets.isStackCover.equals(true) &
                  assets.stackId.isNotNull(),
            );
          await (update(assets)
                ..where((t) => t.id.isIn(stueck) | t.stackId.isInQuery(stapel)))
              .write(AssetsCompanion(isArchived: Value(an)));
        }
      });

  Future<void> setFavorite(String assetId, bool value) =>
      (update(assets)..where((t) => t.id.equals(assetId))).write(
        AssetsCompanion(isFavorite: Value(value)),
      );

  Future<void> setRating(String assetId, int rating) =>
      (update(assets)..where((t) => t.id.equals(assetId))).write(
        AssetsCompanion(rating: Value(rating)),
      );

  Future<void> setRatingBulk(List<String> assetIds, int rating) =>
      transaction(() async {
        for (final stueck in inStuecken(assetIds)) {
          await (update(assets)..where((t) => t.id.isIn(stueck))).write(
            AssetsCompanion(rating: Value(rating)),
          );
        }
      });

  Future<void> setColorLabel(String assetId, String? colorLabel) =>
      (update(assets)..where((t) => t.id.equals(assetId))).write(
        AssetsCompanion(colorLabel: Value(colorLabel)),
      );

  /// Setzt den Favoriten-Status für mehrere Assets in EINER Anweisung.
  ///
  /// Die Auswahlleiste lief vorher in einer Schleife über die Auswahl – bei
  /// 500 markierten Fotos also 500 einzelne Schreibvorgänge statt einem.
  Future<void> setFavoriteBulk(List<String> assetIds, bool value) =>
      transaction(() async {
        for (final stueck in inStuecken(assetIds)) {
          await (update(assets)..where((t) => t.id.isIn(stueck))).write(
            AssetsCompanion(isFavorite: Value(value)),
          );
        }
      });

  Future<void> setColorLabelBulk(List<String> assetIds, String? colorLabel) =>
      transaction(() async {
        for (final stueck in inStuecken(assetIds)) {
          await (update(assets)..where((t) => t.id.isIn(stueck))).write(
            AssetsCompanion(colorLabel: Value(colorLabel)),
          );
        }
      });
}
