#ifndef RUNNER_ZWEITFENSTER_H_
#define RUNNER_ZWEITFENSTER_H_

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

// Das zweite Fenster der Sichtung (#511, #512): eine eigene kleine Engine
// in einem eigenen Fenster, auf Wunsch im Vollbild auf einem anderen
// Bildschirm. Siehe zweitfenster.cc und lib/services/zweitfenster.dart.
//
// [ansicht] ist die Ansicht des Hauptprogramms, [hauptfenster] sein
// Fenster: Daneben, auf einem anderen Bildschirm, öffnet sich das zweite.
void zweitfenster_registrieren(FlView* ansicht, GtkWindow* hauptfenster);

#endif  // RUNNER_ZWEITFENSTER_H_
