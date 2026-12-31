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
  static const aufraeumen = Color(0xFF29A383);
  static const aufnahmedaten = Color(0xFFFFA01C);
  static const archiv = Color(0xFF6F6E77);
  static const papierkorb = Color(0xFF8B8D98);
  static const einstellungen = Color(0xFF12A594);

  static const rueckblick = Color(0xFFD6409F);
  static const kalender = Color(0xFF6E56CF);

  // Zuletzt angesehen, bearbeitet und geteilt (#764).
  static const zuletzt = Color(0xFFAB4ABA);

  // Was es nur am Rechner als eigenen Bereich gibt.
  static const werkzeuge = Color(0xFF978365);

  // Was es nur auf dem Handy gibt (#611, #725).
  static const strecke = Color(0xFF46A758);
  static const rituale = Color(0xFFE54666);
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
  static const aufraeumen = Icons.cleaning_services_outlined;
  static const aufnahmedaten = Icons.event_available_outlined;
  static const archiv = Icons.archive_outlined;
  static const papierkorb = Icons.delete_outline_rounded;
  static const einstellungen = Icons.tune_rounded;

  static const rueckblick = Icons.history_rounded;
  static const kalender = Icons.calendar_month_outlined;
  static const zuletzt = Icons.schedule_rounded;
  static const werkzeuge = Icons.build_outlined;
  static const strecke = Icons.route_outlined;
  static const rituale = Icons.event_repeat_outlined;
}

/// Das Symbol eines Eintrags auf einer Glaskachel seiner Farbe – wie
/// `.farbsymbol` im Browser (packages/server/web/app.css).
///
/// Die Kachel ist eine halb durchsichtige Scheibe: Ihre Farbe liegt wie
/// getöntes Glas auf dem Grund, oben eine Lichtkante und ein gewölbter
/// Glanz, unten eine Spur Tiefe, darunter ein weicher Schatten. Das Symbol
/// steht darauf wie ein Körper: ein Verlauf von Licht oben zur Farbe
/// unten und ein harter Schatten, den es auf die Scheibe wirft. Ohne
/// [aktiv] bleibt das Glas zart getönt und das Symbol in der Farbe;
/// [aktiv] macht die Scheibe dicht und hell, das Symbol weiss, und rundum
/// leuchtet die Farbe nach.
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

  /// Das Symbol steht in der Zeichengrösse der Symbolschrift, 24 Punkte:
  /// Ihre Glyphen sind auf ein Raster von 24 Einheiten gezeichnet, und nur
  /// in dieser Grösse fallen die Striche auf ganze Punkte. Verkleinert
  /// (36 → 20, 40 → 22) lagen sie dazwischen und verschwammen, auch auf
  /// dem Retina-Schirm. Kacheln unter 32 Punkten bekommen drei Viertel
  /// ihrer Grösse, auf gerade Punkte gerundet.
  double get symbolgroesse =>
      groesse >= 32 ? 24 : (groesse * 0.75 / 2).round() * 2.0;

  @override
  Widget build(BuildContext context) {
    final dunkel = Theme.of(context).brightness == Brightness.dark;
    final radius = groesse * 0.3;
    final ton = HSLColor.fromColor(farbe);
    final licht = ton
        .withLightness((ton.lightness + 0.22).clamp(0.0, 1.0))
        .withSaturation((ton.saturation * 0.85).clamp(0.0, 1.0))
        .toColor();
    final tiefe = ton
        .withLightness((ton.lightness - 0.12).clamp(0.0, 1.0))
        .toColor();
    // Das Licht auf dem Symbol selbst: zurückhaltender als auf der Scheibe,
    // damit der Strich oben seinen Kontrast behält.
    final symbolLicht = ton
        .withLightness((ton.lightness + 0.12).clamp(0.0, 1.0))
        .toColor();

    // Die Scheibe: nie ganz deckend. Aktiv dicht genug, dass das weisse
    // Symbol darauf steht; sonst nur ein Hauch der Farbe.
    final deckung = aktiv ? (dunkel ? 0.58 : 0.72) : (dunkel ? 0.22 : 0.16);
    final scheibe = aktiv
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              licht.withValues(alpha: deckung),
              farbe.withValues(alpha: deckung),
              tiefe.withValues(alpha: deckung),
            ],
            stops: const [0, 0.5, 1],
          )
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              farbe.withValues(alpha: deckung),
              farbe.withValues(alpha: deckung * 0.5),
            ],
          );
    // Der Rand: oben hell wie eine Lichtkante, nach unten hin verschwindend.
    final kante = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.white.withValues(alpha: aktiv ? 0.7 : (dunkel ? 0.28 : 0.6)),
        Colors.white.withValues(alpha: aktiv ? 0.15 : (dunkel ? 0.05 : 0.1)),
      ],
    );

    return Container(
      width: groesse,
      height: groesse,
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: kante,
        boxShadow: [
          // Das Auflegen: ein kurzer, dunkler Schatten direkt darunter.
          BoxShadow(
            color: Colors.black.withValues(alpha: dunkel ? 0.45 : 0.14),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
          // Das Leuchten in der eigenen Farbe – aktiv weit, sonst ein Hauch.
          if (aktiv)
            BoxShadow(
              color: farbe.withValues(alpha: dunkel ? 0.65 : 0.45),
              blurRadius: groesse * 0.55,
              offset: Offset(0, groesse * 0.1),
            )
          else
            BoxShadow(
              color: farbe.withValues(alpha: dunkel ? 0.18 : 0.12),
              blurRadius: groesse * 0.3,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius - 1),
          gradient: scheibe,
        ),
        child: Stack(
          children: [
            // Die Tiefe: unten wird das Glas eine Spur dunkler, als
            // stünde die Scheibe auf einer Kante.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: groesse * 0.4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(radius - 1),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0),
                      Colors.black.withValues(
                        alpha: aktiv ? 0.18 : (dunkel ? 0.22 : 0.1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Der Glanz: eine gewölbte Spiegelung in der oberen Hälfte.
            Positioned(
              left: 1.5,
              right: 1.5,
              top: 1,
              height: groesse * 0.5,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(radius - 2),
                    topRight: Radius.circular(radius - 2),
                    bottomLeft: Radius.elliptical(
                      (groesse - 3) / 2,
                      groesse * 0.18,
                    ),
                    bottomRight: Radius.elliptical(
                      (groesse - 3) / 2,
                      groesse * 0.18,
                    ),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(
                        alpha: aktiv ? 0.45 : (dunkel ? 0.14 : 0.5),
                      ),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: _Koerper(
                icon: icon,
                groesse: symbolgroesse,
                farben: aktiv
                    ? [Colors.white, Colors.white, licht]
                    : [symbolLicht, farbe, tiefe],
                schatten: aktiv ? 0.45 : 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Das Symbol als Körper: unter ihm sein Schatten, darüber das Symbol selbst
/// mit einem Verlauf von Licht oben zur Farbe unten.
///
/// Der Schatten ist hart und um einen ganzen Punkt nach unten versetzt. Ein
/// weicher Schatten dicht am Strich und ein heller Saum um Bruchteile eines
/// Punkts verschoben legten sich als Halo um die Striche, und das Symbol
/// wirkte unscharf – am Rechner ohne Retina-Schirm besonders.
///
/// Der Schatten ist **kein** zweites [Icon], sondern das Zeichen der
/// Symbolschrift als Text mit Schatten: `find.byIcon` in den Tests soll
/// je Kachel genau ein Symbol finden.
class _Koerper extends StatelessWidget {
  const _Koerper({
    required this.icon,
    required this.groesse,
    required this.farben,
    required this.schatten,
  });

  final IconData icon;
  final double groesse;

  /// Oben, Mitte, unten.
  final List<Color> farben;
  final double schatten;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      ExcludeSemantics(
        child: SizedBox(
          width: groesse,
          height: groesse,
          child: Center(
            child: RichText(
              overflow: TextOverflow.visible,
              textDirection: TextDirection.ltr,
              text: TextSpan(
                text: String.fromCharCode(icon.codePoint),
                style: TextStyle(
                  inherit: false,
                  color: Colors.transparent,
                  fontSize: groesse,
                  fontFamily: icon.fontFamily,
                  package: icon.fontPackage,
                  fontFamilyFallback: icon.fontFamilyFallback,
                  height: 1.0,
                  leadingDistribution: TextLeadingDistribution.even,
                  shadows: [
                    Shadow(
                      color: Colors.black.withValues(alpha: schatten),
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (rechteck) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: farben,
          stops: const [0, 0.45, 1],
        ).createShader(rechteck),
        child: Icon(icon, size: groesse, color: Colors.white),
      ),
    ],
  );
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
