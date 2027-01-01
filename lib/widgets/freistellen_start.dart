import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';

import '../l10n/app_localizations.dart';
import '../services/freistellen_dienst.dart';
import '../services/importfehler.dart';
import '../services/meldungsdienst.dart';
import '../state/hintergrundlauf.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';

/// Ob sich [foto] freistellen lässt (#616): ein Foto, nicht im gesperrten
/// Ordner – das Ergebnis wird eine offene Aufnahme.
bool freistellenMoeglich(AssetData foto) =>
    foto.type == 'IMAGE' && !foto.isLocked && !foto.isTrashed;

/// Fragt nach dem Hintergrund, reiht das Freistellen von [foto] in die
/// Aufgabenleiste ein (Fortschritt und „Abbrechen“ wie bei jeder Aufgabe)
/// und meldet am Ende, was daraus wurde. Am Rechner und mit Server gleich
/// (siehe [freistellenLauf]).
Future<void> starteFreistellen(
  BuildContext context,
  LibraryState library,
  AssetData foto,
) async {
  final t = AppTexte.of(context);
  if (!freistellenMoeglich(foto)) return;
  if (!library.segmentationHalter.installiert) {
    melde.hinweis(t.aufgModellNoetig(t.freistellenSamModell, t.aufgWoModelle));
    return;
  }
  final hintergrund = await showDialog<Freistellhintergrund>(
    context: context,
    builder: (_) => const _FreistellenDialog(),
  );
  if (hintergrund == null) return;

  String? neu;
  final abweisung = library.reiheAufgabeEin(
    schluessel: freistellenSchluessel,
    titel: t.freistellenTitel,
    leermeldung: t.freistellenTitel,
    auchVerbunden: true,
    strom: () => freistellenLauf(
      library,
      foto,
      hintergrund,
      zusatz: t.freistellenDateizusatz,
      fertig: (id) => neu = id,
    ),
  );
  if (abweisung != null) {
    melde.hinweis(
      abweisung == Startabweisung.laeuftBereits
          ? t.freistellenLaeuftSchon
          : abweisungstext(t, abweisung),
    );
    return;
  }
  final lauf = library.lauf(freistellenSchluessel);
  if (lauf == null) return;
  await lauf.abschluss;
  // Eine Runde später: `beendet` setzt die Bibliothek erst, nachdem der
  // Abschluss gemeldet ist.
  await Future<void>(() {});
  final fehler = lauf.fehler;
  if (neu != null) {
    melde.erfolg(t.freistellenFertig);
  } else if (lauf.abgebrochen) {
    // Wer abbricht, weiss es schon.
  } else if (fehler != null) {
    melde.fehler(freistellFehlertext(t, fehler));
  }
  library.verwerfeLauf(freistellenSchluessel);
}

/// Der Satz zu einem gescheiterten Freistellen.
String freistellFehlertext(AppTexte t, Object fehler) => switch (fehler) {
  Freistellfehler(grund: Freistellgrund.keinModell) => t.aufgModellNoetig(
    t.freistellenSamModell,
    t.aufgWoModelle,
  ),
  Freistellfehler(grund: Freistellgrund.unlesbar) => t.freistellenUnlesbar,
  Freistellfehler(grund: Freistellgrund.nichtsGefunden) =>
    t.freistellenNichtsGefunden,
  StateError(:final message) => t.freistellenFehler(
    importFehlertext(t, message),
  ),
  _ => t.freistellenFehler(importFehlertext(t, fehler)),
};

class _FreistellenDialog extends StatefulWidget {
  const _FreistellenDialog();

  @override
  State<_FreistellenDialog> createState() => _FreistellenDialogState();
}

class _FreistellenDialogState extends State<_FreistellenDialog> {
  var _hintergrund = Freistellhintergrund.durchsichtig;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return AlertDialog(
      title: Text(t.freistellenTitel),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.freistellenText),
            const SizedBox(height: AppSpacing.md),
            SegmentedButton<Freistellhintergrund>(
              segments: [
                ButtonSegment(
                  value: Freistellhintergrund.durchsichtig,
                  label: Text(t.freistellenDurchsichtig),
                ),
                ButtonSegment(
                  value: Freistellhintergrund.weiss,
                  label: Text(t.freistellenWeiss),
                ),
                ButtonSegment(
                  value: Freistellhintergrund.schwarz,
                  label: Text(t.freistellenSchwarz),
                ),
              ],
              selected: {_hintergrund},
              showSelectedIcon: false,
              onSelectionChanged: (w) => setState(() => _hintergrund = w.first),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.allgAbbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _hintergrund),
          child: Text(t.freistellenStarten),
        ),
      ],
    );
  }
}
