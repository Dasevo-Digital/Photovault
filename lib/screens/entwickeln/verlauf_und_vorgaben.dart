part of '../develop_screen.dart';

/// Verlauf, Vorgaben, Kopieren, Speichern und Restaurierung.
mixin _Verlauf on _EntwickelnBasis {
  /// Der Stand einer gespeicherten Zeile als [DevelopAdjustments] – damit
  /// sich gespeicherte und Sitzungsschritte mit **derselben** Rechnung
  /// vergleichen lassen.
  ///
  /// Die Farbtabelle fehlt darin: Die Verlaufszeile hält nur ihre Stärke
  /// fest, nicht die Datei. Ein Unterschied allein in der Tabelle bliebe
  /// deshalb unbenannt – lieber das, als eine erfundene Auskunft.
  DevelopAdjustments _standAus(DevelopHistoryData e) => DevelopAdjustments(
    zuschnitt: Bildzuschnitt.aus(e.cropJson),
    exposure: e.exposure,
    temperature: e.temperature,
    tint: e.tint,
    contrast: e.contrast,
    shadows: e.shadows,
    highlights: e.highlights,
    sharpness: e.sharpness,
    noiseReduction: e.noiseReduction,
    clarity: e.clarity,
    vignette: e.vignette,
    dehaze: e.dehaze,
    structure: e.structure,
    grain: e.grain,
    defringePurple: e.defringePurple,
    defringeGreen: e.defringeGreen,
    lensDistortion: e.lensDistortion,
    lensVignetting: e.lensVignetting,
    lensTcaRed: e.lensTcaRed,
    lensTcaBlue: e.lensTcaBlue,
    lensCorrectionEnabled: e.lensCorrectionEnabled,
    toneCurve: toneCurveAus(e.toneCurveJson),
    colorMixer: colorMixerAus(e.colorMixerJson),
    lutStrength: e.lutStrength,
  );

  /// Übernimmt einen Sitzungsschritt zurück in die Regler.
  void _ladeSchritt(DevelopAdjustments stand) {
    setState(() {
      _exposure = stand.exposure;
      _zuschnitt = stand.zuschnitt;
      _contrast = stand.contrast;
      _shadows = stand.shadows;
      _highlights = stand.highlights;
      _sharpness = stand.sharpness;
      _noiseReduction = stand.noiseReduction;
      _clarity = stand.clarity;
      _vignette = stand.vignette;
      _dehaze = stand.dehaze;
      _structure = stand.structure;
      _grain = stand.grain;
      _defringePurple = stand.defringePurple;
      _defringeGreen = stand.defringeGreen;
      _lensDistortion = stand.lensDistortion;
      _lensVignetting = stand.lensVignetting;
      _lensTcaRed = stand.lensTcaRed;
      _lensTcaBlue = stand.lensTcaBlue;
      _lutStaerke = stand.lutStrength;
      _lensCorrectionEnabled = stand.lensCorrectionEnabled;
      _toneCurve = stand.toneCurve;
      _colorMixer = stand.colorMixer;
      _autoWhiteBalance = stand.temperature == null;
      _temperature = stand.temperature ?? _temperature;
      _tint = stand.tint ?? 0;
    });
    _scheduleRerender();
  }

  Future<void> _showHistory() async {
    final t = AppTexte.of(context);
    final history = await widget.db.developHistoryForAsset(widget.asset.id);
    if (!mounted) return;
    final sprache = Localizations.localeOf(context).toString();
    String zeit(DateTime wann) =>
        DateFormat.yMd(sprache).add_Hms().format(wann);

    /// Was ein Schritt gegenüber seinem Vorgänger geändert hat.
    String was(DevelopAdjustments? vorher, DevelopAdjustments nachher) {
      if (vorher == null) return t.entwVerlaufAusgangsstand;
      final werkzeuge = geaenderteWerkzeuge(vorher, nachher);
      if (werkzeuge.isEmpty) return t.entwVerlaufOhneAenderung;
      return [for (final w in werkzeuge) werkzeugName(t, w)].join(', ');
    }

    final gewaehlt = await showModalBottomSheet<DevelopAdjustments>(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      isScrollControlled: true,
      builder: (context) {
        final zeilen = <Widget>[];

        // **Erst die Sitzung.** Sie ist das, was gerade auf dem Bildschirm
        // passiert ist, und damit das, wonach man sucht. Die gespeicherte
        // Reihe steht darunter.
        if (_sitzung.length > 1) {
          zeilen.add(_verlaufKopf(t.entwVerlaufSitzung));
          for (var i = _sitzung.length - 1; i >= 0; i--) {
            final schritt = _sitzung[i];
            final vorher = i == 0 ? null : _sitzung[i - 1].stand;
            zeilen.add(
              ListTile(
                leading: Icon(
                  i == _sitzung.length - 1 ? Icons.circle : Icons.history,
                  size: i == _sitzung.length - 1 ? 12 : 20,
                  color: Colors.white70,
                ),
                title: Text(
                  was(vorher, schritt.stand),
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  i == _sitzung.length - 1
                      ? '${zeit(schritt.wann)} · ${t.entwVerlaufJetzt}'
                      : zeit(schritt.wann),
                  style: const TextStyle(
                    color: DunkleFlaeche.hinweis,
                    fontSize: 12,
                  ),
                ),
                onTap: () => Navigator.pop(context, schritt.stand),
              ),
            );
          }
        }

        if (history.isNotEmpty) {
          zeilen.add(_verlaufKopf(t.entwVerlaufGespeichert));
          for (var i = 0; i < history.length; i++) {
            final eintrag = history[i];
            // Die Reihe kommt neueste zuerst; der Vorgaenger eines
            // Eintrags steht deshalb HINTER ihm.
            final vorher = i + 1 < history.length
                ? _standAus(history[i + 1])
                : null;
            zeilen.add(
              ListTile(
                leading: const Icon(Icons.history, color: Colors.white70),
                title: Text(
                  was(vorher, _standAus(eintrag)),
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  zeit(eintrag.createdAt),
                  style: const TextStyle(
                    color: DunkleFlaeche.hinweis,
                    fontSize: 12,
                  ),
                ),
                onTap: () => Navigator.pop(context, _standAus(eintrag)),
              ),
            );
          }
        }

        if (zeilen.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Text(
              t.entwKeinVerlauf,
              style: const TextStyle(color: Colors.white70),
            ),
          );
        }
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.7,
            ),
            child: ListView(shrinkWrap: true, children: zeilen),
          ),
        );
      },
    );
    if (gewaehlt != null) _ladeSchritt(gewaehlt);
  }

  Widget _verlaufKopf(String titel) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.md,
      AppSpacing.lg,
      AppSpacing.xs,
    ),
    child: Text(
      titel,
      style: const TextStyle(
        color: DunkleFlaeche.hinweis,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  /// Legt den AKTUELLEN Reglerstand in die Zwischenablage – nicht den
  /// zuletzt gespeicherten. Andernfalls käme man nie zum Kopieren: Das
  /// Speichern schliesst diesen Bildschirm (Fehlerbericht).
  /// Setzt Belichtung und Kontrast auf das, was das Histogramm nahelegt.
  ///
  /// Bewusst kein Modus, sondern ein Griff an die Regler: Man sieht
  /// danach, was die Automatik getan hat, kann nachjustieren und findet es
  /// im Verlauf wieder. Der „Auto-Weissabgleich" daneben ist etwas
  /// anderes – ein Schalter, der den Weissabgleich dem Dekoder überlässt.
  ///
  /// Rechnet auf dem Histogramm des ZULETZT gerenderten Standes. Wer
  /// zweimal hintereinander drückt, bekommt beim zweiten Mal kaum noch
  /// eine Änderung – das ist richtig so und nicht etwa ein Fehler.
  void _automatisch() {
    final daten = _histogram;
    if (daten == null || daten.isEmpty) {
      melde.hinweis(AppTexte.of(context).entwAutomatikOhneHistogramm);
      return;
    }
    final werte = automatikAus(daten);
    setState(() {
      // Auf den bisherigen Stand aufgesetzt, nicht ersetzt: Das Histogramm
      // beschreibt das Bild MIT den aktuellen Reglern.
      _exposure = (_exposure + werte.belichtung).clamp(-3.0, 3.0);
      _contrast = (_contrast + werte.kontrast).clamp(-1.0, 1.0);
    });
    _scheduleRerender();
  }

  /// Legt den AKTUELLEN Reglerstand als benannte Vorgabe ab.
  ///
  /// Wie beim Kopieren der aktuelle und nicht der gespeicherte Stand: Das
  /// Speichern schliesst diesen Bildschirm, man käme sonst nie dazu.
  Future<void> _alsVorgabeSichern() async {
    final t = AppTexte.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => MitTextsteuerung(
        builder: (context, feld) => AlertDialog(
          title: Text(t.entwVorgabeSichern),
          content: TextField(
            contextMenuBuilder: einfuegbaresMenue,
            controller: feld,
            autofocus: true,
            decoration: InputDecoration(hintText: t.entwVorgabeName),
            onSubmitted: (v) => Navigator.pop(context, v.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t.allgAbbrechen),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, feld.text.trim()),
              child: Text(t.allgSpeichern),
            ),
          ],
        ),
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;

    // Der Name ist eindeutig. Ein zweiter Eintrag darf den ersten nicht
    // stillschweigend ersetzen - gefragt wird vorher, nicht hinterher.
    if (await widget.db.developPresetNameVergeben(name)) {
      if (!mounted) return;
      melde.warnung(t.entwVorgabeNameVergeben(name));
      return;
    }

    // Wie beim Speichern (#739): Die Farbtabelle geht vorher zum Server,
    // unter ihrem eindeutigen Namen. Sonst wirkte der Look der Vorgabe auf
    // keinem anderen Gerät (#748). Fehlt sie hier, wird nichts gesichert.
    if (!await _farbtabelleAblegen() || !mounted) return;

    final a = _currentAdjustments();
    await widget.db.fuehreAus(
      EntwicklungsvorgabeSpeichern(
        DevelopPresetsCompanion.insert(
          name: name,
          exposure: Value(a.exposure),
          temperature: Value(a.temperature),
          tint: Value(a.tint),
          contrast: Value(a.contrast),
          shadows: Value(a.shadows),
          highlights: Value(a.highlights),
          sharpness: Value(a.sharpness),
          noiseReduction: Value(a.noiseReduction),
          lensCorrectionEnabled: Value(a.lensCorrectionEnabled),
          clarity: Value(a.clarity),
          vignette: Value(a.vignette),
          dehaze: Value(a.dehaze),
          structure: Value(a.structure),
          grain: Value(a.grain),
          defringePurple: Value(a.defringePurple),
          defringeGreen: Value(a.defringeGreen),
          lensDistortion: Value(a.lensDistortion),
          lensVignetting: Value(a.lensVignetting),
          lensTcaRed: Value(a.lensTcaRed),
          lensTcaBlue: Value(a.lensTcaBlue),
          lutPath: Value(_lutPfad),
          lutStrength: Value(a.lutStrength),
          toneCurveJson: Value(
            _toneCurve.istNeutral ? null : _toneCurve.encode(),
          ),
          colorMixerJson: Value(
            _colorMixer.istNeutral ? null : _colorMixer.encode(),
          ),
          // Automatische Masken gehen mit (#542) – als Art und Regler, nicht
          // als Fläche: Wer die Vorgabe anwendet, bekommt sie auf seinem
          // Foto neu gesucht.
          automaskenJson: Value(
            Automaskenvorgabe.listeAlsJson(_automaskenvorgaben()),
          ),
          erstelltAm: DateTime.now(),
        ),
      ),
    );
    if (!mounted) return;
    melde.erfolg(t.entwVorgabeGesichert(name));
  }

  /// Setzt eine Vorgabe in die Regler – wie beim Einsetzen aus der
  /// Zwischenablage: sichtbar und nachjustierbar, nicht sofort gespeichert.
  Future<void> _vorgabeAnwenden() async {
    final t = AppTexte.of(context);
    final vorgaben = await widget.db.alleDevelopPresets();
    if (!mounted) return;
    if (vorgaben.isEmpty) {
      melde.hinweis(t.entwKeineVorgaben);
      return;
    }
    final gewaehlt = await showDialog<DevelopPresetData>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(t.entwVorgabeWaehlen),
        children: [
          for (final v in vorgaben)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, v),
              child: Text(v.name),
            ),
        ],
      ),
    );
    if (gewaehlt == null || !mounted) return;
    await _ladeLut(gewaehlt.lutPath);
    if (!mounted) return;
    setState(() {
      _exposure = gewaehlt.exposure;
      _autoWhiteBalance = gewaehlt.temperature == null;
      _temperature = gewaehlt.temperature ?? _temperature;
      _tint = gewaehlt.tint ?? _tint;
      _contrast = gewaehlt.contrast;
      _shadows = gewaehlt.shadows;
      _highlights = gewaehlt.highlights;
      _sharpness = gewaehlt.sharpness;
      _noiseReduction = gewaehlt.noiseReduction;
      _clarity = gewaehlt.clarity;
      _vignette = gewaehlt.vignette;
      _dehaze = gewaehlt.dehaze;
      _structure = gewaehlt.structure;
      _grain = gewaehlt.grain;
      _defringePurple = gewaehlt.defringePurple;
      _defringeGreen = gewaehlt.defringeGreen;
      _lensDistortion = gewaehlt.lensDistortion;
      _lensVignetting = gewaehlt.lensVignetting;
      _lensTcaRed = gewaehlt.lensTcaRed;
      _lensTcaBlue = gewaehlt.lensTcaBlue;
      _lensCorrectionEnabled = gewaehlt.lensCorrectionEnabled;
      _lutStaerke = gewaehlt.lutStrength;
      _toneCurve = toneCurveAus(gewaehlt.toneCurveJson);
      _colorMixer = colorMixerAus(gewaehlt.colorMixerJson);
    });
    _scheduleRerender();
    await _automaskenEinsetzen(
      Automaskenvorgabe.listeAus(gewaehlt.automaskenJson),
    );
  }

  /// Sucht die automatischen Masken [vorgaben] auf diesem Foto und legt sie
  /// mit ihren Reglern an (#542). Eine vorhandene derselben Art wird
  /// ersetzt – wie beim Übertragen auf andere Fotos.
  Future<void> _automaskenEinsetzen(List<Automaskenvorgabe> vorgaben) async {
    for (final v in vorgaben) {
      if (!mounted) return;
      for (final alt in [
        for (final m in _masks)
          if ((_neueAutomatik[m.id] ?? Automaske.aus(m.automatik)) == v.art) m,
      ]) {
        await _deleteMask(alt);
      }
      if (!mounted) return;
      await _automaskeAnlegen(v.art, name: v.name, regler: v.regler);
    }
  }

  void _kopiereEinstellungen() {
    final a = _currentAdjustments();
    widget.onEinstellungenKopieren!(
      automasken: _automaskenvorgaben(),
      DevelopSettingsData(
        assetId: widget.asset.id,
        exposure: a.exposure,
        temperature: a.temperature,
        tint: a.tint,
        contrast: a.contrast,
        shadows: a.shadows,
        highlights: a.highlights,
        sharpness: a.sharpness,
        noiseReduction: a.noiseReduction,
        clarity: a.clarity,
        vignette: a.vignette,
        dehaze: a.dehaze,
        structure: a.structure,
        grain: a.grain,
        defringePurple: a.defringePurple,
        defringeGreen: a.defringeGreen,
        lensDistortion: a.lensDistortion,
        lensVignetting: a.lensVignetting,
        lensTcaRed: a.lensTcaRed,
        lensTcaBlue: a.lensTcaBlue,
        lutPath: _lutPfad,
        lutStrength: a.lutStrength,
        lensCorrectionEnabled: a.lensCorrectionEnabled,
        toneCurveJson: a.toneCurve.istNeutral ? null : a.toneCurve.encode(),
        colorMixerJson: a.colorMixer.istNeutral ? null : a.colorMixer.encode(),
        updatedAt: DateTime.now(),
      ),
    );
    melde.erfolg(AppTexte.of(context).entwKopiert);
  }

  /// Setzt die kopierten Werte in die Regler. Bewusst ohne sofortiges
  /// Speichern: Der Nutzer sieht die Vorschau, kann nachjustieren und
  /// entscheidet selbst – anders als beim Stapellauf über die Auswahl, wo
  /// eine Vorschau je Foto gar nicht möglich wäre.
  Future<void> _setzeKopierteEinstellungen() async {
    final w = widget.kopierteEinstellungen?.call();
    if (w == null) return;
    // Die Farbtabelle gehört zum Look; bis 3.89 kam nur ihre Stärke mit.
    await _ladeLut(w.lutPath);
    if (!mounted) return;
    setState(() {
      _exposure = w.exposure;
      _autoWhiteBalance = w.temperature == null;
      if (w.temperature != null) _temperature = w.temperature!;
      if (w.tint != null) _tint = w.tint!;
      _contrast = w.contrast;
      _shadows = w.shadows;
      _highlights = w.highlights;
      _sharpness = w.sharpness;
      _noiseReduction = w.noiseReduction;
      _clarity = w.clarity;
      _vignette = w.vignette;
      _dehaze = w.dehaze;
      _structure = w.structure;
      _grain = w.grain;
      _defringePurple = w.defringePurple;
      _defringeGreen = w.defringeGreen;
      _lensDistortion = w.lensDistortion;
      _lensVignetting = w.lensVignetting;
      _lensTcaRed = w.lensTcaRed;
      _lensTcaBlue = w.lensTcaBlue;
      _lutStaerke = w.lutStrength;
      _lensCorrectionEnabled = w.lensCorrectionEnabled;
      _toneCurve = toneCurveAus(w.toneCurveJson);
      _colorMixer = colorMixerAus(w.colorMixerJson);
    });
    await _requestPreview();
    if (!mounted) return;
    melde.erfolg(AppTexte.of(context).entwEingesetzt);
    // Kopiert von einem anderen Foto: Die automatischen Masken werden hier
    // neu gesucht. Vom selben Foto kopiert, sind sie schon da.
    if (w.assetId != widget.asset.id) {
      await _automaskenEinsetzen(widget.kopierteAutomasken?.call() ?? const []);
    }
  }

  @override
  DevelopSettingsData _aktuellerDatensatz() {
    final a = _currentAdjustments();
    return DevelopSettingsData(
      assetId: widget.asset.id,
      cropJson: _zuschnitt.json,
      exposure: a.exposure,
      temperature: a.temperature,
      tint: a.tint,
      contrast: a.contrast,
      shadows: a.shadows,
      highlights: a.highlights,
      sharpness: a.sharpness,
      noiseReduction: a.noiseReduction,
      clarity: a.clarity,
      vignette: a.vignette,
      dehaze: a.dehaze,
      structure: a.structure,
      grain: a.grain,
      defringePurple: a.defringePurple,
      defringeGreen: a.defringeGreen,
      lensDistortion: a.lensDistortion,
      lensVignetting: a.lensVignetting,
      lensTcaRed: a.lensTcaRed,
      lensTcaBlue: a.lensTcaBlue,
      lutPath: _lutPfad,
      lutStrength: a.lutStrength,
      lensCorrectionEnabled: a.lensCorrectionEnabled,
      toneCurveJson: a.toneCurve.istNeutral ? null : a.toneCurve.encode(),
      colorMixerJson: a.colorMixer.istNeutral ? null : a.colorMixer.encode(),
      updatedAt: DateTime.now(),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    // Vor dem Rendern: Ohne ihre Farbtabelle gespeichert, verlöre das Bild
    // seinen Look, und andere Geräte sähen ihn nie (#739).
    if (!await _farbtabelleAblegen()) {
      if (mounted) setState(() => _saving = false);
      return;
    }
    final adjustments = _currentAdjustments();
    final maskLayers = _currentMaskLayers();
    // In einer verbundenen Kopie liegt das Original erst hier, wenn es
    // jemand geholt hat (Issue #109).
    final sourceFile = await _originalOderMeldung();
    if (sourceFile == null) return;
    final bytes = await NativeImageConverter.developImage(
      sourceFile,
      adjustments: adjustments,
      masks: maskLayers,
      // Dieselbe Kante, auf die sich 100 % bezieht (#662).
      maxDimension: entwicklungSpeicherkante,
      quality: 0.92,
    );
    if (bytes == null) {
      if (mounted) {
        setState(() => _saving = false);
        melde.fehler(AppTexte.of(context).entwSpeichernFehlgeschlagen);
      }
      return;
    }
    // Die Maskendateien zuerst: Nimmt der Server sie nicht, bleibt auch die
    // Entwicklung beim Alten, statt ohne ihre Masken gespeichert zu sein.
    if (!await _maskendateienAblegen()) return;

    // Erst die Datei zum Server, dann der Befehl, der auf sie zeigt –
    // nimmt der Server sie nicht, bleibt alles beim Alten. Ein neuer Name
    // je Speichern, damit verbundene Geräte die neue Fassung holen (#258).
    try {
      await legeEntwicklungAb(
        db: widget.db,
        paths: widget.paths,
        assetId: widget.asset.id,
        jpeg: bytes,
        einstellungen: _aktuellerDatensatz(),
      );
    } on EntwicklungNichtAbgelegt {
      if (mounted) {
        setState(() => _saving = false);
        melde.fehler(AppTexte.of(context).entwSpeichernServerFehlt);
      }
      return;
    }

    // Was die Sitzung an Masken angelegt, umgeformt, gelöscht und
    // eingestellt hat – erst jetzt, mit dem Speichern (BEA-046).
    await _maskenUebernehmen();

    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _reset() async {
    // Das löscht die gespeicherte Entwicklung: nicht ohne Rückfrage, wie in
    // Browser und Handy.
    final t = AppTexte.of(context);
    if (!await confirmDialog(
      context,
      t.entwZuruecksetzenTitel,
      t.entwZuruecksetzenText,
      bestaetigen: t.einstZuruecksetzen,
    )) {
      return;
    }
    // Der Name wechselt mit jedem Speichern (#258) – also der, auf den die
    // Aufnahme gerade zeigt.
    final entwickelt = (await widget.db.assetById(
      widget.asset.id,
    ))?.developedRelativePath;
    // Die Masken gehören zur Entwicklung: Blieben sie stehen, wirkten sie
    // beim nächsten Öffnen wieder (BEA-048).
    await _alleMaskenLoeschen();
    await widget.db.fuehreAus(EntwicklungZuruecksetzen(widget.asset.id));
    if (entwickelt != null &&
        p.isWithin('developed', p.normalize(entwickelt))) {
      final developedFile = widget.paths.absolute(entwickelt);
      if (await developedFile.exists()) await developedFile.delete();
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  // --- KI-Restaurierung (RestoreQueueService, Hintergrund-Warteschlange) --

  /// Stößt nur an – läuft im Hintergrund weiter, auch nachdem dieser
  /// Screen geschlossen wurde (siehe RestoreQueueService, HomeShell-
  /// Warteschlangen-Indikator). Kein Warten in der UI.
  Future<void> _enqueueRestore() async {
    final queue = widget.restoreQueue;
    if (queue == null) return;
    // Erst erklären, dann rechnen. Ein Knopf, der ein Foto minutenlang
    // durch ein Modell schickt, ohne vorher zu sagen, was dabei
    // herauskommt, ist ein Knopf, den man einmal drückt und danach nicht
    // mehr – aus Unsicherheit, nicht aus Ablehnung.
    final t = AppTexte.of(context);
    final los = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(t.modellEsrganTitel),
        content: SizedBox(width: 420, child: Text(t.restaurWasPassiert)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(t.allgAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(t.allgStarten),
          ),
        ],
      ),
    );
    if (los != true || !mounted) return;
    try {
      await queue.enqueue(widget.asset.id);
      if (mounted) {
        melde.erfolg(AppTexte.of(context).entwRestaurierungEingereiht);
      }
    } on RestaurierungNichtVerfuegbar {
      // Der Dienst kennt keine Oberflächensprache und wirft deshalb einen
      // eigenen Typ statt eines fertigen Satzes.
      if (mounted) {
        melde.warnung(AppTexte.of(context).restaurNichtVerfuegbar);
      }
    } catch (e) {
      if (mounted) {
        melde.fehler(AppTexte.of(context).entwRestaurierungFehler('$e'));
      }
    }
  }

  // --- KI-Entrauschen (#275) --------------------------------------------

  /// Entrauscht das Foto in seiner jetzigen Entwicklung mit NAFNet und legt
  /// das Ergebnis als Restaurierung ab – zurückzunehmen wie eine. Hier und
  /// nicht in der Warteschlange: Ein Foto dauert Sekunden bis gut eine
  /// Minute, nicht Minuten wie Real-ESRGAN; auf das Ergebnis wartet man.
  Future<void> _entrauschen() async {
    final queue = widget.restoreQueue;
    final halter = queue?.entrauschHalter;
    if (queue == null || halter == null) return;
    final t = AppTexte.of(context);
    var staerke = 0.7;
    final los = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, setze) => AlertDialog(
          title: Text(t.entwEntrauschenTitel),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.entwEntrauschenText),
                const SizedBox(height: 16),
                Text(t.entwEntrauschenStaerke('${(staerke * 100).round()}')),
                Slider(
                  value: staerke,
                  min: 0.2,
                  max: 1,
                  divisions: 8,
                  onChanged: (v) => setze(() => staerke = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(t.allgAbbrechen),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(t.allgStarten),
            ),
          ],
        ),
      ),
    );
    if (los != true || !mounted) return;
    setState(() => _saving = true);
    final stand = ValueNotifier((0, 0));
    // Wie showDialog: der Wurzel-Navigator, auf dem das Fenster liegt (#406).
    final navigator = Navigator.of(context, rootNavigator: true);
    var abgebrochen = false;
    var offen = true;
    Restaurierungslauf? lauf;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          content: ValueListenableBuilder(
            valueListenable: stand,
            builder: (_, s, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(t.entwEntrauschenLaeuft(s.$1, s.$2)),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: s.$2 == 0 ? null : s.$1 / s.$2),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                abgebrochen = true;
                lauf?.abbrechen();
              },
              child: Text(t.allgAbbrechen),
            ),
          ],
        ),
      ).whenComplete(() => offen = false),
    );
    var fertig = false;
    final dienst = await halter.leihen();
    try {
      if (dienst == null) throw StateError(t.entwEntrauschenModellFehlt);
      final vorlage = await queue.entwickeltesJpeg(widget.asset);
      if (vorlage == null) throw StateError(t.entwRestaurierungFehler(''));
      if (abgebrochen) return;
      lauf = dienst.starteJpeg(
        vorlage,
        staerke: staerke,
        onProgress: (f, g) => stand.value = (f, g),
      );
      final ergebnis = await lauf.ergebnis;
      if (ergebnis == null || abgebrochen) return;
      await queue.legeRestauriertAb(widget.asset.id, ergebnis);
      fertig = true;
    } catch (e) {
      melde.fehler(t.entwEntrauschenFehler('$e'));
    } finally {
      halter.zurueckgeben();
      if (offen) navigator.pop();
      stand.dispose();
      if (mounted) setState(() => _saving = false);
    }
    if (fertig && mounted) {
      melde.erfolg(t.entwEntrauschenFertig);
      Navigator.of(context).pop(true);
    }
  }

  /// Entfernt ein vorhandenes Restaurierungs-Ergebnis (Muster: [_reset]) –
  /// betrifft nur die Datei-Referenz, die globalen Entwickeln-Regler und
  /// Masken bleiben unangetastet.
  Future<void> _removeRestoredResult() async {
    final relativePath = widget.asset.restoredRelativePath;
    if (relativePath == null) return;
    await widget.db.fuehreAus(RestaurierungZuruecksetzen(widget.asset.id));
    final file = widget.paths.absolute(relativePath);
    if (await file.exists()) await file.delete();
    if (mounted) Navigator.of(context).pop(true);
  }
}
