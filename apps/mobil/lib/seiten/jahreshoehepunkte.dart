import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/jahresrueckblick.dart'
    show Jahreszahlen, Zahlenteil, vorjahresunterschiede, vorjahreszeile;
import 'package:kern/services/laendernamen.dart';
import 'package:kern/services/rueckblickseite.dart'
    show Jahreshoehepunkte, aufnahmenDesTages;
import 'package:zierbild/bibliothek_eintraege.dart';

import '../bilder.dart';
import '../einmal_geladen.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'jahresende.dart' show zahlenzeileText, zahlwort;
import 'personen.dart';
import 'raster.dart';
import 'reisen.dart';

/// Ob es in [h] überhaupt etwas zu zeigen gibt.
bool hoehepunkteBelegt(Jahreshoehepunkte h) =>
    h.staerksterTag != null ||
    h.zumErstenMal != null ||
    h.vorjahr != null ||
    h.person != null ||
    h.reise != null;

/// **Höhepunkte und Rekorde eines Jahres (#686)** auf der Seite des
/// Jahresrückblicks: der Tag mit den meisten Aufnahmen, wo man zum ersten
/// Mal war, der Vergleich mit dem Vorjahr, wer am häufigsten im Bild ist
/// und die längste Reise.
///
/// Gerechnet wird im Kern ([Jahreshoehepunkte], Regeln in
/// jahresrueckblick.dart): Jede Angabe ist nur da, wenn sie belegt ist –
/// kein geratenes Datum, kein „zum ersten Mal“ in einer Bibliothek, die
/// erst dieses Jahr beginnt. Was fehlt, bekommt keine Karte. Person, Reise
/// und Tag öffnen sich mit einem Tipp.
class Hoehepunktkarten extends StatelessWidget {
  const Hoehepunktkarten({
    super.key,
    required this.sitzung,
    required this.zahlen,
    required this.hoehepunkte,
  });

  final Sitzung sitzung;

  /// Die Zahlen des Jahres – für den Vergleich mit dem Vorjahr.
  final Jahreszahlen zahlen;
  final Jahreshoehepunkte hoehepunkte;

  /// Höchstens so viele Namen in einer Aufzählung, der Rest als „+n“.
  static const _namen = 3;

  static String _aufzaehlung(List<String> namen) => namen.length <= _namen
      ? namen.join(', ')
      : '${namen.take(_namen).join(', ')} +${namen.length - _namen}';

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toLanguageTag();
    final h = hoehepunkte;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (h.staerksterTag case final tag?)
          _Hoehepunkt(
            symbol: const Icon(Icons.today_outlined),
            titel: t.jrStaerksterTag,
            wert: DateFormat.MMMMEEEEd(sprache).format(tag.tag),
            text: [
              if (tag.fotos > 0) t.jrFotosAnzahl(tag.fotos),
              if (tag.videos > 0) t.jrVideosAnzahl(tag.videos),
            ].join(' · '),
            onTap: () => _oeffne(
              context,
              DateFormat.yMMMMd(sprache).format(tag.tag),
              _Tag(sitzung: sitzung, tag: tag.tag),
            ),
          ),
        if (h.zumErstenMal case final e?)
          () {
            // Englisch wie in der Datenbank: zum Vergleich mit den Orten.
            final neueLaender = {for (final l in e.laender) l.land};
            final laender = [
              for (final l in e.laender) landAnzeige(l.land, sprache),
            ];
            // Orte in einem neuen Land sagt schon das Land.
            final orte = [
              for (final o in e.orte)
                if (!neueLaender.contains(o.land)) o.ort,
            ];
            return _Hoehepunkt(
              symbol: const Icon(Icons.explore_outlined),
              titel: t.jrZumErstenMal,
              wert: _aufzaehlung(laender.isNotEmpty ? laender : orte),
              text: laender.isNotEmpty && orte.isNotEmpty
                  ? t.jrNeueOrte(_aufzaehlung(orte))
                  : null,
            );
          }(),
        // Je Fotos, Videos und Tage der Unterschied, wie am Rechner und im
        // Web (#695): „+2 Fotos · −1 Tag“.
        if (h.vorjahr case final v?)
          _Hoehepunkt(
            symbol: const Icon(Icons.compare_arrows_rounded),
            titel: t.jrVergleich(v.jahr),
            wert: [
              for (final u in vorjahresunterschiede(zahlen, v))
                _unterschied(t, u),
            ].join(' · '),
            text: '${v.jahr}: ${zahlenzeileText(t, vorjahreszeile(v))}',
          ),
        if (h.person case final p?)
          _Hoehepunkt(
            symbol: ClipOval(
              child: SizedBox.square(
                dimension: 40,
                child: Personenbild(
                  paths: sitzung.paths,
                  name: p.person.name,
                  relativ: p.person.coverFaceCropPath,
                ),
              ),
            ),
            titel: t.jrHaeufigsteImBild,
            wert: p.person.name,
            text: t.erinnerungenAnzahl(p.anzahl),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PersonSeite(sitzung: sitzung, person: p.person),
              ),
            ),
          ),
        if (h.reise case final r?)
          () {
            final von = r.reise.von.toLocal(), bis = r.reise.bis.toLocal();
            final datum = von.year == bis.year
                ? DateFormat.MMMd(sprache)
                : DateFormat.yMMMd(sprache);
            return _Hoehepunkt(
              symbol: const Icon(
                Bibliothekssymbole.reisen,
                color: Bibliotheksfarben.reisen,
              ),
              titel: t.jrLaengsteReise,
              wert: r.reise.name,
              text:
                  '${t.jrTageAnzahl(r.tage)} · '
                  '${datum.format(von)} – ${datum.format(bis)}',
              onTap: () => _oeffne(
                context,
                r.reise.name,
                ReiseSeite(sitzung: sitzung, reiseId: r.reise.id),
              ),
            );
          }(),
      ],
    );
  }
}

/// „+2 Fotos“, „−1 Tag“, „±0 Videos“ – mit einem echten Minuszeichen.
String _unterschied(AppTexte t, Zahlenteil u) {
  final zeichen = u.anzahl > 0
      ? '+'
      : u.anzahl < 0
      ? '\u2212'
      : '±';
  return '$zeichen${zahlwort(t, u.art, u.anzahl.abs())}';
}

void _oeffne(BuildContext context, String titel, Widget inhalt) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(titel)),
          body: inhalt,
        ),
      ),
    );

/// Eine Karte: links ein Zeichen, daneben was, der Wert gross und eine
/// Zeile dazu. Für Bildschirmleser ein Eintrag, mit Tipp ein Knopf.
class _Hoehepunkt extends StatelessWidget {
  const _Hoehepunkt({
    required this.symbol,
    required this.titel,
    required this.wert,
    this.text,
    this.onTap,
  });

  final Widget symbol;
  final String titel;
  final String wert;
  final String? text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final farben = Theme.of(context).colorScheme;
    final schrift = Theme.of(context).textTheme;
    final zeile = text;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MergeSemantics(
        child: Semantics(
          button: onTap != null,
          child: Material(
            color: farben.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: farben.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: farben.secondaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: IconTheme.merge(
                          data: IconThemeData(
                            color: farben.onSecondaryContainer,
                          ),
                          child: symbol,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titel,
                            style: schrift.bodySmall?.copyWith(
                              color: farben.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            wert,
                            style: schrift.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (zeile != null && zeile.isNotEmpty)
                            Text(
                              zeile,
                              style: schrift.bodySmall?.copyWith(
                                color: farben.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (onTap != null)
                      ExcludeSemantics(
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: farben.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Die Aufnahmen des Tages mit den meisten – wie ein Monat im Kalender,
/// nur enger. Genau die, die die Karte zählt ([aufnahmenDesTages], #692):
/// nach dem angezeigten Datum, nicht nach dem Dateidatum, und ohne
/// geratene oder nur auf Monat oder Jahr datierte Aufnahmen.
class _Tag extends StatelessWidget {
  const _Tag({required this.sitzung, required this.tag});

  final Sitzung sitzung;
  final DateTime tag;

  @override
  Widget build(BuildContext context) => EinmalGeladen<List<AssetData>>(
    schluessel: tag,
    lade: () => aufnahmenDesTages(sitzung.db, tag),
    builder: (context, s) {
      final a = s.data;
      if (a == null) return const Center(child: CircularProgressIndicator());
      return AufnahmenRaster(
        sitzung: sitzung,
        zeilen: [for (final x in a) Rasterzeile.aus(x)],
      );
    },
  );
}
