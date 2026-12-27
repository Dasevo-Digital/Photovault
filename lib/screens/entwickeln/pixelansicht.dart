part of '../develop_screen.dart';

/// Die Ansicht in echter Pixelgrösse: 100 % und 200 % (#662).
///
/// **Warum.** Die Lupe vergrössert nur, was schon gezeichnet ist – die
/// Vorschau in 1600 Punkten. Schärfe, Rauschminderung und das KI-Entrauschen
/// liessen sich damit vor dem Speichern nicht beurteilen.
///
/// **Was gerechnet wird.** Nur der sichtbare Ausschnitt, und zwar aus dem
/// Original und so gross, wie er im gespeicherten Bild liegt
/// ([pixelausschnitt]): als Zuschnitt in denselben Renderaufruf wie beim
/// Speichern, mit der Zielkante des Ausschnitts. Beide Renderwege
/// verkleinern dann das ganze Bild genau wie beim Speichern und schneiden
/// erst danach, Nachbarfilter und Masken wirken also auf dem ganzen Bild –
/// am Rand des Ausschnitts gibt es keine Naht. Core Image rechnet dabei nur
/// die Fläche, die es braucht.
mixin _Pixelansicht on _EntwickelnBasis {
  /// Ob die Ansicht in Pixelgrösse überhaupt gehen kann: Dafür muss die
  /// Grösse des Originals bekannt sein.
  bool get _pixelansichtMoeglich =>
      (widget.asset.widthPx ?? 0) > 0 && (widget.asset.heightPx ?? 0) > 0;

  void _ansichtWaehlen(Ansichtsmass mass) {
    if (mass == _ansicht) return;
    setState(() {
      _ansicht = mass;
      // Der gerechnete Ausschnitt gehört zum alten Massstab.
      _ausschnittBytes = null;
      _ausschnitt = null;
      if (mass != Ansichtsmass.einpassen) _lupe = false;
    });
    if (mass != Ansichtsmass.einpassen) unawaited(_ausschnittRechnen());
  }

  /// Der Ausschnitt, den das Sichtfeld gerade verlangt.
  Pixelausschnitt? _ausschnittPlan() {
    final feld = _sichtfeld;
    if (feld == null || _ansicht == Ansichtsmass.einpassen) return null;
    final punkte = MediaQuery.devicePixelRatioOf(context) / _ansicht.faktor;
    return pixelausschnitt(
      zuschnitt: _zuschnitt,
      breite: widget.asset.widthPx,
      hoehe: widget.asset.heightPx,
      sichtfeld: Size(feld.width * punkte, feld.height * punkte),
      mitte: _pixelMitte,
    );
  }

  /// Rechnet den sichtbaren Ausschnitt – nie zwei Läufe zugleich. Was
  /// währenddessen anfällt (Verschieben, ein neuer Reglerstand), wird zu
  /// einem einzigen Nachzügler, wie bei der Vorschau ([_einzeln]).
  @override
  Future<void> _ausschnittRechnen() async {
    if (_ansicht == Ansichtsmass.einpassen) return;
    if (_ausschnittRechnet) {
      _ausschnittNochmal = true;
      return;
    }
    _ausschnittRechnet = true;
    if (mounted) setState(() {});
    try {
      do {
        _ausschnittNochmal = false;
        final plan = _ausschnittPlan();
        if (plan == null) return;
        final quelle = await _originalOderMeldung();
        if (quelle == null || !mounted) return;
        final a = _currentAdjustments();
        final roh = await NativeImageConverter.developImage(
          quelle,
          adjustments: DevelopAdjustments(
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
            lensCorrectionEnabled: a.lensCorrectionEnabled,
            toneCurve: a.toneCurve,
            colorMixer: a.colorMixer,
            lut: a.lut,
            lutStrength: a.lutStrength,
            zuschnitt: plan.zuschnitt,
          ),
          masks: _currentMaskLayers(),
          maxDimension: plan.kante,
          // Wie beim Speichern (_save).
          quality: 0.92,
          ausschnittAus: (
            zuschnitt: a.zuschnitt,
            kante: entwicklungSpeicherkante,
          ),
        );
        final bytes = roh == null ? null : await _farbanzeigen(roh);
        if (!mounted || _ansicht == Ansichtsmass.einpassen) return;
        if (bytes != null) {
          setState(() {
            _ausschnittBytes = bytes;
            _ausschnitt = plan;
          });
        }
      } while (_ausschnittNochmal && mounted);
    } on Object {
      // Wie die Vorschau: Ein gescheiterter Ausschnitt lässt den alten
      // stehen, der Bildschirm bleibt bedienbar.
    } finally {
      _ausschnittRechnet = false;
      if (mounted) setState(() {});
    }
  }

  /// Verschiebt die Mitte um [weg] Punkte der Oberfläche – entgegen der
  /// Geste, wie beim Ziehen eines Blatts.
  void _ausschnittVerschieben(Offset weg) {
    final a = _ausschnitt ?? _ausschnittPlan();
    if (a == null) return;
    final punkte = MediaQuery.devicePixelRatioOf(context) / _ansicht.faktor;
    final halbB = a.breite / 2 / a.bildBreite;
    final halbH = a.hoehe / 2 / a.bildHoehe;
    final neu = Offset(
      (_pixelMitte.dx - weg.dx * punkte / a.bildBreite).clamp(
        halbB,
        math.max(halbB, 1 - halbB),
      ),
      (_pixelMitte.dy - weg.dy * punkte / a.bildHoehe).clamp(
        halbH,
        math.max(halbH, 1 - halbH),
      ),
    );
    if (neu == _pixelMitte) return;
    setState(() => _pixelMitte = neu);
    unawaited(_ausschnittRechnen());
  }

  Widget _buildPixelansicht() {
    final t = AppTexte.of(context);
    return LayoutBuilder(
      builder: (context, grenzen) {
        final feld = grenzen.biggest;
        if (_sichtfeld != feld) {
          _sichtfeld = feld;
          // Ein anderes Fenster braucht einen anderen Ausschnitt – erst
          // nach diesem Bild, im Aufbau darf nichts den Zustand ändern.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_ausschnittRechnen());
          });
        }
        final bytes = _ausschnittBytes;
        final a = _ausschnitt;
        final punkte = _ansicht.faktor / MediaQuery.devicePixelRatioOf(context);
        Widget bild;
        if (bytes == null || a == null) {
          bild = const Center(child: CircularProgressIndicator());
        } else {
          // Liegt der gerechnete Ausschnitt noch um die alte Mitte, rückt er
          // so weit, wie sie schon gewandert ist – bis der neue da ist.
          final versatz = Offset(
            (a.mitte.dx - _pixelMitte.dx) * a.bildBreite * punkte,
            (a.mitte.dy - _pixelMitte.dy) * a.bildHoehe * punkte,
          );
          bild = Center(
            child: OverflowBox(
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              child: Transform.translate(
                offset: versatz,
                child: Image.memory(
                  bytes,
                  width: a.breite * punkte,
                  height: a.hoehe * punkte,
                  fit: BoxFit.fill,
                  // Ein Bildpunkt bleibt einer: Bei 200 % zwei mal zwei
                  // gleiche, nicht weichgezeichnet.
                  filterQuality: FilterQuality.none,
                  gaplessPlayback: true,
                ),
              ),
            ),
          );
        }
        return ClipRect(
          child: MouseRegion(
            cursor: SystemMouseCursors.grab,
            child: GestureDetector(
              key: const ValueKey('pixelansicht'),
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) => _ausschnittVerschieben(d.delta),
              onDoubleTap: () => _ansichtWaehlen(Ansichtsmass.einpassen),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  bild,
                  Positioned(
                    bottom: 4,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Text(
                        t.entwAnsichtHinweis,
                        style: const TextStyle(
                          color: DunkleFlaeche.hinweis,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                  if (_ausschnittRechnet && bytes != null)
                    const Positioned(
                      top: 8,
                      right: 8,
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Der Umschalter in der Werkzeugleiste.
  Widget _ansichtsschalter() {
    final t = AppTexte.of(context);
    String name(Ansichtsmass m) => switch (m) {
      Ansichtsmass.einpassen => t.entwAnsichtEinpassen,
      Ansichtsmass.hundert => t.entwAnsicht100,
      Ansichtsmass.zweihundert => t.entwAnsicht200,
    };
    final aktiv = _ansicht != Ansichtsmass.einpassen;
    return PopupMenuButton<Ansichtsmass>(
      key: const ValueKey('ansichtsschalter'),
      enabled: _pixelansichtMoeglich && !_maskEditMode && !_weissPipette,
      tooltip: _pixelansichtMoeglich ? t.entwAnsicht : t.entwAnsichtOhneMasse,
      initialValue: _ansicht,
      onSelected: _ansichtWaehlen,
      itemBuilder: (_) => [
        for (final m in Ansichtsmass.values)
          CheckedPopupMenuItem(
            value: m,
            checked: m == _ansicht,
            child: Text(name(m)),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              aktiv ? Icons.crop_free : Icons.fit_screen_outlined,
              color: aktiv ? Colors.amber : Colors.white70,
            ),
            if (aktiv) ...[
              const SizedBox(width: AppSpacing.xs),
              Text(
                name(_ansicht),
                style: const TextStyle(color: Colors.amber, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
