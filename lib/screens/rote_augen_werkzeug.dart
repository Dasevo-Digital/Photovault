import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:kern/services/face_engine_service.dart';
import 'package:kern/services/rote_augen.dart';

import '../l10n/app_localizations.dart';
import '../services/meldungsdienst.dart';
import '../theme/app_spacing.dart';

/// Was das Werkzeug zurückgibt: das korrigierte Bild in voller Grösse,
/// kodiert wie die anderen Zwischenschritte des Editors (JPEG, Qualität
/// 100).
typedef RoteAugenErgebnis = ({Uint8List bytes, int width, int height});

/// Sucht Gesichter in einem Bild – im Betrieb YuNet ([gesichtssuche]).
typedef Gesichtersuche = Future<List<DetectedFace>> Function(img.Image bild);

/// So gross rechnet die Vorschau – das volle Bild erst beim Anwenden.
const roteAugenVorschauKante = 1600;

/// Die Gesichtssuche mit dem Modell aus [modelsDir] – `null`, wenn es
/// nicht installiert ist. Das Modell wird je Suche geladen und gleich
/// wieder geschlossen: Das Werkzeug sucht einmal beim Öffnen.
Gesichtersuche? gesichtssuche(String? modelsDir) {
  if (modelsDir == null || !FaceEngineService.isDetectionAvailable(modelsDir)) {
    return null;
  }
  return (bild) async {
    final dienst = await FaceEngineService.load(modelsDir);
    if (dienst == null) return const [];
    try {
      return await dienst.detectFaces(bild);
    } finally {
      await dienst.dispose();
    }
  };
}

/// Das Werkzeug „Rote Augen“ im Editor (#616). Die Rechnung steht in
/// `kern/services/rote_augen.dart`.
///
/// Beim Öffnen sucht es die Augen über die Gesichtserkennung und
/// korrigiert sie gleich in der Vorschau; ein Tippen setzt eine weitere
/// Stelle, ein Tippen auf einen Kreis nimmt ihn wieder weg. Gerechnet wird
/// an einer verkleinerten Arbeitskopie, beim Anwenden mit denselben
/// Stellen am vollen Bild. Gespeichert wird wie jede Bearbeitung als neue
/// Fassung, das bisherige Foto bleibt als Variante im Stapel.
class RoteAugenWerkzeug extends StatefulWidget {
  const RoteAugenWerkzeug({
    super.key,
    required this.bytes,
    required this.fertig,
    required this.abbrechen,
    this.gesichterFinden,
  });

  /// Das Bild, wie es im Editor gerade steht.
  final Uint8List bytes;
  final ValueChanged<RoteAugenErgebnis> fertig;
  final VoidCallback abbrechen;

  /// Ohne sie (kein Modell) gibt es nur die Stellen von Hand.
  final Gesichtersuche? gesichterFinden;

  @override
  State<RoteAugenWerkzeug> createState() => _RoteAugenWerkzeugState();
}

class _RoteAugenWerkzeugState extends State<RoteAugenWerkzeug> {
  img.Image? _arbeitsbild;

  /// Volles Bild ÷ Arbeitskopie.
  double _massstab = 1;
  Uint8List? _vorschau;
  List<Augenstelle> _stellen = const [];
  List<int> _korrigiert = const [];

  /// Radius einer Stelle, die von Hand gesetzt wird, in Punkten der
  /// Arbeitskopie.
  double _radius = 12;
  bool _sucht = false;
  bool _wendetAn = false;
  String? _fehler;
  String? _hinweis;

  /// Zählt die Rechnungen; ein älteres Ergebnis, das nach einem neueren
  /// eintrifft, wird verworfen.
  int _lauf = 0;

  @override
  void initState() {
    super.initState();
    _beginne();
  }

  Future<void> _beginne() async {
    try {
      final start = await compute(roteAugenBeginnen, widget.bytes);
      if (!mounted) return;
      // Erst nach dem ersten Warten: Aus initState heraus darf der Kontext
      // noch nicht gefragt werden.
      final t = AppTexte.of(context);
      if (start == null) {
        setState(() => _fehler = t.bearbBildNichtLesbar);
        return;
      }
      final lang = math.max(start.bild.width, start.bild.height);
      setState(() {
        _arbeitsbild = start.bild;
        _massstab = start.breite / start.bild.width;
        _vorschau = start.vorschau;
        // Lieber zu gross als zu klein: Aus einem weiten Kreis nimmt die
        // Rechnung nur die rote Fläche an der Mitte, aus einem zu engen
        // gar nichts, weil die Pupille über seinen Rand reicht.
        _radius = (lang * 0.025).clamp(10.0, 80.0);
        _sucht = widget.gesichterFinden != null;
        _hinweis = widget.gesichterFinden == null
            ? t.bearbRoteAugenOhneModell
            : null;
      });
      final suche = widget.gesichterFinden;
      if (suche == null) return;
      List<Augenstelle> gefunden;
      try {
        final gesichter = await suche(start.bild);
        gefunden = augenstellenAus(
          gesichter,
          start.bild.width,
          start.bild.height,
        );
      } catch (_) {
        // Ohne Gesichtserkennung bleibt das Setzen von Hand.
        gefunden = const [];
      }
      if (!mounted) return;
      setState(() {
        _sucht = false;
        if (gefunden.isEmpty) _hinweis = t.bearbRoteAugenKeinGesicht;
      });
      if (gefunden.isEmpty) return;
      final korrigiert = await _stelle(gefunden);
      if (!mounted || korrigiert == null) return;
      final n = korrigiert.where((k) => k > 0).length;
      setState(() => _hinweis = t.bearbRoteAugenGefunden(n));
    } catch (e) {
      if (mounted) {
        setState(
          () => _fehler = AppTexte.of(context).bearbRoteAugenFehler('$e'),
        );
      }
    }
  }

  /// Neue Stellen: Die Vorschau rechnet neu. Gibt zurück, wie viel je
  /// Stelle korrigiert wurde – `null`, wenn inzwischen eine neuere Rechnung
  /// lief.
  Future<List<int>?> _stelle(List<Augenstelle> neu) async {
    final bild = _arbeitsbild;
    if (bild == null) return null;
    final lauf = ++_lauf;
    setState(() => _stellen = neu);
    final r = await compute(roteAugenVorschau, (bild: bild, stellen: neu));
    if (!mounted || lauf != _lauf) return null;
    setState(() {
      _vorschau = r.vorschau;
      _korrigiert = r.korrigiert;
    });
    return r.korrigiert;
  }

  Future<void> _tippen(Offset stelle, double anzeige) async {
    if (_wendetAn || _sucht) return;
    final x = stelle.dx / anzeige, y = stelle.dy / anzeige;
    final getroffen = _stellen.lastIndexWhere(
      (s) =>
          math.sqrt((s.x - x) * (s.x - x) + (s.y - y) * (s.y - y)) <= s.radius,
    );
    if (getroffen >= 0) {
      await _stelle([..._stellen]..removeAt(getroffen));
      return;
    }
    final t = AppTexte.of(context);
    final korrigiert = await _stelle([..._stellen, Augenstelle(x, y, _radius)]);
    if (!mounted || korrigiert == null || korrigiert.isEmpty) return;
    if (korrigiert.last == 0) melde.hinweis(t.bearbRoteAugenNichtsRot);
  }

  Future<void> _anwenden() async {
    if (_stellen.isEmpty) return;
    final t = AppTexte.of(context);
    setState(() => _wendetAn = true);
    try {
      final r = await compute(roteAugenAnwenden, (
        bytes: widget.bytes,
        stellen: [for (final s in _stellen) s.mal(_massstab)],
      ));
      if (!mounted) return;
      if (r == null) {
        setState(() {
          _wendetAn = false;
          _fehler = t.bearbBildNichtLesbar;
        });
        return;
      }
      widget.fertig(r);
    } catch (e) {
      if (mounted) {
        setState(() {
          _wendetAn = false;
          _fehler = t.bearbRoteAugenFehler('$e');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: _bildflaeche(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: _leiste(t),
        ),
      ],
    );
  }

  Widget _bildflaeche() {
    if (_fehler case final f?) {
      return Center(
        child: Text(f, style: const TextStyle(color: Colors.white70)),
      );
    }
    final bild = _arbeitsbild;
    final zeigen = _vorschau;
    if (bild == null || zeigen == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return LayoutBuilder(
      builder: (context, grenzen) {
        final anzeige = math.min(
          grenzen.maxWidth / bild.width,
          grenzen.maxHeight / bild.height,
        );
        final flaeche = Size(bild.width * anzeige, bild.height * anzeige);
        return Center(
          child: SizedBox.fromSize(
            size: flaeche,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  key: const ValueKey('roteAugenBild'),
                  onTapUp: (d) => _tippen(d.localPosition, anzeige),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.precise,
                    child: Image.memory(
                      zeigen,
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
                IgnorePointer(
                  child: CustomPaint(
                    painter: _StellenMaler(_stellen, _korrigiert, anzeige),
                  ),
                ),
                if (_wendetAn || _sucht)
                  const ColoredBox(
                    color: Colors.black45,
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _leiste(AppTexte t) {
    final bereit = _arbeitsbild != null && !_wendetAn && !_sucht;
    const weiss = TextStyle(color: Colors.white70, fontSize: 12);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Text(_hinweis ?? t.bearbRoteAugenHinweis, style: weiss),
        ),
        Row(
          children: [
            TextButton(
              onPressed: _wendetAn ? null : widget.abbrechen,
              child: Text(
                t.allgAbbrechen,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            IconButton(
              tooltip: t.bearbRoteAugenZurueck,
              color: Colors.white70,
              icon: const Icon(Icons.undo),
              onPressed: bereit && _stellen.isNotEmpty
                  ? () => _stelle(_stellen.sublist(0, _stellen.length - 1))
                  : null,
            ),
            Text(t.bearbRoteAugenGroesse, style: weiss),
            Expanded(
              child: Slider(
                value: _radius,
                min: 3,
                max: 80,
                label: t.bearbRoteAugenGroesse,
                onChanged: bereit ? (v) => setState(() => _radius = v) : null,
              ),
            ),
            FilledButton.icon(
              onPressed: bereit && _korrigiert.any((k) => k > 0)
                  ? _anwenden
                  : null,
              icon: const Icon(Icons.remove_red_eye_outlined),
              label: Text(t.bearbRoteAugenAnwenden),
            ),
          ],
        ),
      ],
    );
  }
}

/// Die Kreise der Stellen: grün, wo korrigiert wurde, sonst grau.
class _StellenMaler extends CustomPainter {
  _StellenMaler(this.stellen, this.korrigiert, this.massstab);

  final List<Augenstelle> stellen;
  final List<int> korrigiert;
  final double massstab;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < stellen.length; i++) {
      final s = stellen[i];
      final ok = i < korrigiert.length && korrigiert[i] > 0;
      canvas.drawCircle(
        Offset(s.x * massstab, s.y * massstab),
        s.radius * massstab,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = ok ? Colors.greenAccent : Colors.white54,
      );
    }
  }

  @override
  bool shouldRepaint(_StellenMaler alt) =>
      alt.stellen != stellen ||
      alt.korrigiert != korrigiert ||
      alt.massstab != massstab;
}

// Die Arbeit läuft über `compute`, ausserhalb des States, damit nur ihre
// Eingaben ins Isolat reisen.

Uint8List _jpeg(img.Image bild) =>
    Uint8List.fromList(img.encodeJpg(bild, quality: 90));

/// Öffnen: Arbeitskopie, ihre erste Vorschau und die Breite des vollen
/// Bilds.
@visibleForTesting
({img.Image bild, Uint8List vorschau, int breite})? roteAugenBeginnen(
  Uint8List bytes,
) {
  final voll = img.decodeImage(bytes);
  if (voll == null) return null;
  final lang = math.max(voll.width, voll.height);
  final bild = lang <= roteAugenVorschauKante
      ? voll
      : img.copyResize(
          voll,
          width: voll.width >= voll.height ? roteAugenVorschauKante : null,
          height: voll.width >= voll.height ? null : roteAugenVorschauKante,
          interpolation: img.Interpolation.average,
        );
  return (bild: bild, vorschau: _jpeg(bild), breite: voll.width);
}

/// Die Vorschau mit den Stellen, dazu je Stelle, wie viel korrigiert wurde.
@visibleForTesting
({Uint8List vorschau, List<int> korrigiert}) roteAugenVorschau(
  ({img.Image bild, List<Augenstelle> stellen}) a,
) {
  final e = entferneRoteAugen(a.bild, a.stellen);
  return (vorschau: _jpeg(e.bild), korrigiert: e.korrigiert);
}

/// Das volle Bild mit den Stellen der Vorschau, umgerechnet auf seine
/// Grösse.
@visibleForTesting
RoteAugenErgebnis? roteAugenAnwenden(
  ({Uint8List bytes, List<Augenstelle> stellen}) a,
) {
  final voll = img.decodeImage(a.bytes);
  if (voll == null) return null;
  final e = entferneRoteAugen(voll, a.stellen, kopie: false);
  return (
    // Wie die anderen Zwischenschritte des Editors: Erst das Speichern
    // kodiert mit der endgültigen Qualität.
    bytes: Uint8List.fromList(img.encodeJpg(e.bild, quality: 100)),
    width: e.bild.width,
    height: e.bild.height,
  );
}
