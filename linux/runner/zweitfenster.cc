#include "zweitfenster.h"

#include <cstring>

// Das zweite Fenster der Sichtung (#511, unter Linux #512).
//
// Wie unter macOS bekommt es eine eigene kleine Engine. Eine zweite Ansicht
// derselben Engine (fl_view_new_for_engine) gaebe es zwar, aber dann
// muesste die App selbst mehrere Ansichten zeichnen, und dafuer steht ihre
// Wurzel auf runApp. Die zweite Engine oeffnet keine Datenbank; sie zeigt
// nur, was das Hauptprogramm ihr ueber diesen Teil schickt, und schickt
// Tasten zurueck.
//
// Anders als unter macOS und Windows kennt die Linux-Engine keinen eigenen
// Einstieg (FlDartProject hat nur Argumente fuer main). Die zweite Engine
// ruft deshalb main mit "--pv-zweitfenster" auf, und main verzweigt
// sofort (lib/main.dart).
//
// **Die zweite Engine wird nie abgebaut.** Beim Abbau einer Engine ruft
// Flutter (fl_opengl_manager.cc, gemessen mit 3.47) eglTerminate auf die
// EGL-Anzeige auf, und die teilen sich alle Engines im Prozess: Danach
// scheitert im Hauptfenster jedes eglMakeCurrent, und das Programm stuerzt
// beim naechsten Bild ab. Das Fenster entsteht deshalb beim ersten Oeffnen
// und wird beim Schliessen nur verborgen; beim naechsten Oeffnen kommt es
// mit derselben Engine wieder.

namespace {

constexpr char kArgument[] = "--pv-zweitfenster";

struct Zustand {
  // Zum Hauptprogramm.
  FlMethodChannel* kanal = nullptr;
  GtkWindow* hauptfenster = nullptr;
  // Das Hauptfenster schliesst: Dann geht nichts mehr an seine Engine.
  bool haupt_weg = false;

  // Einmal angelegt, dann nur noch gezeigt und verborgen.
  GtkWindow* fenster = nullptr;
  FlView* ansicht = nullptr;
  bool offen = false;
  // Zur zweiten Engine.
  FlMethodChannel* inhalt = nullptr;
  // Ob die zweite Engine schon zuhoert; bis dahin wartet der letzte Inhalt.
  bool bereit = false;
  FlValue* wartend = nullptr;
};

// Lebt so lange wie das Programm.
Zustand* zustand = nullptr;

void an_haupt(const gchar* methode, FlValue* werte) {
  if (zustand->haupt_weg) return;
  fl_method_channel_invoke_method(zustand->kanal, methode, werte, nullptr,
                                  nullptr, nullptr);
}

void an_inhalt(FlValue* werte) {
  if (!zustand->bereit || zustand->inhalt == nullptr) return;
  fl_method_channel_invoke_method(zustand->inhalt, "zeige", werte, nullptr,
                                  nullptr, nullptr);
}

void antworte(FlMethodCall* aufruf, FlValue* ergebnis) {
  g_autoptr(GError) fehler = nullptr;
  if (!fl_method_call_respond_success(aufruf, ergebnis, &fehler)) {
    g_warning("Zweitfenster: Antwort ging nicht: %s", fehler->message);
  }
}

void nicht_da(FlMethodCall* aufruf) {
  g_autoptr(GError) fehler = nullptr;
  if (!fl_method_call_respond_not_implemented(aufruf, &fehler)) {
    g_warning("Zweitfenster: Antwort ging nicht: %s", fehler->message);
  }
}

// Schliessen heisst hier: verbergen (siehe oben).
void verberge() {
  if (zustand->fenster == nullptr || !zustand->offen) return;
  zustand->offen = false;
  gtk_widget_hide(GTK_WIDGET(zustand->fenster));
  // Das alte Foto soll beim naechsten Oeffnen nicht kurz aufscheinen.
  g_clear_pointer(&zustand->wartend, fl_value_unref);
  an_inhalt(nullptr);
  an_haupt("geschlossen", nullptr);
}

// Aus der zweiten Engine.
void inhalt_aufruf_cb(FlMethodChannel*, FlMethodCall* aufruf, gpointer) {
  const gchar* methode = fl_method_call_get_name(aufruf);
  if (strcmp(methode, "bereit") == 0) {
    zustand->bereit = true;
    if (zustand->wartend != nullptr) an_inhalt(zustand->wartend);
    if (zustand->offen) an_haupt("bereit", nullptr);
  } else if (strcmp(methode, "taste") == 0) {
    an_haupt("taste", fl_method_call_get_args(aufruf));
  } else if (strcmp(methode, "schliessen") == 0) {
    verberge();
  } else {
    nicht_da(aufruf);
    return;
  }
  antworte(aufruf, nullptr);
}

// Vor FlView angemeldet und mit TRUE beendet: FlView haengt sich beim
// Realisieren selbst an "delete-event" seines Fensters und fragt dann die
// Engine, ob das *Programm* enden darf. Die zweite Engine haette ja
// gesagt, und g_application_quit haette auch das Hauptfenster geschlossen.
gboolean fenster_schliesst_cb(GtkWidget*, GdkEvent*, gpointer) {
  verberge();
  return TRUE;
}

// Sollte nie kommen (siehe oben); dann wenigstens nichts mehr an die
// abgebaute Engine schicken.
void fenster_zu_cb(GtkWidget*, gpointer) {
  if (zustand->inhalt != nullptr) {
    fl_method_channel_set_method_call_handler(zustand->inhalt, nullptr,
                                              nullptr, nullptr);
    g_clear_object(&zustand->inhalt);
  }
  g_clear_pointer(&zustand->wartend, fl_value_unref);
  zustand->fenster = nullptr;
  zustand->ansicht = nullptr;
  zustand->bereit = false;
  if (zustand->offen) {
    zustand->offen = false;
    an_haupt("geschlossen", nullptr);
  }
}

// Laeuft vor dem Abbau des Hauptfensters und seiner Ansicht.
void haupt_zu_cb(GtkWidget*, gpointer) {
  zustand->haupt_weg = true;
  verberge();
}

// Der Bildschirm, auf dem das Hauptfenster steht.
GdkMonitor* monitor_des_hauptfensters(GdkDisplay* anzeige) {
  GdkWindow* haupt =
      zustand->hauptfenster != nullptr
          ? gtk_widget_get_window(GTK_WIDGET(zustand->hauptfenster))
          : nullptr;
  GdkMonitor* hier = haupt != nullptr
                         ? gdk_display_get_monitor_at_window(anzeige, haupt)
                         : nullptr;
  if (hier == nullptr) hier = gdk_display_get_primary_monitor(anzeige);
  if (hier == nullptr && gdk_display_get_n_monitors(anzeige) > 0) {
    hier = gdk_display_get_monitor(anzeige, 0);
  }
  return hier;
}

// Ein anderer Bildschirm als der des Hauptfensters, wenn es einen gibt –
// bei jedem Oeffnen neu, das Hauptfenster kann inzwischen woanders stehen.
void platziere(GtkWindow* fenster, bool vollbild) {
  GdkDisplay* anzeige = gtk_widget_get_display(GTK_WIDGET(fenster));
  GdkMonitor* hier = monitor_des_hauptfensters(anzeige);
  int anderer = -1;
  for (int i = 0; i < gdk_display_get_n_monitors(anzeige); i++) {
    if (gdk_display_get_monitor(anzeige, i) != hier) {
      anderer = i;
      break;
    }
  }
  GdkMonitor* ziel =
      anderer >= 0 ? gdk_display_get_monitor(anzeige, anderer) : hier;
  GdkRectangle flaeche = {0, 0, 1280, 720};
  if (ziel != nullptr) gdk_monitor_get_workarea(ziel, &flaeche);
  if (anderer >= 0) {
    gtk_window_resize(fenster, flaeche.width, flaeche.height);
    // Wirkt unter X11; unter Wayland setzt der Fensterverwalter den Ort,
    // und nur das Vollbild unten waehlt den Bildschirm.
    gtk_window_move(fenster, flaeche.x, flaeche.y);
    if (vollbild) {
      gtk_window_fullscreen_on_monitor(fenster, gtk_window_get_screen(fenster),
                                       anderer);
    } else {
      gtk_window_unfullscreen(fenster);
    }
  } else {
    // Nur ein Bildschirm: ein Fenster, halb so gross, in der Mitte.
    gtk_window_unfullscreen(fenster);
    gtk_window_resize(fenster, flaeche.width / 2, flaeche.height / 2);
    gtk_window_set_position(fenster, GTK_WIN_POS_CENTER);
  }
}

void lege_an(const gchar* titel) {
  g_autoptr(FlDartProject) projekt = fl_dart_project_new();
  char* argumente[] = {const_cast<char*>(kArgument), nullptr};
  fl_dart_project_set_dart_entrypoint_arguments(projekt, argumente);
  // Wie im Hauptfenster (my_application.cc): Skia statt Impeller.
  fl_dart_project_set_enable_impeller(projekt, FALSE);
  FlView* ansicht = fl_view_new(projekt);
  GdkRGBA schwarz;
  gdk_rgba_parse(&schwarz, "#000000");
  fl_view_set_background_color(ansicht, &schwarz);

  // Vor dem Start der Engine (beim Realisieren der Ansicht): Ihr erstes
  // "bereit" darf nicht verloren gehen.
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  zustand->inhalt = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(ansicht)),
      "photo_vault/zweitfenster/inhalt", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(zustand->inhalt, inhalt_aufruf_cb,
                                            nullptr, nullptr);

  // Nicht an die GtkApplication gehaengt: Schliesst man das Hauptfenster,
  // soll das Programm enden, auch wenn dieses noch offen ist.
  GtkWindow* fenster = GTK_WINDOW(gtk_window_new(GTK_WINDOW_TOPLEVEL));
  gtk_window_set_title(fenster, titel);
  gtk_container_add(GTK_CONTAINER(fenster), GTK_WIDGET(ansicht));
  gtk_widget_show(GTK_WIDGET(ansicht));
  g_signal_connect(fenster, "delete-event", G_CALLBACK(fenster_schliesst_cb),
                   nullptr);
  g_signal_connect(fenster, "destroy", G_CALLBACK(fenster_zu_cb), nullptr);

  zustand->fenster = fenster;
  zustand->ansicht = ansicht;
  zustand->bereit = false;
}

void oeffne(const gchar* titel, bool vollbild) {
  if (zustand->offen) {
    gtk_window_present(zustand->fenster);
    return;
  }
  if (zustand->fenster == nullptr) {
    lege_an(titel);
  } else {
    gtk_window_set_title(zustand->fenster, titel);
  }
  // Vor dem Zeigen: Beim ersten Mal startet damit die Engine, und ihr
  // "bereit" geht nur an das Hauptprogramm, solange das Fenster offen ist.
  zustand->offen = true;
  platziere(zustand->fenster, vollbild);
  gtk_widget_show(GTK_WIDGET(zustand->fenster));
  gtk_window_present(zustand->fenster);
  gtk_widget_grab_focus(GTK_WIDGET(zustand->ansicht));
}

const gchar* text_aus(FlValue* karte, const gchar* schluessel,
                      const gchar* vorgabe) {
  if (karte == nullptr || fl_value_get_type(karte) != FL_VALUE_TYPE_MAP) {
    return vorgabe;
  }
  FlValue* wert = fl_value_lookup_string(karte, schluessel);
  return wert != nullptr && fl_value_get_type(wert) == FL_VALUE_TYPE_STRING
             ? fl_value_get_string(wert)
             : vorgabe;
}

bool schalter_aus(FlValue* karte, const gchar* schluessel, bool vorgabe) {
  if (karte == nullptr || fl_value_get_type(karte) != FL_VALUE_TYPE_MAP) {
    return vorgabe;
  }
  FlValue* wert = fl_value_lookup_string(karte, schluessel);
  return wert != nullptr && fl_value_get_type(wert) == FL_VALUE_TYPE_BOOL
             ? fl_value_get_bool(wert)
             : vorgabe;
}

// Aus dem Hauptprogramm.
void haupt_aufruf_cb(FlMethodChannel*, FlMethodCall* aufruf, gpointer) {
  const gchar* methode = fl_method_call_get_name(aufruf);
  FlValue* werte = fl_method_call_get_args(aufruf);
  if (strcmp(methode, "oeffne") == 0) {
    oeffne(text_aus(werte, "titel", "Photo Vault"),
           schalter_aus(werte, "vollbild", true));
    g_autoptr(FlValue) ergebnis = fl_value_new_bool(zustand->offen);
    antworte(aufruf, ergebnis);
    // Eine wiederverwendete Engine hoert schon zu und meldet sich nicht
    // noch einmal; das Hauptprogramm wartet aber darauf.
    if (zustand->bereit) an_haupt("bereit", nullptr);
  } else if (strcmp(methode, "zeige") == 0) {
    g_clear_pointer(&zustand->wartend, fl_value_unref);
    if (werte != nullptr) {
      zustand->wartend = fl_value_ref(werte);
      if (zustand->offen) an_inhalt(werte);
    }
    antworte(aufruf, nullptr);
  } else if (strcmp(methode, "schliesse") == 0) {
    verberge();
    antworte(aufruf, nullptr);
  } else {
    nicht_da(aufruf);
  }
}

}  // namespace

void zweitfenster_registrieren(FlView* ansicht, GtkWindow* hauptfenster) {
  if (zustand != nullptr) return;
  zustand = new Zustand();
  zustand->hauptfenster = hauptfenster;
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  zustand->kanal = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(ansicht)),
      "photo_vault/zweitfenster", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(zustand->kanal, haupt_aufruf_cb,
                                            nullptr, nullptr);
  g_signal_connect(hauptfenster, "destroy", G_CALLBACK(haupt_zu_cb), nullptr);
}
