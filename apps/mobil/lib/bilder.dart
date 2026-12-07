import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:kern/abgleich/dateibeschaffung.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/asset_display_path.dart';
import 'package:kern/services/storage_paths.dart';

/// Ein Bild der Bibliothek, das erst vom Server kommt, wenn es hier noch
/// fehlt (siehe `StoragePaths.bereit`), und danach hier liegen bleibt.
class BibliotheksBild extends ImageProvider<BibliotheksBild> {
  const BibliotheksBild(this.paths, this.relativ);

  final StoragePaths paths;
  final String relativ;

  @override
  Future<BibliotheksBild> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<BibliotheksBild>(this);

  @override
  ImageStreamCompleter loadImage(
    BibliotheksBild key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: _lade(key, decode),
    scale: 1,
    debugLabel: relativ,
  );

  Future<ui.Codec> _lade(
    BibliotheksBild key,
    ImageDecoderCallback decode,
  ) async {
    try {
      final datei = await paths.bereit(relativ);
      return await decode(await ui.ImmutableBuffer.fromFilePath(datei.path));
    } catch (_) {
      // Offline: nicht im Bildspeicher behalten, der nächste Blick holt es.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is BibliotheksBild &&
      other.relativ == relativ &&
      identical(other.paths, paths);

  @override
  int get hashCode => Object.hash(relativ, identityHashCode(paths));
}

/// Ein Foto als JPEG mit höchstens [kante] Punkten an der langen Seite,
/// gewandelt vom Server (`api/v1/aufnahmen/<id>/jpeg`) – für grosse
/// Kacheln, deren Foto keine Fassung hat, die das Telefon selbst liest
/// (siehe [schaerfereKachel]). Es bleibt nur im Bildspeicher: Das Original
/// dafür zu laden hiesse Megabytes je Kachel.
class ServerJpeg extends ImageProvider<ServerJpeg> {
  const ServerJpeg(this.verbindung, this.id, this.kante);

  final Serververbindung verbindung;
  final String id;
  final int kante;

  /// Die Anfrage an den Server.
  String get pfad =>
      'api/v1/aufnahmen/${Uri.encodeComponent(id)}/jpeg'
      '?kante=$kante&qualitaet=85';

  @override
  Future<ServerJpeg> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<ServerJpeg>(this);

  @override
  ImageStreamCompleter loadImage(ServerJpeg key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(
        codec: _lade(key, decode),
        scale: 1,
        debugLabel: pfad,
      );

  Future<ui.Codec> _lade(ServerJpeg key, ImageDecoderCallback decode) async {
    try {
      final r = await verbindung.anfrage(
        'GET',
        pfad,
        zeitlimit: const Duration(seconds: 30),
      );
      if (r.statusCode != 200) {
        throw Serverfehler.aus(r.statusCode, r.body, r.headers);
      }
      return await decode(await ui.ImmutableBuffer.fromUint8List(r.bodyBytes));
    } catch (_) {
      // Offline oder abgelehnt: Die Miniatur bleibt, der nächste Halt
      // versucht es noch einmal.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ServerJpeg &&
      other.id == id &&
      other.kante == kante &&
      identical(other.verbindung, verbindung);

  @override
  int get hashCode => Object.hash(id, kante, identityHashCode(verbindung));
}

/// Die lange Kante der Miniaturen, die der Server anlegt.
const miniaturKante = 400;

/// Ob eine Kachel von [breite] × [hoehe] Bildpunkten mehr braucht, als die
/// Miniatur eines Fotos von [bildBreite] × [bildHoehe] hat – dann die lange
/// Kante, die das Foto dafür haben müsste, sonst `null` (auch ohne Masse).
/// Mit etwas Spielraum, damit nicht jede Kachel knapp über der Grenze
/// nachlädt.
int? schaerfereKante(
  double breite,
  double hoehe,
  int? bildBreite,
  int? bildHoehe,
) {
  if (bildBreite == null ||
      bildHoehe == null ||
      bildBreite <= 0 ||
      bildHoehe <= 0) {
    return null;
  }
  final lang = math.max(bildBreite, bildHoehe).toDouble();
  // Die Kachel ist gefüllt (BoxFit.cover): Das Bild muss sie in beiden
  // Richtungen decken.
  final faktor = math.max(
    breite / (miniaturKante * bildBreite / lang),
    hoehe / (miniaturKante * bildHoehe / lang),
  );
  return faktor <= 1.15 ? null : (miniaturKante * faktor).ceil();
}

/// Woraus eine grosse Kachel scharf wird (#539): die angezeigte Fassung
/// (Vorschau, Entwicklung, Restaurierung, Standbild eines Videos), wenn das
/// Telefon sie selbst liest – sie kommt in den Zwischenspeicher und dient
/// danach auch dem Betrachter –, sonst bei einem Foto ein JPEG vom
/// [server] mit der nötigen [kante], in Stufen zu 400 Punkten, damit
/// Kacheln gleicher Grösse dasselbe teilen. `null`: Es bleibt bei der
/// Miniatur.
ImageProvider? schaerfereKachel(
  StoragePaths paths,
  Serververbindung? server,
  Rasterzeile z,
  int kante,
) {
  final f = z.fassung;
  if (f != null && istDirektAnzeigbar(f)) return BibliotheksBild(paths, f);
  if (z.type != 'IMAGE' || server == null) return null;
  return ServerJpeg(
    server,
    z.id,
    ((kante + 399) ~/ 400 * 400).clamp(800, 1600),
  );
}

/// Das Foto [a] in voller Auflösung (#256) – oder `null`, wenn
/// [displayRelativePath] es schon ist.
///
/// Was das Telefon selbst liest, kommt als Datei der Bibliothek; HEIC, RAW
/// und DNG wandelt der Server dafür in ein JPEG in Originalgrösse (siehe
/// [Dateibeschaffung.vollbildPfad]).
ImageProvider? vollesBild(StoragePaths paths, AssetData a) {
  if (!zeigtVorschau(a)) return null;
  final quelle = vollbildQuelle(a);
  return BibliotheksBild(
    paths,
    istDirektAnzeigbar(quelle) ? quelle : Dateibeschaffung.vollbildPfad(a),
  );
}

/// Woher der Betrachter ein Foto nimmt.
class Bildquelle {
  const Bildquelle({required this.ansicht, required this.zoom, this.voll});

  /// Was er zeigt – schon auf die Grösse dekodiert, die er braucht.
  final ImageProvider ansicht;

  /// Was er beim Vergrössern zeigt, ungekürzt.
  final ImageProvider zoom;

  /// Die volle Auflösung, falls [ansicht] für den Bildschirm zu klein sein
  /// kann (siehe [reichtFuer]); `null`, wenn sie immer genügt.
  final ImageProvider? voll;
}

/// Höchstens so viele Punkte dekodiert der Betrachter, solange niemand
/// zoomt – mehr zeigt kein Bildschirm.
const betrachterKante = 3000;

/// Ob ein Bild von [breite] × [hoehe] Pixeln auf einem [schirm] (in Pixeln)
/// scharf ist, also nicht vergrössert werden muss. Ein Querformat auf dem
/// hochkant gehaltenen Telefon braucht nur dessen Breite.
bool reichtFuer(int breite, int hoehe, Size schirm) {
  final faktor = schirm.width / breite < schirm.height / hoehe
      ? schirm.width / breite
      : schirm.height / hoehe;
  return faktor <= 1.02;
}

/// Woher der Betrachter [a] nimmt, wenn es vom Server kommt.
Bildquelle bildquelleVomServer(StoragePaths paths, AssetData a) {
  final ansicht = BibliotheksBild(paths, displayRelativePath(a));
  final voll = vollesBild(paths, a);
  return Bildquelle(
    ansicht: ResizeImage(
      ansicht,
      width: betrachterKante,
      height: betrachterKante,
      policy: ResizeImagePolicy.fit,
      allowUpscaling: false,
    ),
    zoom: voll ?? ansicht,
    voll: voll,
  );
}

/// Eine Miniatur im Raster: auf ihre Grösse dekodiert, mit ruhiger Fläche,
/// solange sie lädt oder fehlt.
class Miniatur extends StatelessWidget {
  const Miniatur({
    super.key,
    required this.paths,
    required this.relativ,
    this.zeile,
    this.format = true,
    this.herz = true,
    this.bild,
    this.schaerfer,
  });

  final StoragePaths paths;
  final String? relativ;

  /// Woher die Kachel ein schärferes Bild nimmt, wenn sie mehr braucht als
  /// die Miniatur – zur langen Kante, die es haben müsste (siehe
  /// [schaerfereKante], [schaerfereKachel]). Geholt wird es erst nach einer
  /// Viertelsekunde Stillstand; beim schnellen Durchrollen nie.
  final ImageProvider? Function(int kante)? schaerfer;

  /// Statt einer Datei der Bibliothek – etwa eine Miniatur aus der
  /// Fotomediathek des Telefons.
  final ImageProvider? bild;

  /// Die Aufnahme hinter der Kachel: Mit ihr trägt die Kachel dieselben
  /// Marken wie am Rechner (asset_thumbnail_tile.dart) und im Browser
  /// (web/app.js, marken) – Favorit oben links, Ort unten links,
  /// Videolänge oder Live unten rechts, Serie oder Format oben rechts.
  final Rasterzeile? zeile;

  /// Ob oben rechts Format oder Serie stehen darf – dort steht bei noch
  /// nicht gesicherten Fotos schon die Wolke.
  final bool format;

  /// Ob das Herz oben links stehen darf – beim Wählen steht dort der Kreis.
  final bool herz;

  static const _schatten = [Shadow(color: Colors.black54, blurRadius: 4)];

  @override
  Widget build(BuildContext context) {
    final farben = Theme.of(context).colorScheme;
    final flaeche = ColoredBox(color: farben.surfaceContainerHighest);
    final r = relativ;
    final z = zeile;
    return LayoutBuilder(
      builder: (context, c) {
        final dichte = MediaQuery.devicePixelRatioOf(context);
        final breite = (c.maxWidth * dichte).ceil().clamp(64, 1024);
        // Grosse Kacheln – zwei Spalten, quer, Reihen – brauchen mehr als
        // die 400 Punkte der Miniatur, sonst sehen die Fotos weich aus. Die
        // Miniatur bleibt darunter, bis das scharfe Bild da ist.
        final kante = schaerfer == null || z == null || bild != null
            ? null
            : schaerfereKante(
                c.maxWidth * dichte,
                c.maxHeight * dichte,
                z.widthPx,
                z.heightPx,
              );
        final scharf = kante == null ? null : schaerfer!(kante);
        // Auf kleinen Kacheln nur das Nötigste – wie im Browser.
        final klein = c.maxWidth < 72;
        final serie = z != null && z.isStackCover ? (z.stackSize ?? 0) : 0;
        final kuerzel = z?.kuerzel ?? '';
        return Stack(
          fit: StackFit.expand,
          children: [
            if (bild == null && r == null)
              flaeche
            else
              Image(
                image: ResizeImage(
                  bild ?? BibliotheksBild(paths, r!),
                  width: breite,
                ),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                // Was das Bild zeigt, sagt die Kachel selbst (#540); ein
                // leeres „Bild“ für VoiceOver half niemandem.
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => flaeche,
                frameBuilder: (context, kind, frame, sofort) =>
                    frame == null && !sofort ? flaeche : kind,
              ),
            if (scharf != null && z != null)
              _NachKurzemHalt(
                key: ValueKey((z.id, kante)),
                child: Image(
                  image: _deckend(
                    scharf,
                    c.maxWidth * dichte,
                    c.maxHeight * dichte,
                    quer: (z.widthPx ?? 0) >= (z.heightPx ?? 0),
                  ),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  frameBuilder: (context, kind, frame, sofort) =>
                      frame == null && !sofort ? const SizedBox.shrink() : kind,
                ),
              ),
            if (z != null && z.type == 'VIDEO')
              Positioned(
                right: 4,
                bottom: 4,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (z.durationSeconds != null && !klein) ...[
                      Text(
                        videodauer(z.durationSeconds!),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          shadows: _schatten,
                        ),
                      ),
                      const SizedBox(width: 3),
                    ],
                    const Icon(
                      Icons.play_circle_fill,
                      color: Colors.white,
                      size: 19,
                      shadows: _schatten,
                    ),
                  ],
                ),
              )
            else if (z != null && z.linkedAssetId != null)
              const Positioned(
                right: 4,
                bottom: 4,
                child: Icon(
                  Icons.motion_photos_on,
                  color: Colors.white,
                  size: 18,
                  shadows: _schatten,
                ),
              ),
            if (herz && z != null && z.isFavorite)
              const Positioned(
                left: 4,
                top: 4,
                child: Icon(
                  Icons.favorite,
                  color: Color(0xFFFF5A5F),
                  size: 16,
                  shadows: _schatten,
                ),
              ),
            if (z != null && z.verortet && !klein)
              const Positioned(
                left: 3,
                bottom: 4,
                child: Icon(
                  Icons.location_on,
                  color: Colors.white,
                  size: 15,
                  shadows: _schatten,
                ),
              ),
            if (format && !klein && (serie > 1 || kuerzel.isNotEmpty))
              Positioned(
                right: 4,
                top: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    child: serie > 1
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.filter_none,
                                color: Colors.white,
                                size: 11,
                              ),
                              const SizedBox(width: 3),
                              Text('$serie', style: _schildschrift),
                            ],
                          )
                        : Text(kuerzel, style: _schildschrift),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  static const _schildschrift = TextStyle(
    color: Colors.white,
    fontSize: 10,
    fontWeight: FontWeight.w600,
  );

  /// Auf die Grösse dekodiert, die die Kachel deckt: ein Querformat nach
  /// ihrer Höhe, ein Hochformat nach ihrer Breite.
  static ImageProvider _deckend(
    ImageProvider bild,
    double breite,
    double hoehe, {
    required bool quer,
  }) => quer
      ? ResizeImage(bild, height: hoehe.ceil().clamp(64, 2048))
      : ResizeImage(bild, width: breite.ceil().clamp(64, 2048));
}

/// Zeigt [child] erst, wenn es eine Viertelsekunde im Baum stand – damit
/// beim schnellen Durchrollen keine Kachel das schärfere Bild holt (wie am
/// Rechner, asset_thumbnail_tile.dart).
class _NachKurzemHalt extends StatefulWidget {
  const _NachKurzemHalt({super.key, required this.child});

  final Widget child;

  static const warten = Duration(milliseconds: 250);

  @override
  State<_NachKurzemHalt> createState() => _NachKurzemHaltState();
}

class _NachKurzemHaltState extends State<_NachKurzemHalt> {
  Timer? _uhr;
  var _an = false;

  @override
  void initState() {
    super.initState();
    _uhr = Timer(_NachKurzemHalt.warten, () {
      if (mounted) setState(() => _an = true);
    });
  }

  @override
  void dispose() {
    _uhr?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _an ? widget.child : const SizedBox.shrink();
}

/// „m:ss“, ab einer Stunde „h:mm:ss“ – wie am Rechner.
String videodauer(double sekunden) {
  final g = sekunden.round();
  final h = g ~/ 3600;
  final m = (g % 3600) ~/ 60;
  final s = (g % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

/// Das Gesicht einer Person – oder, ohne Gesichtsbild, ihr Anfangsbuchstabe
/// auf einer Fläche, statt eines leeren grauen Kreises.
class Personenbild extends StatelessWidget {
  const Personenbild({
    super.key,
    required this.paths,
    required this.name,
    required this.relativ,
  });

  final StoragePaths paths;
  final String name;
  final String? relativ;

  @override
  Widget build(BuildContext context) {
    final r = relativ;
    if (r != null) {
      return ClipOval(
        child: Miniatur(paths: paths, relativ: r),
      );
    }
    final farben = Theme.of(context).colorScheme;
    final anfang = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: farben.secondaryContainer,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          anfang,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: farben.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}
