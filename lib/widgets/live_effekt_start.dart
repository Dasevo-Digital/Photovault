import 'dart:async';

import 'package:kern/db/database.dart';

import '../l10n/app_localizations.dart';
import '../services/importfehler.dart';
import '../services/live_effekte_dienst.dart';
import '../services/meldungsdienst.dart';
import '../state/hintergrundlauf.dart';
import '../state/library_state.dart';

/// Ob [foto] ein Live Photo ist, aus dem sich Live-Effekte rechnen lassen
/// (#542): ein Foto mit Video, nicht im gesperrten Ordner – das Ergebnis
/// wird eine offene Aufnahme.
bool liveEffekteMoeglich(AssetData foto) =>
    foto.type == 'IMAGE' && foto.linkedAssetId != null && !foto.isLocked;

/// Der Name des Effekts in der Sprache der Oberfläche – im Menü und im
/// Dateinamen des Ergebnisses.
String liveEffektZusatz(AppTexte t, LiveEffekt effekt) => switch (effekt) {
  LiveEffekt.langzeitbelichtung => t.liveLangzeitbelichtung,
  LiveEffekt.abpraller => t.liveAbpraller,
};

/// Reiht [effekt] für das Live Photo [foto] in die Aufgabenleiste ein
/// (Fortschritt und „Abbrechen“ wie bei jeder Aufgabe) und meldet am Ende,
/// was daraus wurde. Am Rechner und mit Server gleich (siehe
/// [liveEffektLauf]).
Future<void> starteLiveEffekt(
  AppTexte t,
  LibraryState library,
  AssetData foto,
  LiveEffekt effekt,
) async {
  if (!liveEffekteMoeglich(foto)) return;
  String? neu;
  final titel = effekt == LiveEffekt.langzeitbelichtung
      ? t.liveLaufLangzeit
      : t.liveLaufAbpraller;
  final abweisung = library.reiheAufgabeEin(
    schluessel: liveEffektSchluessel,
    titel: titel,
    leermeldung: titel,
    auchVerbunden: true,
    strom: () => liveEffektLauf(
      library,
      foto,
      effekt,
      zusatz: liveEffektZusatz(t, effekt),
      fertig: (id) => neu = id,
    ),
  );
  if (abweisung != null) {
    melde.hinweis(
      abweisung == Startabweisung.laeuftBereits
          ? t.liveLaeuftSchon
          : abweisungstext(t, abweisung),
    );
    return;
  }
  final lauf = library.lauf(liveEffektSchluessel);
  if (lauf == null) return;
  await lauf.abschluss;
  // Eine Runde später: `beendet` setzt die Bibliothek erst, nachdem der
  // Abschluss gemeldet ist.
  await Future<void>(() {});
  final fehler = lauf.fehler;
  if (neu != null) {
    melde.erfolg(
      effekt == LiveEffekt.langzeitbelichtung
          ? t.liveFertigLangzeit
          : t.liveFertigAbpraller,
    );
  } else if (lauf.abgebrochen) {
    // Wer abbricht, weiss es schon.
  } else if (fehler != null) {
    melde.fehler(liveFehlertext(t, fehler));
  }
  library.verwerfeLauf(liveEffektSchluessel);
}

/// Der Satz zu einem gescheiterten Live-Effekt.
String liveFehlertext(AppTexte t, Object fehler) => switch (fehler) {
  Livefehler(grund: Livegrund.ohneVideo) => t.liveFehlerOhneVideo,
  Livefehler(grund: Livegrund.unlesbar) => t.liveFehlerUnlesbar,
  Livefehler(grund: Livegrund.keinVideoschreiber) =>
    t.liveFehlerKeinVideoschreiber,
  Livefehler(:final ursache) => t.liveFehlerAllgemein(
    importFehlertext(t, ursache),
  ),
  StateError(:final message) => t.liveFehlerAllgemein(
    importFehlertext(t, message),
  ),
  _ => t.liveFehlerAllgemein(importFehlertext(t, fehler)),
};
