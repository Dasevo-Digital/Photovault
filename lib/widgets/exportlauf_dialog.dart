import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';

import '../l10n/app_localizations.dart';
import '../services/export_service.dart';
import '../services/exportlauf.dart';
import '../services/meldungsdienst.dart';
import '../services/pixelansicht.dart' show entwicklungSpeicherkante;
import '../services/zuletzt_verlauf.dart';
import '../state/library_state.dart';

/// Exportiert [assets] nach [ziel] mit Fortschritt und Abbrechen (#659) –
/// derselbe Weg für die Auswahl und für das Album (siehe [Exportlauf]).
///
/// Mit [teile] in mehreren Vorgaben auf einmal (#616), jede in ihren
/// Unterordner von [ziel] ([Mehrfachexport]); Fortschritt und Meldung
/// zählen dann Dateien.
///
/// Am Ende eine Meldung, was ankam, und je eine Warnung für das, was eine
/// Zusage auslassen musste (Datenschutz, Wasserzeichen, Privatzone). Nach
/// der Erfolgsmeldung und als Warnung, nicht als Hinweis: Sie schränkt die
/// Zeile darüber ein, und wer sie überliest, hält den Export für
/// vollständig.
Future<void> exportiereMitFortschritt(
  BuildContext context,
  LibraryState library,
  List<AssetData> assets,
  String ziel, {
  Exportvorgabe? vorgabe,
  List<Exportteil>? teile,
}) async {
  final exporter = ExportService(library.paths, library: library);
  final mehrfach = teile == null ? null : Mehrfachexport(exporter, ziel, teile);
  final einfach = mehrfach == null
      ? Exportlauf(exporter, ziel, vorgabe: vorgabe)
      : null;
  final gesamt = assets.length * (teile?.length ?? 1);
  final erledigt = ValueNotifier(0);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _Exportfortschritt(
      abgebrochen: () => mehrfach?.abgebrochen ?? einfach!.abgebrochen,
      abbrechen: mehrfach?.abbrechen ?? einfach!.abbrechen,
      erledigt: erledigt,
      gesamt: gesamt,
    ),
  );
  final Exportbilanz bilanz;
  try {
    void zaehle(int n) => erledigt.value = n;
    bilanz =
        await (mehrfach?.laufe(assets, fortschritt: zaehle) ??
            einfach!.laufe(assets, fortschritt: zaehle));
  } finally {
    if (context.mounted) {
      // Das Fenster liegt auf dem Wurzel-Navigator (showDialog). Ohne
      // rootNavigator schloss pop die Zeitleiste im Arbeitsbereich, und
      // „Exportiere …“ blieb stehen (#406).
      Navigator.of(context, rootNavigator: true).pop();
    }
    erledigt.dispose();
  }
  // Was ankam, steht unter „Zuletzt geteilt“ (#764).
  final ids = bilanz.exportierteIds.toSet();
  unawaited(
    Zuletztverlauf.merkeGeteilt([
      for (final a in assets)
        if (ids.contains(a.id)) a,
    ]),
  );
  if (!context.mounted) return;
  final t = AppTexte.of(context);
  if (teile != null) {
    if (bilanz.abgebrochen) {
      melde.warnung(
        t.exportMehrfachAbgebrochen(bilanz.exportiert, gesamt, ziel),
      );
    } else {
      melde.erfolg(
        t.exportMehrfachFertig(bilanz.exportiert, gesamt, teile.length, ziel),
      );
    }
  } else if (bilanz.abgebrochen) {
    melde.warnung(
      t.auswExportAbgebrochen(bilanz.exportiert, assets.length, ziel),
    );
  } else {
    melde.erfolg(t.auswExportFertig(bilanz.exportiert, assets.length, ziel));
  }
  if (bilanz.datenschutzAusgelassen > 0) {
    melde.warnung(t.datenschutzAusgelassen(bilanz.datenschutzAusgelassen));
  }
  if (bilanz.ohneWasserzeichen > 0) {
    melde.warnung(t.wasserzeichenAusgelassen(bilanz.ohneWasserzeichen));
  }
  if (bilanz.privat > 0) melde.warnung(t.privatzoneAusgelassen(bilanz.privat));
  if (bilanz.nurGespeicherteFassung > 0) {
    melde.warnung(
      t.exportNurGespeicherteFassung(
        bilanz.nurGespeicherteFassung,
        entwicklungSpeicherkante,
      ),
    );
  }
}

/// Das Fenster während des Exports. Der Builder von `showDialog` läuft bei
/// jedem Neuaufbau der App noch einmal (siehe `ProgressDialog`); Lauf und
/// Zähler liegen deshalb draussen.
class _Exportfortschritt extends StatelessWidget {
  const _Exportfortschritt({
    required this.abgebrochen,
    required this.abbrechen,
    required this.erledigt,
    required this.gesamt,
  });

  /// Vom [Exportlauf] oder [Mehrfachexport].
  final bool Function() abgebrochen;
  final void Function() abbrechen;
  final ValueNotifier<int> erledigt;
  final int gesamt;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: erledigt,
      builder: (context, n, _) => StatefulBuilder(
        builder: (context, setState) {
          void brichAb() => setState(abbrechen);
          // Escape bricht ab, statt nur das Fenster zu schliessen – der
          // Export liefe sonst unsichtbar weiter.
          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (geschlossen, _) {
              if (!geschlossen && !abgebrochen()) brichAb();
            },
            child: AlertDialog(
              content: Row(
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      abgebrochen()
                          ? t.auswExportWirdAbgebrochen(n, gesamt)
                          : t.auswExportiereLaeuft(n, gesamt),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: abgebrochen() ? null : brichAb,
                  child: Text(t.allgAbbrechen),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
