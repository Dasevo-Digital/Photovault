import 'package:flutter/material.dart';

import 'package:kern/services/fokuspunkt.dart';

/// Ein Rahmen um die Stelle, auf die die Kamera scharfgestellt hat (#511).
///
/// Wie [Textrahmen] ein [Positioned] in einem [Stack], dessen Fläche genau
/// das Foto ist. Nur Ecken statt eines geschlossenen Kastens – so sieht es
/// aus wie im Sucher, und die Schärfe darunter bleibt sichtbar.
class Fokusrahmen extends StatelessWidget {
  const Fokusrahmen({super.key, required this.bereich, required this.flaeche});

  final Fokusbereich bereich;

  /// Die Fläche, auf der das Foto liegt.
  final Size flaeche;

  /// Grün – abgesetzt vom Blau der Textkästen und den Farben der
  /// Gesichtsrahmen.
  static const Color farbe = Color(0xFF76FF03);

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: bereich.links * flaeche.width,
      top: bereich.oben * flaeche.height,
      width: bereich.breite * flaeche.width,
      height: bereich.hoehe * flaeche.height,
      child: const IgnorePointer(child: CustomPaint(painter: _Ecken())),
    );
  }
}

class _Ecken extends CustomPainter {
  const _Ecken();

  @override
  void paint(Canvas canvas, Size size) {
    // In Fotopunkten gezeichnet: die Linie im Verhältnis zur kurzen Seite
    // des Rahmens, damit sie bei jedem Zoom sichtbar bleibt.
    final kurz = size.shortestSide;
    final strich = Paint()
      ..color = Fokusrahmen.farbe
      ..style = PaintingStyle.stroke
      ..strokeWidth = (kurz * 0.06).clamp(2.0, 40.0);
    final lang = kurz * 0.3;
    final pfad = Path();
    for (final (x, y, dx, dy) in [
      (0.0, 0.0, 1.0, 1.0),
      (size.width, 0.0, -1.0, 1.0),
      (0.0, size.height, 1.0, -1.0),
      (size.width, size.height, -1.0, -1.0),
    ]) {
      pfad
        ..moveTo(x + dx * lang, y)
        ..lineTo(x, y)
        ..lineTo(x, y + dy * lang);
    }
    canvas.drawPath(pfad, strich);
  }

  @override
  bool shouldRepaint(_Ecken alt) => false;
}
