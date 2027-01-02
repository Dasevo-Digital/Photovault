part of '../develop_screen.dart';

/// Die Vorschau: Shader und Live-Bild, LUT, Histogramm, Vorher/Nachher.
mixin _Vorschau on _EntwickelnBasis {
  /// Ob die Shader-Vorschau überhaupt zeichnen kann: nicht bei aktiver
  /// Farbanzeige, nicht bei Zuschnitt oder Drehung, nicht mit Masken –
  /// und erst, wenn Programm und Basis geladen sind. Wo nicht, zeigt der
  /// Bildschirm immer das nativ gerechnete Bild, auch beim Ziehen (#655).
  @override
  bool get _shaderMoeglich =>
      !_farbeAktiv &&
      _zuschnitt.istGanz &&
      beschneidungBedienbar(
        maskenVorhanden: _masks.isNotEmpty,
        shaderGeladen: _shader != null,
        basisGeladen: _shaderBasis != null,
      );

  /// Ob sie auch gezeigt wird. Zwei Anlässe, und der zweite ist der
  /// Grund für die Trennung von [_shaderMoeglich]:
  ///
  /// - **Beim Ziehen**, damit die Regler live wirken.
  /// - **Solange die Beschneidungswarnung an ist** – die Markierung
  ///   entsteht im Shader, ein fertig gerendertes JPEG trägt sie nicht.
  ///   Hinge das weiter am Ziehen, wäre der Knopf dafür nur in dem
  ///   Sekundenbruchteil zwischen Loslassen und fertigem Render
  ///   anklickbar, also praktisch gar nicht.
  bool get _zeigeShaderVorschau => shaderVorschauZeigen(
    bedienbar: _shaderMoeglich,
    zieht: _dragging,
    warnungAn: _beschneidungZeigen,
  );

  /// Ob der Vorher/Nachher-Trennstrich gerade zu sehen ist. Getrennt vom
  /// Umschalter, weil „eingeschaltet" und „zeigbar" zwei Dinge sind –
  /// dieselbe Lehre wie bei der Beschneidungswarnung.
  bool get _zeigeTrennstrich => trennstrichZeigen(
    eingeschaltet: _trennstrich != null,
    originalDa: _vorherBytes != null,
    shaderLaeuft: _zeigeShaderVorschau,
  );

  /// Lädt Shader-Programm und neutrale Basis für die Live-Vorschau.
  ///
  /// Wird am Ende von [_init] aufgerufen, also erst nachdem die Sperre
  /// geprüft und die Vorschau geladen ist. Beides ist optional: Schlägt es
  /// fehl (Plattform ohne Shader, Foto nicht renderbar), bleibt schlicht
  /// das bisherige Verhalten – nach jedem Reglerstopp ein nativer Render.
  @override
  Future<void> _initShaderVorschau({required bool unbearbeitet}) async {
    if (_farbeAktiv || _shaderBasis != null) return;
    final shader = await ladeDevelopShader();
    if (!mounted) return;
    if (shader != null) setState(() => _shader = shader);

    // Bei einem unbearbeiteten Foto IST die angezeigte Vorschau bereits der
    // neutrale Stand – die lässt sich direkt als Shader-Basis verwenden.
    // Ein zusätzlicher nativer Render wäre reine Verschwendung und würde
    // die Optimierung aus _init() (kein CIRAWFilter-Durchlauf für
    // unveränderte Fotos) wieder zunichtemachen.
    Uint8List? bytes = unbearbeitet ? _previewBytes : null;
    if (bytes == null) {
      await _ensureOriginalPreviewLoaded();
      bytes = _originalPreviewBytes;
    }
    if (bytes == null || !mounted) return;
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      // Der Dekoder selbst haelt nativen Speicher und wird hier nicht mehr
      // gebraucht - das Bild aus dem Einzelbild lebt unabhaengig weiter.
      codec.dispose();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() => _shaderBasis = frame.image);
    } catch (_) {
      // Ohne Basis keine Live-Vorschau – kein Grund, den Screen zu stören.
    }
  }

  Future<void> _init() async {
    // Redundant zur Sperre in asset_viewer_screen.dart (der einzige
    // Einstiegspunkt): schützt auch dann, falls diese Ansicht je aus einem
    // anderen Kontext heraus geöffnet würde, bevor überhaupt ein nativer
    // Renderversuch auf der noch verschlüsselten Originaldatei unternommen
    // wird.
    if (widget.asset.isLocked) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = AppTexte.of(context).entwGesperrt;
        });
      }
      return;
    }

    try {
      _farbverwaltung = await Farbverwaltung.fuer(
        widget.farbpfade ?? widget.paths,
      );
      _monitorprofil = (await _farbverwaltung!.laden()).bildschirm != 'system';
    } on Object {
      if (mounted) {
        setState(() {
          _loading = false;
          _previewBytes = null;
          _error = AppTexte.of(context).farbraumFehler;
        });
      }
      return;
    }
    final settings = await widget.db.developSettingsForAsset(widget.asset.id);
    if (settings != null) {
      _zuschnitt = Bildzuschnitt.aus(settings.cropJson);
      _exposure = settings.exposure;
      _contrast = settings.contrast;
      _shadows = settings.shadows;
      _highlights = settings.highlights;
      _sharpness = settings.sharpness;
      _noiseReduction = settings.noiseReduction;
      _clarity = settings.clarity;
      _vignette = settings.vignette;
      _dehaze = settings.dehaze;
      _structure = settings.structure;
      _grain = settings.grain;
      _defringePurple = settings.defringePurple;
      _defringeGreen = settings.defringeGreen;
      _lensDistortion = settings.lensDistortion;
      _lensVignetting = settings.lensVignetting;
      _lensTcaRed = settings.lensTcaRed;
      _lensTcaBlue = settings.lensTcaBlue;
      _lutStaerke = settings.lutStrength;
      await _ladeLut(settings.lutPath);
      _lensCorrectionEnabled = settings.lensCorrectionEnabled;
      _toneCurve = toneCurveAus(settings.toneCurveJson);
      _colorMixer = colorMixerAus(settings.colorMixerJson);
      if (settings.temperature != null) {
        _autoWhiteBalance = false;
        _temperature = settings.temperature!;
        _tint = settings.tint ?? 0;
      }
    }
    _masks = await widget.db.masksForAsset(widget.asset.id);
    // Eine Maske von einem anderen Gerät liegt hier noch nicht (#109). Der
    // Bildaufbau braucht ihre Datei, und er läuft ohne Warten.
    for (final m in _masks) {
      try {
        await widget.paths.bereit(m.maskRelativePath);
      } on Object {
        // Ohne Netz: Das Rendern meldet es, statt hier hängenzubleiben.
      }
    }
    // Der Ausgangsstand ist der erste Schritt: der einzige Weg ganz
    // zurueck.
    _sitzungBegonnen = true;
    _sitzung = mitSchritt(const [], _currentAdjustments());
    if (mounted) setState(() => _loading = false);

    // Nach dem Anzeigen, nicht davor: Der Bildschirm soll nicht auf eine
    // Auskunft warten, die nur eine Beschriftung betrifft.
    final original = await _originalOderMeldung();
    if (original == null) return;
    final stand = await NativeImageConverter.lensCorrectionStatus(original);
    if (mounted) setState(() => _korrekturstand = stand);
    unawaited(_sucheObjektivprofil(original));

    if (settings == null && _masks.isEmpty) {
      // Unverändertes Foto: die bereits vorhandene Vorschau/Originaldatei
      // direkt anzeigen statt beim bloßen Öffnen unnötig einmal nativ neu zu
      // rendern (mit DevelopAdjustments.neutral käme ohnehin dasselbe Bild
      // heraus) – erspart bei RAW-Dateien einen vollen CIRAWFilter-Durchlauf,
      // nur um exakt das zu zeigen, was schon auf der Platte liegt.
      await _showExistingPreview();
      unawaited(_initShaderVorschau(unbearbeitet: true));
    } else {
      await _requestPreview();
      unawaited(_initShaderVorschau(unbearbeitet: false));
    }
  }

  /// Sucht das Lensfun-Profil für die Anzeige (#792). Gerechnet wird mit
  /// dem Profil ohnehin, siehe [Objektivprofile.haengeAn]; hier geht es
  /// nur um den Satz dazu.
  Future<void> _sucheObjektivprofil(File original) async {
    if (!Objektivprofile.istRaw(original.path)) return;
    final suche = await Objektivprofile.suche(original);
    final kamera = await Objektivprofile.kamera(original);
    if (!mounted) return;
    setState(() {
      _lensfunSuche = suche;
      _lensfunKamera = kamera;
    });
  }

  Future<void> _showExistingPreview() async {
    if (_farbeAktiv) {
      // RAW, HEIC, PNG und CMYK-Quellen gehen zuerst durch den normalen
      // RGB-Renderweg; die ICC-Stufe verarbeitet dessen neutrale Ausgabe.
      await _requestPreview();
      return;
    }
    try {
      // Am Rechner das Original, nicht das Ansichtsbild (#333) – aber in
      // der Kante jeder anderen Vorschau dieses Bildschirms (#657). Ganz
      // genommen arbeiteten Shader-Basis, Histogramm und Masken mit 24
      // oder 45 Megapixeln, ein hochskaliertes Foto mit noch mehr.
      // Gespeichert wird ohnehin aus dem Original.
      final datei = await widget.paths.bereit(
        displayRelativePath(widget.asset, mitAnsichtsbild: false),
      );
      final bytes = await _farbanzeigen(
        await verkleinertAufKante(
          await datei.readAsBytes(),
          kante: _EntwickelnBasis._vorschauKante,
        ),
      );
      if (!mounted) return;
      setState(() => _previewBytes = bytes);
      unawaited(_recomputeHistogram());
    } catch (_) {
      // Vorschaudatei fehlt/unlesbar – auf den nativen Renderpfad zurückfallen.
      await _requestPreview();
    }
  }

  /// Liest die gespeicherte Farbtabelle ein.
  ///
  /// Eine fehlende oder beschädigte Datei darf den Bildschirm nicht
  /// aufhalten: Der Look fällt dann weg, das Foto erscheint trotzdem, und
  /// der Nutzer bekommt einen Hinweis. Ohne diesen Zweig bliebe das
  /// Entwickeln für ein Foto dauerhaft unerreichbar, nur weil eine
  /// Zusatzdatei fehlt.
  ///
  /// Der Pfad bleibt dabei stehen (#739): Bis 3.89 fiel er weg, und wer
  /// danach speicherte, entfernte den Look für alle Geräte – auch für den
  /// Rechner, der die Datei hat. Gespeichert wird jetzt erst, wenn die
  /// Tabelle da ist oder der Nutzer sie entfernt hat (siehe
  /// [_farbtabelleAblegen]). Verbunden holt [StoragePaths.bereit] die
  /// Datei vom Server.
  @override
  Future<void> _ladeLut(String? relativerPfad) async {
    final pfad = farbtabellenpfad(relativerPfad);
    _lutPfad = pfad;
    _lut = null;
    if (pfad == null) return;
    try {
      final datei = await widget.paths.bereit(pfad);
      _lut = parseCubeLut(await datei.readAsString());
    } catch (_) {
      if (mounted) {
        melde.warnung(
          AppTexte.of(context).entwLutFehlt(farbtabellenname(pfad)),
        );
      }
    }
  }

  /// Wählt eine `.cube`-Datei, kopiert sie in die Bibliothek und aktiviert
  /// sie.
  ///
  /// Kopiert statt verwiesen: Eine Entwicklung, die auf eine Datei im
  /// Download-Ordner zeigt, sähe nach dem nächsten Aufräumen anders aus,
  /// und ein Backup enthielte den Look nicht. Verbunden geht sie gleich mit
  /// zum Server (#739), siehe [farbtabelleUebernehmen].
  @override
  Future<void> _lutWaehlen() async {
    final auswahl = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['cube'],
      dialogTitle: AppTexte.of(context).entwLutWaehlen,
    );
    final quelle = auswahl?.path;
    if (quelle == null) return;

    try {
      final (:pfad, :tabelle) = await farbtabelleUebernehmen(
        widget.paths,
        File(quelle),
      );
      _lutAbgelegt = pfad;

      if (!mounted) return;
      setState(() {
        _lut = tabelle;
        _lutPfad = pfad;
        _lutStaerke = 1;
        _dragging = false;
      });
      _scheduleRerender();
    } on CubeAusnahme catch (e) {
      if (!mounted) return;
      melde.fehler(_lutFehlertext(AppTexte.of(context), e));
    } on FarbtabelleNichtAbgelegt {
      if (!mounted) return;
      melde.fehler(AppTexte.of(context).entwLutNichtAbgelegt);
    } catch (e) {
      if (!mounted) return;
      melde.fehler(AppTexte.of(context).entwLutNichtLesbar('$e'));
    }
  }

  /// Vor dem Speichern (#739): Fehlt die Tabelle hier, wird nicht
  /// gespeichert – das Bild verlöre sonst seinen Look, auf allen Geräten.
  /// Entfernt der Nutzer sie selbst, geht es ohne. Liegt sie hier, geht
  /// sie einmal je Sitzung zum Server, bevor ein Befehl auf sie zeigt; so
  /// kommt auch eine Tabelle von vor 3.90 dort an – unter ihrem
  /// eindeutigen Namen, auf den danach auch die Einstellungen zeigen
  /// ([farbtabelleAblegen]). `false` mit Meldung.
  @override
  Future<bool> _farbtabelleAblegen() async {
    final pfad = _lutPfad;
    if (pfad == null) return true;
    final t = AppTexte.of(context);
    if (_lut == null) {
      melde.fehler(t.entwLutFehltSpeichern(farbtabellenname(pfad)));
      return false;
    }
    if (_lutAbgelegt == pfad) return true;
    try {
      final abgelegt = await farbtabelleAblegen(widget.paths, pfad);
      _lutAbgelegt = abgelegt;
      _lutPfad = abgelegt;
      return true;
    } catch (_) {
      if (mounted) melde.fehler(t.entwLutNichtAbgelegt);
      return false;
    }
  }

  /// Übersetzt den Grund aus [CubeAusnahme] in einen Satz. Die Dienstschicht
  /// liefert bewusst nur den Typ – welche Sprache gesprochen wird, weiss
  /// erst die Oberfläche.
  String _lutFehlertext(AppTexte t, CubeAusnahme e) => switch (e.grund) {
    CubeFehler.nurEindimensional => t.entwLutEindimensional,
    CubeFehler.keineGroesse => t.entwLutOhneGroesse,
    CubeFehler.ungueltigeGroesse => t.entwLutGroesse(e.zeile),
    CubeFehler.falscheZeilenzahl => t.entwLutZeilenzahl,
    CubeFehler.unlesbareZeile => t.entwLutZeile(e.zeile),
  };

  @override
  DevelopAdjustments _currentAdjustments() => DevelopAdjustments(
    exposure: _exposure,
    temperature: _autoWhiteBalance ? null : _temperature,
    tint: _autoWhiteBalance ? null : _tint,
    contrast: _contrast,
    shadows: _shadows,
    highlights: _highlights,
    sharpness: _sharpness,
    noiseReduction: _noiseReduction,
    clarity: _clarity,
    vignette: _vignette,
    dehaze: _dehaze,
    structure: _structure,
    grain: _grain,
    defringePurple: _defringePurple,
    defringeGreen: _defringeGreen,
    lensDistortion: _lensDistortion,
    lensVignetting: _lensVignetting,
    lensTcaRed: _lensTcaRed,
    lensTcaBlue: _lensTcaBlue,
    lensCorrectionEnabled: _lensCorrectionEnabled,
    toneCurve: _toneCurve,
    colorMixer: _colorMixer,
    lut: _lut,
    lutStrength: _lutStaerke,
    zuschnitt: _zuschnitt,
  );

  /// Baut die Masken-Ebenen für den nativen Renderaufruf: für die gerade
  /// ausgewählte Maske werden die LIVE-Entwurfswerte verwendet (damit
  /// Regler-Änderungen sofort sichtbar werden), für alle anderen die
  /// zuletzt gespeicherten Werte aus der DB.
  @override
  List<MaskAdjustmentLayer> _currentMaskLayers() {
    return _masks.map((mask) {
      final adjustments = mask.id == _selectedMaskId
          ? DevelopAdjustments(
              exposure: _maskExposure,
              temperature: _maskAutoWhiteBalance ? null : _maskTemperature,
              tint: _maskAutoWhiteBalance ? null : _maskTint,
              contrast: _maskContrast,
              shadows: _maskShadows,
              highlights: _maskHighlights,
              sharpness: _maskSharpness,
              noiseReduction: _maskNoiseReduction,
              dehaze: _maskDehaze,
              structure: _maskStructure,
              colorMixer: maskenmischer(_maskSaturation),
            )
          : reglerAusMaske(mask);
      return MaskAdjustmentLayer(
        maskFilePath: widget.paths.absolute(mask.maskRelativePath).path,
        adjustments: adjustments,
      );
    }).toList();
  }

  /// Rendert eine Vorschau über den nativen Kanal – immer aus der echten
  /// Originaldatei (nicht aus previewRelativePath/developedRelativePath),
  /// da nur die Originaldatei bei RAW-Formaten die vollen Rohdaten für
  /// CIRAWFilter enthält. [_requestToken] verwirft spät eintreffende
  /// Antworten auf schnelles Regler-Ziehen, damit nie eine neuere Vorschau
  /// von einer älteren, langsameren Anfrage überschrieben wird.
  @override
  Future<void> _requestPreview() async {
    final token = ++_requestToken;
    setState(() => _rendering = true);
    final sourceFile = await _originalOderMeldung();
    if (sourceFile == null) return;
    Uint8List? bytes;
    final adjustments = _currentAdjustments();
    try {
      final roh = await NativeImageConverter.developImage(
        sourceFile,
        adjustments: adjustments,
        masks: _currentMaskLayers(),
        maxDimension: _EntwickelnBasis._vorschauKante,
        quality: 0.85,
      );
      bytes = roh == null ? null : await _farbanzeigen(roh);
    } on Object {
      if (token == _requestToken && mounted) {
        setState(() {
          _rendering = false;
          _dragging = false;
          _previewBytes = null;
          _error = AppTexte.of(context).farbraumFehler;
        });
      }
      return;
    }
    if (token != _requestToken || !mounted) return;
    setState(() {
      _rendering = false;
      // Jetzt erst ist der native Render da – ab hier darf die
      // Shader-Vorschau abgelöst werden (siehe onChangeEnd im _slider).
      _dragging = false;
      if (bytes != null) {
        _previewBytes = bytes;
        _vorschauZuschnitt = adjustments.zuschnitt;
        _error = null;
      } else {
        _error = AppTexte.of(context).entwVorschauFehlt;
      }
    });
    if (bytes != null) {
      unawaited(_recomputeHistogram());
      // Ein neuer Zuschnitt braucht auch ein neues Vorher-Bild.
      unawaited(_vorherZuschneiden());
      // Und die Ansicht in Pixelgrösse den neuen Stand (#662).
      unawaited(_ausschnittRechnen());
    }
  }

  /// Rechnet **waehrend** des Ziehens nativ – fuer die Regler, die der
  /// Shader nicht zeigen kann, und fuer alle, solange er gar nicht
  /// zeichnen kann (siehe [_shaderMoeglich], #655).
  ///
  /// **Warum das geht.** Ein Render der Vorschau kostet an einer
  /// Aufnahme von 6000×4000 Punkten gemessen 42 ms (Kante 1600; 1200
  /// bringt nichts, 2048 kostet 44). Das sind rund zwanzig Bilder je
  /// Sekunde – genug, dass ein Regler sich anfuehlt wie einer.
  ///
  /// **Warum ohne feste Taktrate.** Ein RAW geht durch CIRAWFilter und
  /// braucht ein Vielfaches; unter Linux und Windows rechnet an dieser
  /// Stelle der Shader das ganze Bild samt Kodierung (siehe
  /// [DevelopRender]), und auch das dauert laenger. Eine feste
  /// Drosselung waere dort eine Warteschlange, die nie leer wird.
  /// Stattdessen laeuft immer nur **ein** Render; was waehrenddessen an
  /// Bewegung anfaellt, wird zu einem einzigen Nachzuegler
  /// zusammengefasst. Schnelle Dateien bekommen dadurch viele Bilder,
  /// langsame wenige – von selbst, ohne dass irgendwo eine Zahl steht.
  @override
  Future<void> _liveNativ() => _einzeln();

  /// Rechnet die Vorschau, aber nie zwei Läufe zugleich: Kommt während
  /// eines Laufs ein neuer Stand, wird er zu einem Nachzügler (siehe
  /// [_liveNativ]).
  ///
  /// Gilt auch für den Entpreller (#658). Er liess je gesetzter Änderung
  /// einen Render los, auch wenn der vorige noch lief; verworfen wurde nur
  /// dessen Ergebnis, nicht die Arbeit. Unter Linux und Windows hiess das
  /// zwei Umwandlungen desselben RAW nebeneinander.
  ///
  /// **In den Verlauf schreibt dieser Lauf nichts** (#690). Bis 3.89 hielt
  /// er den Stand fest, sobald sein letzter Render fertig war. Der Verlauf
  /// hing damit an der Renderzeit, und die ist unter Linux und Windows
  /// eine ganz andere: Dort rechnet der Shader das ganze Bild samt
  /// Kodierung, ein RAW geht vorher durch die Umwandlung. Wer nach dem
  /// Loslassen in den Verlauf sah, fand seinen Zug noch nicht, und ein
  /// Render, der hängen blieb oder scheiterte, nahm ihn ganz mit. Jetzt
  /// hält das Ende der Geste den Schritt fest ([_zugBeendet],
  /// [_gesteBeendet]), auf jeder Plattform gleich.
  Future<void> _einzeln() async {
    if (_liveRendert) {
      _liveNochmal = true;
      return;
    }
    _liveRendert = true;
    try {
      do {
        _liveNochmal = false;
        await _requestPreview();
      } while (_liveNochmal && mounted);
    } finally {
      _liveRendert = false;
    }
  }

  @override
  void _scheduleRerender() => _debouncer.run(() {
    // **Hier und nicht im Regler**: Der Entprelle laesst genau einen
    // Durchgang je gesetzter Aenderung durch. Am Regler selbst waere
    // jeder Punkt Reglerweg ein Schritt, und der Verlauf haette nach
    // einem Zug zweihundert Eintraege.
    _merkeSchritt();
    unawaited(_einzeln());
  });

  /// Haelt den aktuellen Stand als Schritt fest, wenn er neu ist.
  @override
  void _merkeSchritt() {
    if (!_sitzungBegonnen) return;
    final vorher = _sitzung.length;
    _sitzung = mitSchritt(_sitzung, _currentAdjustments());
    if (_sitzung.length != vorher && mounted) setState(() {});
  }

  /// Berechnet das Histogramm zur aktuellen Vorschau neu – ausgelagert über
  /// `compute()`, da Dekodieren + Auswerten des Vorschaubilds sonst bei
  /// jedem Regler-Loslassen den UI-Thread blockieren würde.
  ///
  /// Fehler werden bewusst verschluckt: das Histogramm ist eine reine
  /// Zusatzanzeige und darf die Entwicklung nie stören.
  Future<void> _recomputeHistogram() async {
    final bytes = _previewBytes;
    if (bytes == null) return;
    final token = ++_histogramToken;
    setState(() => _histogramPending = true);
    try {
      final auswertung = await compute(computeBildAuswertung, bytes);
      if (token != _histogramToken || !mounted) return;
      setState(() {
        _histogram = auswertung?.histogramm;
        _waveform = auswertung?.waveform;
        // Fällt beim Dekodieren ohnehin an (siehe BildAuswertung) – der
        // Trennstrich braucht es, um auf dem Bild zu sitzen und nicht auf
        // dem Widget.
        _vorschauSeitenverhaeltnis = auswertung?.seitenverhaeltnis;
        _histogramPending = false;
      });
    } catch (_) {
      if (token != _histogramToken || !mounted) return;
      setState(() => _histogramPending = false);
    }
  }

  /// Rendert die unbearbeitete Vorschau (neutrale Regler) einmalig und
  /// cached sie – für das Gedrückt-Halten-"Vorher"-Bild. Kein zusätzlicher
  /// nativer Aufruf bei wiederholtem Halten.
  Future<void> _ensureOriginalPreviewLoaded() async {
    if (_originalPreviewBytes != null) {
      unawaited(_vorherZuschneiden());
      return;
    }
    if (_loadingOriginalPreview) return;
    _loadingOriginalPreview = true;
    final sourceFile = await _originalOderMeldung();
    if (sourceFile == null) {
      _loadingOriginalPreview = false;
      return;
    }
    final bytes = await NativeImageConverter.developImage(
      sourceFile,
      adjustments: DevelopAdjustments.neutral,
      maxDimension: _EntwickelnBasis._vorschauKante,
      quality: 0.85,
    );
    _loadingOriginalPreview = false;
    if (bytes == null) return;
    try {
      final farbig = await _farbanzeigen(bytes);
      if (!mounted) return;
      setState(() {
        _originalRoh = bytes;
        _originalPreviewBytes = farbig;
      });
      unawaited(_vorherZuschneiden());
    } on Object {
      if (mounted) setState(() => _error = AppTexte.of(context).farbraumFehler);
    }
  }

  /// Das Vorher-Bild so, wie die Vorschau gerade zu sehen ist: mit
  /// demselben Zuschnitt und derselben Drehung. `null`, solange es noch
  /// gerechnet wird.
  ///
  /// Gerendert wird das Vorher-Bild ohne Zuschnitt – es dient zugleich
  /// als Grundlage der Shader-Vorschau, und die läuft nur ohne Zuschnitt.
  /// Neben einer beschnittenen oder gedrehten Vorschau verglich der
  /// Trennstrich deshalb zwei verschiedene Ausschnitte, und das
  /// Gedrückthalten zeigte plötzlich das ganze Foto (#465).
  Uint8List? get _vorherBytes {
    final aus = _originalPreviewBytes;
    if (aus == null || _vorschauZuschnitt.istGanz) return aus;
    final z = _vorherImAusschnitt;
    return z != null &&
            identical(z.aus, aus) &&
            z.zuschnitt.json == _vorschauZuschnitt.json
        ? z.bytes
        : null;
  }

  /// Schneidet das Vorher-Bild zu wie die gezeigte Vorschau – mit
  /// derselben Rechnung ([schneideEntwicklung], also
  /// [schneideBild]) und vor der Farbanzeige, wie beim Render der
  /// Vorschau.
  Future<void> _vorherZuschneiden() async {
    final roh = _originalRoh;
    final aus = _originalPreviewBytes;
    final z = _vorschauZuschnitt;
    if (roh == null || aus == null || z.istGanz) return;
    final schon = _vorherImAusschnitt;
    if (schon != null &&
        identical(schon.aus, aus) &&
        schon.zuschnitt.json == z.json) {
      return;
    }
    try {
      final bytes = await _farbanzeigen(await schneideEntwicklung(roh, z));
      if (!mounted ||
          !identical(_originalPreviewBytes, aus) ||
          _vorschauZuschnitt.json != z.json) {
        return;
      }
      setState(
        () => _vorherImAusschnitt = (aus: aus, zuschnitt: z, bytes: bytes),
      );
    } on Object {
      // Ohne Vorher-Bild bleibt der Vergleich aus, wie solange es lädt.
    }
  }

  /// Schaltet den Vorher/Nachher-Trennstrich um.
  ///
  /// Beim Einschalten muss das unbearbeitete Bild angefordert werden –
  /// bisher geschah das nur beim Gedrueckt-Halten. Ohne diesen Aufruf
  /// bliebe der Strich stumm aus (siehe [trennstrichZeigen]), und man
  /// suchte den Fehler beim Knopf.
  void _trennstrichUmschalten() {
    if (_trennstrich == null) {
      _ensureOriginalPreviewLoaded();
      setState(() => _trennstrich = 0.5);
    } else {
      setState(() => _trennstrich = null);
    }
  }

  /// Vorher und Nachher nebeneinander, getrennt durch einen ziehbaren
  /// Strich.
  ///
  /// Beide Bilder liegen bereits vor – links das unbearbeitete, rechts das
  /// entwickelte. Es entsteht kein zusaetzlicher Render.
  Widget _buildTrennstrichVergleich() {
    final verhaeltnis = _vorschauSeitenverhaeltnis;
    // Ohne bekanntes Seitenverhaeltnis waere die Lage des Strichs geraten.
    // Dann lieber das normale Bild zeigen, bis die Auswertung da ist.
    if (verhaeltnis == null) {
      return Image.memory(
        _previewBytes!,
        gaplessPlayback: true,
        fit: BoxFit.contain,
      );
    }

    return VorherNachherVergleich(
      original: _vorherBytes!,
      bearbeitet: _previewBytes!,
      seitenverhaeltnis: verhaeltnis,
      anteil: _trennstrich!,
      beiVerschieben: (a) => setState(() => _trennstrich = a),
      vorherText: AppTexte.of(context).entwVorher,
      nachherText: AppTexte.of(context).entwNachher,
    );
  }
}
