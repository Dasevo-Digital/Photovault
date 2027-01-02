part of 'database.dart';

/// Anlegen und Aufstufen des Schemas: Indizes, Volltextsuche, Hilfen der Migration.
extension Migrationsschritte on AppDatabase {
  Future<void> _createKalenderIndex() => customStatement(
    'CREATE INDEX IF NOT EXISTS idx_assets_kalender ON assets(is_trashed,is_locked,coalesce(datum_von,file_created_at))',
  );

  /// Ohne Statistik hält der Planer „nicht im Papierkorb, nicht gesperrt“
  /// für eine scharfe Bedingung, obwohl sie fast alles trifft, und wählt die
  /// falschen Wege: An 100.000 Fotos kostete allein das die Alben über eine
  /// Sekunde. 0x10002 prüft alle Tabellen beim Öffnen; ist nichts zu tun,
  /// kostet es nichts. Ohne `analysis_limit`: Damit wurde die Reparatur beim
  /// Öffnen zehnmal so langsam.
  Future<void> statistikPflegen() =>
      customStatement('PRAGMA optimize = 0x10002');

  /// Baut den Volltextindex samt [_suchindexNummern] und Auslösern ganz neu
  /// aus den Aufnahmen – für neue Bibliotheken, in der Wanderung und beim
  /// Öffnen, wenn die Auslöser nicht die von [_suchindexAusloeser] sind
  /// (siehe [suchindexOhneStufe]).
  ///
  /// Wegwerfen und neu anlegen statt `DELETE FROM`: FTS5 kennt kein
  /// ALTER TABLE, und ein DELETE müsste jede Zeile einzeln aus dem Index
  /// austragen.
  Future<void> _createAssetSearchFts() async {
    for (final name in _suchindexAusloeser.keys) {
      await customStatement('DROP TRIGGER IF EXISTS $name');
    }
    await customStatement('DROP TABLE IF EXISTS asset_search_fts');
    await customStatement('DROP TABLE IF EXISTS $_suchindexNummern');
    await customStatement('''
      CREATE VIRTUAL TABLE asset_search_fts USING fts5(
        asset_id UNINDEXED,
        original_file_name,
        description,
        ocr_text,
        ai_caption,
        ai_caption_de,
        transkript,
        tokenize = 'unicode61 remove_diacritics 2'
      )
    ''');
    await customStatement(
      'CREATE TABLE $_suchindexNummern '
      '(nr INTEGER PRIMARY KEY, asset_id TEXT NOT NULL UNIQUE)',
    );
    await customStatement(
      'INSERT INTO $_suchindexNummern (asset_id) SELECT id FROM assets',
    );
    await customStatement('''
      INSERT INTO asset_search_fts
        (rowid, asset_id, original_file_name, description, ocr_text,
         ai_caption, ai_caption_de, transkript)
      SELECT n.nr, a.id, a.original_file_name, coalesce(a.description, ''),
             coalesce(a.ocr_text, ''), coalesce(a.ai_caption, ''),
             coalesce(a.ai_caption_de, ''), coalesce(a.transkript, '')
      FROM assets a JOIN $_suchindexNummern n ON n.asset_id = a.id
    ''');
    for (final sql in _suchindexAusloeser.values) {
      await customStatement(sql);
    }
  }

  /// Welche Zeile des Volltextindex zu welcher Aufnahme gehört (#672).
  ///
  /// FTS5 findet eine Zeile nur über ihre `rowid` schnell; `asset_id` ist
  /// dort eine Spalte ohne Index (`UNINDEXED`). Die Auslöser löschten bis
  /// 3.87 mit `WHERE asset_id = old.id` und lasen dafür jedes Mal den ganzen
  /// Index: 22 ms je Textänderung und 19 ms je endgültig gelöschtem Foto bei
  /// 100.000 Fotos, linear wachsend – den Papierkorb mit 5.000 Fotos zu
  /// leeren dauerte so rund anderthalb Minuten. Über diese Tabelle ist es
  /// ein Griff über den Schlüssel, gleich schnell bei 5.000 wie bei 50.000
  /// Fotos.
  ///
  /// Eine eigene Nummer statt `assets.rowid`: Die Aufnahmen haben keinen
  /// INTEGER PRIMARY KEY, und dann darf `VACUUM` (Sicherung, Abzug für die
  /// Geräte) ihre rowid neu vergeben. `nr` ist der Schlüssel dieser Tabelle
  /// und bleibt. Der Name beginnt mit `asset_search_fts` und hält die
  /// Tabelle damit aus dem Abgleich heraus: Jede Datenbank baut ihren Index
  /// aus ihren eigenen Aufnahmen.
  static const _suchindexNummern = 'asset_search_fts_nr';

  /// Nimmt die Indexzeile der Aufnahme [id] heraus (`old.id`/`new.id`).
  static String _indexzeileWeg(String id) =>
      '''

  DELETE FROM asset_search_fts
    WHERE rowid = (SELECT nr FROM $_suchindexNummern WHERE asset_id = $id);
  DELETE FROM $_suchindexNummern WHERE asset_id = $id;''';

  /// Schreibt die Indexzeile von `new` – und nimmt vorher eine heraus, die
  /// unter derselben Kennung noch steht. Ein `INSERT OR REPLACE` löscht die
  /// alte Zeile, ohne den Lösch-Auslöser zu rufen (SQLite tut das nur mit
  /// `recursive_triggers`); der Abgleich tat das bis 3.87 mit jeder Zeile
  /// vom Server, und jede Änderung liess den alten Text im Index zurück
  /// (#673). Eine ältere Fassung der App, die noch so schreibt, räumt damit
  /// trotzdem auf.
  static final _indexzeileNeu =
      '''
${_indexzeileWeg('new.id')}
  INSERT INTO $_suchindexNummern (asset_id) VALUES (new.id);
  INSERT INTO asset_search_fts
    (rowid, asset_id, original_file_name, description, ocr_text,
     ai_caption, ai_caption_de, transkript)
  SELECT nr, new.id, new.original_file_name, coalesce(new.description, ''),
         coalesce(new.ocr_text, ''), coalesce(new.ai_caption, ''),
         coalesce(new.ai_caption_de, ''), coalesce(new.transkript, '')
  FROM $_suchindexNummern WHERE asset_id = new.id;''';

  /// Die drei Auslöser, die den Volltextindex mitführen – Name und SQL, so
  /// wie SQLite es in `sqlite_master` ablegt. [suchindexOhneStufe] erkennt
  /// daran, ob eine Bibliothek sie schon hat.
  ///
  /// **`UPDATE OF` genügt nicht.** Es feuert, sobald eine der Spalten in
  /// der SET-Klausel STEHT – nicht erst, wenn sich ihr Wert ändert. drift
  /// schreibt bei `update(...).write(...)` regelmässig ganze Zeilen zurück,
  /// und die Durchgänge (Texterkennung, Bildbeschreibung) tun das für die
  /// ganze Bibliothek. Gemessen kostete ein Zeilen-UPDATE mit Auslöser
  /// 1,56 ms gegen 0,03 ms ohne. Der Preis war nicht das Neuschreiben des
  /// Index, sondern das Suchen der alten Zeile im ganzen Index (siehe
  /// [_suchindexNummern]); die Bedingung spart die Arbeit trotzdem, für
  /// lauter unveränderten Text.
  ///
  /// `IS NOT` und nicht `<>`: Nur `IS NOT` vergleicht NULL richtig. Mit
  /// `<>` wäre jeder Übergang von oder nach NULL unbemerkt geblieben – und
  /// genau so sieht das erste Beschreiben eines leeren Feldes aus.
  ///
  /// Ändert sich die Kennung selbst, wandert die Indexzeile mit; sonst
  /// stünde in den Nummern eine Kennung, die es nicht mehr gibt.
  static final _suchindexAusloeser = {
    'assets_fts_insert':
        'CREATE TRIGGER assets_fts_insert AFTER INSERT ON assets BEGIN'
        '$_indexzeileNeu\nEND',
    'assets_fts_update':
        '''
CREATE TRIGGER assets_fts_update
AFTER UPDATE OF id, original_file_name, description, ocr_text, ai_caption,
  ai_caption_de, transkript
ON assets
WHEN new.id IS NOT old.id
  OR new.original_file_name IS NOT old.original_file_name
  OR new.description IS NOT old.description
  OR new.ocr_text IS NOT old.ocr_text
  OR new.ai_caption IS NOT old.ai_caption
  OR new.ai_caption_de IS NOT old.ai_caption_de
  OR new.transkript IS NOT old.transkript
BEGIN${_indexzeileWeg('old.id')}$_indexzeileNeu
END''',
    'assets_fts_delete':
        'CREATE TRIGGER assets_fts_delete AFTER DELETE ON assets BEGIN'
        '${_indexzeileWeg('old.id')}\nEND',
  };

  /// Setzt beim Öffnen die Auslöser des Volltextindex auf die von
  /// [_suchindexAusloeser] und baut den Index dabei einmal neu (#672,
  /// #673) – ohne eigene Schemastufe, wie [indizesOhneStufe].
  ///
  /// **Warum ohne Stufe.** Eine neue Stufe hiesse, dass verbundene Geräte
  /// und Server nicht mehr abgleichen, bis alle dieselbe Fassung haben
  /// (`AbgleichsschemaAnders`) – das Telefon also, bis der App Store die
  /// neue Fassung freigibt. Index, Nummern und Auslöser gehören aber zu
  /// keiner abgeglichenen Tabelle, und eine ältere Fassung arbeitet mit den
  /// neuen Auslösern genauso: Sie legt sie nur in der Wanderung an, nie
  /// beim Öffnen.
  ///
  /// **Warum neu aufbauen.** In einer verbundenen Kopie stehen aus der Zeit
  /// vor #673 zu jeder Änderung vom Server alte Indexzeilen, mit Text, den
  /// jemand geändert oder gelöscht hat: Die Suche fand ihn weiter, und er
  /// stand lesbar in der Datei. Der Neubau aus den Aufnahmen lässt nur die
  /// jetzigen Texte übrig, und erst er füllt die Nummern.
  ///
  /// Ist alles schon so, kostet es eine Abfrage auf `sqlite_master`.
  Future<void> suchindexOhneStufe() async {
    String ohneLeerraum(String? sql) =>
        (sql ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    final da = {
      for (final z in await customSelect(
        'SELECT name, sql FROM sqlite_master '
        "WHERE (type = 'trigger' AND tbl_name = 'assets' "
        "AND name LIKE 'assets~_fts~_%' ESCAPE '~') "
        "OR (type = 'table' AND name = '$_suchindexNummern')",
      ).get())
        z.read<String>('name'): ohneLeerraum(z.readNullable<String>('sql')),
    };
    final passt =
        da.containsKey(_suchindexNummern) &&
        da.length == _suchindexAusloeser.length + 1 &&
        _suchindexAusloeser.entries.every(
          (e) => da[e.key] == ohneLeerraum(e.value),
        );
    if (passt) return;
    await transaction(_createAssetSearchFts);
  }

  /// Bestückt AiTagVocabulary mit dem ursprünglichen, festen Begriffs-Array
  /// – für Neuinstallationen ([onCreate], das NICHT durch [onUpgrade] läuft)
  /// ebenso wie für das Upgrade bestehender Installationen auf v24.
  Future<void> _seedAiTagVocabulary() => batch(
    (b) => b.insertAll(aiTagVocabulary, [
      for (final term in defaultAiTagVocabulary)
        AiTagVocabularyCompanion.insert(term: term),
    ]),
  );

  /// Indizes für die im Betrieb häufigsten Filter/Sortierungen – ohne sie
  /// degenerieren mehrere Abfragen (Timeline/Alben/Personen-Ansicht, die
  /// Personen-/Album-Filter in [searchAssets]) bei wachsender Bibliothek zu
  /// vollständigen Tabellen-Scans, siehe die einzelnen Abfragen weiter unten.
  /// In einer eigenen Methode, damit sowohl frisch angelegte Datenbanken
  /// ([onCreate]) als auch bestehende (Migration `from < 11`) dieselben
  /// Indizes bekommen.
  /// Der Index für „gehört diese Aufnahme schon zu einer Reise?".
  ///
  /// In einer eigenen Routine und aus **beiden** Wegen aufgerufen – aus
  /// [onCreate] wie aus der Migration. Ein Index, den nur bestehende
  /// Bibliotheken bekommen, fehlt genau dort, wo niemand ihn vermisst:
  /// bei der Neuinstallation.
  Future<void> _createIndicesV51(Migrator m) => customStatement(
    'CREATE INDEX IF NOT EXISTS idx_reise_aufnahme_asset '
    'ON reise_aufnahmen (asset_id)',
  );

  /// Indizes, die keine eigene Schemastufe brauchen (#268): Ein Index
  /// ändert keine Zeile, und eine ältere Fassung öffnet die Bibliothek mit
  /// ihm genauso. `IF NOT EXISTS` macht jedes weitere Öffnen zum Nullschritt.
  ///
  /// Die Stapel einer Aufnahme (`assetsInStack`, `sichtbaresTitelbild`) und
  /// ihr Live-Photo-Partner (`zugehoerige`) lasen ohne sie die ganze
  /// Tabelle – am Server bei 8922 Aufnahmen eine Millisekunde, aber teils
  /// je Stapel in einer Schleife. Teilindizes: Die meisten Aufnahmen
  /// gehören zu keinem Stapel und keinem Partner.
  Future<void> indizesOhneStufe() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_beschriftungen_album_zeit '
      'ON beschriftungsvorschlaege (album_id, angelegt DESC, id DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_beschriftungen_offen '
      'ON beschriftungsvorschlaege (album_id, zustand)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_beschriftungen_asset '
      'ON beschriftungsvorschlaege (asset_id)',
    );
    // Der Index der Zeitleiste trägt alles, was Zählungen und Monate lesen:
    // Kalt las eine Monatsliste sonst 84 MB statt 6 MB. Erst der neue, dann
    // weg mit dem alten.
    //
    // Seit dem Archiv (#304) gehört `is_archived` dazu, sonst müsste jede
    // Zählung der Zeitleiste wieder in die Zeilen greifen. Seit der
    // Datierung ebenso `datum_von` und `datum_genauigkeit`: Jahr und Monat
    // einer Aufnahme lesen sie, und ohne sie lasen die Zählungen des
    // Kalenders wieder die ganze Tabelle. Ein Index ohne eine dieser
    // Spalten (von davor) wird deshalb ersetzt.
    final spalten = {
      for (final z in await customSelect(
        "SELECT name FROM pragma_index_info('idx_assets_sichtbar')",
      ).get())
        z.read<String>('name'),
    };
    if (spalten.isNotEmpty &&
        !spalten.containsAll(const [
          'is_archived',
          'datum_von',
          'datum_genauigkeit',
        ])) {
      await customStatement('DROP INDEX idx_assets_sichtbar');
    }
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_assets_sichtbar ON assets ('
      'is_trashed, is_locked, file_created_at DESC, id DESC, '
      'type, linked_asset_id, stack_id, is_stack_cover, is_archived, '
      'datum_von, datum_genauigkeit)',
    );
    await customStatement(
      'DROP INDEX IF EXISTS idx_assets_trashed_locked_created',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_faces_person_asset '
      'ON faces (person_id, asset_id)',
    );
    await customStatement('DROP INDEX IF EXISTS idx_faces_person_id');
    // Tierfunde je Aufnahme (Angaben, Löschen) und je Tier (Suche nach dem
    // Namen, Anzahlen) – wie die Gesichter (#542).
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tierfunde_asset '
      'ON tierfunde (asset_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tierfunde_tier_asset '
      'ON tierfunde (tier_id, asset_id)',
    );
    // Der Partner eines Live Photos: Der Import jeder Datei las sonst alle
    // unverknüpften Aufnahmen.
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_assets_dateiname '
      'ON assets (original_file_name COLLATE NOCASE)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_assets_stack_id '
      'ON assets (stack_id) WHERE stack_id IS NOT NULL',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_assets_linked_asset_id '
      'ON assets (linked_asset_id) WHERE linked_asset_id IS NOT NULL',
    );
    // Die Fotos eines Schlagworts: Die Suche am Handy und im Browser fragt
    // je Wort `tag_id IN (…)`, das Aufräumen unbenutzter Schlagwörter je
    // Kandidat, ob ihn noch ein Foto trägt. Der Primärschlüssel beginnt
    // mit `asset_id` und hilft dabei nicht – jede dieser Fragen las die
    // ganze Tabelle, mit KI-Schlagwörtern bis zu fünf Zeilen je Foto.
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_asset_tags_tag '
      'ON asset_tags (tag_id, asset_id)',
    );
    // Standen bis 3.80 nur im Weg der Wanderung (Stufen 40 und 42): Eine
    // neu angelegte Bibliothek bekam sie nie, und die Verwandten einer
    // Person und ihre Ereignisse lasen dort die ganze Tabelle (#536).
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_beziehung_andere '
      'ON person_beziehungen (andere_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_ereignis_person '
      'ON lebensereignisse (person_id)',
    );
    await _sortierindizes();
  }

  /// Je ein Index für die Reihenfolgen der Kachelwand ausser dem
  /// Aufnahmedatum (das trägt `idx_assets_kalender`), siehe
  /// [sortierungSql] (#536).
  ///
  /// **Aufbau.** Vorn `is_trashed, is_locked` – beide stehen als Gleichheit
  /// in jeder Abfrage der Kachelwand, ob als Wert (`rasterSichtbar`) oder als
  /// gebundener Parameter (drift). Ein Teilindex `WHERE is_trashed = 0 AND
  /// is_locked = 0` wäre kleiner, aber SQLite nimmt ihn nur, wenn die
  /// Abfrage dieselbe Bedingung **als Wert** nennt; die Fassung des
  /// Abfragebauers ginge leer aus. Danach die Spalten hinter `ORDER BY`
  /// samt dem zweiten Schlüssel: Ohne ihn bliebe bei der Bewertung (fast
  /// alles 0) die Sortierung einer riesigen Gruppe im Speicher übrig.
  /// Aufsteigend angelegt, weil SQLite einen Index auch rückwärts liest;
  /// nur beim Namen läuft der zweite Schlüssel gegen den ersten.
  Future<void> _sortierindizes() async {
    const datum = 'coalesce(datum_von,file_created_at)';
    for (final (name, spalten) in const [
      ('idx_assets_sortierung_import', 'imported_at, $datum'),
      (
        'idx_assets_sortierung_name',
        'original_file_name COLLATE NOCASE, $datum DESC',
      ),
      ('idx_assets_sortierung_bewertung', 'rating, $datum'),
      ('idx_assets_sortierung_groesse', 'file_size_bytes, $datum'),
    ]) {
      await customStatement(
        'CREATE INDEX IF NOT EXISTS $name '
        'ON assets (is_trashed, is_locked, $spalten)',
      );
    }
  }

  Future<void> _createIndicesV55(Migrator m) async {
    // Die Punkte einer Spur werden immer am Stück und in ihrer
    // Reihenfolge geholt; ohne Index wäre das bei zehntausend Punkten je
    // Spur ein Durchlauf über alle Spuren.
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_spurpunkte_spur '
      'ON spurpunkte (spur_id, nummer)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_spuren_aktivitaet '
      'ON spuren (aktivitaet_id)',
    );
  }

  Future<void> _createIndicesV54(Migrator m) async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_aktivitaet_aufnahme_asset '
      'ON aktivitaet_aufnahmen (asset_id)',
    );
    // Die Aktivitäten einer Reise werden bei jedem Öffnen einer Reise
    // geholt; ohne Index ist das ein Durchlauf über alle.
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_aktivitaeten_reise '
      'ON aktivitaeten (reise_id)',
    );
  }

  Future<void> _createPerformanceIndices(Migrator m) async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_assets_trashed_locked_created '
      'ON assets (is_trashed, is_locked, file_created_at DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_assets_location '
      'ON assets (location_country, location_state, location_city)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_faces_asset_id ON faces (asset_id)',
    );
    // Teilindex, nicht vollständig: Nur ein kleiner Teil aller Gesichter ist
    // beiseitegelegt, und genau danach wird gefragt. Gemessen an 17.836
    // Gesichtern / 7.988 Fotos: ohne Index 8,3 ms, mit Teilindex 0,49 ms.
    // Ein vollständiger Index über is_ignored brachte nichts – der Planer
    // benutzt ihn nicht, weil die Spalte für den Regelfall (0) nichts
    // eingrenzt.
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_faces_ignored '
      'ON faces (is_ignored) WHERE is_ignored = 1',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_faces_person_id ON faces (person_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_album_assets_asset_id ON album_assets (asset_id)',
    );
  }

  /// Zusätzliche Indizes ab Version 14: Papierkorb-Sortierung nach Alter
  /// (für den automatischen Ablauf sowie die Papierkorb-Ansichten),
  /// Kartenansicht (nur Fotos mit GPS-Koordinaten) und Backup-Status – alle
  /// drei filtern bei einer sehr großen Bibliothek sonst auf einem
  /// Großteil der Tabelle, ohne dass die bestehenden Indizes (siehe
  /// [_createPerformanceIndices]) dafür etwas hergeben. Die Teilindizes
  /// ("WHERE ...") halten die jeweils indexierte Zeilenmenge klein (nur
  /// GPS-Fotos bzw. noch nicht gesicherte Fotos) statt die komplette
  /// Tabelle zu indexieren.
  Future<void> _createIndicesV14(Migrator m) async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_assets_trashed_at '
      'ON assets (is_trashed, trashed_at DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_assets_gps '
      'ON assets (latitude, longitude) WHERE latitude IS NOT NULL',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_assets_not_backed_up '
      'ON assets (is_trashed, is_locked) WHERE backed_up = 0',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_assets_not_auto_backed_up '
      'ON assets (is_trashed, is_locked) WHERE auto_backed_up = 0',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_assets_camera '
      'ON assets (camera_make, camera_model)',
    );
  }

  /// Füllt [Assets.dateiformat] für den Bestand aus dem Dateinamen.
  ///
  /// **Eine einzige Anweisung, nicht ein Aufruf je Foto.** Bei 8.000
  /// Fotos wäre der Unterschied noch zu verschmerzen; bei 100.000 wäre es
  /// eine Migration, bei der man denkt, die App sei hängen geblieben.
  ///
  /// Die Endung ist alles hinter dem LETZTEN Punkt – `rindex` statt
  /// `instr`. Ein Dateiname wie `Urlaub.2019.jpg` hat zwei Punkte, und
  /// `2019.jpg` wäre kein Format.
  ///
  /// Namen ohne Punkt bleiben `NULL`: Sie haben kein Format, und das ist
  /// etwas anderes als ein unbekanntes.
  Future<void> _trageDateiformateNach() => customStatement(
    'UPDATE assets SET dateiformat = nullif(lower(substr('
    '  original_file_name,'
    '  length(rtrim(original_file_name,'
    "    replace(original_file_name, '.', ''))) + 1)), '') "
    'WHERE dateiformat IS NULL '
    "  AND instr(original_file_name, '.') > 0",
  );

  /// Index für den Formatfilter. Teilindex: Fotos ohne Format sind der
  /// seltene Fall und werden nie gesucht.
  Future<void> _createIndicesV48(Migrator m) => customStatement(
    'CREATE INDEX IF NOT EXISTS idx_assets_dateiformat '
    'ON assets (dateiformat) WHERE dateiformat IS NOT NULL',
  );

  /// Legt [spalte] nur an, wenn sie in [tabellenName] noch fehlt.
  ///
  /// Bestimmt für vorhandene Zuordnungen nachträglich die Herkunft.
  ///
  /// **Das ist eine Vermutung, und sie muss eine bleiben.** Bis Fassung 56
  /// stand nirgends, wer ein Schlagwort vergeben hat; rückwirkend lässt es
  /// sich nur erschliessen. Die Regel ist bewusst eng:
  ///
  /// Als `ki` gilt eine Zuordnung nur, wenn **beides** zutrifft – der
  /// Begriff steht im Vokabular der Bilderkennung, **und** das Foto ist
  /// nachweislich durch die Verschlagwortung gelaufen (`ai_tags_scanned`).
  /// Nur solche Zeilen kann die Bilderkennung überhaupt erzeugt haben.
  ///
  /// **Was schiefgehen kann, und was es kostet:** Wer selbst „Strand" an
  /// ein Foto geschrieben hat, das später durch die Verschlagwortung lief,
  /// bekommt seine Zuordnung als `ki` gestempelt. Beim Sperren dieses Fotos
  /// verschwindet sie dann – und kommt beim Entsperren zurück, sofern die
  /// Bilderkennung sie erneut vorschlägt. Der Schaden trifft also nur, wer
  /// ein Foto sperrt, und auch dort nur einen Begriff, den das Programm
  /// ohnehin für passend hält.
  ///
  /// Andersherum wäre der Schaden dauerhaft: Alles auf `hand` zu stempeln
  /// hiesse, dass in jeder gewachsenen Bibliothek genau die Schlagwörter
  /// weiter im Klartext stehen, deretwegen diese Spalte angelegt wurde.
  Future<void> _bestimmeTagquelleNachtraeglich() => customUpdate(
    'UPDATE asset_tags SET quelle = ? '
    'WHERE tag_id IN (SELECT t.id FROM tags t '
    '                 JOIN ai_tag_vocabulary v ON v.term = t.name) '
    '  AND asset_id IN (SELECT a.id FROM assets a '
    '                   WHERE a.ai_tags_scanned = 1)',
    variables: const [Variable<String>(Tagquelle.ki)],
    updates: {assetTags},
  );

  /// Schützt gegen den Fall, dass eine Datenbank bereits auf eine
  /// Schemaversion gestempelt wurde, deren Migration die Spalte gar nicht
  /// angelegt hat – dann würde ein blindes addColumn beim Nachholen mit
  /// "duplicate column" scheitern und der Start bräche ab.
  Future<void> _addColumnIfMissing(
    Migrator m,
    TableInfo table,
    GeneratedColumn spalte,
    String tabellenName,
    String spaltenName,
  ) async {
    final vorhanden = await customSelect(
      'PRAGMA table_info($tabellenName)',
    ).get();
    final namen = vorhanden.map((r) => r.data['name'] as String).toSet();
    if (namen.contains(spaltenName)) return;
    await m.addColumn(table, spalte);
  }

  /// **Die Schritte stehen aufsteigend, und das ist eine Zusage.**
  ///
  /// Ein Schritt darf voraussetzen, was die niedrigeren angelegt
  /// haben – Schritt 65 biegt Zuordnungen in `aktivitaet_aufnahmen`
  /// um, und diese Tabelle entsteht in Schritt 54.
  ///
  /// Ab Schritt 48 standen sie einmal absteigend: 71, 70, 69 … 48.
  /// Fuer eine Bibliothek ab Fassung 54 fiel das nie auf, weil die
  /// betroffenen Schritte dort gar nicht mehr laufen. Eine aeltere
  /// liess sich dagegen **gar nicht mehr oeffnen** – Schritt 65
  /// schrieb in eine Tabelle, die Schritt 54 erst spaeter anlegte,
  /// und die Migration brach mit „no such table" ab. Gefunden an
  /// einer Bibliothek der Fassung 27 (30.08. angelegt, nie wieder
  /// geoeffnet), nicht durch Codelesen.
  ///
  /// `pruefstand_migration_reihenfolge_test.dart` haelt die
  /// Reihenfolge fest, damit ein neuer Schritt nicht wieder oben
  /// einsortiert wird.
  Future<void> stufeAuf(Migrator m, int from, int to) async {
    if (from < 2) {
      await m.addColumn(assets, assets.facesScanned);
    }
    if (from < 3) {
      await m.addColumn(assets, assets.previewRelativePath);
    }
    if (from < 4) {
      await m.addColumn(assets, assets.linkedAssetId);
    }
    if (from < 5) {
      await m.addColumn(assets, assets.latitude);
      await m.addColumn(assets, assets.longitude);
    }
    if (from < 6) {
      await m.addColumn(assets, assets.isLocked);
      await m.createTable(privacySettings);
    }
    if (from < 7) {
      await m.addColumn(privacySettings, privacySettings.kdfSalt);
      await m.addColumn(privacySettings, privacySettings.wrappedMasterKeyNonce);
      await m.addColumn(privacySettings, privacySettings.wrappedMasterKey);
      // Das alte Schema (Version 6) hat "gesperrte" Fotos nie
      // tatsächlich verschlüsselt, nur aus den normalen Ansichten
      // gefiltert. Ein bestehender PIN-Hash lässt sich nicht sicher
      // ins neue Master-Key-Schema übernehmen (der Klartext-PIN ist
      // aus einem Hash nicht rekonstruierbar) – deshalb hier
      // zurückgesetzt. Da unter Version 6 ohnehin nie verschlüsselt
      // wurde, ist "entsperren" das einzig korrekte Verhalten (es
      // geht nichts verloren, nur der PIN-Schutz muss neu
      // eingerichtet werden, jetzt mit echter Verschlüsselung).
      await (update(assets)..where((t) => t.isLocked.equals(true))).write(
        const AssetsCompanion(isLocked: Value(false)),
      );
      await delete(privacySettings).go();
    }
    if (from < 8) {
      await m.addColumn(assets, assets.autoBackedUp);
      await m.createTable(backupSettings);
    }
    if (from < 9) {
      await m.addColumn(assets, assets.cameraMake);
      await m.addColumn(assets, assets.cameraModel);
      await m.addColumn(assets, assets.lensModel);
      await m.addColumn(assets, assets.focalLengthMm);
      await m.addColumn(assets, assets.fNumber);
      await m.addColumn(assets, assets.iso);
      await m.addColumn(assets, assets.exposureTimeSeconds);
    }
    if (from < 10) {
      await m.addColumn(assets, assets.locationCountry);
      await m.addColumn(assets, assets.locationState);
      await m.addColumn(assets, assets.locationCity);
    }
    if (from < 11) {
      await _createPerformanceIndices(m);
    }
    if (from < 12) {
      await m.createTable(savedSearches);
    }
    if (from < 13) {
      await m.createTable(trashSettings);
    }
    if (from < 14) {
      await _createIndicesV14(m);
    }
    if (from < 15) {
      await m.createTable(cameraPresets);
      await m.createTable(cameraPresetTags);
    }
    if (from < 16) {
      await m.addColumn(assets, assets.developedRelativePath);
      await m.createTable(developSettings);
    }
    if (from < 17) {
      await m.addColumn(assets, assets.rating);
      await m.addColumn(assets, assets.colorLabel);
      await m.addColumn(assets, assets.ocrText);
      await m.addColumn(assets, assets.ocrScanned);
      await m.addColumn(assets, assets.sharpnessScore);
    }
    if (from < 18) {
      await m.createTable(developHistory);
    }
    if (from < 19) {
      await m.addColumn(assets, assets.trimmedRelativePath);
      await m.createTable(videoTrims);
    }
    if (from < 20) {
      await m.addColumn(assets, assets.stackId);
      await m.addColumn(assets, assets.isStackCover);
      await m.addColumn(assets, assets.stackSize);
    }
    if (from < 21) {
      await m.createTable(developMasks);
    }
    if (from < 22) {
      await m.addColumn(assets, assets.aiCaption);
      await m.addColumn(assets, assets.aiCaptionScanned);
    }
    if (from < 23) {
      await m.createTable(appSettings);
    }
    if (from < 24) {
      await m.createTable(aiTagVocabulary);
      await _seedAiTagVocabulary();
    }
    if (from < 25) {
      await m.addColumn(faces, faces.eyeOpenScore);
    }
    if (from < 26) {
      await m.addColumn(developMasks, developMasks.shapeDefinitionJson);
    }
    if (from < 27) {
      await m.addColumn(assets, assets.restoredRelativePath);
      await m.createTable(restoreJobs);
    }
    if (from < 28) {
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.autoAnalyzeAfterImport,
        'app_settings',
        'auto_analyze_after_import',
      );
    }
    if (from < 29) {
      // Beide bewusst nachgeholt: Eine fehlerhafte Zwischenfassung hat
      // Datenbanken als Version 28 gestempelt, ohne die zugehörige
      // Spalte anzulegen. Ohne dieses Nachholen bliebe eine so
      // markierte Datenbank dauerhaft unbrauchbar, weil Drift die
      // Migration für erledigt hält und nie erneut ausführt.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.autoAnalyzeAfterImport,
        'app_settings',
        'auto_analyze_after_import',
      );
      await _addColumnIfMissing(
        m,
        backupSettings,
        backupSettings.autoBackupMaxMbPerRun,
        'backup_settings',
        'auto_backup_max_mb_per_run',
      );
    }
    if (from < 30) {
      await m.createTable(automationRules);
      await m.createTable(automationRuleTags);
    }
    if (from < 31) {
      await _addColumnIfMissing(
        m,
        assets,
        assets.aiTagsScanned,
        'assets',
        'ai_tags_scanned',
      );
    }
    if (from < 32) {
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.watchedFolderPath,
        'app_settings',
        'watched_folder_path',
      );
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.watchedFolderToken,
        'app_settings',
        'watched_folder_token',
      );
    }
    if (from < 33) {
      // Tonwertkurve und Farbmischer. Beide nullable, `null` = neutral
      // – vorhandene Entwicklungen bleiben dadurch unverändert
      // gültig, es ist nichts nachzutragen.
      await _addColumnIfMissing(
        m,
        developSettings,
        developSettings.toneCurveJson,
        'develop_settings',
        'tone_curve_json',
      );
      await _addColumnIfMissing(
        m,
        developSettings,
        developSettings.colorMixerJson,
        'develop_settings',
        'color_mixer_json',
      );
      await _addColumnIfMissing(
        m,
        developHistory,
        developHistory.toneCurveJson,
        'develop_history',
        'tone_curve_json',
      );
      await _addColumnIfMissing(
        m,
        developHistory,
        developHistory.colorMixerJson,
        'develop_history',
        'color_mixer_json',
      );
    }
    if (from < 34) {
      // Lernende Gesichtserkennung. Ohne Rückmeldungen verhält sich
      // alles wie bisher: Die persönliche Schwelle bleibt null, es
      // gilt die allgemeine.
      await m.createTable(faceMatchFeedback);
      await _addColumnIfMissing(
        m,
        people,
        people.similarityThreshold,
        'people',
        'similarity_threshold',
      );
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.faceSimilarityThreshold,
        'app_settings',
        'face_similarity_threshold',
      );
    }
    if (from < 35) {
      // Übersetzung. Beide Schalter stehen auf aus, vorhandene
      // englische Beschreibungen bleiben unangetastet – erst wer die
      // Modelle installiert und den Schalter umlegt, bekommt Deutsch.
      await _addColumnIfMissing(
        m,
        assets,
        assets.aiCaptionDe,
        'assets',
        'ai_caption_de',
      );
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.translateCaptions,
        'app_settings',
        'translate_captions',
      );
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.translateSearchAndTags,
        'app_settings',
        'translate_search_and_tags',
      );
    }
    if (from < 36) {
      // Oberflächensprache. Standard 'system' – für bestehende
      // Installationen ändert sich damit nichts, solange das System
      // auf Deutsch steht.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.sprache,
        'app_settings',
        'sprache',
      );
    }
    if (from < 37) {
      // Export-Voreinstellungen. Eine neue, anfangs leere Tabelle –
      // ohne eine einzige gespeicherte Vorgabe verhält sich der Export
      // wie bisher, die vier festen Grössen bleiben erhalten.
      await m.createTable(exportPresets);
    }
    if (from < 38) {
      // Ignorierte Gesichter. Ein Merkmal an der bestehenden Tabelle,
      // keine eigene: Die Alternative wäre eine Ausschlussliste
      // gewesen, die bei jeder Abfrage mitgejoint werden müsste – für
      // eine Eigenschaft, die genau ein Gesicht betrifft.
      await _addColumnIfMissing(
        m,
        faces,
        faces.isIgnored,
        'faces',
        'is_ignored',
      );
      // Erst nach der Spalte – ein Index auf eine noch nicht
      // existierende Spalte scheitert.
      await _createPerformanceIndices(m);
    }
    if (from < 39) {
      // Klarheit, Vignettierung und importierte Farbtabellen – in
      // beiden Tabellen, damit der Verlauf nichts fallen lässt.
      // Ausgeschrieben statt in einer Schleife: Über beide Tabellen zu
      // laufen verliert deren konkreten Typ und damit die Spalten.
      await _addColumnIfMissing(
        m,
        developSettings,
        developSettings.clarity,
        'develop_settings',
        'clarity',
      );
      await _addColumnIfMissing(
        m,
        developSettings,
        developSettings.vignette,
        'develop_settings',
        'vignette',
      );
      await _addColumnIfMissing(
        m,
        developSettings,
        developSettings.lutPath,
        'develop_settings',
        'lut_path',
      );
      await _addColumnIfMissing(
        m,
        developSettings,
        developSettings.lutStrength,
        'develop_settings',
        'lut_strength',
      );
      await _addColumnIfMissing(
        m,
        developHistory,
        developHistory.clarity,
        'develop_history',
        'clarity',
      );
      await _addColumnIfMissing(
        m,
        developHistory,
        developHistory.vignette,
        'develop_history',
        'vignette',
      );
      await _addColumnIfMissing(
        m,
        developHistory,
        developHistory.lutPath,
        'develop_history',
        'lut_path',
      );
      await _addColumnIfMissing(
        m,
        developHistory,
        developHistory.lutStrength,
        'develop_history',
        'lut_strength',
      );
    }
    if (from < 40) {
      // Stammbaum: Verwandtschaften und Lebensdaten. Beides ist rein
      // additiv – eine leere Beziehungstabelle und zwei leere Spalten
      // verhalten sich wie zuvor, der Stammbaum einer Person ohne
      // Einträge ist schlicht leer.
      await m.createTable(personBeziehungen);
      await _addColumnIfMissing(
        m,
        people,
        people.geburtsdatum,
        'people',
        'geburtsdatum',
      );
      await _addColumnIfMissing(
        m,
        people,
        people.sterbedatum,
        'people',
        'sterbedatum',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_beziehung_andere ON person_beziehungen (andere_id)',
      );
    }
    if (from < 41) {
      // Geschlecht, nur für die Verwandtschaftsbezeichnungen. Leer
      // bedeutet „nicht angegeben" – der Stammbaum zeigt dann die
      // geschlechtsneutrale Form.
      await _addColumnIfMissing(
        m,
        people,
        people.geschlecht,
        'people',
        'geschlecht',
      );
    }
    if (from < 42) {
      // Lebensereignisse. Eine neue, anfangs leere Tabelle – ohne
      // einen einzigen Eintrag verhält sich alles wie zuvor.
      await m.createTable(lebensereignisse);
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_ereignis_person '
        'ON lebensereignisse (person_id)',
      );
    }
    if (from < 43) {
      // Belichtungskorrektur und Kleinbild-Brennweite. Beide bleiben
      // für bestehende Fotos leer, bis „Kameradaten einlesen" läuft –
      // die Info-Ansicht lässt eine fehlende Angabe einfach weg.
      await _addColumnIfMissing(
        m,
        assets,
        assets.exposureBiasEv,
        'assets',
        'exposure_bias_ev',
      );
      await _addColumnIfMissing(
        m,
        assets,
        assets.focalLength35mm,
        'assets',
        'focal_length35mm',
      );
    }
    if (from < 44) {
      // Merkmal für eine von Hand geänderte Bildunterschrift. Für
      // bestehende Fotos falsch – vorher liess sie sich gar nicht
      // ändern.
      await _addColumnIfMissing(
        m,
        assets,
        assets.aiCaptionEdited,
        'assets',
        'ai_caption_edited',
      );
    }
    if (from < 45) {
      // Ausnahmen der Duplikatsuche. Neue, anfangs leere Tabelle –
      // ohne einen einzigen Eintrag verhält sich die Suche wie zuvor.
      await m.createTable(duplikatAusnahmen);
    }
    if (from < 46) {
      // Der Lichter-Regler. Vorgabe 0 heisst neutral: Jede bereits
      // gespeicherte Entwicklung sieht nach der Migration genauso
      // aus wie davor – niemand findet sein Bild verändert vor.
      await _addColumnIfMissing(
        m,
        developSettings,
        developSettings.highlights,
        'develop_settings',
        'highlights',
      );
      await _addColumnIfMissing(
        m,
        developMasks,
        developMasks.highlights,
        'develop_masks',
        'highlights',
      );
      await _addColumnIfMissing(
        m,
        developHistory,
        developHistory.highlights,
        'develop_history',
        'highlights',
      );
    }
    if (from < 47) {
      // Benannte Entwicklungs-Vorgaben. Neue, anfangs leere Tabelle –
      // ohne einen einzigen Eintrag verhält sich alles wie zuvor.
      await m.createTable(developPresets);
    }
    if (from < 48) {
      // Dateiformat als eigene, indexierte Spalte – Suche nach
      // „nur DNG" ohne Tabellen-Scan.
      await _addColumnIfMissing(
        m,
        assets,
        assets.dateiformat,
        'assets',
        'dateiformat',
      );
      await _trageDateiformateNach();
      await _createIndicesV48(m);
    }
    if (from < 49) {
      // Die zuletzt gewählte Kartenansicht überdauert jetzt das
      // Schliessen des Bildschirms.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.kartenansicht,
        'app_settings',
        'kartenansicht',
      );
    }
    if (from < 50) {
      // Lebensereignisse bekommen eine Koordinate zum Ortsnamen.
      // Beide Spalten leer: Das Nachtragen läuft nicht hier,
      // sondern beim ersten Start mit geladenem GeoNames-Auszug
      // (siehe LibraryState.trageEreignisorteNach) – ohne den
      // Datensatz gäbe es nichts einzutragen, und eine Migration,
      // die auf einen optionalen Download wartet, wäre eine
      // Migration, die manchmal nicht fertig wird.
      await _addColumnIfMissing(
        m,
        lebensereignisse,
        lebensereignisse.ortBreite,
        'lebensereignisse',
        'ort_breite',
      );
      await _addColumnIfMissing(
        m,
        lebensereignisse,
        lebensereignisse.ortLaenge,
        'lebensereignisse',
        'ort_laenge',
      );
    }
    if (from < 51) {
      // Reisen. Drei neue, anfangs leere Tabellen – ohne einen
      // einzigen Eintrag verhält sich alles wie zuvor.
      await m.createTable(reisen);
      await m.createTable(reiseAufnahmen);
      await m.createTable(verworfeneReisen);
      await _createIndicesV51(m);
    }
    if (from < 52) {
      // Selbst gesetzte Ortsmarken. Neue, anfangs leere Tabelle –
      // solange niemand einen Haken setzt, zählt die Weltkarte
      // genau wie vorher nur die Fotos.
      await m.createTable(ortsmarken);
    }
    if (from < 53) {
      // Die Startzeit der KI-Restaurierung. Ohne sie liess sich
      // keine ehrliche Restzeit rechnen; laufende Auftraege gibt
      // es beim Start ohnehin keine (siehe
      // resetStuckRunningRestoreJobs), die Spalte darf also leer
      // beginnen.
      await _addColumnIfMissing(
        m,
        restoreJobs,
        restoreJobs.startedAt,
        'restore_jobs',
        'started_at',
      );
    }
    if (from < 54) {
      // Aktivitäten. Drei neue, anfangs leere Tabellen – ohne
      // einen einzigen Eintrag verhält sich alles wie zuvor.
      await m.createTable(aktivitaeten);
      await m.createTable(aktivitaetAufnahmen);
      await m.createTable(verworfeneAktivitaeten);
      await _createIndicesV54(m);
    }
    if (from < 55) {
      // Aufgezeichnete Spuren. Zwei neue, anfangs leere Tabellen –
      // ohne einen einzigen Eintrag verhält sich alles wie zuvor.
      await m.createTable(spuren);
      await m.createTable(spurpunkte);
      await _createIndicesV55(m);
    }
    if (from < 56) {
      // Woher ein Schlagwort stammt (siehe [Tagquelle]).
      await _addColumnIfMissing(
        m,
        assetTags,
        assetTags.quelle,
        'asset_tags',
        'quelle',
      );
      await _bestimmeTagquelleNachtraeglich();
    }
    if (from < 57) {
      // Von der Gesichtssuche ausgenommen (siehe die Spalte).
      await _addColumnIfMissing(
        m,
        assets,
        assets.faceScanExcluded,
        'assets',
        'face_scan_excluded',
      );
    }
    if (from < 58) {
      // Der eigene CARTO-Schlüssel (siehe die Spalte). Null heisst
      // „keiner" und damit invertierte OSM-Kacheln – die dunkle
      // Karte funktioniert also ohne jedes Zutun weiter, nur ohne
      // das Wasserzeichen.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.cartoSchluessel,
        'app_settings',
        'carto_schluessel',
      );
    }
    if (from < 59) {
      // Wie viele schwere Aufgaben nebeneinander laufen dürfen
      // (siehe die Spalte). Vorgabe eins = das bisherige Verhalten.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.maxGleichzeitig,
        'app_settings',
        'max_gleichzeitig',
      );
    }
    if (from < 60) {
      // Wo der erkannte Text im Bild steht (siehe die Spalte). Leer
      // fuer alles Bisherige; die Texterkennung holt es nach.
      await _addColumnIfMissing(
        m,
        assets,
        assets.ocrBoxen,
        'assets',
        'ocr_boxen',
      );
    }
    if (from < 61) {
      // Schaerfe des Gesichtsausschnitts (siehe die Spalte). Leer
      // fuer alles Bisherige; der Nachlauf holt es aus den bereits
      // gespeicherten Ausschnitten, ohne ein Foto neu zu dekodieren.
      await _addColumnIfMissing(m, faces, faces.schaerfe, 'faces', 'schaerfe');
    }
    if (from < 62) {
      // Abgelehnte Serienvorschlaege – bis hierher verschwand ein
      // „nein" mit dem Schliessen des Bildschirms.
      await m.createTable(verworfeneSerien);
    }
    if (from < 63) {
      // Die alten Augenwerte entstanden mit falscher Normierung und
      // sagten „geschlossen" zu offenen Augen. `null` heisst laut
      // Spaltendoku „noch nicht berechnet" – das ist die ehrliche
      // Auskunft, bis ein Gesichtsdurchlauf sie neu ermittelt.
      await m.database.customStatement(
        'UPDATE faces SET eye_open_score = NULL',
      );
    }
    if (from < 64) {
      // „Schon nachgesehen" beim Ortsnachtrag (siehe die Spalte).
      // `false` fuer alles Bestehende ist Absicht: Der erste Lauf
      // nach dem Umstieg geht noch einmal ueber alles – und findet
      // dabei die Videos, an die er vorher nie herankam.
      await _addColumnIfMissing(
        m,
        assets,
        assets.gpsGeprueft,
        'assets',
        'gps_geprueft',
      );
    }
    if (from < 65) {
      // Zuordnungen, die auf die VIDEOHÄLFTE eines Live Photos
      // zeigen, auf das Foto umbiegen.
      //
      // Wie es dazu kam: Die Reise-/Aktivitätserkennung sah bis
      // hierher auch die Videohälften, weil ihr die Einschränkung
      // fehlte, die überall sonst gilt (siehe
      // [aufnahmenFuerReiseerkennung]). Was daraus entstand, hing
      // davon ab, welche Hälfte gerade Datum und Ort trug – und die
      // wurden beim Videodatum (Fassung 64) und beim CR3-Nachtrag
      // nachträglich berichtigt.
      //
      // An der gewachsenen Bibliothek: 19 Zuordnungen zeigten auf
      // eine Videohälfte, nur 5 der zugehörigen Fotos waren
      // ebenfalls zugeordnet. Zwei Aktivitäten – „Gifhorn -
      // Mühlenmuseum" und „Eiluhmer Horn" – bestanden damit aus
      // sieben Videoschnipseln und keinem einzigen Foto.
      //
      // `insertOrIgnore`, dann löschen: Ist das Foto schon drin,
      // bleibt es bei ihm, und die Videozeile fällt trotzdem weg.
      // Andersherum stünde beides da und jedes Live Photo zählte
      // doppelt.
      for (final tabelle in ['aktivitaet_aufnahmen', 'reise_aufnahmen']) {
        final spalte = tabelle == 'aktivitaet_aufnahmen'
            ? 'aktivitaet_id'
            : 'reise_id';
        await m.database.customStatement('''
                INSERT OR IGNORE INTO $tabelle ($spalte, asset_id)
                SELECT z.$spalte, a.linked_asset_id
                FROM $tabelle z JOIN assets a ON a.id = z.asset_id
                WHERE a.type != 'IMAGE' AND a.linked_asset_id IS NOT NULL
              ''');
        await m.database.customStatement('''
                DELETE FROM $tabelle WHERE asset_id IN (
                  SELECT id FROM assets
                  WHERE type != 'IMAGE' AND linked_asset_id IS NOT NULL
                )
              ''');
      }
    }
    if (from < 66) {
      // Die eigene Kartenquelle (siehe die Spalten). Alles leer und
      // nicht zugestimmt = genau das bisherige Verhalten: Der
      // Eintrag taucht im Kartenmenue erst auf, wenn er ausgefuellt
      // ist.
      for (final spalte in [
        appSettings.eigeneKarteName,
        appSettings.eigeneKarteUrl,
        appSettings.eigeneKarteNennung,
        appSettings.eigeneKarteStufe,
        appSettings.eigeneKarteZugestimmt,
      ]) {
        await _addColumnIfMissing(
          m,
          appSettings,
          spalte,
          'app_settings',
          spalte.name,
        );
      }
    }
    if (from < 67) {
      // Vorgabe true = genau das bisherige Verhalten.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.karteHochaufloesend,
        'app_settings',
        'karte_hochaufloesend',
      );
    }
    if (from < 68) {
      // Beides leer = genau das bisherige Verhalten: Der Baum
      // beginnt bei der Person mit den meisten Verwandten.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.stammbaumAnsicht,
        'app_settings',
        'stammbaum_ansicht',
      );
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.stammbaumPerson,
        'app_settings',
        'stammbaum_person',
      );
      // Die mittlere Stufe ist genau die Groesse, die es vorher
      // als einzige gab.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.zeitleisteKachelstufe,
        'app_settings',
        'zeitleiste_kachelstufe',
      );
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.listenspalten,
        'app_settings',
        'listenspalten',
      );
    }
    if (from < 69) {
      // Vorgabe = Quadrate, also genau das bisherige Bild. Wer
      // nichts umstellt, merkt von der zweiten Form nichts.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.zeitleisteFormNr,
        'app_settings',
        'zeitleiste_form_nr',
      );
    }
    if (from < 70) {
      // Vorgabe an. Die Spalte ist neu, also hat noch niemand eine
      // Wahl getroffen - und wer die Bewegung nicht will, findet
      // den Schalter in den Einstellungen.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.schwebeVorschau,
        'app_settings',
        'schwebe_vorschau',
      );
    }
    if (from < 71) {
      // Vorgabe Mittag - genau die Beleuchtung, die es vorher als
      // einzige gab.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.gelaendeStimmungNr,
        'app_settings',
        'gelaende_stimmung_nr',
      );
    }
    if (from < 72) {
      // Die Wanderobjekte aus OpenStreetMap und die Liste der
      // schon erfragten Ausschnitte.
      await m.createTable(wanderpunkte);
      await m.createTable(wanderabfragen);
      // Die vier Spalten der Geländeauflage. Die Vorgaben stehen
      // bei den Spalten selbst; sie aendern das Bild sichtbar, und
      // das ist Absicht (siehe [AppSettings.gelaendeGrundNr]).
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.gelaendeGrundNr,
        'app_settings',
        'gelaende_grund_nr',
      );
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.gelaendeWege,
        'app_settings',
        'gelaende_wege',
      );
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.gelaendeBeschriftung,
        'app_settings',
        'gelaende_beschriftung',
      );
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.gelaendeHoehenlinien,
        'app_settings',
        'gelaende_hoehenlinien',
      );
    }
    if (from < 73) {
      // Der Schalter fuer die Schilder. Vorgabe an - sie sind der
      // Grund, warum die Landschaft mehr sagt als eine Karte.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.gelaendeWanderobjekte,
        'app_settings',
        'gelaende_wanderobjekte',
      );
    }
    if (from < 74) {
      // Eine Spur darf jetzt auch an einer Reise haengen. Die
      // Spalte bleibt bei allen vorhandenen Spuren leer - die
      // gehoeren zu Aktivitaeten.
      await _addColumnIfMissing(
        m,
        spuren,
        spuren.reiseId,
        'spuren',
        'reise_id',
      );
    }
    if (from < 75) {
      // Woher der Aufnahmezeitpunkt stammt (siehe die beiden
      // Spalten). BEIDE `false` fuer alles Bestehende, und das ist
      // die vorsichtige Wahl:
      //
      // Es waere verlockend, hier gleich `datum_geschaetzt` fuer
      // alles zu setzen, was auf einer vollen Stunde liegt - an der
      // echten Bibliothek traefe das 1097 Aufnahmen und damit fast
      // genau die richtigen. Aber eben nur fast: Ein Foto, das
      // wirklich um Punkt 18 Uhr entstand, bekaeme eine Marke, die
      // eine Falschaussage waere. Statt einer Vermutung ueber alle
      // laeuft der Nachtrag einmal ueber die Bibliothek und sieht
      // in JEDER Datei nach, ob ein Aufnahmedatum darin steht.
      await _addColumnIfMissing(
        m,
        assets,
        assets.datumGeschaetzt,
        'assets',
        'datum_geschaetzt',
      );
      await _addColumnIfMissing(
        m,
        assets,
        assets.datumGeprueft,
        'assets',
        'datum_geprueft',
      );
    }
    if (from < 76) {
      // Ein geerbter Ort ist kein gemessener (siehe die Spalte),
      // und abgelehnte Vorschlaege sollen abgelehnt bleiben -
      // dieselbe Machart wie bei Reisen, Aktivitaeten und Serien.
      await _addColumnIfMissing(
        m,
        assets,
        assets.ortGeerbt,
        'assets',
        'ort_geerbt',
      );
      await m.createTable(verworfeneOrtsvorschlaege);
    }
    if (from < 77) {
      // Ein Video war bis hierher ein einziges Standbild (siehe
      // die Spalte und die Tabelle). `false` fuer alles
      // Bestehende: Der Nachtrag sieht sich jedes Video einmal an.
      await _addColumnIfMissing(
        m,
        assets,
        assets.videobilderGeprueft,
        'assets',
        'videobilder_geprueft',
      );
      await m.createTable(videoeinbettungen);
    }
    if (from < 78) {
      // Der Zeitzonenversatz aus der Datei (siehe die Spalte). Er
      // wird vom selben Nachtrag mitgelesen, der nach der Herkunft
      // des Datums sieht - die Datei ist dann ohnehin offen.
      await _addColumnIfMissing(
        m,
        assets,
        assets.zeitversatzMinuten,
        'assets',
        'zeitversatz_minuten',
      );
    }
    if (from < 79) {
      // Vorgabe = neueste Aufnahme oben, also genau die
      // Reihenfolge, die es vorher als einzige gab. Wer nichts
      // umstellt, merkt von der Wahl nichts.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.zeitleisteSortierungNr,
        'app_settings',
        'zeitleiste_sortierung_nr',
      );
    }
    if (from < 80) {
      // Neue Tabelle, also nichts umzuschreiben: Wer nichts
      // schreibt, hat keine Tagesnotizen, und die Ansicht sieht
      // aus wie bisher.
      await m.createTable(reisetagnotizen);
    }
    if (from < 81) {
      // Jede bestehende Reise wird über den Vorgabewert eine
      // „Reise" – was sie bisher der Sache nach war. Wer eine als
      // Einsatz oder Dienstreise führen will, sagt es danach.
      await _addColumnIfMissing(m, reisen, reisen.art, 'reisen', 'art');
    }
    if (from < 82) {
      // Index und Auslöser lesen seit Schema 92 auch das Transkript; die
      // Spalte muss deshalb schon hier da sein, nicht erst bei 92.
      await _addColumnIfMissing(
        m,
        assets,
        assets.transkript,
        'assets',
        'transkript',
      );
      await _createAssetSearchFts();
    }
    if (from < 83) {
      await _addColumnIfMissing(
        m,
        privacySettings,
        privacySettings.protectMetadata,
        'privacy_settings',
        'protect_metadata',
      );
    }
    if (from < 84) {
      // Hier bekam der Auslöser seine Bedingung. Seit #672 setzt nur noch
      // [_createAssetSearchFts] Index, Nummern und Auslöser, und zwar
      // alle zusammen – Schritt 92 tut das, und er folgt hier immer.
      await _addColumnIfMissing(
        m,
        assets,
        assets.transkript,
        'assets',
        'transkript',
      );
    }
    if (from < 85) {
      // Drei neue Spalten, alle leer: Vor dem ersten Lauf gibt es
      // keine Vorschlaege, und genau so sieht die App danach aus.
      for (final (spalte, name) in [
        (faces.vorschlagPersonId, 'vorschlag_person_id'),
        (faces.vorschlagWert, 'vorschlag_wert'),
        (faces.vorschlagGeprueftAm, 'vorschlag_geprueft_am'),
      ]) {
        await _addColumnIfMissing(m, faces, spalte, 'faces', name);
      }
    }
    if (from < 86) {
      // Vorgabe aus, also genau das bisherige Bild.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.zeitleisteMitTagen,
        'app_settings',
        'zeitleiste_mit_tagen',
      );
    }
    if (from < 87) {
      // Alle drei leer = die Vorgabe des Lebensbaums.
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.lebensbaumRichtung,
        'app_settings',
        'lebensbaum_richtung',
      );
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.lebensbaumStil,
        'app_settings',
        'lebensbaum_stil',
      );
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.lebensbaumGenerationen,
        'app_settings',
        'lebensbaum_generationen',
      );
    }
    if (from < 88) {
      // Leer: Abgelehnt hat noch niemand etwas.
      await m.createTable(verworfeneDokumente);
    }
    if (from < 89) {
      await m.createTable(gemerkteErinnerungen);
    }
    if (from < 90) {
      // Leer: Bis zum ersten Lauf zählen die Karten wie bisher alles.
      await m.createTable(aufgabenlaeufe);
    }
    if (from < 91) {
      // Alle drei leer = der ganze Baum, wie bisher.
      for (final (spalte, name) in [
        (appSettings.lebensbaumFamilieOben, 'lebensbaum_familie_oben'),
        (appSettings.lebensbaumFamilieUnten, 'lebensbaum_familie_unten'),
        (appSettings.lebensbaumFamilieKreis, 'lebensbaum_familie_kreis'),
      ]) {
        await _addColumnIfMissing(m, appSettings, spalte, 'app_settings', name);
      }
    }
    if (from < 92) {
      // Erst die Spalten, dann der Index: Die Auslöser lesen
      // `new.transkript`, und den Volltextindex legt nur ein Neubau mit
      // der zusätzlichen Spalte an – FTS5 kennt kein ALTER TABLE.
      for (final (spalte, name) in [
        (assets.transkript, 'transkript'),
        (assets.transkriptSprache, 'transkript_sprache'),
        (assets.transkriptGeprueft, 'transkript_geprueft'),
      ]) {
        await _addColumnIfMissing(m, assets, spalte, 'assets', name);
      }
      for (final ausloeser in [
        'assets_fts_insert',
        'assets_fts_update',
        'assets_fts_delete',
      ]) {
        await customStatement('DROP TRIGGER IF EXISTS $ausloeser');
      }
      await customStatement('DROP TABLE IF EXISTS asset_search_fts');
      await _createAssetSearchFts();
    }
    if (from < 93) {
      // Leer: Was vorher gerechnet wurde, hat keine bekannte Herkunft.
      await m.createTable(ergebnisherkunft);
    }
    if (from < 94) {
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.vorschlaegeAutomatischAb,
        'app_settings',
        'vorschlaege_automatisch_ab',
      );
      await _addColumnIfMissing(
        m,
        faces,
        faces.automatischZugeordnet,
        'faces',
        'automatisch_zugeordnet',
      );
    }
    if (from < 95) {
      // Alle drei leer = der Baum wie bisher.
      for (final (spalte, name) in [
        (appSettings.stammbaumOben, 'stammbaum_oben'),
        (appSettings.stammbaumUnten, 'stammbaum_unten'),
        (appSettings.stammbaumKreis, 'stammbaum_kreis'),
      ]) {
        await _addColumnIfMissing(m, appSettings, spalte, 'app_settings', name);
      }
    }
    if (from < 96) {
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.formateStapeln,
        'app_settings',
        'formate_stapeln',
      );
    }
    if (from < 97) {
      await _addColumnIfMissing(
        m,
        assets,
        assets.isArchived,
        'assets',
        'is_archived',
      );
    }
    if (from < 98) {
      await _addColumnIfMissing(
        m,
        assets,
        assets.papierkorbAktion,
        'assets',
        'papierkorb_aktion',
      );
    }
    if (from < 99) {
      await m.createTable(beschriftungsvorschlaege);
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.erinnerungsfilter,
        'app_settings',
        'erinnerungsfilter',
      );
    }
    if (from < 100) {
      await m.createTable(developVariants);
      await m.createTable(developVariantFiles);
      await _addColumnIfMissing(
        m,
        developSettings,
        developSettings.cropJson,
        'develop_settings',
        'crop_json',
      );
      await _addColumnIfMissing(
        m,
        developHistory,
        developHistory.cropJson,
        'develop_history',
        'crop_json',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS develop_variants_asset ON develop_variants(asset_id)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS develop_variant_files_path ON develop_variant_files(relative_path)',
      );
    }
    if (from < 101) {
      for (final (spalte, name) in [
        (assets.datumVon, 'datum_von'),
        (assets.datumBis, 'datum_bis'),
        (assets.datumGenauigkeit, 'datum_genauigkeit'),
        (assets.datumQuelle, 'datum_quelle'),
        (assets.datumHinweis, 'datum_hinweis'),
      ]) {
        await _addColumnIfMissing(m, assets, spalte, 'assets', name);
      }
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_assets_kalender ON assets(is_trashed,is_locked,coalesce(datum_von,file_created_at))',
      );
    }
    if (from < 102) {
      await _kehreTemperaturUm();
    }
    if (from < 103) {
      // Der Schalter „Ort mitgeben“ der Exportvorgaben (#468). Die Vorgabe
      // `false` ist, was bis 102 für jede Vorgabe galt (siehe
      // ExportPresets.ortMitgeben).
      await _addColumnIfMissing(
        m,
        exportPresets,
        exportPresets.ortMitgeben,
        'export_presets',
        'ort_mitgeben',
      );
    }
    if (from < 104) {
      // Das Wasserzeichen der Exportvorgaben (#497). `NULL` ist, was bis
      // 103 für jede Vorgabe galt: keines.
      await _addColumnIfMissing(
        m,
        exportPresets,
        exportPresets.wasserzeichen,
        'export_presets',
        'wasserzeichen',
      );
    }
    if (from < 105) {
      // Albenordner, Albumbeschreibung, eigene Reihenfolge und eigene Orte
      // (#542). Alles leer = wie bis 104: kein Ordner, keine Beschreibung,
      // Fotos nach Aufnahmedatum, Alben das neueste zuerst, keine Orte.
      for (final (spalte, name) in [
        (albums.beschreibung, 'beschreibung'),
        (albums.ordnerId, 'ordner_id'),
        (albums.position, 'position'),
        (albums.sortierung, 'sortierung'),
      ]) {
        await _addColumnIfMissing(m, albums, spalte, 'albums', name);
      }
      await _addColumnIfMissing(
        m,
        albumAssets,
        albumAssets.position,
        'album_assets',
        'position',
      );
      await m.createTable(albumOrdner);
      await m.createTable(eigeneOrte);
      // Videobearbeitung, automatische Masken und deren Vorgaben (#542).
      // `NULL` ist, was bis 104 galt: nur geschnitten, gezeichnete Masken,
      // Vorgaben ohne Masken.
      await _addColumnIfMissing(
        m,
        videoTrims,
        videoTrims.bearbeitungJson,
        'video_trims',
        'bearbeitung_json',
      );
      await _addColumnIfMissing(
        m,
        developMasks,
        developMasks.automatik,
        'develop_masks',
        'automatik',
      );
      await _addColumnIfMissing(
        m,
        developPresets,
        developPresets.automaskenJson,
        'develop_presets',
        'automasken_json',
      );
      // Tiere wiedererkennen (#542): zwei neue Tabellen, keine bestehende
      // Spalte ändert sich. Ihre Indizes stehen in [indizesOhneStufe].
      await m.createTable(tiere);
      await m.createTable(tierfunde);
      // Urheber und Rechte (#542): je Aufnahme, als Vorlage der Bibliothek
      // und je Kameravorgabe. `NULL` ist, was bis 104 für alles galt: keine
      // Angabe. Was die Dateien schon tragen, liest ein Nachlauf ein
      // (siehe `leseUrheberangabenNach`).
      for (final (tabelle, spalte, tabellenName, spaltenName)
          in <(TableInfo, GeneratedColumn, String, String)>[
            (assets, assets.urheber, 'assets', 'urheber'),
            (assets, assets.rechte, 'assets', 'rechte'),
            (
              appSettings,
              appSettings.urheberVorlage,
              'app_settings',
              'urheber_vorlage',
            ),
            (
              appSettings,
              appSettings.rechteVorlage,
              'app_settings',
              'rechte_vorlage',
            ),
            (cameraPresets, cameraPresets.urheber, 'camera_presets', 'urheber'),
            (cameraPresets, cameraPresets.rechte, 'camera_presets', 'rechte'),
          ]) {
        await _addColumnIfMissing(
          m,
          tabelle,
          spalte,
          tabellenName,
          spaltenName,
        );
      }
    }
    if (from < 106) {
      // Aus einer Freigabe übernommen (#700). `NULL` ist, was bis 105 für
      // alles galt: selbst importiert.
      await _addColumnIfMissing(
        m,
        assets,
        assets.herkunft,
        'assets',
        'herkunft',
      );
    }
    if (from < 107) {
      // Regeln, die archivieren, und die Zeitleiste ohne Empfangenes
      // (#722). `NULL` ist, was bis 106 galt: nicht archivieren, alles
      // zeigen.
      await _addColumnIfMissing(
        m,
        automationRules,
        automationRules.autoArchive,
        'automation_rules',
        'auto_archive',
      );
      await _addColumnIfMissing(
        m,
        appSettings,
        appSettings.zeitleisteOhneEmpfangene,
        'app_settings',
        'zeitleiste_ohne_empfangene',
      );
      // Aufräumen (#723): Was behalten wurde. Leer: Bisher hat niemand
      // aufgeräumt.
      await m.createTable(aufraeumBehalten);
    }
    if (from < 108) {
      // Heikle Fotos vor dem Teilen (#727). Leer ist, was bisher galt:
      // Niemand wurde gefragt, nichts ist aus einem Link weggelassen. Nur
      // anlegen, was fehlt – ein abgebrochener Lauf darf neu beginnen.
      final da = {
        for (final z in await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        ).get())
          z.read<String>('name'),
      };
      if (!da.contains(trotzdemGeteilt.actualTableName)) {
        await m.createTable(trotzdemGeteilt);
      }
      if (!da.contains(freigabeAusnahmen.actualTableName)) {
        await m.createTable(freigabeAusnahmen);
      }
    }
    if (from < 109) {
      // Fotorituale (#725). `NULL` ist, was bis 108 für jedes Album galt:
      // kein Ritual. Ältere Geräte lesen die Bibliothek weiter; die Spalte
      // kennen sie nur nicht.
      await _addColumnIfMissing(m, albums, albums.ritual, 'albums', 'ritual');
    }
    if (from < 110) {
      // Neue Regler im Entwickeln: Dunst und Struktur (#663). 0 ist, was bis
      // 109 für jedes Foto, jeden Verlaufseintrag, jede Vorgabe und jede
      // Maske galt. Ältere Geräte lesen die Bibliothek weiter; die Spalten
      // kennen sie nur nicht.
      for (final (tabelle, name) in <(TableInfo, String)>[
        (developSettings, 'develop_settings'),
        (developHistory, 'develop_history'),
        (developPresets, 'develop_presets'),
        (developMasks, 'develop_masks'),
      ]) {
        for (final spalte in _neueEntwicklungsspalten110) {
          final c = tabelle.columnsByName[spalte];
          if (c == null) continue;
          await _addColumnIfMissing(m, tabelle, c, name, spalte);
        }
      }
    }
    if (from < 111) {
      // Format einer Exportvorgabe (#788). `NULL` ist, was bis dahin für
      // jede Vorgabe galt: JPEG.
      await _addColumnIfMissing(
        m,
        exportPresets,
        exportPresets.format,
        'export_presets',
        'format',
      );
    }
    if (from < 112) {
      // Ob ein Foto eine Gain Map trägt (#669). `NULL` heisst „noch nicht
      // nachgesehen“ – das gilt für alles bis 111, bis der Nachlauf
      // `leseGainMapsNach` dort lief, wo die Originale liegen. Ältere
      // Geräte überlesen die Spalte.
      await _addColumnIfMissing(
        m,
        assets,
        assets.hatGainMap,
        'assets',
        'hat_gain_map',
      );
    }
    if (from < 113) {
      // Objektivkorrektur von Hand (#792). 0 ist, was bis 112 für jedes
      // Foto, jeden Verlaufseintrag und jede Vorgabe galt. Ältere Geräte
      // lesen die Bibliothek weiter; die Spalten kennen sie nur nicht.
      for (final (tabelle, name) in <(TableInfo, String)>[
        (developSettings, 'develop_settings'),
        (developHistory, 'develop_history'),
        (developPresets, 'develop_presets'),
      ]) {
        for (final spalte in neueEntwicklungsspalten113) {
          await _addColumnIfMissing(
            m,
            tabelle,
            tabelle.columnsByName[spalte]!,
            name,
            spalte,
          );
        }
      }
    }
  }

  /// Die Spalten, die Schritt 113 in Einstellungen, Verlauf und Vorgaben
  /// anlegt, mit ihren Namen in SQL.
  static const neueEntwicklungsspalten113 = [
    'lens_distortion',
    'lens_vignetting',
    'lens_tca_red',
    'lens_tca_blue',
  ];

  /// Die Spalten, die Schritt 110 in den Entwicklungstabellen anlegt, mit
  /// ihren Namen in SQL. Nicht jede steht in jeder Tabelle – was eine
  /// Tabelle nicht hat, überspringt der Schritt.
  static const _neueEntwicklungsspalten110 = [
    'dehaze',
    'structure',
    'grain',
    'saturation',
    'defringe_purple',
    'defringe_green',
  ];

  /// Die Tabellen, deren Spalte `temperature` eine Farbtemperatur trägt.
  /// Entwicklungsvarianten speichern sie im JSON ihres Stands; der trägt
  /// eine eigene Fassung und wird beim Lesen umgerechnet (siehe
  /// [Entwicklungsstand.decode]).
  static const temperaturTabellen = [
    'develop_settings',
    'develop_history',
    'develop_presets',
    'develop_masks',
  ];

  /// Schritt 102 (#466): Die Temperatur heisst jetzt wie in Lightroom
  /// „höher ist wärmer“; bis 101 hiess sie „höher ist kühler“. Jede
  /// gespeicherte Zahl wird so umgerechnet, dass das Bild gleich bleibt
  /// ([temperaturAusFruehererBedeutung]).
  ///
  /// **Genau einmal.** Die Umrechnung ist nicht wiederholbar – ein zweiter
  /// Lauf drehte die Wirkung zurück. drift schreibt die neue Schemastufe aber
  /// erst nach allen Schritten und ohne Transaktion; bräche die App
  /// dazwischen ab, liefe der Schritt beim nächsten Start noch einmal. Darum
  /// stehen Umrechnung und Stufe 102 in einer Transaktion: Entweder ist
  /// beides geschehen oder nichts.
  ///
  /// **Jede Datenbank für sich.** Server, Rechner und Handy rechnen ihre
  /// Kopie beim Aufstufen selbst um, mit derselben bitgleichen Rechnung. Auf
  /// dem Server schreibt das Protokoll die Änderungen mit, und die Kopien
  /// holen danach dieselben Zahlen, die sie schon haben. Solange Server und
  /// Kopie verschiedene Stufen haben, gleicht nichts ab
  /// (`AbgleichsschemaAnders`): Eine App mit Stufe 101 meldet „App zu alt“,
  /// statt neue Zahlen mit der alten Rechnung zu zeigen.
  ///
  /// Befehle, die eine verbundene Kopie noch nicht hinausgeschickt hat,
  /// liegen verschlüsselt in `pv_ausgang`; den Schlüssel kennt nur der
  /// Abgleich. Für ihn bleibt die Marke `pv_weissabgleich_umkehr`, siehe
  /// `Abgleich.richteEin`.
  Future<void> _kehreTemperaturUm() => transaction(() async {
    for (final tabelle in temperaturTabellen) {
      final zeilen = await customSelect(
        'SELECT rowid AS zeile, temperature FROM $tabelle '
        'WHERE temperature IS NOT NULL',
      ).get();
      if (zeilen.isEmpty) continue;
      await batch((b) {
        for (final z in zeilen) {
          b.customStatement(
            'UPDATE $tabelle SET temperature = ? WHERE rowid = ?',
            [
              temperaturAusFruehererBedeutung(
                (z.data['temperature'] as num).toDouble(),
              ),
              z.data['zeile'],
            ],
          );
        }
      });
    }
    final warteschlange = await customSelect(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' "
      "AND name IN ('pv_ausgang', 'pv_abgleichsfaelle')",
    ).get();
    if (warteschlange.isNotEmpty) {
      await customStatement(
        'CREATE TABLE IF NOT EXISTS pv_weissabgleich_umkehr '
        '(id INTEGER PRIMARY KEY CHECK (id = 0))',
      );
      await customStatement(
        'INSERT OR IGNORE INTO pv_weissabgleich_umkehr (id) VALUES (0)',
      );
    }
    await customStatement('PRAGMA user_version = 102');
  });
}
