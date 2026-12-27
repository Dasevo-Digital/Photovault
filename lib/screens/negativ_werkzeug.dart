import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:kern/services/negativ.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';

/// Was das Werkzeug zurückgibt: das Positiv in voller Grösse, kodiert wie
/// die anderen Zwischenschritte des Editors (JPEG, Qualität 100).
typedef NegativErgebnis = ({Uint8List bytes, int width, int height});

/// So gross rechnet die Vorschau – das volle Bild erst beim Umkehren.
const negativVorschauKante = 1024;

/// Das Werkzeug „Negativ“ im Editor (#667): ein abfotografiertes oder
/// gescanntes Filmnegativ als Positiv. Die Rechnung steht in
/// `kern/services/negativ.dart`.
///
/// Gerechnet wird an einer verkleinerten Arbeitskopie; Schwarz- und
/// Weisspunkt, die sie misst, gelten dann auch fürs volle Bild – so wird
/// das Ergebnis, wie die Vorschau es zeigt. Das Original bleibt: Der
/// Editor speichert wie jede Bearbeitung als neue Fassung, das Negativ
/// liegt danach als Variante im Stapel.
class NegativWerkzeug extends StatefulWidget {
  const NegativWerkzeug({
    super.key,
    required this.bytes,
    required this.fertig,
    required this.abbrechen,
  });

  /// Das Bild, wie es im Editor gerade steht.
  final Uint8List bytes;
  final ValueChanged<NegativErgebnis> fertig;
  final VoidCallback abbrechen;

  @override
  State<NegativWerkzeug> createState() => _NegativWerkzeugState();
}

class _NegativWerkzeugState extends State<NegativWerkzeug> {
  img.Image? _arbeitsbild;
  Uint8List? _negativBild;
  Uint8List? _vorschau;
  Negativeinstellungen? _einstellungen;
  Negativpunkte? _punkte;
  bool _pipette = false;
  bool _wendetAn = false;
  String? _fehler;

  /// Zählt die Rechnungen; ein älteres Ergebnis, das nach einem neueren
  /// eintrifft, wird verworfen.
  int _lauf = 0;

  /// Für welche Maske und Filmart [_punkte] gemessen sind (#667).
  ({Filmmaske maske, bool schwarzweiss})? _gemessenFuer;

  static ({Filmmaske maske, bool schwarzweiss}) _messart(
    Negativeinstellungen e,
  ) => (maske: e.maske, schwarzweiss: e.schwarzweiss);

  /// Ob [_punkte] zu [_einstellungen] gehören. Während einer Neumessung
  /// nicht: Dann wartet Umkehren auf sie.
  bool get _punktePassen {
    final e = _einstellungen;
    return _punkte != null && e != null && _gemessenFuer == _messart(e);
  }

  @override
  void initState() {
    super.initState();
    _beginne();
  }

  Future<void> _beginne() async {
    try {
      final start = await compute(negativBeginnen, widget.bytes);
      if (!mounted) return;
      if (start == null) {
        setState(() => _fehler = AppTexte.of(context).bearbBildNichtLesbar);
        return;
      }
      setState(() {
        _arbeitsbild = start.bild;
        _negativBild = start.negativ;
        _einstellungen = start.einstellungen;
        _punkte = start.punkte;
        _gemessenFuer = _messart(start.einstellungen);
        _vorschau = start.vorschau;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _fehler = AppTexte.of(context).bearbNegativFehler('$e'));
      }
    }
  }

  /// Neue Einstellungen. Ändert sich Maske oder Filmart, werden Schwarz und
  /// Weiss neu gemessen; die Regler verschieben die gemessenen Punkte nur.
  ///
  /// Ob neu gemessen wird, sagt der Vergleich mit [_gemessenFuer] (#667),
  /// nicht der Aufrufer: Wer einen Regler loslässt, während eine Messung
  /// läuft, verwirft deren Ergebnis, und vorher rechnete der Regler dann
  /// mit den alten Punkten weiter – Schwarzweiss mit den Punkten des
  /// Farbfilms, dauerhaft. Jetzt misst er selbst neu.
  Future<void> _stelle(Negativeinstellungen neu) async {
    final bild = _arbeitsbild;
    if (bild == null) return;
    final lauf = ++_lauf;
    final fuer = _messart(neu);
    final punkte = fuer == _gemessenFuer ? _punkte : null;
    setState(() => _einstellungen = neu);
    final r = await compute(negativVorschau, (
      bild: bild,
      einstellungen: neu,
      punkte: punkte,
    ));
    if (!mounted || lauf != _lauf) return;
    setState(() {
      _punkte = r.punkte;
      _gemessenFuer = fuer;
      _vorschau = r.vorschau;
    });
  }

  void _pipetteBei(Offset stelle, Size flaeche) {
    final bild = _arbeitsbild;
    final e = _einstellungen;
    if (bild == null || e == null) return;
    final x = (stelle.dx / flaeche.width * bild.width).floor();
    final y = (stelle.dy / flaeche.height * bild.height).floor();
    setState(() => _pipette = false);
    _stelle(
      e.copyWith(
        maske: filmmaskeBei(
          bild,
          x.clamp(0, bild.width - 1),
          y.clamp(0, bild.height - 1),
        ),
      ),
    );
  }

  Future<void> _anwenden() async {
    final e = _einstellungen;
    final p = _punkte;
    if (e == null || p == null || !_punktePassen) return;
    setState(() => _wendetAn = true);
    try {
      final r = await compute(negativAnwenden, (
        bytes: widget.bytes,
        einstellungen: e,
        punkte: p,
      ));
      if (!mounted) return;
      if (r == null) {
        setState(() {
          _wendetAn = false;
          _fehler = AppTexte.of(context).bearbBildNichtLesbar;
        });
        return;
      }
      widget.fertig(r);
    } catch (e) {
      if (mounted) {
        setState(() {
          _wendetAn = false;
          _fehler = AppTexte.of(context).bearbNegativFehler('$e');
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
            child: _bildflaeche(t),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: _leiste(t),
        ),
      ],
    );
  }

  Widget _bildflaeche(AppTexte t) {
    if (_fehler case final f?) {
      return Center(
        child: Text(f, style: const TextStyle(color: Colors.white70)),
      );
    }
    final bild = _arbeitsbild;
    final zeigen = _pipette ? _negativBild : _vorschau;
    if (bild == null || zeigen == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return LayoutBuilder(
      builder: (context, grenzen) {
        final massstab = math.min(
          grenzen.maxWidth / bild.width,
          grenzen.maxHeight / bild.height,
        );
        final flaeche = Size(bild.width * massstab, bild.height * massstab);
        return Center(
          child: SizedBox.fromSize(
            size: flaeche,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  key: const ValueKey('negativBild'),
                  onTapUp: _pipette
                      ? (d) => _pipetteBei(d.localPosition, flaeche)
                      : null,
                  child: MouseRegion(
                    cursor: _pipette
                        ? SystemMouseCursors.precise
                        : MouseCursor.defer,
                    child: Image.memory(
                      zeigen,
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
                if (_pipette)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: AppSpacing.sm,
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          child: Text(
                            t.bearbNegativPipetteHinweis,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_wendetAn)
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
    final e = _einstellungen;
    final bereit = e != null && !_wendetAn;
    const weiss = TextStyle(color: Colors.white70, fontSize: 12);
    Widget regler(
      String name,
      double wert,
      Negativeinstellungen Function(double) neu,
    ) => Expanded(
      child: Row(
        children: [
          Text(name, style: weiss),
          Expanded(
            child: Slider(
              value: wert,
              min: -0.5,
              max: 0.5,
              label: name,
              onChanged: bereit
                  ? (v) => setState(() => _einstellungen = neu(v))
                  : null,
              onChangeEnd: bereit ? (v) => _stelle(neu(v)) : null,
            ),
          ),
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            TextButton(
              onPressed: _wendetAn ? null : widget.abbrechen,
              child: Text(
                t.allgAbbrechen,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(t.bearbNegativFarbe)),
                ButtonSegment(
                  value: true,
                  label: Text(t.bearbNegativSchwarzweiss),
                ),
              ],
              selected: {e?.schwarzweiss ?? false},
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(foregroundColor: Colors.white70),
              onSelectionChanged: bereit
                  ? (wahl) => _stelle(e.copyWith(schwarzweiss: wahl.first))
                  : null,
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton(
              tooltip: t.bearbNegativMaskeAuto,
              color: Colors.white70,
              icon: const Icon(Icons.auto_awesome_outlined),
              onPressed: bereit
                  ? () => _stelle(
                      e.copyWith(maske: bestimmeFilmmaske(_arbeitsbild!)),
                    )
                  : null,
            ),
            IconButton(
              tooltip: t.bearbNegativPipette,
              color: Colors.white70,
              isSelected: _pipette,
              selectedIcon: const Icon(Icons.colorize, color: Colors.amber),
              icon: const Icon(Icons.colorize_outlined),
              onPressed: bereit
                  ? () => setState(() => _pipette = !_pipette)
                  : null,
            ),
            const Spacer(),
            FilledButton.icon(
              onPressed: bereit && _punktePassen ? _anwenden : null,
              icon: const Icon(Icons.invert_colors),
              label: Text(t.bearbNegativAnwenden),
            ),
          ],
        ),
        Row(
          children: [
            regler(
              t.bearbNegativSchwarz,
              e?.schwarz ?? 0,
              (v) => e!.copyWith(schwarz: v),
            ),
            const SizedBox(width: AppSpacing.md),
            regler(
              t.bearbNegativWeiss,
              e?.weiss ?? 0,
              (v) => e!.copyWith(weiss: v),
            ),
          ],
        ),
      ],
    );
  }
}

// Die Arbeit läuft über `compute`, ausserhalb des States, damit nur ihre
// Eingaben ins Isolat reisen.

Uint8List _jpeg(img.Image bild) =>
    Uint8List.fromList(img.encodeJpg(bild, quality: 90));

/// Öffnen: Arbeitskopie, gemessene Maske und erste Vorschau. Eine Maske
/// ohne Farbe heisst Schwarzweissfilm.
@visibleForTesting
({
  img.Image bild,
  Uint8List negativ,
  Negativeinstellungen einstellungen,
  Negativpunkte punkte,
  Uint8List vorschau,
})?
negativBeginnen(Uint8List bytes) {
  final voll = img.decodeImage(bytes);
  if (voll == null) return null;
  final lang = math.max(voll.width, voll.height);
  final bild = lang <= negativVorschauKante
      ? voll
      : img.copyResize(
          voll,
          width: voll.width >= voll.height ? negativVorschauKante : null,
          height: voll.width >= voll.height ? null : negativVorschauKante,
          interpolation: img.Interpolation.average,
        );
  final maske = bestimmeFilmmaske(bild);
  final e = Negativeinstellungen(
    maske: maske,
    schwarzweiss: maske.vermutlichSchwarzweiss,
  );
  final punkte = messeNegativpunkte(bild, maske, schwarzweiss: e.schwarzweiss);
  return (
    bild: bild,
    negativ: _jpeg(bild),
    einstellungen: e,
    punkte: punkte,
    vorschau: _jpeg(kehreNegativUm(bild, e, punkte: punkte)),
  );
}

/// Eine neue Vorschau; ohne Punkte werden sie neu gemessen.
@visibleForTesting
({Negativpunkte punkte, Uint8List vorschau}) negativVorschau(
  ({img.Image bild, Negativeinstellungen einstellungen, Negativpunkte? punkte})
  a,
) {
  final punkte =
      a.punkte ??
      messeNegativpunkte(
        a.bild,
        a.einstellungen.maske,
        schwarzweiss: a.einstellungen.schwarzweiss,
      );
  return (
    punkte: punkte,
    vorschau: _jpeg(kehreNegativUm(a.bild, a.einstellungen, punkte: punkte)),
  );
}

/// Das volle Bild, mit den Punkten der Vorschau.
@visibleForTesting
NegativErgebnis? negativAnwenden(
  ({Uint8List bytes, Negativeinstellungen einstellungen, Negativpunkte punkte})
  a,
) {
  final voll = img.decodeImage(a.bytes);
  if (voll == null) return null;
  final positiv = kehreNegativUm(voll, a.einstellungen, punkte: a.punkte);
  return (
    // Wie die anderen Zwischenschritte des Editors: Erst das Speichern
    // kodiert mit der endgültigen Qualität.
    bytes: Uint8List.fromList(img.encodeJpg(positiv, quality: 100)),
    width: positiv.width,
    height: positiv.height,
  );
}
