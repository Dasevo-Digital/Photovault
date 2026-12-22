import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../fernseher.dart';
import '../l10n/app_localizations.dart';
import 'als_jpeg.dart'
    show neuerTeilordner, neuerTemporaerordner, raeumeTemporaereOrdnerAuf;

/// Wie ein erstelltes Video an andere Apps geht – das Teilen-Blatt des
/// Systems, in Tests eine Attrappe. [ursprung] ist der Knopf, an dem das
/// Blatt am iPad als Sprechblase hängt.
Future<void> Function(File datei, Rect? ursprung) teileErstelltesVideo =
    _teileUeberDasSystem;

Future<void> _teileUeberDasSystem(File datei, Rect? ursprung) =>
    SharePlus.instance.share(
      ShareParams(
        files: [XFile(datei.path, mimeType: 'video/mp4')],
        sharePositionOrigin: ursprung,
      ),
    );

/// Woran die Ordner der erstellten Videos zu erkennen sind.
const _videoOrdner = 'pv_video_';

/// Wohin ein Video geht, das das Telefon erstellt – Flug, Diashow (#623):
/// [dateiname] in einem neuen Ordner unter dem Ordner für Temporäres, wie
/// die Kopien zum Teilen ([neuerTeilordner]).
///
/// **Warum nicht `getTemporaryDirectory()`.** Das ist unter iOS
/// `Library/Caches`, nicht `tmp/`, und den leert iOS nur, wenn der Platz
/// knapp wird. Bis 1.4.0 lagen die Videos dort – grob 90 MB je Flugminute,
/// je Reise eine eigene Datei –, wurden von keinem Aufräumen der App
/// erfasst und blieben auch nach dem Abmelden mit Fotos und Route des
/// vorigen Kontos liegen (#640). [raeumeErstellteVideosAuf] räumt sie weg.
Future<File> zielFuerErstelltesVideo(String dateiname) async {
  final ordner = await neuerTemporaerordner(_videoOrdner);
  return File(p.join(ordner.path, dateiname));
}

/// Löscht die erstellten Videos früherer Läufe ([zielFuerErstelltesVideo])
/// und gibt zurück, wie viele Bytes sie belegten – beim Start, beim
/// Abmelden und mit „Zwischenspeicher leeren“. Gleich nach dem Ansehen
/// geht es nicht: Die App, an die das Video geteilt wurde, liest es
/// womöglich erst später.
Future<int> raeumeErstellteVideosAuf() =>
    raeumeTemporaereOrdnerAuf(_videoOrdner);

/// Ein Video, das das Telefon eben selbst erstellt hat – der Flug über
/// eine Reise oder Aktivität, die Diashow als Video –, zum Ansehen (#623).
///
/// **Warum.** Bis 1.3.1 ging nach dem Erstellen gleich das Teilen-Blatt
/// auf. Ansehen ließ sich das Video nur auf dem Umweg über „Video sichern“
/// und die Fotos-App; wer das Blatt schloss, hatte es nie gesehen, und die
/// Datei lag nur noch im Zwischenspeicher.
///
/// Weitergeben geht von hier aus: Teilen oben rechts – in die Fotos, in
/// eine Nachricht, wohin auch immer. Die Datei liegt in einem eigenen
/// Ordner ([zielFuerErstelltesVideo]), den die App beim nächsten Start,
/// beim Abmelden und mit „Zwischenspeicher leeren“ wegräumt (#640).
Future<void> zeigeErstelltesVideo(
  NavigatorState navigator, {
  required File datei,
  required String titel,
}) => navigator.push(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => ErstelltesVideo(datei: datei, titel: titel),
  ),
);

class ErstelltesVideo extends StatefulWidget {
  const ErstelltesVideo({super.key, required this.datei, required this.titel});

  final File datei;
  final String titel;

  @override
  State<ErstelltesVideo> createState() => _ErstelltesVideoState();
}

class _ErstelltesVideoState extends State<ErstelltesVideo> {
  late final VideoPlayerController _spieler = VideoPlayerController.file(
    widget.datei,
  );
  var _bereit = false;
  var _fehler = false;

  @override
  void initState() {
    super.initState();
    unawaited(_lade());
  }

  Future<void> _lade() async {
    try {
      await _spieler.initialize();
      if (!mounted) return;
      setState(() => _bereit = true);
      await _spieler.play();
    } on Object {
      // Teilen geht trotzdem: Die Datei ist da, nur spielt sie hier nicht.
      if (mounted) setState(() => _fehler = true);
    }
  }

  /// Anhalten und weiter; am Ende von vorn.
  void _tippe() {
    final v = _spieler.value;
    if (v.isPlaying) {
      unawaited(_spieler.pause());
      return;
    }
    if (v.duration > Duration.zero && v.position >= v.duration) {
      unawaited(_spieler.seekTo(Duration.zero));
    }
    unawaited(_spieler.play());
  }

  Future<void> _teile(BuildContext knopf) async {
    final box = knopf.findRenderObject();
    final ursprung = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    if (_bereit) unawaited(_spieler.pause());
    await teileErstelltesVideo(widget.datei, ursprung);
  }

  @override
  void dispose() {
    unawaited(_spieler.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.titel),
        actions: [
          Builder(
            builder: (knopf) => IconButton(
              tooltip: t.betrachterTeilen,
              icon: Icon(Icons.adaptive.share),
              onPressed: () => _teile(knopf),
            ),
          ),
        ],
      ),
      body: SafeArea(child: _inhalt(t)),
    );
  }

  Widget _inhalt(AppTexte t) {
    if (_fehler) {
      return Center(
        child: Text(
          t.erstelltesVideoNichtAbspielbar,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70),
        ),
      );
    }
    if (!_bereit) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white54),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tippe,
      child: Center(
        child: AspectRatio(
          aspectRatio: _spieler.value.aspectRatio,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              VideoPlayer(_spieler),
              // Steht das Video, zeigt ein Zeichen, wie es weitergeht.
              ValueListenableBuilder(
                valueListenable: _spieler,
                builder: (_, v, _) {
                  if (v.isPlaying) return const SizedBox.shrink();
                  final amEnde =
                      v.duration > Duration.zero && v.position >= v.duration;
                  return Center(
                    child: Icon(
                      amEnde ? Icons.replay : Icons.play_arrow,
                      size: 72,
                      color: Colors.white70,
                    ),
                  );
                },
              ),
              VideoProgressIndicator(_spieler, allowScrubbing: true),
              // AirPlay (#542) wie im Betrachter: unten rechts.
              const Positioned(right: 4, bottom: 8, child: AirPlayKnopf()),
            ],
          ),
        ),
      ),
    );
  }
}
