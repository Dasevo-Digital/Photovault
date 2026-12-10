/// Wie die Bereiche der Bibliothek aussehen – in Rechner, Handy und
/// Browser gleich.
///
/// Die Farben stehen ebenso im Browser (packages/server/web/app.js,
/// `BIBLIOTHEK`); wer hier eine ändert, ändert sie dort mit. Die Symbole
/// sind die Material-Gegenstücke zu den gezeichneten im Browser.
library;

import 'package:flutter/material.dart';

abstract final class Bibliotheksfarben {
  static const favoriten = Color(0xFFE5484D);
  static const personen = Color(0xFF8E4EC6);
  static const karte = Color(0xFF30A46C);
  static const orte = Color(0xFF00A2C7);
  static const reisen = Color(0xFFF76B15);
  static const stammbaum = Color(0xFFA18072);
  static const statistik = Color(0xFF0090FF);
  static const fotokammer = Color(0xFFAD7F58);
  static const duplikate = Color(0xFF3E63DD);
  static const aufnahmedaten = Color(0xFFFFA01C);
  static const archiv = Color(0xFF6F6E77);
  static const papierkorb = Color(0xFF8B8D98);
  static const einstellungen = Color(0xFF12A594);

  static const rueckblick = Color(0xFFD6409F);
  static const kalender = Color(0xFF6E56CF);

  // Was es nur am Rechner als eigenen Bereich gibt.
  static const werkzeuge = Color(0xFF978365);
}

abstract final class Bibliothekssymbole {
  static const fotos = Icons.photo_library_outlined;
  static const fotosGewaehlt = Icons.photo_library;
  static const suche = Icons.search;
  static const alben = Icons.photo_album_outlined;
  static const albenGewaehlt = Icons.photo_album;
  static const bibliothek = Icons.grid_view_outlined;
  static const bibliothekGewaehlt = Icons.grid_view_rounded;

  static const favoriten = Icons.favorite_border_rounded;
  static const personen = Icons.people_outline_rounded;
  static const karte = Icons.place_outlined;
  static const orte = Icons.public_rounded;
  static const reisen = Icons.luggage_outlined;
  static const stammbaum = Icons.account_tree_outlined;
  static const statistik = Icons.bar_chart_rounded;
  static const fotokammer = Icons.move_to_inbox_outlined;
  static const duplikate = Icons.filter_none_rounded;
  static const aufnahmedaten = Icons.event_available_outlined;
  static const archiv = Icons.archive_outlined;
  static const papierkorb = Icons.delete_outline_rounded;
  static const einstellungen = Icons.tune_rounded;

  static const rueckblick = Icons.history_rounded;
  static const kalender = Icons.calendar_month_outlined;
  static const werkzeuge = Icons.build_outlined;
}

/// Das Symbol eines Eintrags auf einer Glanzkachel seiner Farbe – wie
/// `.farbsymbol` im Browser (packages/server/web/app.css).
///
/// Die Kachel ist leicht gewölbt gezeichnet: ein Verlauf von oben links
/// nach unten rechts, ein lichter Rand, der oben am hellsten ist, ein
/// Glanz über der oberen Hälfte und ein weicher Schatten darunter. Das
/// Symbol wirft seinerseits einen Hauch Schatten, damit es auf der Kachel
/// liegt statt in ihr. Ohne [aktiv] bleibt die Kachel ein zarter Ton der
/// Farbe mit dem Symbol in der Farbe; [aktiv] hebt sie: voll in der Farbe
/// mit weissem Symbol, und rundum leuchtet die Farbe nach.
///
/// Alle Masse hängen an [groesse], damit die Kachel in der Seitenleiste
/// (36), in Listen (32–36) und auf der Bibliotheksseite (40) dieselbe
/// Form hat.
class Farbsymbol extends StatelessWidget {
  const Farbsymbol({
    super.key,
    required this.icon,
    required this.farbe,
    this.groesse = 40,
    this.aktiv = false,
  });

  final IconData icon;
  final Color farbe;
  final double groesse;

  /// Der gewählte Bereich oder ein Knopf, der immer leuchten soll.
  final bool aktiv;

  @override
  Widget build(BuildContext context) {
    final dunkel = Theme.of(context).brightness == Brightness.dark;
    final radius = groesse * 0.3;
    final ton = HSLColor.fromColor(farbe);
    final licht = ton
        .withLightness((ton.lightness + 0.14).clamp(0.0, 1.0))
        .withSaturation((ton.saturation * 0.9).clamp(0.0, 1.0))
        .toColor();
    final tiefe = ton
        .withLightness((ton.lightness - 0.13).clamp(0.0, 1.0))
        .toColor();
    final fuellung = aktiv
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [licht, farbe, tiefe],
            stops: const [0, 0.55, 1],
          )
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              farbe.withValues(alpha: dunkel ? 0.36 : 0.26),
              farbe.withValues(alpha: dunkel ? 0.16 : 0.10),
            ],
          );
    // Der Rand: oben hell wie eine Lichtkante, nach unten hin verschwindend.
    final rand = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.white.withValues(alpha: aktiv ? 0.6 : (dunkel ? 0.2 : 0.7)),
        Colors.white.withValues(alpha: aktiv ? 0.08 : 0),
      ],
    );
    return Container(
      width: groesse,
      height: groesse,
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: rand,
        boxShadow: [
          // Das Auflegen: ein kurzer, dunkler Schatten direkt darunter.
          BoxShadow(
            color: Colors.black.withValues(alpha: dunkel ? 0.4 : 0.12),
            blurRadius: 3,
            offset: const Offset(0, 1.5),
          ),
          // Das Leuchten in der eigenen Farbe – aktiv weit, sonst ein Hauch.
          if (aktiv)
            BoxShadow(
              color: farbe.withValues(alpha: dunkel ? 0.6 : 0.42),
              blurRadius: groesse * 0.5,
              spreadRadius: -1,
              offset: Offset(0, groesse * 0.12),
            )
          else
            BoxShadow(
              color: farbe.withValues(alpha: dunkel ? 0.2 : 0.14),
              blurRadius: groesse * 0.25,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius - 1),
          gradient: fuellung,
        ),
        child: Stack(
          children: [
            // Der Glanz: die obere Hälfte wie von oben beleuchtet.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: groesse * 0.5,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(radius - 1),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(
                        alpha: aktiv ? 0.3 : (dunkel ? 0.1 : 0.35),
                      ),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: Icon(
                icon,
                size: groesse * 0.55,
                color: aktiv ? Colors.white : farbe,
                shadows: [
                  Shadow(
                    color: Colors.black.withValues(alpha: aktiv ? 0.35 : 0.18),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ein Ziel der Leiste unten (am Handy und am schmalen Rechnerfenster):
/// die Glanzkachel im Akzent des Themas, gewählt leuchtend. Der Streifen,
/// den die [NavigationBar] sonst hinter das gewählte Symbol legt, bleibt
/// dabei unsichtbar ([Colors.transparent]) – die Kachel selbst zeigt die
/// Wahl.
class Reiterkachel extends StatelessWidget {
  const Reiterkachel(this.icon, {super.key, this.aktiv = false});

  final IconData icon;
  final bool aktiv;

  static const groesse = 32.0;

  @override
  Widget build(BuildContext context) => Farbsymbol(
    icon: icon,
    farbe: Theme.of(context).colorScheme.primary,
    groesse: groesse,
    aktiv: aktiv,
  );
}
