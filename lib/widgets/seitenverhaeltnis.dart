import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// Ein fest vorgegebenes Seitenverhältnis beim Zuschneiden (#616), in
/// Bearbeiten und Entwickeln. Dieselbe Auswahl wie beim Ausschnitt eines
/// Videos, dazu 3:2 und das Verhältnis des Fotos selbst.
enum Seitenverhaeltnis {
  frei(null),
  original(null),
  quadrat(1),
  vierFuenf(4 / 5),
  dreiZwei(3 / 2),
  sechzehnNeun(16 / 9),
  neunSechzehn(9 / 16);

  const Seitenverhaeltnis(this._wert);
  final double? _wert;

  String name(AppTexte t) => switch (this) {
    frei => t.zuschnittFrei,
    original => t.zuschnittOriginal,
    quadrat => '1:1',
    vierFuenf => '4:5',
    dreiZwei => '3:2',
    sechzehnNeun => '16:9',
    neunSechzehn => '9:16',
  };

  /// Breite durch Höhe für ein Bild mit dem Verhältnis [bild]; `null` für
  /// [frei]. Mit [getauscht] hoch statt quer (und umgekehrt).
  double? wert(double bild, {bool getauscht = false}) {
    final v = this == original ? bild : _wert;
    if (v == null) return null;
    return getauscht ? 1 / v : v;
  }

  /// Ob Tauschen etwas ändert: nicht bei [frei] und [quadrat].
  bool get tauschbar => this != frei && this != quadrat;
}

/// Das grösste Rechteck mit dem Verhältnis [v] (Breite durch Höhe), mittig
/// in [flaeche].
Rect mittigMitVerhaeltnis(double v, Size flaeche) {
  var b = flaeche.width, h = b / v;
  if (h > flaeche.height) {
    h = flaeche.height;
    b = h * v;
  }
  return Rect.fromLTWH((flaeche.width - b) / 2, (flaeche.height - h) / 2, b, h);
}

/// Das Rechteck zwischen der festen Ecke [fest] und der gezogenen [zu] mit
/// dem Verhältnis [v], innerhalb von [flaeche] und mindestens [mindest]
/// gross (beide Seiten).
///
/// Die Grösse folgt dem Zeiger entlang der Diagonale: Sein Abstand von
/// [fest] wird auf die Diagonale des Verhältnisses projiziert. So wächst
/// und schrumpft der Rahmen auch, wenn nur in eine Richtung gezogen wird.
/// Stösst er an den Rand, wird er kleiner, nicht schief. Die Seite, auf
/// der er liegt, folgt dem Zeiger, ausser [rechts] bzw. [unten] legen sie
/// fest (ein Eckanfasser klappt nicht über die feste Ecke hinaus).
Rect rahmenMitVerhaeltnis(
  Offset fest,
  Offset zu,
  double v,
  Size flaeche, {
  double mindest = 0,
  bool? rechts,
  bool? unten,
}) {
  final nachRechts = rechts ?? zu.dx >= fest.dx;
  final nachUnten = unten ?? zu.dy >= fest.dy;
  final a = math.max(0.0, nachRechts ? zu.dx - fest.dx : fest.dx - zu.dx);
  final b = math.max(0.0, nachUnten ? zu.dy - fest.dy : fest.dy - zu.dy);
  // Projektion von (a, b) auf die Richtung (v, 1): die Höhe.
  var h = (a * v + b) / (v * v + 1);
  final maxB = nachRechts ? flaeche.width - fest.dx : fest.dx;
  final maxH = nachUnten ? flaeche.height - fest.dy : fest.dy;
  final minH = math.max(mindest, mindest / v);
  h = math.max(h, minH);
  h = math.min(h, math.min(maxH, maxB / v));
  final b2 = h * v;
  final links = nachRechts ? fest.dx : fest.dx - b2;
  final oben = nachUnten ? fest.dy : fest.dy - h;
  return Rect.fromLTWH(links, oben, b2, h);
}

/// Die Knöpfe für das Seitenverhältnis: Frei, Original, 1:1, 4:5, 3:2,
/// 16:9, 9:16 und Hoch/Quer tauschen.
class SeitenverhaeltnisAuswahl extends StatelessWidget {
  const SeitenverhaeltnisAuswahl({
    super.key,
    required this.wert,
    required this.getauscht,
    required this.beiWahl,
    this.dunkel = false,
  });

  final Seitenverhaeltnis wert;
  final bool getauscht;
  final void Function(Seitenverhaeltnis wert, bool getauscht) beiWahl;

  /// Für die dunkle Fläche von Bearbeiten und Entwickeln.
  final bool dunkel;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final thema = Theme.of(context);
    final knoepfe = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final v in Seitenverhaeltnis.values)
          ChoiceChip(
            label: Text(v.name(t), style: const TextStyle(fontSize: 12)),
            visualDensity: VisualDensity.compact,
            selected: v == wert,
            onSelected: (_) => beiWahl(v, v.tauschbar && getauscht),
          ),
        IconButton(
          tooltip: t.zuschnittTauschen,
          icon: const Icon(Icons.crop_rotate),
          isSelected: getauscht,
          onPressed: wert.tauschbar ? () => beiWahl(wert, !getauscht) : null,
        ),
      ],
    );
    if (!dunkel) return knoepfe;
    // Auf Schwarz: die Farben des dunklen Schemas, sonst stünde dunkle
    // Schrift auf dunklem Grund.
    return Theme(
      data: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: thema.colorScheme.primary,
          brightness: Brightness.dark,
        ),
      ),
      child: knoepfe,
    );
  }
}
