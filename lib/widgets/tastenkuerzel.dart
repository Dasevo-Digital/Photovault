import 'dart:io';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/zweitfenster.dart';
import '../theme/app_spacing.dart';

/// Ob gerade in ein Textfeld geschrieben wird.
///
/// Für jede Tastenbehandlung, die über Textfeldern sitzt: Zeichen, die
/// ein Textfeld nicht selbst als Kürzel verbraucht, laufen an ihm vorbei
/// nach oben durch. Ohne diese Prüfung öffnete „?“ im Suchfeld der
/// Einstellungen die Kürzeltafel und kam im Feld nie an, und „2026“ in
/// der Suche vergab vier Bewertungen.
bool schreibtGerade() {
  final ctx = FocusManager.instance.primaryFocus?.context;
  return ctx != null &&
      ctx.findAncestorStateOfType<EditableTextState>() != null;
}

/// Die Tafel aller Tastaturkürzel – an zwei Stellen gezeigt und deshalb
/// hier zu Hause: im Fenster, das „?" öffnet, und als Gruppe in den
/// Einstellungen.
///
/// **Warum sie zweimal auftaucht.** Die Tafel gab es schon; erreichbar war
/// sie ausschliesslich über „?" – eine Taste, die nirgends genannt wurde.
/// Eine Übersicht der Tastenkürzel hinter einem unbekannten Tastenkürzel
/// ist dieselbe Sackgasse, die die Bewertungen bis 2.5.0 ungenutzt liess:
/// die Funktion war da, der Weg dorthin nicht.
///
/// **Die Taste davor** (#742): ⌘ am Mac, sonst Strg bzw. Ctrl. Bis 3.89
/// stand überall ⌘, auch unter Linux und Windows, wo es diese Taste nicht
/// gibt; die Kürzel selbst nehmen dort Strg (siehe `HomeShell`).
class Tastenkuerzeltafel extends StatelessWidget {
  const Tastenkuerzeltafel({super.key, this.mitBefehlstaste});

  /// Ob ⌘ gezeigt wird statt Strg. `null`: wie das System, auf dem die App
  /// läuft. Vorgegeben nur in Tests.
  final bool? mitBefehlstaste;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final mac = mitBefehlstaste ?? Platform.isMacOS;
    // Allein vor einem Mausgriff, mit der Taste zusammen: am Mac „⌘1“,
    // sonst „Strg+1“.
    final zusatz = mac ? '⌘' : t.kuerzelStrg;
    final mit = mac ? '⌘' : '$zusatz+';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Abschnitt(
          titel: t.kuerzelNavigation,
          kuerzel: [
            ('${mit}1 – ${mit}0', t.kuerzelBereicheWechseln),
            ('${mit}K', t.kuerzelBefehlspalette),
            ('—', t.kuerzelUebrigeBereiche(mit)),
            ('?', t.kuerzelUebersichtOeffnen),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        // Neu in 2.5.0 – und bis hierher in keiner Übersicht genannt.
        _Abschnitt(
          titel: t.kuerzelRaster,
          kuerzel: [
            (t.kuerzelUmschaltKlick, t.kuerzelBereichWaehlen),
            (t.kuerzelStrgKlick(zusatz), t.kuerzelEinzelnWaehlen),
            ('← ↑ ↓ →', t.kuerzelRahmenBewegen),
            (t.kuerzelUmschaltPfeil, t.kuerzelAuswahlZiehen),
            ('0 – 5', t.kuerzelBewertungSetzen),
            ('6 – 9', t.kuerzelFarbmarkeSetzen),
            ('F', t.kuerzelFavoritUmschalten),
            ('Esc', t.kuerzelAuswahlLeeren),
            ('⏎', t.kuerzelFotoOeffnen),
            if (Zweitfenster.verfuegbar) ('Z', t.kuerzelZweitfenster),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          t.kuerzelWirktAuf,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _Abschnitt(
          titel: t.kuerzelVollbild,
          kuerzel: [
            ('← / →', t.kuerzelVorherigesNaechstes),
            (t.kuerzelLeertaste, t.kuerzelNaechstesFoto),
            ('0 – 5', t.kuerzelBewertungSetzen),
            ('6 – 9', t.kuerzelFarbmarkeSetzen),
            // Bewerten und weiter (#790), in Sichtung und Fotokammer.
            (t.kuerzelUmschaltZiffer, t.kuerzelBewertenUndWeiter),
            ('F', t.kuerzelFavoritUmschalten),
            // Die Sichthilfen werten nur Tasten aus (siehe
            // _AssetViewerScreenState._handleKeyEvent); ohne diese Zeilen
            // stünden sie in keiner Übersicht.
            ('R', t.kuerzelDrittelRaster),
            ('P', t.kuerzelFokusPeaking),
            if (Zweitfenster.verfuegbar) ('Z', t.kuerzelZweitfenster),
            ('⌫ / Delete', t.kuerzelPapierkorbMitBestaetigung),
            // Eine Magic Mouse kann nicht kneifen - siehe
            // [BildZoomGesten]. Ohne diese Zeile waere der Zoom dort eine
            // Geste, die niemand findet.
            (t.kuerzelZoomWischen(zusatz), t.kuerzelZoomImBild),
            ('Esc', t.allgSchliessen),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _Abschnitt(
          titel: t.kuerzelSichtung,
          kuerzel: [
            ('⌫ / Delete', t.kuerzelSofortAblehnen),
            ('0 – 9', t.kuerzelWeiterNachBewertung),
          ],
        ),
      ],
    );
  }
}

class _Abschnitt extends StatelessWidget {
  final String titel;
  final List<(String, String)> kuerzel;
  const _Abschnitt({required this.titel, required this.kuerzel});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titel, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        for (final (taste, was) in kuerzel)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Feste Spalte, damit die Beschreibungen eine Kante bilden.
                // 132 statt der früheren 110: „Umschalt-Klick" passte sonst
                // schon bei gewöhnlicher Schriftgrösse nicht.
                SizedBox(
                  width: 132,
                  child: Text(
                    taste,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    was,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
