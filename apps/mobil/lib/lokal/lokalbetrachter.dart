import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';
import 'package:video_player/video_player.dart';

import '../l10n/app_localizations.dart';
import '../seiten/loeschen.dart' show vomGeraetLoeschen;
import '../seiten/sicherung.dart';
import '../sicherung/photo_manager_rolle.dart';
import '../app_sperre.dart';
import '../bilder.dart';
import '../sitzung.dart';
import 'ungesichert.dart';

/// Aufnahmen, die nur auf dem Telefon liegen, eine nach der anderen –
/// direkt aus der Fotomediathek, mit dem Hinweis, dass sie noch nicht
/// gesichert sind, und dem Knopf, es jetzt zu tun.
class Lokalbetrachter extends StatefulWidget {
  const Lokalbetrachter({
    super.key,
    required this.sitzung,
    required this.aufnahmen,
    required this.start,
  });

  final Sitzung sitzung;
  final List<LokaleAufnahme> aufnahmen;
  final int start;

  @override
  State<Lokalbetrachter> createState() => _LokalbetrachterState();
}

class _LokalbetrachterState extends State<Lokalbetrachter> {
  late final _seiten = PageController(initialPage: widget.start);
  late int _index = widget.start;

  @override
  void dispose() {
    _seiten.dispose();
    super.dispose();
  }

  /// Nur auf dem Telefon, also nur dort zu löschen (#205); das System
  /// fragt selbst noch einmal – ausser unter Android 7 bis 9: Dort fragt
  /// die App selbst (#729), denn die Aufnahme ist noch nicht gesichert.
  Future<void> _vomTelefonLoeschen(LokaleAufnahme a) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    if (await PhotoManagerRolle.loeschweise() == Loeschweise.sofort) {
      if (!mounted) return;
      final ja = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(t.lokalVomTelefonLoeschen),
          content: Text(t.lokalLoeschenFrage),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t.abbrechen),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t.sicherungFreigebenLoeschen),
            ),
          ],
        ),
      );
      if (ja != true) return;
    }
    final r = await vomGeraetLoeschen(bote, t, [
      a.id,
    ], PhotoManagerRolle().loesche);
    if (r == null) return;
    final n = r.geloescht;
    bote.showSnackBar(SnackBar(content: Text(t.vomTelefonGeloescht(n))));
    if (n == 0) return;
    await widget.sitzung.sicherung?.zaehleUngesicherte();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final a = widget.aufnahmen[_index];
    final sprache = Localizations.localeOf(context).toLanguageTag();
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black54,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DateFormat.yMMMd(sprache).format(a.aufgenommen.toLocal()),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: Colors.white),
            ),
            Text(
              t.lokalNochNichtGesichert,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: Colors.white70),
            ),
          ],
        ),
        actions: [
          if (!a.serie)
            IconButton(
              tooltip: t.lokalVomTelefonLoeschen,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _vomTelefonLoeschen(a),
            ),
          if (widget.sitzung.sicherung case final d?)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              icon: const Icon(Icons.cloud_upload_outlined),
              label: Text(t.lokalJetztSichern),
              onPressed: d.laeuft
                  ? null
                  : () => jetztSichern(context, d, db: widget.sitzung.db),
            ),
        ],
      ),
      body: PageView.builder(
        controller: _seiten,
        itemCount: widget.aufnahmen.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i) {
          final x = widget.aufnahmen[i];
          final e = x.entity;
          if (e == null) {
            return const ColoredBox(color: Colors.black26);
          }
          if (x.video) return _LokalesVideo(x, widget.sitzung.appSperre);
          return _LokalesFoto(e);
        },
      ),
    );
  }
}

/// Ein Foto vom Telefon (#595): in Bildschirmgrösse, das Original erst beim
/// Zoomen und dann höchstens [zoomKante] gross.
///
/// Bis 3.84 kam bei jedem Blättern das Original – aus iCloud geladen, falls
/// es nur dort lag, ganz in den Speicher gelesen und ungekürzt dekodiert.
class _LokalesFoto extends StatefulWidget {
  const _LokalesFoto(this.entity);

  final AssetEntity entity;

  @override
  State<_LokalesFoto> createState() => _LokalesFotoState();
}

class _LokalesFotoState extends State<_LokalesFoto> {
  final _ansicht = TransformationController();
  var _gezoomt = false;

  @override
  void initState() {
    super.initState();
    _ansicht.addListener(_beobachte);
  }

  void _beobachte() {
    if (_gezoomt || _ansicht.value.getMaxScaleOnAxis() <= 1.05) return;
    setState(() => _gezoomt = true);
  }

  @override
  void dispose() {
    _ansicht
      ..removeListener(_beobachte)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final dichte = MediaQuery.devicePixelRatioOf(context);
      final lang = c.biggest.longestSide.isFinite
          ? c.biggest.longestSide
          : MediaQuery.sizeOf(context).longestSide;
      final kante = (lang * dichte).round().clamp(256, betrachterKante);
      return InteractiveViewer(
        transformationController: _ansicht,
        maxScale: 6,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image(
              image: AssetEntityImageProvider(
                widget.entity,
                isOriginal: false,
                thumbnailSize: ThumbnailSize.square(kante),
              ),
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
            if (_gezoomt)
              Image(
                image: begrenzt(
                  AssetEntityImageProvider(widget.entity),
                  zoomKante,
                ),
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
          ],
        ),
      );
    },
  );
}

/// Ein Video vom Telefon: aus der Datei, Tipp startet und hält an.
class _LokalesVideo extends StatefulWidget {
  const _LokalesVideo(this.aufnahme, this.sperre);

  final LokaleAufnahme aufnahme;
  final AppSperre? sperre;

  @override
  State<_LokalesVideo> createState() => _LokalesVideoState();
}

class _LokalesVideoState extends State<_LokalesVideo> {
  VideoPlayerController? _spieler;
  var _fehler = false;
  late final VoidCallback _sperreAus;

  @override
  void initState() {
    super.initState();
    // Hinter der Sperre kein Ton (#385).
    _sperreAus = beimVerdecken(widget.sperre, () => _spieler?.pause());
    _starte();
  }

  Future<void> _starte() async {
    VideoPlayerController? s;
    try {
      final datei = await widget.aufnahme.entity!.file;
      if (datei == null) throw StateError('keine Datei');
      s = VideoPlayerController.file(datei);
      await s.initialize();
      if (!mounted) {
        await s.dispose();
        return;
      }
      setState(() => _spieler = s);
    } catch (_) {
      // Auch ein Spieler, der nicht anlief, hält einen Spieler der
      // Plattform samt Decoder (#619).
      if (s != null && !identical(s, _spieler)) unawaited(_gibFrei(s));
      if (mounted) setState(() => _fehler = true);
    }
  }

  static Future<void> _gibFrei(VideoPlayerController s) async {
    try {
      await s.dispose();
    } on Object {
      // Schon frei oder nie angelegt.
    }
  }

  @override
  void dispose() {
    _sperreAus();
    _spieler?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _spieler;
    if (_fehler) {
      return const Center(
        child: Icon(Icons.videocam_off_outlined, color: Colors.white54),
      );
    }
    if (s == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white54),
      );
    }
    return GestureDetector(
      onTap: () => setState(() => s.value.isPlaying ? s.pause() : s.play()),
      child: Center(
        child: AspectRatio(
          aspectRatio: s.value.aspectRatio,
          child: Stack(
            alignment: Alignment.center,
            children: [
              VideoPlayer(s),
              if (!s.value.isPlaying)
                const Icon(
                  Icons.play_circle_outline,
                  color: Colors.white70,
                  size: 64,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
