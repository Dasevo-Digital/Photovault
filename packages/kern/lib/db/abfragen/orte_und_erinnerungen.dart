part of '../database.dart';

/// Ein Punkt der Karte, siehe [ErinnerungsAbfragen.orteKurz].
typedef Kartenort = ({String id, double breite, double laenge, DateTime zeit});

/// Jüngste zuerst, bei gleichem Zeitpunkt nach Kennung – dieselbe Folge wie
/// [ErinnerungsAbfragen.orteKurz].
int kartenortNeuesteZuerst(Kartenort a, Kartenort b) {
  final z = b.zeit.compareTo(a.zeit);
  return z != 0 ? z : b.id.compareTo(a.id);
}

/// Ein erkannter Ort, siehe [ErinnerungsAbfragen.ortsgruppen].
typedef Ortseintrag = ({
  String stadt,
  String? land,
  int anzahl,
  String titelbildId,
  String? titelbildVorschau,
});

/// Verortete Aufnahmen, „An diesem Tag“, gemerkte Erinnerungen, bearbeitete Dateien.
extension ErinnerungsAbfragen on AppDatabase {
  Stream<void> erinnerungsAenderungen() {
    final tabellen = <ResultSetImplementation>{
      appSettings,
      assets,
      faces,
      albumAssets,
      people,
      lebensereignisse,
      personBeziehungen,
      reiseAufnahmen,
      reisen,
      gemerkteErinnerungen,
    };
    return _gedrosselt(
      () => customSelect(
        'SELECT id FROM app_settings WHERE id=0',
        readsFrom: tabellen,
      ),
      TableUpdateQuery.onAllTables(tabellen),
    ).map((_) {});
  }

  Future<Erinnerungsfilter> erinnerungsfilter() async {
    final row = await (select(
      appSettings,
    )..where((t) => t.id.equals(0))).getSingleOrNull();
    final text = row?.erinnerungsfilter;
    return text == null
        ? Erinnerungsfilter()
        : Erinnerungsfilter.ausJson(jsonDecode(text));
  }

  Future<void> setzeErinnerungsfilter(Erinnerungsfilter filter) =>
      into(appSettings).insertOnConflictUpdate(
        AppSettingsCompanion(
          id: const Value(0),
          erinnerungsfilter: Value(filter.kodiert()),
        ),
      );

  Future<Expression<bool>> erinnerungsBedingung() async {
    final filter = await erinnerungsfilter();
    Expression<bool> bedingung = const Constant(true);
    if (filter.personen.isNotEmpty) {
      bedingung &= assets.id.isNotInQuery(
        selectOnly(faces)
          ..addColumns([faces.assetId])
          ..where(faces.personId.isIn(filter.personen)),
      );
    }
    if (filter.alben.isNotEmpty) {
      bedingung &= assets.id.isNotInQuery(
        selectOnly(albumAssets)
          ..addColumns([albumAssets.assetId])
          ..where(albumAssets.albumId.isIn(filter.alben)),
      );
    }
    // Eine datierte Aufnahme nach ihrer Datierung, wie in der Zeitleiste
    // (#481): Ein auf 1985 datierter Scan gehört nicht in den Zeitraum
    // seines Dateidatums.
    final grenzen = filter.zeitgrenzen, tage = filter.kalendertage;
    for (var i = 0; i < grenzen.length; i++) {
      bedingung &=
          (assets.datumVon.isNull() &
              (assets.fileCreatedAt.isSmallerThanValue(grenzen[i].von) |
                  assets.fileCreatedAt.isBiggerOrEqualValue(grenzen[i].bis))) |
          (assets.datumVon.isNotNull() &
              (assets.datumVon.isSmallerThanValue(tage[i].von) |
                  assets.datumVon.isBiggerOrEqualValue(tage[i].bis)));
    }
    return bedingung;
  }

  Future<List<AssetData>> filtereErinnerungsaufnahmen(
    List<AssetData> liste,
  ) async {
    if (liste.isEmpty) return [];
    final erlaubt = <String>{};
    final bedingung = await erinnerungsBedingung();
    for (var i = 0; i < liste.length; i += 400) {
      final ids = liste.skip(i).take(400).map((a) => a.id);
      erlaubt.addAll(
        (await (selectOnly(assets)
                  ..addColumns([assets.id])
                  ..where(
                    bedingung &
                        assets.id.isIn(ids) &
                        assets.isLocked.equals(false) &
                        assets.isTrashed.equals(false),
                  ))
                .get())
            .map((r) => r.read(assets.id)!),
      );
    }
    return [
      for (final a in liste)
        if (erlaubt.contains(a.id)) a,
    ];
  }

  /// Alle nicht gelöschten Assets mit aufgelöstem Orts-Namen (Land/
  /// Bundesland/Stadt), neueste zuerst – für die "Erkannte Orte"-Sektion im
  /// Erkunden-Tab. Die Gruppierung zu einem repräsentativen Foto je Ort
  /// (erstes Vorkommen = zeitlich aktuellstes Foto dieses Orts) übernimmt der
  /// Aufrufer, da sie reine Präsentationslogik ist.
  Future<List<AssetData>> assetsWithResolvedLocation() =>
      (select(assets)
            ..where(
              (t) =>
                  t.isTrashed.equals(false) &
                  t.isLocked.equals(false) &
                  t.locationCity.isNotNull() &
                  // Sonst würde das .mov eines Live-Photos als eigenes Foto am
                  // selben Ort mitgezählt (siehe searchAssets).
                  _isPrimaryGridEntry(t),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.fileCreatedAt)]))
          .get();

  /// Alle nicht gelöschten Assets mit bekanntem Ort – für die Kartenansicht.
  Future<List<AssetData>> assetsWithLocation() =>
      (select(assets)..where(_mitOrt)).get();

  /// Nur Kennung, Ort und Zeitpunkt der Aufnahmen aus [assetsWithLocation]:
  /// Für die Punkte der Karte reicht das, und ganze Zeilen hielten den
  /// Server an. Jüngste zuerst – der Marker einer Gruppe zeigt ihr erstes
  /// Foto (siehe `gruppiereFuerKarte`).
  ///
  /// Mit [nur] bloss diese Aufnahmen, soweit sie auf die Karte gehören:
  /// Nach der Vollansicht muss die Karte nur die Fotos nachsehen, die dort
  /// offen waren, nicht die ganze Bibliothek (#536).
  ///
  /// Als SQL von Hand und nicht über `selectOnly`: Dessen Abbildung je
  /// Spalte kostete bei 30 000 verorteten Fotos 150 ms, die rohe Abfrage
  /// samt Abbildung 27 ms (`tool/messe_karte_laden_test.dart`). Die
  /// Bedingung ist die von [assetsWithLocation].
  Future<List<Kartenort>> orteKurz({Iterable<String>? nur}) async {
    Future<List<Kartenort>> hole(List<String>? ids) async {
      final zeilen = await customSelect(
        'SELECT id, latitude, longitude, file_created_at FROM assets '
        'WHERE $rasterSichtbar '
        'AND latitude IS NOT NULL AND longitude IS NOT NULL'
        '${ids == null ? '' : ' AND id IN (${List.filled(ids.length, '?').join(', ')})'} '
        'ORDER BY file_created_at DESC, id DESC',
        variables: [for (final id in ids ?? const <String>[]) Variable(id)],
        readsFrom: {assets},
      ).get();
      return [
        for (final z in zeilen)
          (
            id: z.read<String>('id'),
            breite: z.read<double>('latitude'),
            laenge: z.read<double>('longitude'),
            zeit: z.read<DateTime>('file_created_at'),
          ),
      ];
    }

    if (nur == null) return hole(null);
    final alle = [
      for (final teil in inStuecken(nur, groesse: 5000)) ...await hole(teil),
    ];
    return alle..sort(kartenortNeuesteZuerst);
  }

  /// Wie [orteKurz], aber nur zwischen den Breiten [sued] und [nord] und –
  /// wenn gesetzt – in den Längenbereichen [laengen] (je von, bis, in -180
  /// bis 180): für die Karte im Browser, die ab mittlerem Zoom nur ihren
  /// Ausschnitt holt (#644, siehe `Kartenausschnitt`). Die Bedingung auf
  /// Breite und Länge trifft den Index `idx_assets_gps`.
  Future<List<Kartenort>> orteImAusschnitt({
    required double sued,
    required double nord,
    List<(double, double)>? laengen,
  }) async {
    final laengenbedingung = laengen == null
        ? ''
        : 'AND (${List.filled(laengen.length, 'longitude BETWEEN ? AND ?').join(' OR ')}) ';
    final zeilen = await customSelect(
      'SELECT id, latitude, longitude, file_created_at FROM assets '
      'WHERE $rasterSichtbar '
      'AND latitude IS NOT NULL AND longitude IS NOT NULL '
      'AND latitude BETWEEN ? AND ? '
      '$laengenbedingung'
      'ORDER BY file_created_at DESC, id DESC',
      variables: [
        Variable(sued),
        Variable(nord),
        for (final (von, bis) in laengen ?? const <(double, double)>[]) ...[
          Variable(von),
          Variable(bis),
        ],
      ],
      readsFrom: {assets},
    ).get();
    return [
      for (final z in zeilen)
        (
          id: z.read<String>('id'),
          breite: z.read<double>('latitude'),
          laenge: z.read<double>('longitude'),
          zeit: z.read<DateTime>('file_created_at'),
        ),
    ];
  }

  /// Die erkannten Orte (Stadt und Land) mit Anzahl und dem jüngsten Foto
  /// als Titelbild, der zuletzt besuchte Ort zuerst – für den Streifen
  /// „Orte“ im Erkunden-Tab.
  ///
  /// Dieselbe Menge wie [assetsWithResolvedLocation], aber in SQL
  /// gruppiert: Der Streifen holte dafür alle vollen Zeilen mit Stadt und
  /// gruppierte sie bei jedem Aufbau neu (#536). Das Titelbild ist die
  /// Zeile mit dem grössten Zeitpunkt; SQLite liefert bei genau einem
  /// `max()` die übrigen Spalten aus eben dieser Zeile.
  Future<List<Ortseintrag>> ortsgruppen({int grenze = 20}) async {
    final zeilen = await customSelect(
      'SELECT location_city AS stadt, location_country AS land, '
      'count(*) AS anzahl, id, thumbnail_relative_path AS vorschau, '
      'max(file_created_at) AS neueste '
      'FROM assets WHERE $rasterSichtbar AND location_city IS NOT NULL '
      "GROUP BY location_city, coalesce(location_country, '') "
      'ORDER BY neueste DESC LIMIT ?',
      variables: [Variable<int>(grenze)],
      readsFrom: {assets},
    ).get();
    return [
      for (final z in zeilen)
        (
          stadt: z.read<String>('stadt'),
          land: z.readNullable<String>('land'),
          anzahl: z.read<int>('anzahl'),
          titelbildId: z.read<String>('id'),
          titelbildVorschau: z.readNullable<String>('vorschau'),
        ),
    ];
  }

  /// Zählvariante, siehe [countLocationBackfill].
  ///
  /// Gebraucht dort, wo nur die Frage „gibt es überhaupt einen Ort?"
  /// ansteht – die Übersicht blendet den Abschnitt sonst ein und zeigt
  /// eine leere Karte. Die Liste dafür zu laden hiesse, mehrere tausend
  /// Zeilen zu holen, um `isNotEmpty` zu fragen, und zwar ein zweites
  /// Mal neben der Karte, die sie ohnehin lädt.
  Future<int> countAssetsWithLocation() => _countWhere(_mitOrt(assets));

  Expression<bool> _mitOrt($AssetsTable t) =>
      t.isTrashed.equals(false) &
      t.isLocked.equals(false) &
      t.latitude.isNotNull() &
      t.longitude.isNotNull() &
      _isPrimaryGridEntry(t);

  /// Der Schwerpunkt aller verorteten Aufnahmen – als eine Zeile.
  ///
  /// Dieselbe Menge wie [assetsWithLocation], nur eben nicht als Menge:
  /// Wer den Mittelpunkt sucht, braucht keine 1091 vollständigen Zeilen.
  /// An einer echten Bibliothek gemessen (7988 Aufnahmen, 1091 davon
  /// verortet): **76 ms für die vollen Zeilen, 2 ms für diese Abfrage** –
  /// und der Weg, auf dem sie gebraucht wird, läuft bei jedem Start
  /// (siehe `LibraryState.trageEreignisorteNach`).
  ///
  /// `null`, wenn keine einzige Aufnahme verortet ist – dann gibt es
  /// keinen Schwerpunkt, und ein geratener wäre schlimmer als keiner.
  Future<({double breite, double laenge})?> schwerpunktVerorteterFotos() async {
    final breite = assets.latitude.avg();
    final laenge = assets.longitude.avg();
    final zeile =
        await (selectOnly(assets)
              ..addColumns([breite, laenge])
              ..where(
                assets.isTrashed.equals(false) &
                    assets.isLocked.equals(false) &
                    assets.latitude.isNotNull() &
                    assets.longitude.isNotNull() &
                    _isPrimaryGridEntry(assets),
              ))
            .getSingle();
    final b = zeile.read(breite);
    final l = zeile.read(laenge);
    return b == null || l == null ? null : (breite: b, laenge: l);
  }

  /// Trägt für mehrere Ereignisse auf einmal die Koordinate nach.
  ///
  /// **In einem Rutsch und nicht Zeile für Zeile.** Jedes einzelne
  /// `UPDATE` ist sonst eine eigene Transaktion mit eigenem Schreiben auf
  /// die Platte. An einer Dateidatenbank gemessen, 600 Ereignisse – so
  /// viele bringt ein GEDCOM mit 300 Personen mit:
  /// **einzeln 209 ms, gesammelt 4 ms.**
  Future<void> setzeEreignisorte(
    Map<String, ({double breite, double laenge})> orte,
  ) => batch((b) {
    for (final e in orte.entries) {
      b.update(
        lebensereignisse,
        LebensereignisseCompanion(
          ortBreite: Value(e.value.breite),
          ortLaenge: Value(e.value.laenge),
        ),
        where: (t) => t.id.equals(e.key),
      );
    }
  });

  /// Alle Fotos/Videos, die exakt heute vor 1, 2, 3 … Jahren aufgenommen
  /// wurden (Monat+Tag, unabhängig vom Aufnahmejahr) – für die
  /// "Erinnerungen"-Sektion im Erkunden-Tab, analog zu "Vor X Jahren" in
  /// Google Fotos/Apple Fotos.
  ///
  /// **In zwei Schritten: erst fragen, wer gemeint ist, dann die Gemeinten
  /// laden.** Der Tagesvergleich bleibt in Dart – `strftime(…, 'localtime')`
  /// wäre eine Wette auf die Zeitzonenrechnung von SQLite gegen die von
  /// Dart, und an einem ganzen Jahr durchgespielt lieferte sie zwar überall
  /// dieselbe Anzahl, aber bei gleichen Zeitstempeln eine andere
  /// Reihenfolge. Gefragt wird deshalb nur nach Kennung und Datum, und erst
  /// die Handvoll Treffer wird vollständig geladen.
  ///
  /// Vorher wurde die **ganze Bibliothek** in Objekte umgesetzt, um daraus
  /// zwei Fotos zu behalten – 56 Spalten mal 7341 Zeilen für einen Vergleich
  /// von Monat und Tag. An der gewachsenen Bibliothek gemessen, und über
  /// alle 366 Tage gegen die alte Fassung geprüft (6141 Treffer an 260
  /// Tagen, keine Abweichung):
  ///
  /// ```
  /// alles laden, in Dart filtern   250,1 ms
  /// erst Kennung und Datum          30,9 ms
  /// ```
  /// Die Erinnerungen: was heute vor Jahren entstanden ist.
  ///
  /// **Ohne geschätzte Daten.** Ein geratener Zeitstempel ist hier
  /// besonders schädlich, weil dieser Abschnitt aus dem Datum eine
  /// Behauptung macht: „vor 20 Jahren, an genau diesem Tag". An der
  /// echten Bibliothek liegen 948 Aufnahmen auf einem einzigen erfundenen
  /// Zeitpunkt – am 27. August wären sie alle auf einmal erschienen, und
  /// keine einzige davon entstand an diesem Tag.
  ///
  /// **Die Marke allein genuegt nicht.** `datum_geschaetzt` wird erst
  /// gesetzt, wenn der Lauf „Herkunft der Aufnahmedaten" ueber die
  /// Bibliothek gegangen ist – an der echten stand sie am 10.09.2026 bei
  /// **0**, und die Abwehr oben war damit wirkungslos: Am 27. August
  /// haette dieser Abschnitt 1103 Aufnahmen gezeigt, 1096 davon mit einer
  /// erfundenen Uhrzeit.
  ///
  /// Deshalb zusaetzlich der Verdacht selbst, der keinen Lauf braucht:
  /// ein Zeitstempel auf voller Ortszeit-Stunde (siehe
  /// [countAuffaelligeAufnahmedaten]). Der Preis dafuer sind die rund
  /// **zwei** Aufnahmen, die eine volle Stunde zufaellig treffen; der
  /// Ertrag sind die 1095, die es nicht zufaellig tun.
  Future<List<AssetData>> assetsOnThisDay(DateTime today) async {
    final treffer = <String>[];
    final kandidaten = await _erinnerungskandidaten(
      today,
      (jahr) => (
        von: DateTime(jahr, today.month, today.day - 1),
        bis: DateTime(jahr, today.month, today.day + 2),
      ),
    );
    for (final (:id, :wann) in kandidaten) {
      if (wann.month == today.month &&
          wann.day == today.day &&
          wann.year != today.year) {
        treffer.add(id);
      }
    }
    if (treffer.isEmpty) return const [];
    final geladen = await (select(
      assets,
    )..where((t) => t.id.isIn(treffer))).get();
    return geladen..sort((a, b) => b.fileCreatedAt.compareTo(a.fileCreatedAt));
  }

  /// Ob die Uhrzeit von [wann] vermutlich erfunden ist: auf voller
  /// Ortszeit-Stunde ([_aufVollerStunde]) und von niemandem bestätigt.
  ///
  /// **Er gilt nur, solange niemand nachgesehen hat.** Der Lauf
  /// „Herkunft der Aufnahmedaten" öffnet die Datei und setzt
  /// [Assets.datumGeprueft]; was er dabei nicht als geschätzt markiert,
  /// hat dort ein echtes Datum stehen. An der echten Bibliothek sind das
  /// **149 Aufnahmen auf voller Stunde, die der Lauf bestätigt hat** –
  /// 148 davon am 27. August. Sie danach weiter auszuschliessen hiesse,
  /// eine Vermutung über einen Beleg zu stellen.
  ///
  /// In Dart und nicht in SQL (#680): siehe [countAuffaelligeAufnahmedaten].
  bool _verdaechtigeUhrzeit(DateTime wann, {required bool geprueft}) =>
      !geprueft && _aufVollerStunde(wann);

  /// Kennung und Zeitstempel der Aufnahmen, die als Erinnerung in Frage
  /// kommen – aber nur aus dem [zeitraum] jedes Jahres ausser dem von
  /// [heute]. Den genauen Kalendertag prüft der Aufrufer in Dart.
  ///
  /// **Warum nicht mehr die ganze Bibliothek (#648, #642).** Vorher las
  /// diese Frage Kennung und Datum *aller* sichtbaren Aufnahmen und
  /// verglich Monat und Tag in Dart. Und gestellt wird sie oft: am Rechner
  /// nach Änderungen an der Bibliothek, am Telefon bei neuen Aufnahmen.
  /// Jetzt ist jeder Zeitraum ein Sprung in `idx_assets_sichtbar`
  /// (`is_trashed, is_locked, file_created_at`), und gelesen wird nur, was
  /// darin liegt. Gemessen an 200.000 Aufnahmen über 70 Jahre, „heute vor
  /// Jahren" samt dem Laden der Treffer:
  ///
  /// ```
  /// alle lesen, in Dart vergleichen   125 ms   (ohne das Laden)
  /// je Jahr ein Zeitraum                8 ms
  /// ```
  ///
  /// **Warum dieser Index und nicht `idx_assets_kalender`.** Der Rückblick
  /// richtet sich nach `file_created_at`, auch bei datierten Scans; der
  /// Kalenderindex ordnet nach `coalesce(datum_von, file_created_at)`, und
  /// ein Bereich darauf verlöre den Scan von 2020, den jemand auf 1985
  /// datiert hat.
  ///
  /// **Warum die Zeiträume als Liste kommen und nicht als ODER.** Ein ODER
  /// über die Jahre nimmt SQLite nur, solange es wenige sind: Mit gut 200
  /// Jahren (ein einziges Foto von 1601 genügt) schätzte der Planer die
  /// Sprünge teurer als den ganzen Durchlauf und prüfte dann das ODER an
  /// jeder Zeile – sechsmal langsamer als vorher. `json_each` mit CROSS
  /// JOIN legt die Folge fest: erst die Zeiträume, dann je einer davon im
  /// Index.
  ///
  /// **Warum der Tagesvergleich in Dart bleibt.** Die Zeiträume sind
  /// grosszügig – einen Tag zu jeder Seite –, damit weder Sommerzeit noch
  /// eine Zeitzone mit halbstündigem Versatz einen Rand verschiebt. Was
  /// am Ende zählt, ist dieselbe Rechnung in Ortszeit wie vorher; die
  /// Zeiträume treffen nur eine Obermenge davon.
  Future<List<({String id, DateTime wann})>> _erinnerungskandidaten(
    DateTime heute,
    ({DateTime von, DateTime bis}) Function(int jahr) zeitraum,
  ) async {
    final spanne = await customSelect(
      'SELECT (SELECT min(file_created_at) FROM assets '
      'WHERE is_trashed = 0 AND is_locked = 0) AS erste, '
      '(SELECT max(file_created_at) FROM assets '
      'WHERE is_trashed = 0 AND is_locked = 0) AS letzte',
      readsFrom: {assets},
    ).getSingle();
    final erste = spanne.readNullable<int>('erste');
    final letzte = spanne.readNullable<int>('letzte');
    if (erste == null || letzte == null) return const [];
    int jahrVon(int sekunden) =>
        DateTime.fromMillisecondsSinceEpoch(sekunden * 1000).year;
    int sekunden(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;

    // Ein unsinniger Zeitstempel – Jahr 1601 aus einer leeren
    // Windows-Zeit, 2106 aus einem übergelaufenen Zähler – soll nicht
    // tausende leerer Zeiträume nach sich ziehen. Was vor [frueheste] oder
    // nach [spaeteste] liegt, kommt deshalb am Stück und wird wie alles
    // andere in Dart gefiltert.
    final frueheste = math.max(jahrVon(erste), heute.year - 200);
    final spaeteste = math.min(jahrVon(letzte), heute.year + 10);
    final bereiche = [
      if (jahrVon(erste) < frueheste) [erste, sekunden(DateTime(frueheste))],
      for (var jahr = frueheste; jahr <= spaeteste; jahr++)
        if (jahr != heute.year)
          if (zeitraum(jahr) case (:final von, :final bis))
            [sekunden(von), sekunden(bis)],
      if (jahrVon(letzte) > spaeteste)
        [sekunden(DateTime(spaeteste + 1)), letzte + 1],
    ];
    if (bereiche.isEmpty) return const [];

    // Die Spalten mit Tabellennamen: `json_each` hat selbst eine Spalte
    // `type`.
    final rest = GenerationContext.fromDb(this)..hasMultipleTables = true;
    (assets.datumGeschaetzt.equals(false) &
            _inZeitleiste(assets) &
            await erinnerungsBedingung())
        .writeInto(rest);
    final zeilen = await customSelect(
      'SELECT assets.rowid AS zeile, assets.id AS id, '
      'assets.file_created_at AS wann, '
      'assets.datum_geprueft AS geprueft '
      'FROM json_each(?) AS b CROSS JOIN assets '
      'ON assets.is_trashed = 0 AND assets.is_locked = 0 '
      "AND assets.file_created_at >= json_extract(b.value, '\$[0]') "
      "AND assets.file_created_at < json_extract(b.value, '\$[1]') "
      'WHERE ${rest.sql}',
      variables: [
        Variable<String>(jsonEncode(bereiche)),
        ...rest.introducedVariables,
      ],
      readsFrom: {assets},
    ).get();

    // Die Zeilen kommen Zeitraum für Zeitraum. Vorher lief die Frage über
    // die Tabelle selbst, also in der Folge des Einlesens – und wer je
    // Jahr nur einige nimmt ([assetsInDiesemMonat]), soll dieselben
    // bekommen wie bisher. Überlappen sich die Ränder (das Stück vor
    // [frueheste] und dessen erster Zeitraum), zählt jede Zeile einmal.
    final kandidaten = {
      for (final z in zeilen)
        if (DateTime.fromMillisecondsSinceEpoch(z.read<int>('wann') * 1000)
            case final wann
            when !_verdaechtigeUhrzeit(
              wann,
              geprueft: z.read<bool>('geprueft'),
            ))
          z.read<int>('zeile'): (id: z.read<String>('id'), wann: wann),
    };
    final folge = kandidaten.keys.toList()..sort();
    return [for (final k in folge) kandidaten[k]!];
  }

  /// Was an jedem der [tage] in früheren Jahren entstanden ist – für die
  /// Erinnerungsseite, die zwei Wochen zurückblickt.
  ///
  /// **Ein Durchgang statt einer Frage je Tag.** Die schlanke Liste aller
  /// Aufnahmen kostet 31 ms an der echten Bibliothek; vierzehnmal
  /// hintereinander wäre fast eine halbe Sekunde. Dieselben Regeln wie
  /// [assetsOnThisDay]: kein geratenes Datum, keins auf voller Stunde,
  /// nichts aus Papierkorb oder Tresor, nur das Gesicht eines Stapels.
  ///
  /// Gelesen über `rawData` und nicht über `zeile.read(…)`: Der bequeme
  /// Weg schlägt jede Spalte über ihren Typ-Umsetzer nach, und bei 7341
  /// Zeilen kostete allein das die Hälfte der Zeit (58 ms gegen 31 ms).
  Future<Map<DateTime, List<AssetData>>> assetsAnTagen(
    List<DateTime> tage,
  ) async {
    final gesucht = {for (final t in tage) t.month * 100 + t.day: t};
    final schlank = selectOnly(assets)
      ..addColumns([assets.id, assets.fileCreatedAt, assets.datumGeprueft])
      ..where(
        assets.isTrashed.equals(false) &
            assets.isLocked.equals(false) &
            assets.datumGeschaetzt.equals(false) &
            _inZeitleiste(assets) &
            await erinnerungsBedingung(),
      );
    final jeTag = <DateTime, List<String>>{};
    for (final zeile in await schlank.get()) {
      final wann = DateTime.fromMillisecondsSinceEpoch(
        zeile.rawData.read<int>('assets.file_created_at') * 1000,
      );
      if (_verdaechtigeUhrzeit(
        wann,
        geprueft: zeile.rawData.read<bool>('assets.datum_geprueft'),
      )) {
        continue;
      }
      final tag = gesucht[wann.month * 100 + wann.day];
      if (tag == null || wann.year >= tag.year) continue;
      (jeTag[tag] ??= []).add(zeile.rawData.read<String>('assets.id'));
    }
    if (jeTag.isEmpty) return const {};
    final alle = {
      for (final a in await (select(
        assets,
      )..where((t) => t.id.isIn(jeTag.values.expand((x) => x)))).get())
        a.id: a,
    };
    return {
      for (final MapEntry(key: tag, value: ids) in jeTag.entries)
        tag: [for (final id in ids) ?alle[id]]
          ..sort((a, b) => b.fileCreatedAt.compareTo(a.fileCreatedAt)),
    };
  }

  /// Die Reisen mit den meisten Lieblingsfotos – favorisiert oder mit
  /// vier, fünf Sternen –, die besten zuerst. Reisen ohne ein einziges
  /// bleiben draussen: „schönste" nach einer Zahl, die null ist, wäre nur
  /// die Reihenfolge der Tabelle.
  Future<List<({ReisenData reise, int lieblinge})>> schoensteReisen({
    int hoechstens = 8,
  }) async {
    final n = reiseAufnahmen.assetId.count();
    final query =
        selectOnly(reiseAufnahmen).join([
            innerJoin(assets, assets.id.equalsExp(reiseAufnahmen.assetId)),
          ])
          ..addColumns([reiseAufnahmen.reiseId, n])
          ..where(
            assets.isTrashed.equals(false) &
                assets.isLocked.equals(false) &
                (assets.isFavorite.equals(true) |
                    assets.rating.isBiggerOrEqualValue(4)) &
                await erinnerungsBedingung(),
          )
          ..groupBy([reiseAufnahmen.reiseId])
          ..orderBy([OrderingTerm.desc(n)])
          ..limit(hoechstens);
    final zeilen = [
      for (final r in await query.get())
        (id: r.read(reiseAufnahmen.reiseId)!, anzahl: r.read(n)!),
    ];
    final gefunden = {
      for (final r in await (select(
        reisen,
      )..where((t) => t.id.isIn([for (final z in zeilen) z.id]))).get())
        r.id: r,
    };
    return [
      for (final z in zeilen)
        if (gefunden[z.id] case final reise?)
          (reise: reise, lieblinge: z.anzahl),
    ];
  }

  Future<List<GemerkteErinnerungenData>> alleGemerktenErinnerungen() => (select(
    gemerkteErinnerungen,
  )..orderBy([(t) => OrderingTerm.desc(t.tag)])).get();

  Future<void> merkeErinnerung({
    required String id,
    required String titel,
    required DateTime tag,
    required List<String> assetIds,
  }) => into(gemerkteErinnerungen).insertOnConflictUpdate(
    GemerkteErinnerungenCompanion.insert(
      id: id,
      titel: titel,
      tag: tag,
      assetIds: jsonEncode(assetIds),
      gemerktAm: DateTime.now(),
    ),
  );

  Future<void> vergissErinnerung(String id) =>
      (delete(gemerkteErinnerungen)..where((t) => t.id.equals(id))).go();

  /// Die Aufnahmen einer gemerkten Erinnerung, in ihrer Reihenfolge –
  /// ohne die, die inzwischen gelöscht oder gesperrt sind.
  Future<List<AssetData>> aufnahmenDerErinnerung(
    GemerkteErinnerungenData e,
  ) async {
    final ids = (jsonDecode(e.assetIds) as List).cast<String>();
    return [
      for (final a in await filtereErinnerungsaufnahmen(await assetsByIds(ids)))
        if (!a.isTrashed && !a.isLocked) a,
    ];
  }

  /// Was in diesem **Monat** frueherer Jahre entstanden ist – ohne den
  /// heutigen Tag, denn den zeigt [assetsOnThisDay].
  ///
  /// **Warum es die zweite, weitere Frage braucht.** Der Tagesabschnitt
  /// trifft an der echten Bibliothek nur an **261 von 365** Tagen etwas,
  /// und an 107 davon sind es hoechstens drei Aufnahmen. An den uebrigen
  /// 104 Tagen verschwand der Abschnitt wortlos – heute, am 12.
  /// September, war das so. Der Monat ist die naechstgroessere Frage, die
  /// fast immer eine Antwort hat, und sie ist genauso wahr: „im
  /// September vor 13 Jahren" behauptet nichts ueber den Tag.
  ///
  /// [hoechstensJeJahr] deckelt, was ein einzelner Jahrgang beisteuert –
  /// ohne das waere ein Monat mit 900 Aufnahmen kein Rueckblick, sondern
  /// die Zeitleiste.
  Future<List<AssetData>> assetsInDiesemMonat(
    DateTime heute, {
    int hoechstensJeJahr = 12,
  }) async {
    final kandidaten = await _erinnerungskandidaten(
      heute,
      (jahr) => (
        von: DateTime(jahr, heute.month, 0),
        bis: DateTime(jahr, heute.month + 1, 2),
      ),
    );
    final jeJahr = <int, List<String>>{};
    for (final (:id, :wann) in kandidaten) {
      if (wann.month != heute.month || wann.year == heute.year) continue;
      if (wann.day == heute.day) continue;
      final liste = jeJahr.putIfAbsent(wann.year, () => []);
      if (liste.length < hoechstensJeJahr) liste.add(id);
    }
    final treffer = [for (final l in jeJahr.values) ...l];
    if (treffer.isEmpty) return const [];
    final geladen = await (select(
      assets,
    )..where((t) => t.id.isIn(treffer))).get();
    return geladen..sort((a, b) => b.fileCreatedAt.compareTo(a.fileCreatedAt));
  }

  /// Ersetzt Original-Datei (Pfad + Prüfsumme) eines Assets nach einer
  /// Bildbearbeitung (Zuschneiden/Drehen/Spiegeln, siehe
  /// `speichereBearbeitung`). Löscht eine ggf. vorhandene konvertierte
  /// Vorschau (HEIC/RAW & Co.): nach der Bearbeitung ist die neue
  /// Originaldatei selbst bereits ein direkt darstellbares JPEG.
  ///
  /// [fileSizeBytes] ist die Grösse der neuen Datei. Ohne sie führte ein
  /// 3-MP-JPEG weiter die 68 MB seines DNG.
  ///
  /// [hatGainMap] sagt, ob die neue Datei eine Gain Map trägt (#669) – die
  /// Bearbeitung aus der Fotos-App des iPhones tut es (#704), eine am
  /// Rechner gerenderte nicht. `null` heisst „unbekannt“ und zeigt das Foto
  /// wie bisher ohne HDR.
  Future<void> setEditedAssetFile(
    String assetId, {
    required String relativePath,
    required String checksum,
    int? fileSizeBytes,
    bool? hatGainMap,
  }) => (update(assets)..where((t) => t.id.equals(assetId))).write(
    AssetsCompanion(
      relativePath: Value(relativePath),
      checksum: Value(checksum),
      hatGainMap: Value(hatGainMap),
      fileSizeBytes: fileSizeBytes == null
          ? const Value.absent()
          : Value(fileSizeBytes),
      previewRelativePath: const Value(null),
      // Ein evtl. vorhandenes entwickeltes Bild wurde für die ALTE
      // Pixel-Grundlage berechnet (vor Zuschnitt/Drehung) und würde nach
      // dem destruktiven Bearbeiten falschen Inhalt zeigen – die
      // DevelopSettings-Zeile selbst bleibt bewusst bestehen (der Nutzer
      // müsste sie sonst nach jedem Zuschnitt neu einstellen), nur der
      // veraltete gerenderte Cache wird hier zurückgesetzt.
      developedRelativePath: const Value(null),
      // Dasselbe für den Zuschnitt eines Videos (#750): Er wurde aus der
      // alten Datei geschnitten. Bei Fotos ist er ohnehin leer.
      trimmedRelativePath: const Value(null),
    ),
  );

  /// Setzt den ursprünglichen, für Menschen lesbaren Dateinamen – u.a. nach
  /// einem Restore aus einem Backup nötig: der Reimport dort liest den
  /// Namen zunächst aus dem Backup-Pfad (`originals/{yyyy}/{mm}/{id}.ext`,
  /// also der Asset-UUID statt des Originalnamens), erst
  /// [BackupService._applyMetadataExport] korrigiert ihn anschließend
  /// anhand von metadata.json.
  Future<void> setOriginalFileName(String assetId, String name) =>
      (update(assets)..where((t) => t.id.equals(assetId))).write(
        AssetsCompanion(originalFileName: Value(name)),
      );
}
