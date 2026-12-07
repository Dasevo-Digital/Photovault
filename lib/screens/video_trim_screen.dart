import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';

import 'package:kern/db/database.dart';
import '../services/native_image_converter.dart';
import 'package:kern/services/storage_paths.dart';
import '../theme/app_spacing.dart';
import '../widgets/video_playback.dart';
import '../services/meldungsdienst.dart';
import 'schnittsteuerung.dart';

/// Nicht-destruktive Videobearbeitung: Start-/Endpunkt über eine
/// Bereichsleiste wählen, dazu drehen, den Ton abschalten, einen
/// Ausschnitt wählen, das Tempo ändern und – wo das Werkzeug es kann –
/// beruhigen (#542). "Speichern" rechnet das Ergebnis (macOS über
/// AVFoundation, siehe ImageConverter.swift `Videobearbeiter`; Linux und
/// Windows über ffmpeg, siehe [ffmpegBearbeitung]) und legt es als
/// separate Datei unter `Assets.trimmedRelativePath` ab – das Original
/// wird nie verändert, analog zu [DevelopScreen] für Fotos. Nicht für
/// gesperrte (verschlüsselte) Assets, aus demselben Grund wie dort.
///
/// Die Vorschau zeigt Drehung, Ausschnitt, Ton und Tempo schon vor dem
/// Rechnen; nur das Beruhigen sieht man erst im Ergebnis. „Als neues Video
/// sichern“ legt das Ergebnis stattdessen als eigene Aufnahme ab
/// ([VideoTrimScreen.alsNeuesVideo]).
class VideoTrimScreen extends StatefulWidget {
  final AssetData asset;
  final AppDatabase db;
  final StoragePaths paths;

  /// „Als neues Video sichern“ (#542): Legt die fertig gerechnete [datei]
  /// unter [name] als neue Aufnahme neben das Original (in dessen
  /// Variantenstapel) und gibt ihre Kennung zurück. Ohne Angabe gibt es
  /// den Knopf nicht.
  final Future<String?> Function(File datei, String name)? alsNeuesVideo;

  const VideoTrimScreen({
    super.key,
    required this.asset,
    required this.db,
    required this.paths,
    this.alsNeuesVideo,
  });

  @override
  State<VideoTrimScreen> createState() => _VideoTrimScreenState();
}

class _VideoTrimScreenState extends State<VideoTrimScreen> {
  VideoPlaybackController? _controller;
  RangeValues? _range;
  Schnittsteuerung? _steuerung;
  final _abos = <StreamSubscription<void>>[];
  String? _fehler;
  bool _saving = false;
  bool _hasExistingTrim = false;

  Videobearbeitung _b = Videobearbeitung.neutral;
  Videomoeglichkeiten _moeglich = Videomoeglichkeiten.keine;

  /// Ob gerade der Ausschnitt gewählt wird – dann steht das Video
  /// ungedreht und ganz da, mit dem Rahmen darüber.
  bool _ausschnittWaehlen = false;

  /// Das Seitenverhältnis des Ergebnisses, an das der Rahmen gebunden ist,
  /// `null` = frei.
  double? _verhaeltnis;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final controller = VideoPlaybackController();
    _controller = controller;
    unawaited(
      Videobearbeiten.moeglichkeiten().then((m) {
        if (!mounted) return;
        setState(() => _moeglich = m);
        unawaited(_vorschauAnpassen());
      }),
    );
    // Verbunden liegt das Original beim Server (#109). Ohne Netz bleibt
    // es bei der Meldung unten.
    var ok = false;
    try {
      ok = await controller.open(
        await widget.paths.bereit(widget.asset.relativePath),
      );
    } on Object {
      ok = false;
    }
    if (!mounted) return;
    if (!ok) {
      // Ohne diese Prüfung bliebe der Ladekreis für immer stehen, weil
      // _range nie gesetzt wird.
      setState(() => _fehler = AppTexte.of(context).videoNichtGeoeffnet);
      return;
    }

    final existing = await widget.db.videoTrimForAsset(widget.asset.id);
    final durationSeconds = controller.duration.inMilliseconds / 1000;
    if (!mounted) return;
    final bereich = RangeValues(
      existing?.startSeconds ?? 0,
      existing?.endSeconds ?? durationSeconds,
    );
    final steuerung = Schnittsteuerung(
      bereich: bereich,
      springe: controller.seek,
      spiele: controller.play,
      halte: controller.pause,
    );
    _abos.addAll([
      controller.positionStream.listen((s) {
        unawaited(steuerung.stelleGemeldet(s));
      }),
      controller.changes.listen((_) {
        if (!controller.isPlaying) steuerung.angehalten();
        if (mounted) setState(() {});
      }),
    ]);
    setState(() {
      _hasExistingTrim = existing != null;
      _range = bereich;
      _steuerung = steuerung;
      _b = Videobearbeitung.aus(existing?.bearbeitungJson);
    });
    await _vorschauAnpassen();
    // Ein vorhandener Schnitt zeigt gleich sein erstes Bild.
    if (bereich.start > 0) {
      await controller.seek(
        Duration(milliseconds: (bereich.start * 1000).round()),
      );
    }
  }

  @override
  void dispose() {
    for (final a in _abos) {
      unawaited(a.cancel());
    }
    _controller?.dispose();
    super.dispose();
  }

  /// Ton und Tempo der Vorschau nach der Einstellung.
  Future<void> _vorschauAnpassen() async {
    final c = _controller;
    if (c == null || !c.isReady) return;
    await c.setVolume(_b.stumm || _tonEntfaellt ? 0 : 100);
    await c.setRate(_b.tempo);
  }

  void _setze(Videobearbeitung neu) {
    setState(() => _b = neu);
    unawaited(_vorschauAnpassen());
  }

  /// Ob der Ton wegen des Tempos entfällt (ffmpeg ohne `atempo`).
  bool get _tonEntfaellt =>
      !_b.stumm && _b.tempo != 1 && !_moeglich.tempoMitTon;

  /// Was gespeichert wird: ohne das, was hier nicht geht – etwa Beruhigen,
  /// eingestellt unter Linux, gespeichert unter macOS.
  Videobearbeitung get _wirksam => _b.kopie(
    ruhig: _b.ruhig && _moeglich.beruhigen,
    stumm: _b.stumm || _tonEntfaellt,
  );

  void _griffBewegt(RangeValues neu) {
    setState(() => _range = neu);
    unawaited(_steuerung?.griffBewegt(neu));
  }

  void _umschalten() {
    final controller = _controller;
    final steuerung = _steuerung;
    if (controller == null || steuerung == null || _saving) return;
    unawaited(
      steuerung
          .umschalten(controller.position)
          .whenComplete(() => mounted ? setState(() {}) : null),
    );
  }

  double get _durationSeconds =>
      (_controller?.duration.inMilliseconds ?? 0) / 1000;

  String _formatSeconds(double seconds) {
    final duration = Duration(milliseconds: (seconds * 1000).round());
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final secs = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$secs';
  }

  Future<void> _save() async {
    final range = _range;
    if (range == null) return;
    setState(() {
      _saving = true;
      _ausschnittWaehlen = false;
    });
    // Die Vorschau hält an, solange gerechnet wird.
    if (_steuerung?.spielt ?? false) {
      await _steuerung?.umschalten(Duration.zero);
    }
    final bearbeitung = _wirksam;

    // Ein neuer Name je Schnitt, und das Original erst holen – verbunden
    // liegt es beim Server (#109).
    final outputRelativePath = widget.paths.neuerSchnittpfad(widget.asset.id);
    final outputFile = widget.paths.absolute(outputRelativePath);
    await outputFile.parent.create(recursive: true);
    final vorher = widget.asset.trimmedRelativePath;

    final File quelle;
    try {
      quelle = await widget.paths.bereit(widget.asset.relativePath);
    } on Exception {
      // Weder hier noch beim Server erreichbar: Sonst blieb der Knopf tot.
      if (mounted) {
        setState(() => _saving = false);
        melde.fehler(AppTexte.of(context).videoZuschneidenFehler);
      }
      return;
    }
    final success = await Videobearbeiten.rechne(
      quelle,
      start: range.start,
      ende: range.end,
      bearbeitung: bearbeitung,
      zielPfad: outputFile.path,
    );

    if (!success) {
      if (await outputFile.exists()) await outputFile.delete();
      if (mounted) {
        setState(() => _saving = false);
        melde.fehler(AppTexte.of(context).videoZuschneidenFehler);
      }
      return;
    }

    try {
      await widget.paths.abgelegt(outputRelativePath);
    } catch (_) {
      if (await outputFile.exists()) await outputFile.delete();
      if (mounted) {
        setState(() => _saving = false);
        melde.fehler(AppTexte.of(context).videoZuschneidenFehler);
      }
      return;
    }
    // Nur geschnitten bleibt es beim bisherigen Befehl, den auch ältere
    // Fassungen kennen.
    await widget.db.fuehreAus(
      bearbeitung.istNeutral
          ? SchnittSpeichern(
              widget.asset.id,
              range.start,
              range.end,
              outputRelativePath,
            )
          : VideobearbeitungSpeichern(
              widget.asset.id,
              range.start,
              range.end,
              outputRelativePath,
              bearbeitung.json,
            ),
    );
    // Der vorige Schnitt hier; am Server bleibt er liegen (siehe
    // legeEntwicklungAb).
    if (vorher != null && vorher != outputRelativePath) {
      final alt = widget.paths.absolute(vorher);
      if (await alt.exists()) await alt.delete();
    }

    if (mounted) Navigator.of(context).pop(true);
  }

  /// Rechnet die Bearbeitung in eine eigene Datei und legt sie als neue
  /// Aufnahme ab; das Original und ein schon gespeicherter Schnitt bleiben,
  /// wie sie sind. Name, Datum und Ort kommen vom Original (siehe
  /// `ordneHochskaliertEin`).
  Future<void> _alsNeuesSichern() async {
    final range = _range;
    final ablegen = widget.alsNeuesVideo;
    if (range == null || ablegen == null) return;
    final t = AppTexte.of(context);
    setState(() {
      _saving = true;
      _ausschnittWaehlen = false;
    });
    if (_steuerung?.spielt ?? false) {
      await _steuerung?.umschalten(Duration.zero);
    }
    final arbeit = await Directory.systemTemp.createTemp('pv_neues_video_');
    var gesichert = false;
    try {
      final quelle = await widget.paths.bereit(widget.asset.relativePath);
      final ziel = File(p.join(arbeit.path, 'video.mp4'));
      final ok = await Videobearbeiten.rechne(
        quelle,
        start: range.start,
        ende: range.end,
        bearbeitung: _wirksam,
        zielPfad: ziel.path,
      );
      if (ok) {
        final stamm = p
            .basenameWithoutExtension(widget.asset.originalFileName)
            .trim();
        final id = await ablegen(
          ziel,
          '${stamm.isEmpty ? 'VID' : stamm} (${t.videoNeuZusatz}).mp4',
        );
        gesichert = id != null;
      }
    } catch (_) {
      gesichert = false;
    } finally {
      try {
        await arbeit.delete(recursive: true);
      } catch (_) {}
    }
    if (!mounted) return;
    if (!gesichert) {
      setState(() => _saving = false);
      melde.fehler(t.videoZuschneidenFehler);
      return;
    }
    melde.erfolg(t.videoNeuGesichert);
    Navigator.of(context).pop(true);
  }

  Future<void> _reset() async {
    final vorher = widget.asset.trimmedRelativePath;
    await widget.db.fuehreAus(SchnittZuruecksetzen(widget.asset.id));
    final trimmedFile = widget.paths.absolute(
      vorher ?? widget.paths.trimmedRelativePath(widget.asset.id),
    );
    if (await trimmedFile.exists()) await trimmedFile.delete();
    if (mounted) Navigator.of(context).pop(true);
  }

  /// Bindet den Rahmen an [verhaeltnis] (Breite durch Höhe des
  /// Ergebnisses) und legt ihn mittig ins Bild; `null` lässt ihn frei, mit
  /// [ganz] gilt wieder das ganze Bild.
  void _verhaeltnisWaehlen(double? verhaeltnis, {bool ganz = false}) {
    final c = _controller;
    if (c == null) return;
    setState(() => _verhaeltnis = verhaeltnis);
    if (ganz) {
      _setze(_b.kopie(ohneAusschnitt: true));
    } else if (verhaeltnis != null) {
      _setze(
        _b.kopie(
          ausschnitt: Videoausschnitt.mittig(
            verhaeltnis,
            bildBreite: c.aspectRatio,
            bildHoehe: 1,
            quer: _b.quer,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final range = _range;
    final spielt = _steuerung?.spielt ?? false;
    final t = AppTexte.of(context);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.space): _umschalten},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(AppTexte.of(context).videoZuschneiden),
            actions: [
              if (_hasExistingTrim)
                TextButton(
                  onPressed: _saving ? null : _reset,
                  child: Text(
                    AppTexte.of(context).einstZuruecksetzen,
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              if (_saving)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                )
              else ...[
                if (widget.alsNeuesVideo != null)
                  IconButton(
                    icon: const Icon(Icons.video_call_outlined),
                    tooltip: AppTexte.of(context).videoAlsNeuesSichern,
                    onPressed: _alsNeuesSichern,
                  ),
                IconButton(
                  icon: const Icon(Icons.check),
                  tooltip: AppTexte.of(context).allgSpeichern,
                  onPressed: _save,
                ),
              ],
            ],
          ),
          body: SafeArea(
            child: _fehler != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xxl),
                      child: Text(
                        _fehler!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                  )
                : controller == null || !controller.isReady || range == null
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Center(child: _bild(controller)),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xl,
                          vertical: AppSpacing.lg,
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatSeconds(range.start),
                                  style: const TextStyle(color: Colors.white70),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      color: Colors.white,
                                      tooltip: spielt
                                          ? t.videoVorschauAnhalten
                                          : t.videoVorschauAbspielen,
                                      icon: Icon(
                                        spielt ? Icons.pause : Icons.play_arrow,
                                      ),
                                      onPressed: _saving ? null : _umschalten,
                                    ),
                                    Text(
                                      // Die Länge des Ergebnisses: Mit
                                      // doppeltem Tempo ist es halb so lang.
                                      t.videoSchnittLaenge(
                                        _formatSeconds(
                                          _b.dauer(range.start, range.end),
                                        ),
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  _formatSeconds(range.end),
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ],
                            ),
                            RangeSlider(
                              values: range,
                              min: 0,
                              max: _durationSeconds > 0 ? _durationSeconds : 1,
                              onChanged: _saving ? null : _griffBewegt,
                            ),
                            _werkzeuge(t),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  /// Das Video, wie es nach dem Speichern aussieht – oder beim Wählen des
  /// Ausschnitts ganz und ungedreht mit dem Rahmen darüber.
  Widget _bild(VideoPlaybackController controller) {
    final verhaeltnis = controller.aspectRatio;
    if (_ausschnittWaehlen) {
      final gebunden = _verhaeltnis;
      return AspectRatio(
        aspectRatio: verhaeltnis,
        child: Stack(
          fit: StackFit.expand,
          children: [
            VideoSurface(controller: controller, fit: BoxFit.fill),
            Ausschnittsrahmen(
              ausschnitt: _b.ausschnitt ?? Videoausschnitt.ganz,
              // In Anteilen des Bildes: Ein quadratisches Ergebnis aus
              // einem 16:9-Video ist 9/16 so breit wie hoch.
              seitenverhaeltnis: gebunden == null
                  ? null
                  : (_b.quer ? 1 / gebunden : gebunden) / verhaeltnis,
              geaendert: (a) => _setze(_b.kopie(ausschnitt: a)),
            ),
          ],
        ),
      );
    }
    final a = _b.ausschnitt ?? Videoausschnitt.ganz;
    return RotatedBox(
      quarterTurns: _b.drehung % 4,
      child: AspectRatio(
        aspectRatio: verhaeltnis * a.breite / a.hoehe,
        child: Videoausschnittsflaeche(
          ausschnitt: a,
          child: VideoSurface(controller: controller, fit: BoxFit.fill),
        ),
      ),
    );
  }

  Widget _werkzeuge(AppTexte t) {
    final m = _moeglich;
    final aus = _saving;
    String stufe(double w) {
      final zahl = w == w.roundToDouble() ? '${w.toInt()}' : '$w';
      return '${zahl.replaceAll('.', ',')}×';
    }

    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            if (m.drehen) ...[
              IconButton(
                color: Colors.white,
                tooltip: t.videoDrehenLinks,
                icon: const Icon(Icons.rotate_left),
                onPressed: aus
                    ? null
                    : () => _setze(_b.kopie(drehung: _b.drehung + 3)),
              ),
              IconButton(
                color: Colors.white,
                tooltip: t.videoDrehenRechts,
                icon: const Icon(Icons.rotate_right),
                onPressed: aus
                    ? null
                    : () => _setze(_b.kopie(drehung: _b.drehung + 1)),
              ),
            ],
            if (m.ausschnitt)
              IconButton(
                color: _ausschnittWaehlen
                    ? Colors.lightBlueAccent
                    : Colors.white,
                tooltip: t.videoAusschnitt,
                icon: const Icon(Icons.crop),
                onPressed: aus
                    ? null
                    : () => setState(
                        () => _ausschnittWaehlen = !_ausschnittWaehlen,
                      ),
              ),
            if (m.stumm)
              IconButton(
                color: Colors.white,
                tooltip: _b.stumm ? t.videoTonAn : t.videoTonAus,
                icon: Icon(_b.stumm ? Icons.volume_off : Icons.volume_up),
                onPressed: aus
                    ? null
                    : () => _setze(_b.kopie(stumm: !_b.stumm)),
              ),
            if (m.tempo)
              PopupMenuButton<double>(
                tooltip: t.videoTempo,
                enabled: !aus,
                initialValue: _b.tempo,
                onSelected: (w) => _setze(_b.kopie(tempo: w)),
                itemBuilder: (context) => [
                  for (final w in Videobearbeitung.tempi)
                    PopupMenuItem(value: w, child: Text(stufe(w))),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.speed, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        stufe(_b.tempo),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            if (m.beruhigen)
              Tooltip(
                message: t.videoBeruhigenHinweis,
                child: FilterChip(
                  label: Text(t.videoBeruhigen),
                  avatar: const Icon(Icons.vibration, size: 16),
                  selected: _b.ruhig,
                  onSelected: aus ? null : (w) => _setze(_b.kopie(ruhig: w)),
                ),
              ),
          ],
        ),
        if (_ausschnittWaehlen)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            children: [
              for (final (name, wert, ganz) in <(String, double?, bool)>[
                (t.videoAusschnittGanz, null, true),
                (t.videoAusschnittFrei, null, false),
                ('1:1', 1, false),
                ('4:5', 4 / 5, false),
                ('16:9', 16 / 9, false),
                ('9:16', 9 / 16, false),
              ])
                ChoiceChip(
                  label: Text(name, style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                  selected: ganz
                      ? (_b.ausschnitt?.istGanz ?? true)
                      : wert == _verhaeltnis &&
                            !(_b.ausschnitt?.istGanz ?? true),
                  onSelected: aus
                      ? null
                      : (_) => _verhaeltnisWaehlen(wert, ganz: ganz),
                ),
            ],
          ),
        if (_tonEntfaellt)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              t.videoTempoOhneTon,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

/// Zeigt von [child] nur den [ausschnitt] – über die ganze eigene Fläche
/// gestreckt. So sieht die Vorschau aus wie das gerechnete Video.
class Videoausschnittsflaeche extends StatelessWidget {
  const Videoausschnittsflaeche({
    super.key,
    required this.ausschnitt,
    required this.child,
  });

  final Videoausschnitt ausschnitt;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (ausschnitt.istGanz) return child;
    return LayoutBuilder(
      builder: (context, box) {
        final breite = box.maxWidth / ausschnitt.breite;
        final hoehe = box.maxHeight / ausschnitt.hoehe;
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: breite,
            maxWidth: breite,
            minHeight: hoehe,
            maxHeight: hoehe,
            child: Transform.translate(
              offset: Offset(
                -ausschnitt.links * breite,
                -ausschnitt.oben * hoehe,
              ),
              child: SizedBox(width: breite, height: hoehe, child: child),
            ),
          ),
        );
      },
    );
  }
}

/// Der Rahmen zum Wählen des Ausschnitts: innen ziehen verschiebt, an den
/// Ecken ziehen ändert die Grösse. Ausserhalb wird abgedunkelt.
///
/// [seitenverhaeltnis] ist das Verhältnis der Anteile (Breite durch Höhe,
/// je als Anteil des Bildes), an das der Rahmen gebunden ist, `null` =
/// frei.
class Ausschnittsrahmen extends StatefulWidget {
  const Ausschnittsrahmen({
    super.key,
    required this.ausschnitt,
    required this.geaendert,
    this.seitenverhaeltnis,
  });

  final Videoausschnitt ausschnitt;
  final ValueChanged<Videoausschnitt> geaendert;
  final double? seitenverhaeltnis;

  @override
  State<Ausschnittsrahmen> createState() => _AusschnittsrahmenState();
}

enum _Griff { verschieben, obenLinks, obenRechts, untenLinks, untenRechts }

class _AusschnittsrahmenState extends State<Ausschnittsrahmen> {
  _Griff? _griff;
  Videoausschnitt _start = Videoausschnitt.ganz;
  Offset _summe = Offset.zero;

  static const _eckenreichweite = 28.0;

  _Griff? _griffBei(Offset p, Size s) {
    final a = widget.ausschnitt;
    final r = Rect.fromLTWH(
      a.links * s.width,
      a.oben * s.height,
      a.breite * s.width,
      a.hoehe * s.height,
    );
    for (final (ecke, griff) in [
      (r.topLeft, _Griff.obenLinks),
      (r.topRight, _Griff.obenRechts),
      (r.bottomLeft, _Griff.untenLinks),
      (r.bottomRight, _Griff.untenRechts),
    ]) {
      if ((ecke - p).distance <= _eckenreichweite) return griff;
    }
    return r.contains(p) ? _Griff.verschieben : null;
  }

  Videoausschnitt _gezogen(Size s) {
    final dx = _summe.dx / s.width;
    final dy = _summe.dy / s.height;
    final a = _start;
    return switch (_griff) {
      null => a,
      _Griff.verschieben => Videoausschnitt(
        a.links + dx,
        a.oben + dy,
        a.breite,
        a.hoehe,
      ),
      _ => _eckeZiehen(a, dx, dy),
    };
  }

  Videoausschnitt _eckeZiehen(Videoausschnitt a, double dx, double dy) {
    var links = a.links, oben = a.oben;
    var rechts = a.links + a.breite, unten = a.oben + a.hoehe;
    final g = _griff!;
    final linksGezogen = g == _Griff.obenLinks || g == _Griff.untenLinks;
    final obenGezogen = g == _Griff.obenLinks || g == _Griff.obenRechts;
    if (linksGezogen) {
      links = (links + dx).clamp(0.0, rechts - Videoausschnitt.kleinste);
    } else {
      rechts = (rechts + dx).clamp(links + Videoausschnitt.kleinste, 1.0);
    }
    if (obenGezogen) {
      oben = (oben + dy).clamp(0.0, unten - Videoausschnitt.kleinste);
    } else {
      unten = (unten + dy).clamp(oben + Videoausschnitt.kleinste, 1.0);
    }
    final v = widget.seitenverhaeltnis;
    if (v != null) {
      // Gebunden: Die Breite führt, die Höhe folgt – an der Kante, die
      // gerade gezogen wird. Stösst sie an den Rand, wird die Breite
      // entsprechend kleiner.
      final platz = obenGezogen ? unten : 1 - oben;
      final hoehe = ((rechts - links) / v).clamp(
        Videoausschnitt.kleinste,
        platz,
      );
      final breite = hoehe * v;
      if (obenGezogen) {
        oben = unten - hoehe;
      } else {
        unten = oben + hoehe;
      }
      if (linksGezogen) {
        links = rechts - breite;
      } else {
        rechts = links + breite;
      }
    }
    return Videoausschnitt(links, oben, rechts - links, unten - oben);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final s = Size(box.maxWidth, box.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (d) {
            _griff = _griffBei(d.localPosition, s);
            _start = widget.ausschnitt;
            _summe = Offset.zero;
          },
          onPanUpdate: (d) {
            if (_griff == null) return;
            _summe += d.delta;
            widget.geaendert(_gezogen(s));
          },
          onPanEnd: (_) => _griff = null,
          child: CustomPaint(size: s, painter: _RahmenMaler(widget.ausschnitt)),
        );
      },
    );
  }
}

class _RahmenMaler extends CustomPainter {
  _RahmenMaler(this.a);

  final Videoausschnitt a;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(
      a.links * size.width,
      a.oben * size.height,
      a.breite * size.width,
      a.hoehe * size.height,
    );
    final aussen = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(r);
    canvas.drawPath(aussen, Paint()..color = Colors.black54);
    canvas.drawRect(
      r,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final griff = Paint()..color = Colors.white;
    for (final e in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      canvas.drawCircle(e, 6, griff);
    }
  }

  @override
  bool shouldRepaint(_RahmenMaler alt) => alt.a != a;
}
