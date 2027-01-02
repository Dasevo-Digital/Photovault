import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppTexte
/// returned by `AppTexte.of(context)`.
///
/// Applications need to include `AppTexte.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppTexte.localizationsDelegates,
///   supportedLocales: AppTexte.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppTexte.supportedLocales
/// property.
abstract class AppTexte {
  AppTexte(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppTexte of(BuildContext context) {
    return Localizations.of<AppTexte>(context, AppTexte)!;
  }

  static const LocalizationsDelegate<AppTexte> delegate = _AppTexteDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @umzugBudgetFehler.
  ///
  /// In de, this message translates to:
  /// **'Der Export enthält mehr als 200.000 Dateien oder insgesamt mehr als 128 MiB JSON-/XMP-Beilagen. Teile ihn bitte in kleinere Ordner oder Exporte auf.'**
  String get umzugBudgetFehler;

  /// No description provided for @umzugQuelleLesen.
  ///
  /// In de, this message translates to:
  /// **'Export wird entpackt und geprüft …'**
  String get umzugQuelleLesen;

  /// No description provided for @umzugKonflikt.
  ///
  /// In de, this message translates to:
  /// **'Die Beschreibungen widersprechen sich. Vorgeschlagen wird Takeout; ohne Übernahme bleiben die Datei-Angaben erhalten.'**
  String get umzugKonflikt;

  /// Verwirft einen Dialog, ohne etwas zu ändern.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get allgAbbrechen;

  /// No description provided for @allgSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get allgSpeichern;

  /// No description provided for @allgSchliessen.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get allgSchliessen;

  /// No description provided for @allgErstellen.
  ///
  /// In de, this message translates to:
  /// **'Erstellen'**
  String get allgErstellen;

  /// No description provided for @allgStarten.
  ///
  /// In de, this message translates to:
  /// **'Starten'**
  String get allgStarten;

  /// No description provided for @allgName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get allgName;

  /// No description provided for @allgMehr.
  ///
  /// In de, this message translates to:
  /// **'Mehr'**
  String get allgMehr;

  /// No description provided for @allgAlleAnzeigen.
  ///
  /// In de, this message translates to:
  /// **'Alle anzeigen'**
  String get allgAlleAnzeigen;

  /// No description provided for @navFotos.
  ///
  /// In de, this message translates to:
  /// **'Fotos'**
  String get navFotos;

  /// No description provided for @navArchiv.
  ///
  /// In de, this message translates to:
  /// **'Archiv'**
  String get navArchiv;

  /// No description provided for @auswArchiv.
  ///
  /// In de, this message translates to:
  /// **'Archivieren oder aus dem Archiv holen'**
  String get auswArchiv;

  /// No description provided for @auswRueckArchiviert.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}} archiviert'**
  String auswRueckArchiviert(int anzahl);

  /// No description provided for @auswRueckAusArchiv.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}} aus dem Archiv geholt'**
  String auswRueckAusArchiv(int anzahl);

  /// No description provided for @navFavoriten.
  ///
  /// In de, this message translates to:
  /// **'Favoriten'**
  String get navFavoriten;

  /// No description provided for @navOrte.
  ///
  /// In de, this message translates to:
  /// **'Orte'**
  String get navOrte;

  /// No description provided for @navStatistik.
  ///
  /// In de, this message translates to:
  /// **'Statistik'**
  String get navStatistik;

  /// No description provided for @navRueckblick.
  ///
  /// In de, this message translates to:
  /// **'Rückblick'**
  String get navRueckblick;

  /// No description provided for @navDuplikate.
  ///
  /// In de, this message translates to:
  /// **'Duplikate'**
  String get navDuplikate;

  /// No description provided for @navPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb'**
  String get navPapierkorb;

  /// No description provided for @navBibliothek.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek'**
  String get navBibliothek;

  /// No description provided for @navGruppeEntdecken.
  ///
  /// In de, this message translates to:
  /// **'Entdecken'**
  String get navGruppeEntdecken;

  /// No description provided for @navGruppeVerwalten.
  ///
  /// In de, this message translates to:
  /// **'Verwalten'**
  String get navGruppeVerwalten;

  /// No description provided for @navImportieren.
  ///
  /// In de, this message translates to:
  /// **'Importieren'**
  String get navImportieren;

  /// No description provided for @navLeisteFixieren.
  ///
  /// In de, this message translates to:
  /// **'Leiste fixieren'**
  String get navLeisteFixieren;

  /// No description provided for @navLeisteLoesen.
  ///
  /// In de, this message translates to:
  /// **'Fixierung lösen'**
  String get navLeisteLoesen;

  /// No description provided for @navKalender.
  ///
  /// In de, this message translates to:
  /// **'Kalender'**
  String get navKalender;

  /// No description provided for @navReisen.
  ///
  /// In de, this message translates to:
  /// **'Reisen'**
  String get navReisen;

  /// No description provided for @kuerzelUebrigeBereiche.
  ///
  /// In de, this message translates to:
  /// **'Die Ziffern folgen der Leiste von oben: {taste}1 Fotos bis {taste}9 Stammbaum, {taste}0 Einstellungen. Alles Weitere über {taste}K.'**
  String kuerzelUebrigeBereiche(String taste);

  /// No description provided for @navKarte.
  ///
  /// In de, this message translates to:
  /// **'Karte'**
  String get navKarte;

  /// No description provided for @navSuche.
  ///
  /// In de, this message translates to:
  /// **'Suche'**
  String get navSuche;

  /// No description provided for @navPersonen.
  ///
  /// In de, this message translates to:
  /// **'Personen'**
  String get navPersonen;

  /// No description provided for @navAlben.
  ///
  /// In de, this message translates to:
  /// **'Alben'**
  String get navAlben;

  /// No description provided for @navWerkzeuge.
  ///
  /// In de, this message translates to:
  /// **'Werkzeuge'**
  String get navWerkzeuge;

  /// No description provided for @navEinstellungen.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get navEinstellungen;

  /// No description provided for @importierenTooltip.
  ///
  /// In de, this message translates to:
  /// **'Fotos/Videos importieren'**
  String get importierenTooltip;

  /// Nur sichtbar, wenn mehr als eine Bibliothek bekannt ist.
  ///
  /// In de, this message translates to:
  /// **'Geöffnete Bibliothek: {name}'**
  String geoeffneteBibliothek(String name);

  /// No description provided for @restaurierungWirdVorbereitet.
  ///
  /// In de, this message translates to:
  /// **'KI-Restaurierung wird vorbereitet …'**
  String get restaurierungWirdVorbereitet;

  /// No description provided for @restaurierungWartend.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto in der Warteschlange für die KI-Restaurierung} other{{anzahl} Fotos in der Warteschlange für die KI-Restaurierung}}'**
  String restaurierungWartend(int anzahl);

  /// fortschritt ist entweder leer oder etwa ', 12/340' – als fertiger Text übergeben, weil er nur bei bekannter Gesamtzahl erscheint.
  ///
  /// In de, this message translates to:
  /// **'{stufe} wird berechnet (Schritt {nummer} von {gesamt}{fortschritt})'**
  String analyseLaeuft(
    String stufe,
    int nummer,
    int gesamt,
    String fortschritt,
  );

  /// No description provided for @kuerzelTitel.
  ///
  /// In de, this message translates to:
  /// **'Tastaturkürzel'**
  String get kuerzelTitel;

  /// No description provided for @kuerzelRaster.
  ///
  /// In de, this message translates to:
  /// **'Raster (Zeitleiste, Kalender, Album, Suche)'**
  String get kuerzelRaster;

  /// No description provided for @kuerzelUmschaltKlick.
  ///
  /// In de, this message translates to:
  /// **'Umschalt-Klick'**
  String get kuerzelUmschaltKlick;

  /// No description provided for @kuerzelStrg.
  ///
  /// In de, this message translates to:
  /// **'Strg'**
  String get kuerzelStrg;

  /// No description provided for @kuerzelStrgKlick.
  ///
  /// In de, this message translates to:
  /// **'{taste}-Klick'**
  String kuerzelStrgKlick(String taste);

  /// No description provided for @kuerzelUmschaltPfeil.
  ///
  /// In de, this message translates to:
  /// **'Umschalt + Pfeil'**
  String get kuerzelUmschaltPfeil;

  /// No description provided for @kuerzelBereichWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Alles bis hierher dazunehmen'**
  String get kuerzelBereichWaehlen;

  /// No description provided for @kuerzelEinzelnWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Eine einzelne Kachel umschalten'**
  String get kuerzelEinzelnWaehlen;

  /// No description provided for @kuerzelRahmenBewegen.
  ///
  /// In de, this message translates to:
  /// **'Den Rahmen durchs Raster bewegen'**
  String get kuerzelRahmenBewegen;

  /// No description provided for @kuerzelAuswahlZiehen.
  ///
  /// In de, this message translates to:
  /// **'Die Auswahl mitziehen'**
  String get kuerzelAuswahlZiehen;

  /// No description provided for @kuerzelFarbmarkeSetzen.
  ///
  /// In de, this message translates to:
  /// **'Farbmarke setzen'**
  String get kuerzelFarbmarkeSetzen;

  /// No description provided for @kuerzelAuswahlLeeren.
  ///
  /// In de, this message translates to:
  /// **'Auswahl leeren'**
  String get kuerzelAuswahlLeeren;

  /// No description provided for @kuerzelFotoOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Foto öffnen'**
  String get kuerzelFotoOeffnen;

  /// No description provided for @kuerzelWirktAuf.
  ///
  /// In de, this message translates to:
  /// **'Die Tasten wirken auf die Auswahl. Gibt es keine, wirken sie auf die Kachel, auf der der Rahmen steht.'**
  String get kuerzelWirktAuf;

  /// No description provided for @einstBeschrKuerzel.
  ///
  /// In de, this message translates to:
  /// **'Alle Tastaturkürzel auf einen Blick'**
  String get einstBeschrKuerzel;

  /// No description provided for @kuerzelNavigation.
  ///
  /// In de, this message translates to:
  /// **'Navigation'**
  String get kuerzelNavigation;

  /// No description provided for @kuerzelVollbild.
  ///
  /// In de, this message translates to:
  /// **'Vollbildansicht'**
  String get kuerzelVollbild;

  /// No description provided for @kuerzelSichtung.
  ///
  /// In de, this message translates to:
  /// **'Sichtungs-Modus (Culling)'**
  String get kuerzelSichtung;

  /// No description provided for @kuerzelBereicheWechseln.
  ///
  /// In de, this message translates to:
  /// **'Zwischen den Hauptbereichen wechseln'**
  String get kuerzelBereicheWechseln;

  /// No description provided for @kuerzelUebersichtOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Diese Übersicht öffnen'**
  String get kuerzelUebersichtOeffnen;

  /// No description provided for @kuerzelVorherigesNaechstes.
  ///
  /// In de, this message translates to:
  /// **'Vorheriges / nächstes Foto'**
  String get kuerzelVorherigesNaechstes;

  /// No description provided for @kuerzelLeertaste.
  ///
  /// In de, this message translates to:
  /// **'Leertaste'**
  String get kuerzelLeertaste;

  /// No description provided for @kuerzelNaechstesFoto.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Foto'**
  String get kuerzelNaechstesFoto;

  /// No description provided for @kuerzelUmschaltZiffer.
  ///
  /// In de, this message translates to:
  /// **'Umschalt + 0 – 9'**
  String get kuerzelUmschaltZiffer;

  /// No description provided for @kuerzelBewertenUndWeiter.
  ///
  /// In de, this message translates to:
  /// **'Bewerten und zum nächsten Foto'**
  String get kuerzelBewertenUndWeiter;

  /// No description provided for @kuerzelBewertungSetzen.
  ///
  /// In de, this message translates to:
  /// **'Sternebewertung setzen'**
  String get kuerzelBewertungSetzen;

  /// No description provided for @kuerzelFavoritUmschalten.
  ///
  /// In de, this message translates to:
  /// **'Favorit umschalten'**
  String get kuerzelFavoritUmschalten;

  /// No description provided for @kuerzelPapierkorbMitBestaetigung.
  ///
  /// In de, this message translates to:
  /// **'In den Papierkorb verschieben (mit Bestätigung)'**
  String get kuerzelPapierkorbMitBestaetigung;

  /// No description provided for @kuerzelSofortAblehnen.
  ///
  /// In de, this message translates to:
  /// **'Sofort ablehnen und weiter (ohne Bestätigung)'**
  String get kuerzelSofortAblehnen;

  /// No description provided for @kuerzelWeiterNachBewertung.
  ///
  /// In de, this message translates to:
  /// **'Mit „Nach dem Bewerten weiter“ in der Leiste: bewerten und weiter, auch ohne Umschalt'**
  String get kuerzelWeiterNachBewertung;

  /// No description provided for @kuerzelZoomWischen.
  ///
  /// In de, this message translates to:
  /// **'{taste} + Wischen'**
  String kuerzelZoomWischen(String taste);

  /// No description provided for @kuerzelZoomImBild.
  ///
  /// In de, this message translates to:
  /// **'Ins Bild hinein- und herauszoomen (auch mit einer Magic Mouse)'**
  String get kuerzelZoomImBild;

  /// No description provided for @kuerzelDrittelRaster.
  ///
  /// In de, this message translates to:
  /// **'Drittel-Raster ein- oder ausblenden'**
  String get kuerzelDrittelRaster;

  /// No description provided for @kuerzelFokusPeaking.
  ///
  /// In de, this message translates to:
  /// **'Fokus-Peaking ein- oder ausschalten'**
  String get kuerzelFokusPeaking;

  /// No description provided for @timelineLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Fotos in der Bibliothek.'**
  String get timelineLeer;

  /// No description provided for @timelineJahre.
  ///
  /// In de, this message translates to:
  /// **'Jahre'**
  String get timelineJahre;

  /// No description provided for @timelineDetails.
  ///
  /// In de, this message translates to:
  /// **'Details'**
  String get timelineDetails;

  /// No description provided for @loeschenTitel.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Foto löschen?} other{{anzahl} Fotos löschen?}}'**
  String loeschenTitel(int anzahl);

  /// No description provided for @loeschenHinweis.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Wird in den Papierkorb verschoben.} other{Diese Fotos werden in den Papierkorb verschoben.}}'**
  String loeschenHinweis(int anzahl);

  /// No description provided for @albumNeu.
  ///
  /// In de, this message translates to:
  /// **'Neues Album'**
  String get albumNeu;

  /// No description provided for @albumName.
  ///
  /// In de, this message translates to:
  /// **'Albumname'**
  String get albumName;

  /// No description provided for @albenLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Alben vorhanden.'**
  String get albenLeer;

  /// No description provided for @albenIntelligente.
  ///
  /// In de, this message translates to:
  /// **'Intelligente Alben'**
  String get albenIntelligente;

  /// No description provided for @albenGewoehnliche.
  ///
  /// In de, this message translates to:
  /// **'Alben'**
  String get albenGewoehnliche;

  /// No description provided for @albenOrdnerNeu.
  ///
  /// In de, this message translates to:
  /// **'Neuer Ordner'**
  String get albenOrdnerNeu;

  /// No description provided for @albenOrdnerName.
  ///
  /// In de, this message translates to:
  /// **'Name des Ordners'**
  String get albenOrdnerName;

  /// No description provided for @albenOrdnerUmbenennen.
  ///
  /// In de, this message translates to:
  /// **'Ordner umbenennen'**
  String get albenOrdnerUmbenennen;

  /// No description provided for @albenOrdnerAufloesen.
  ///
  /// In de, this message translates to:
  /// **'Ordner auflösen'**
  String get albenOrdnerAufloesen;

  /// No description provided for @albenOrdnerAufloesenFrage.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ auflösen? Die Alben darin bleiben erhalten und stehen danach oben.'**
  String albenOrdnerAufloesenFrage(String name);

  /// No description provided for @albenOrdnerAufgeloest.
  ///
  /// In de, this message translates to:
  /// **'Ordner „{name}“ aufgelöst'**
  String albenOrdnerAufgeloest(String name);

  /// No description provided for @albenOrdnerNachOben.
  ///
  /// In de, this message translates to:
  /// **'Nach oben'**
  String get albenOrdnerNachOben;

  /// No description provided for @albenOrdnerNachUnten.
  ///
  /// In de, this message translates to:
  /// **'Nach unten'**
  String get albenOrdnerNachUnten;

  /// No description provided for @albenOrdnerLeer.
  ///
  /// In de, this message translates to:
  /// **'Leer – Alben hierher ziehen.'**
  String get albenOrdnerLeer;

  /// No description provided for @albumInOrdner.
  ///
  /// In de, this message translates to:
  /// **'In Ordner verschieben'**
  String get albumInOrdner;

  /// No description provided for @albumOhneOrdner.
  ///
  /// In de, this message translates to:
  /// **'Ohne Ordner'**
  String get albumOhneOrdner;

  /// No description provided for @albumVerschoben.
  ///
  /// In de, this message translates to:
  /// **'„{album}“ verschoben'**
  String albumVerschoben(String album);

  /// No description provided for @albumLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Album löschen'**
  String get albumLoeschen;

  /// No description provided for @albumLoeschenFrage.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ löschen? Die Fotos bleiben in der Bibliothek, nur das Album verschwindet.'**
  String albumLoeschenFrage(String name);

  /// No description provided for @albumLoeschenFrageGeteilt.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ löschen? Die Fotos bleiben in der Bibliothek, nur das Album verschwindet – auch bei den Konten, mit denen es geteilt ist.'**
  String albumLoeschenFrageGeteilt(String name);

  /// No description provided for @albumIntelligentLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Intelligentes Album löschen'**
  String get albumIntelligentLoeschen;

  /// No description provided for @albumIntelligentLoeschenFrage.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ entfernen? Die Aufnahmen bleiben, nur die gespeicherte Suche verschwindet.'**
  String albumIntelligentLoeschenFrage(String name);

  /// No description provided for @albenIntelligentWoher.
  ///
  /// In de, this message translates to:
  /// **'Ein intelligentes Album ist eine gespeicherte Suche: Es sammelt keine Aufnahmen ein, sondern zeigt jedes Mal neu, was gerade passt. Angelegt wird es in der Suche über das Lesezeichen neben dem Suchfeld.'**
  String get albenIntelligentWoher;

  /// No description provided for @erkundenPersonen.
  ///
  /// In de, this message translates to:
  /// **'Personen'**
  String get erkundenPersonen;

  /// No description provided for @erkundenOrte.
  ///
  /// In de, this message translates to:
  /// **'Orte'**
  String get erkundenOrte;

  /// No description provided for @erkundenLetzteAlben.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt hinzugefügte Alben'**
  String get erkundenLetzteAlben;

  /// No description provided for @erkundenLetzteFotos.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt hinzugefügte Fotos'**
  String get erkundenLetzteFotos;

  /// No description provided for @erkundenZuletztAngesehen.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt angesehen'**
  String get erkundenZuletztAngesehen;

  /// No description provided for @erkundenZuletztBearbeitet.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt bearbeitet'**
  String get erkundenZuletztBearbeitet;

  /// No description provided for @erkundenZuletztGeteilt.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt geteilt'**
  String get erkundenZuletztGeteilt;

  /// No description provided for @zuletztTitel.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt'**
  String get zuletztTitel;

  /// No description provided for @zuletztAngesehen.
  ///
  /// In de, this message translates to:
  /// **'Angesehen'**
  String get zuletztAngesehen;

  /// No description provided for @zuletztBearbeitet.
  ///
  /// In de, this message translates to:
  /// **'Bearbeitet'**
  String get zuletztBearbeitet;

  /// No description provided for @zuletztGeteilt.
  ///
  /// In de, this message translates to:
  /// **'Geteilt'**
  String get zuletztGeteilt;

  /// No description provided for @zuletztLeerAngesehen.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts angesehen. Ein Foto zählt, sobald es zwei Sekunden im Vollbild stand.'**
  String get zuletztLeerAngesehen;

  /// No description provided for @zuletztLeerBearbeitet.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts bearbeitet.'**
  String get zuletztLeerBearbeitet;

  /// No description provided for @zuletztLeerGeteilt.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts geteilt oder exportiert.'**
  String get zuletztLeerGeteilt;

  /// No description provided for @zuletztAus.
  ///
  /// In de, this message translates to:
  /// **'Der Verlauf ist ausgeschaltet.'**
  String get zuletztAus;

  /// No description provided for @zuletztVerlaufFuehren.
  ///
  /// In de, this message translates to:
  /// **'Verlauf führen'**
  String get zuletztVerlaufFuehren;

  /// No description provided for @zuletztVerlaufHinweis.
  ///
  /// In de, this message translates to:
  /// **'Was du ansiehst, teilst und exportierst, merkt sich nur dieser Rechner. Gesperrte Fotos stehen nie darin. „Zuletzt bearbeitet“ kommt aus der Bibliothek und bleibt auch ausgeschaltet.'**
  String get zuletztVerlaufHinweis;

  /// No description provided for @zuletztVerlaufLeeren.
  ///
  /// In de, this message translates to:
  /// **'Verlauf leeren'**
  String get zuletztVerlaufLeeren;

  /// No description provided for @zuletztVerlaufLeerenFrage.
  ///
  /// In de, this message translates to:
  /// **'Verlauf leeren?'**
  String get zuletztVerlaufLeerenFrage;

  /// No description provided for @zuletztVerlaufLeerenText.
  ///
  /// In de, this message translates to:
  /// **'„Zuletzt angesehen“ und „Zuletzt geteilt“ werden auf diesem Rechner geleert. Die Fotos, Links und Albumteilungen bleiben.'**
  String get zuletztVerlaufLeerenText;

  /// No description provided for @erkundenErinnerungen.
  ///
  /// In de, this message translates to:
  /// **'Erinnerungen'**
  String get erkundenErinnerungen;

  /// No description provided for @ohneOrtLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Fotos mit bekanntem Ort.'**
  String get ohneOrtLeer;

  /// No description provided for @karteTitel.
  ///
  /// In de, this message translates to:
  /// **'Karte'**
  String get karteTitel;

  /// No description provided for @karteAnsicht.
  ///
  /// In de, this message translates to:
  /// **'Kartenansicht'**
  String get karteAnsicht;

  /// No description provided for @karteTexturNachweis.
  ///
  /// In de, this message translates to:
  /// **'Erd-/Sternentextur: Solar System Scope (CC BY 4.0)'**
  String get karteTexturNachweis;

  /// No description provided for @karteLuftbildNachweis.
  ///
  /// In de, this message translates to:
  /// **'Luftbild: {nennung}'**
  String karteLuftbildNachweis(String nennung);

  /// No description provided for @karteGlobusLuftbildHinweis.
  ///
  /// In de, this message translates to:
  /// **'Der Globus zeigt hier Luftbilder. Straßen und Ortsnamen stehen in der Karte – tippe auf einen Pin, um an dieser Stelle zu wechseln.'**
  String get karteGlobusLuftbildHinweis;

  /// No description provided for @kalenderLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Fotos für eine Jahresübersicht.'**
  String get kalenderLeer;

  /// No description provided for @kalenderJahrLeer.
  ///
  /// In de, this message translates to:
  /// **'Keine Fotos in diesem Jahr.'**
  String get kalenderJahrLeer;

  /// No description provided for @kalenderAnzahlFotos.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{{anzahl} Foto/Video} other{{anzahl} Fotos/Videos}}'**
  String kalenderAnzahlFotos(int anzahl);

  /// No description provided for @sucheSpeichernTitel.
  ///
  /// In de, this message translates to:
  /// **'Suche speichern'**
  String get sucheSpeichernTitel;

  /// No description provided for @sucheModellFehlt.
  ///
  /// In de, this message translates to:
  /// **'Für die Kontext-Suche fehlt das Bildsuche-Modell. Es lässt sich in den Einstellungen unter „KI-Modelle“ laden.'**
  String get sucheModellFehlt;

  /// No description provided for @sucheModellLaedt.
  ///
  /// In de, this message translates to:
  /// **'Modell für die Bildsuche wird geladen …'**
  String get sucheModellLaedt;

  /// No description provided for @sucheOhneEmbeddings.
  ///
  /// In de, this message translates to:
  /// **'Noch ist kein Foto für die KI-Bildsuche ausgewertet. Der Durchgang steht unter Werkzeuge → Aufgaben („CLIP-Embeddings“).'**
  String get sucheOhneEmbeddings;

  /// No description provided for @sucheOhneTexterkennung.
  ///
  /// In de, this message translates to:
  /// **'Noch ist auf keinem Foto Text erkannt worden. Der Durchgang steht unter Werkzeuge → Aufgaben („Text erkennen (OCR)“).'**
  String get sucheOhneTexterkennung;

  /// No description provided for @sucheModellUnbrauchbar.
  ///
  /// In de, this message translates to:
  /// **'Das Modell {datei} liegt zwar auf der Platte, lässt sich aber nicht öffnen. Lade es unter Einstellungen → KI-Modelle neu – die Suche und die KI-Schlagwörter brauchen es.'**
  String sucheModellUnbrauchbar(String datei);

  /// No description provided for @sucheFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Suche fehlgeschlagen: {fehler}'**
  String sucheFehlgeschlagen(String fehler);

  /// No description provided for @suchePlatzhalterKontext.
  ///
  /// In de, this message translates to:
  /// **'z.B. „Sonnenuntergang am Meer“, „Hund im Schnee“ …'**
  String get suchePlatzhalterKontext;

  /// No description provided for @suchePlatzhalterDateiname.
  ///
  /// In de, this message translates to:
  /// **'Dateiname …'**
  String get suchePlatzhalterDateiname;

  /// No description provided for @suchePlatzhalterBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung …'**
  String get suchePlatzhalterBeschreibung;

  /// No description provided for @suchePlatzhalterText.
  ///
  /// In de, this message translates to:
  /// **'Text im Foto …'**
  String get suchePlatzhalterText;

  /// No description provided for @suchePlatzhalterBildunterschrift.
  ///
  /// In de, this message translates to:
  /// **'z.B. „dog“, „sunset“ …'**
  String get suchePlatzhalterBildunterschrift;

  /// No description provided for @werkzStaubText.
  ///
  /// In de, this message translates to:
  /// **'Untersucht eine Stichprobe der Aufnahmen einer Kamera darauf, ob an immer derselben Stelle ein dunkler Fleck sitzt.'**
  String get werkzStaubText;

  /// No description provided for @staubTitel.
  ///
  /// In de, this message translates to:
  /// **'Sensorstaub suchen'**
  String get staubTitel;

  /// No description provided for @staubErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Sensorstaub sitzt bei jeder Aufnahme derselben Kamera an derselben Stelle. Genau daran ist er zu erkennen: Die App untersucht eine über den ganzen Zeitraum verteilte Stichprobe und meldet nur, was immer wieder an derselben Stelle auftaucht. Ein einzelnes dunkles Pünktchen kann alles sein.'**
  String get staubErklaerung;

  /// No description provided for @staubKeineKameras.
  ///
  /// In de, this message translates to:
  /// **'In dieser Bibliothek ist keine Kamera vermerkt.'**
  String get staubKeineKameras;

  /// No description provided for @staubSuchen.
  ///
  /// In de, this message translates to:
  /// **'Suchen'**
  String get staubSuchen;

  /// No description provided for @staubFortschritt.
  ///
  /// In de, this message translates to:
  /// **'{erledigt} von {gesamt} Aufnahmen untersucht'**
  String staubFortschritt(int erledigt, int gesamt);

  /// No description provided for @staubNichtsGefunden.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Auf der untersuchten Aufnahme wurde kein Sensorstaub gefunden.} other{Auf {anzahl} untersuchten Aufnahmen wurde kein Sensorstaub gefunden.}}'**
  String staubNichtsGefunden(int anzahl);

  /// No description provided for @staubGefunden.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Stelle, die immer wieder auftaucht} other{{anzahl} Stellen, die immer wieder auftauchen}}'**
  String staubGefunden(int anzahl);

  /// No description provided for @staubAufWievielen.
  ///
  /// In de, this message translates to:
  /// **'auf {treffer} von {gesamt} untersuchten Aufnahmen'**
  String staubAufWievielen(int treffer, int gesamt);

  /// No description provided for @staubUebersprungen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} von {gesamt} Aufnahmen liessen sich nicht lesen und wurden übersprungen.'**
  String staubUebersprungen(int anzahl, int gesamt);

  /// No description provided for @staubImEditorOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Eine betroffene Aufnahme im Bildeditor öffnen'**
  String get staubImEditorOeffnen;

  /// No description provided for @allgKamera.
  ///
  /// In de, this message translates to:
  /// **'Kamera'**
  String get allgKamera;

  /// No description provided for @sucheSatzVerwerfen.
  ///
  /// In de, this message translates to:
  /// **'Deutung zurücknehmen und wörtlich suchen'**
  String get sucheSatzVerwerfen;

  /// No description provided for @sucheOptionen.
  ///
  /// In de, this message translates to:
  /// **'Suchoptionen'**
  String get sucheOptionen;

  /// No description provided for @sucheAusloesen.
  ///
  /// In de, this message translates to:
  /// **'Suchen'**
  String get sucheAusloesen;

  /// No description provided for @sucheAnleitung.
  ///
  /// In de, this message translates to:
  /// **'Gib einen Suchbegriff ein oder wähle Suchoptionen.'**
  String get sucheAnleitung;

  /// No description provided for @sucheKeineTreffer.
  ///
  /// In de, this message translates to:
  /// **'Keine Treffer.'**
  String get sucheKeineTreffer;

  /// No description provided for @viewerInfo.
  ///
  /// In de, this message translates to:
  /// **'Info'**
  String get viewerInfo;

  /// No description provided for @viewerTeilen.
  ///
  /// In de, this message translates to:
  /// **'Teilen'**
  String get viewerTeilen;

  /// No description provided for @viewerExportieren.
  ///
  /// In de, this message translates to:
  /// **'Exportieren'**
  String get viewerExportieren;

  /// No description provided for @viewerEntwickeln.
  ///
  /// In de, this message translates to:
  /// **'Entwickeln'**
  String get viewerEntwickeln;

  /// No description provided for @viewerBearbeiten.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get viewerBearbeiten;

  /// No description provided for @viewerZuschneiden.
  ///
  /// In de, this message translates to:
  /// **'Video bearbeiten'**
  String get viewerZuschneiden;

  /// No description provided for @viewerDiaschauStarten.
  ///
  /// In de, this message translates to:
  /// **'Diaschau starten'**
  String get viewerDiaschauStarten;

  /// No description provided for @viewerDiaschauStoppen.
  ///
  /// In de, this message translates to:
  /// **'Diaschau stoppen'**
  String get viewerDiaschauStoppen;

  /// No description provided for @viewerFavoritSetzen.
  ///
  /// In de, this message translates to:
  /// **'Als Favorit markieren (F)'**
  String get viewerFavoritSetzen;

  /// No description provided for @viewerFavoritEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Favorit entfernen (F)'**
  String get viewerFavoritEntfernen;

  /// No description provided for @viewerInGesperrtenOrdner.
  ///
  /// In de, this message translates to:
  /// **'In gesperrten Ordner verschieben (verschlüsselt)'**
  String get viewerInGesperrtenOrdner;

  /// No description provided for @viewerInPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'In den Papierkorb verschieben (⌫)'**
  String get viewerInPapierkorb;

  /// No description provided for @viewerVorherigesFoto.
  ///
  /// In de, this message translates to:
  /// **'Vorheriges Foto'**
  String get viewerVorherigesFoto;

  /// No description provided for @viewerNaechstesFoto.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Foto'**
  String get viewerNaechstesFoto;

  /// No description provided for @viewerInTimelineZeigen.
  ///
  /// In de, this message translates to:
  /// **'Foto in der Timeline anzeigen'**
  String get viewerInTimelineZeigen;

  /// No description provided for @viewerAehnlicheZeigen.
  ///
  /// In de, this message translates to:
  /// **'Ähnliche Bilder anzeigen'**
  String get viewerAehnlicheZeigen;

  /// No description provided for @viewerMetadatenBearbeiten.
  ///
  /// In de, this message translates to:
  /// **'Metadaten bearbeiten'**
  String get viewerMetadatenBearbeiten;

  /// No description provided for @viewerGesichterBearbeiten.
  ///
  /// In de, this message translates to:
  /// **'Gesichter bearbeiten'**
  String get viewerGesichterBearbeiten;

  /// No description provided for @viewerGesichterZeigen.
  ///
  /// In de, this message translates to:
  /// **'Gesichter zeigen'**
  String get viewerGesichterZeigen;

  /// No description provided for @viewerGesichterVerbergen.
  ///
  /// In de, this message translates to:
  /// **'Gesichter verbergen'**
  String get viewerGesichterVerbergen;

  /// No description provided for @viewerKeineGesichter.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Foto ist kein Gesicht erkannt.'**
  String get viewerKeineGesichter;

  /// No description provided for @viewerOriginalNichtDa.
  ///
  /// In de, this message translates to:
  /// **'Das Original liegt nicht hier, und der Server ist nicht erreichbar. Zu sehen ist die Vorschau.'**
  String get viewerOriginalNichtDa;

  /// No description provided for @viewerOriginalFehler.
  ///
  /// In de, this message translates to:
  /// **'Das Original lässt sich nicht öffnen.'**
  String get viewerOriginalFehler;

  /// No description provided for @viewerGesichtBenennen.
  ///
  /// In de, this message translates to:
  /// **'Gesicht benennen'**
  String get viewerGesichtBenennen;

  /// No description provided for @viewerEntwicklungAnwenden.
  ///
  /// In de, this message translates to:
  /// **'Kopierte Entwicklung anwenden'**
  String get viewerEntwicklungAnwenden;

  /// No description provided for @viewerEntwicklungAnwendenLang.
  ///
  /// In de, this message translates to:
  /// **'Kopierte Entwicklung auf dieses Foto anwenden'**
  String get viewerEntwicklungAnwendenLang;

  /// No description provided for @viewerFokusPeaking.
  ///
  /// In de, this message translates to:
  /// **'Fokus-Peaking: scharfe Kanten hervorheben (P)'**
  String get viewerFokusPeaking;

  /// No description provided for @viewerGesichtUnscharf.
  ///
  /// In de, this message translates to:
  /// **'Auch das schärfste Gesicht ist unscharf'**
  String get viewerGesichtUnscharf;

  /// No description provided for @viewerTextZeigen.
  ///
  /// In de, this message translates to:
  /// **'Erkannten Text hervorheben'**
  String get viewerTextZeigen;

  /// No description provided for @viewerTextVerbergen.
  ///
  /// In de, this message translates to:
  /// **'Texthervorhebung ausblenden'**
  String get viewerTextVerbergen;

  /// No description provided for @viewerKeinText.
  ///
  /// In de, this message translates to:
  /// **'In diesem Foto wurde kein Text erkannt.'**
  String get viewerKeinText;

  /// No description provided for @viewerTextNochNicht.
  ///
  /// In de, this message translates to:
  /// **'Für dieses Foto sind noch keine Textstellen gespeichert – ein Lauf der Texterkennung holt sie nach.'**
  String get viewerTextNochNicht;

  /// No description provided for @viewerZeileKopiert.
  ///
  /// In de, this message translates to:
  /// **'„{text}“ kopiert'**
  String viewerZeileKopiert(String text);

  /// No description provided for @viewerFlachesSchwenken.
  ///
  /// In de, this message translates to:
  /// **'Flaches Schwenken statt 3D-Kugel'**
  String get viewerFlachesSchwenken;

  /// No description provided for @viewerFlacheVorschau.
  ///
  /// In de, this message translates to:
  /// **'Flache Vorschau statt 360°-Ansicht'**
  String get viewerFlacheVorschau;

  /// No description provided for @viewerExportZielordner.
  ///
  /// In de, this message translates to:
  /// **'Zielordner zum Exportieren wählen'**
  String get viewerExportZielordner;

  /// No description provided for @viewerExportiert.
  ///
  /// In de, this message translates to:
  /// **'Exportiert: {dateien}'**
  String viewerExportiert(String dateien);

  /// No description provided for @viewerExportFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Export fehlgeschlagen: {fehler}'**
  String viewerExportFehlgeschlagen(String fehler);

  /// No description provided for @viewerTeilenFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Teilen fehlgeschlagen: {fehler}'**
  String viewerTeilenFehlgeschlagen(String fehler);

  /// No description provided for @personenTab.
  ///
  /// In de, this message translates to:
  /// **'Personen'**
  String get personenTab;

  /// No description provided for @personenUnbenannteTab.
  ///
  /// In de, this message translates to:
  /// **'Unbenannte Gesichter'**
  String get personenUnbenannteTab;

  /// No description provided for @personenLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Personen angelegt. Wechsle zum Tab „Unbenannte Gesichter“, wähle ein paar Gesichter aus und ordne sie einer neuen Person zu.'**
  String get personenLeer;

  /// No description provided for @tiereTab.
  ///
  /// In de, this message translates to:
  /// **'Tiere'**
  String get tiereTab;

  /// No description provided for @tiereLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Tiere gefunden. Gesucht wird nach Hunden, Katzen und Pferden.'**
  String get tiereLeer;

  /// No description provided for @tiereOhneModell.
  ///
  /// In de, this message translates to:
  /// **'Ohne das Modell „Tiere erkennen“ findet Photo Vault keine Tiere. Es lässt sich unter Einstellungen › KI-Modelle laden.'**
  String get tiereOhneModell;

  /// No description provided for @tiereAmServer.
  ///
  /// In de, this message translates to:
  /// **'Der Server sucht nach Tieren; was er findet, kommt mit dem Abgleich.'**
  String get tiereAmServer;

  /// No description provided for @tiereOffen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto ist} other{{anzahl} Fotos sind}} noch nicht nach Tieren durchsucht.'**
  String tiereOffen(int anzahl);

  /// No description provided for @tiereJetztSuchen.
  ///
  /// In de, this message translates to:
  /// **'Jetzt suchen'**
  String get tiereJetztSuchen;

  /// No description provided for @tiereSucheTitel.
  ///
  /// In de, this message translates to:
  /// **'Nach Tieren suchen'**
  String get tiereSucheTitel;

  /// No description provided for @tiereNichtsZuSuchen.
  ///
  /// In de, this message translates to:
  /// **'Alle Fotos sind schon nach Tieren durchsucht.'**
  String get tiereNichtsZuSuchen;

  /// No description provided for @tiereBenannt.
  ///
  /// In de, this message translates to:
  /// **'Benannte Tiere'**
  String get tiereBenannt;

  /// No description provided for @tiereFotos.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}}'**
  String tiereFotos(int anzahl);

  /// No description provided for @tiereIstEs.
  ///
  /// In de, this message translates to:
  /// **'Ist das {name}?'**
  String tiereIstEs(String name);

  /// No description provided for @tiereDasIst.
  ///
  /// In de, this message translates to:
  /// **'Das ist {name}'**
  String tiereDasIst(String name);

  /// No description provided for @tiereAlleBestaetigen.
  ///
  /// In de, this message translates to:
  /// **'Alle bestätigen'**
  String get tiereAlleBestaetigen;

  /// No description provided for @tiereGruppen.
  ///
  /// In de, this message translates to:
  /// **'Ähnliche ohne Namen'**
  String get tiereGruppen;

  /// No description provided for @tiereEinzelne.
  ///
  /// In de, this message translates to:
  /// **'Weitere ohne Namen'**
  String get tiereEinzelne;

  /// No description provided for @tiereWeitere.
  ///
  /// In de, this message translates to:
  /// **'… und {anzahl} weitere'**
  String tiereWeitere(int anzahl);

  /// No description provided for @tiereBenennen.
  ///
  /// In de, this message translates to:
  /// **'Benennen …'**
  String get tiereBenennen;

  /// No description provided for @tiereBeiseitelegen.
  ///
  /// In de, this message translates to:
  /// **'Beiseitelegen'**
  String get tiereBeiseitelegen;

  /// No description provided for @tiereBeiseitegelegt.
  ///
  /// In de, this message translates to:
  /// **'Beiseitegelegt ({anzahl})'**
  String tiereBeiseitegelegt(int anzahl);

  /// No description provided for @tiereZurueckholen.
  ///
  /// In de, this message translates to:
  /// **'Zurückholen'**
  String get tiereZurueckholen;

  /// No description provided for @tiereFotoOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Foto öffnen'**
  String get tiereFotoOeffnen;

  /// No description provided for @tiereWerIstDas.
  ///
  /// In de, this message translates to:
  /// **'Wer ist das?'**
  String get tiereWerIstDas;

  /// No description provided for @tiereNeuerName.
  ///
  /// In de, this message translates to:
  /// **'Oder ein neues Tier: Name'**
  String get tiereNeuerName;

  /// No description provided for @tiereUmbenennen.
  ///
  /// In de, this message translates to:
  /// **'Umbenennen …'**
  String get tiereUmbenennen;

  /// No description provided for @tiereZusammenfuehrenMit.
  ///
  /// In de, this message translates to:
  /// **'Ist dasselbe Tier wie …'**
  String get tiereZusammenfuehrenMit;

  /// No description provided for @tiereLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Tier löschen'**
  String get tiereLoeschen;

  /// No description provided for @tiereLoeschenText.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ löschen? Die Fotos bleiben; das Tier steht darauf danach wieder ohne Namen.'**
  String tiereLoeschenText(String name);

  /// No description provided for @personenLangeDruecken.
  ///
  /// In de, this message translates to:
  /// **'lange drücken: zusammenführen'**
  String get personenLangeDruecken;

  /// No description provided for @personenKeineUnbenannten.
  ///
  /// In de, this message translates to:
  /// **'Keine unbenannten Gesichter (mehr). Neue erscheinen hier automatisch, sobald du weitere Fotos importierst oder erneut nach Gesichtern suchst. Einzelne kannst du auch selbst markieren: Foto öffnen, Rechtsklick → „Gesichter bearbeiten“ → „Gesicht nachtragen – Rahmen aufziehen“.'**
  String get personenKeineUnbenannten;

  /// No description provided for @personenOhneGesichtsmodell.
  ///
  /// In de, this message translates to:
  /// **'Ohne ein Modell für die Gesichtserkennung findet Photo Vault keine Gesichter.'**
  String get personenOhneGesichtsmodell;

  /// No description provided for @personenNochNichtDurchsucht.
  ///
  /// In de, this message translates to:
  /// **'{offen, plural, =1{Eine Aufnahme ist noch nicht nach Gesichtern durchsucht.} other{{offen} Aufnahmen sind noch nicht nach Gesichtern durchsucht.}} Solange das aussteht, kann hier nichts stehen.'**
  String personenNochNichtDurchsucht(int offen);

  /// No description provided for @personenJetztSuchen.
  ///
  /// In de, this message translates to:
  /// **'Jetzt nach Gesichtern suchen'**
  String get personenJetztSuchen;

  /// No description provided for @personenSucheLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Die Gesichtssuche läuft gerade. Die ersten Funde erscheinen hier, sobald sie durch ist.'**
  String get personenSucheLaeuft;

  /// No description provided for @personenSchwellenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ähnlichkeitsschwelle einstellbar unter Werkzeuge → Gesichtserkennung.'**
  String get personenSchwellenHinweis;

  /// No description provided for @personenDoppelklickHinweis.
  ///
  /// In de, this message translates to:
  /// **'Doppelklick auf ein Gesicht öffnet das ganze Foto zur Kontrolle.'**
  String get personenDoppelklickHinweis;

  /// No description provided for @personenAutomatischGruppieren.
  ///
  /// In de, this message translates to:
  /// **'Automatisch gruppieren'**
  String get personenAutomatischGruppieren;

  /// No description provided for @personenAehnlicheAuswaehlen.
  ///
  /// In de, this message translates to:
  /// **'Ähnliche mit auswählen'**
  String get personenAehnlicheAuswaehlen;

  /// No description provided for @personenAehnlicheAbwaehlen.
  ///
  /// In de, this message translates to:
  /// **'Ähnliche abwählen'**
  String get personenAehnlicheAbwaehlen;

  /// No description provided for @personenZuordnen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Gesicht zuordnen} other{{anzahl} Gesichter zuordnen}}'**
  String personenZuordnen(int anzahl);

  /// No description provided for @personenModellFehlt.
  ///
  /// In de, this message translates to:
  /// **'Für die Ähnlichkeitssuche wird das SFace-Modell benötigt (siehe Einstellungen → Modelle).'**
  String get personenModellFehlt;

  /// No description provided for @personenKeineAehnlichen.
  ///
  /// In de, this message translates to:
  /// **'Keine ähnlichen Gesichter über der Schwelle {schwelle} gefunden.'**
  String personenKeineAehnlichen(String schwelle);

  /// No description provided for @personenZuWenigeFuerClustering.
  ///
  /// In de, this message translates to:
  /// **'Nicht genug unbenannte Gesichter mit Embedding für ein Clustering.'**
  String get personenZuWenigeFuerClustering;

  /// No description provided for @personenKeineGruppen.
  ///
  /// In de, this message translates to:
  /// **'Keine ähnlichen Gruppen gefunden.'**
  String get personenKeineGruppen;

  /// No description provided for @personenDauertTitel.
  ///
  /// In de, this message translates to:
  /// **'Das kann etwas dauern'**
  String get personenDauertTitel;

  /// No description provided for @personenDauertText.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} unbenannte Gesichter gefunden. Die automatische Gruppierung vergleicht jedes mit jedem und kann bei so vielen Gesichtern einige Zeit dauern (die App bleibt währenddessen bedienbar). Trotzdem starten?'**
  String personenDauertText(int anzahl);

  /// No description provided for @personenZusammenfuehrenMit.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ zusammenführen mit …'**
  String personenZusammenfuehrenMit(String name);

  /// No description provided for @personenZusammenfuehrenTitel.
  ///
  /// In de, this message translates to:
  /// **'Zusammenführen bestätigen'**
  String get personenZusammenfuehrenTitel;

  /// No description provided for @personenZusammenfuehrenText.
  ///
  /// In de, this message translates to:
  /// **'Alle Fotos von „{quelle}“ werden „{ziel}“ zugeordnet. „{quelle}“ wird danach gelöscht. Das lässt sich nicht rückgängig machen.'**
  String personenZusammenfuehrenText(String quelle, String ziel);

  /// No description provided for @personenZusammenfuehren.
  ///
  /// In de, this message translates to:
  /// **'Zusammenführen'**
  String get personenZusammenfuehren;

  /// No description provided for @spracheTitel.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get spracheTitel;

  /// No description provided for @spracheSystem.
  ///
  /// In de, this message translates to:
  /// **'Systemsprache'**
  String get spracheSystem;

  /// No description provided for @spracheDeutsch.
  ///
  /// In de, this message translates to:
  /// **'Deutsch'**
  String get spracheDeutsch;

  /// No description provided for @spracheEnglisch.
  ///
  /// In de, this message translates to:
  /// **'English'**
  String get spracheEnglisch;

  /// No description provided for @spracheHinweis.
  ///
  /// In de, this message translates to:
  /// **'Betrifft nur die Oberfläche. Deine Alben, Schlagwörter und Personennamen bleiben, wie sie sind.'**
  String get spracheHinweis;

  /// No description provided for @spracheVokabularTitel.
  ///
  /// In de, this message translates to:
  /// **'Schlagwort-Vokabular mitübersetzen?'**
  String get spracheVokabularTitel;

  /// No description provided for @spracheVokabularText.
  ///
  /// In de, this message translates to:
  /// **'{bekannt} der {gesamt} Begriffe im Vokabular stammen aus der mitgelieferten Startbestückung und lassen sich zuverlässig übersetzen. Bereits vergebene Schlagwörter wandern mit, es geht nichts verloren.'**
  String spracheVokabularText(int bekannt, int gesamt);

  /// No description provided for @spracheVokabularSelbstAngelegt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{} =1{Ein selbst hinzugefügter Begriff bleibt unverändert.} other{{anzahl} selbst hinzugefügte Begriffe bleiben unverändert.}}'**
  String spracheVokabularSelbstAngelegt(int anzahl);

  /// No description provided for @spracheVokabularUebersetzen.
  ///
  /// In de, this message translates to:
  /// **'Übersetzen'**
  String get spracheVokabularUebersetzen;

  /// No description provided for @spracheVokabularBehalten.
  ///
  /// In de, this message translates to:
  /// **'Unverändert lassen'**
  String get spracheVokabularBehalten;

  /// No description provided for @spracheVokabularFertig.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Begriff übersetzt.} other{{anzahl} Begriffe übersetzt.}}'**
  String spracheVokabularFertig(int anzahl);

  /// No description provided for @erkundenKeineOrte.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Orte aufgelöst (siehe Werkzeuge → Aufgaben, „Land/Bundesland/Stadt auflösen“).'**
  String get erkundenKeineOrte;

  /// No description provided for @erkundenKeineFotos.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Fotos importiert.'**
  String get erkundenKeineFotos;

  /// No description provided for @karteKeineOrteLang.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Fotos mit bekanntem Ort.\n\nDer Ort wird beim Import automatisch aus den GPS-Daten eines Fotos übernommen (falls vorhanden) oder lässt sich in der Info-Ansicht eines Fotos/Videos (Vollbildvorschau → ⓘ) manuell festlegen.'**
  String get karteKeineOrteLang;

  /// No description provided for @einstOrdnerNichtGeoeffnet.
  ///
  /// In de, this message translates to:
  /// **'Ordner konnte nicht geöffnet werden: {pfad}'**
  String einstOrdnerNichtGeoeffnet(String pfad);

  /// No description provided for @einstBibWechselnTitel.
  ///
  /// In de, this message translates to:
  /// **'Zu „{name}“ wechseln?'**
  String einstBibWechselnTitel(String name);

  /// No description provided for @einstBibWechselnText.
  ///
  /// In de, this message translates to:
  /// **'Die App wird danach geschlossen und öffnet beim nächsten Start die gewählte Bibliothek.\n\nEs werden keine Fotos verschoben oder gelöscht – beide Bibliotheken bleiben unverändert an ihrem Ort.'**
  String get einstBibWechselnText;

  /// No description provided for @einstBibGewechselt.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek wurde gewechselt. Es wurden keine Daten verschoben. Die App wird jetzt geschlossen – bitte danach manuell neu öffnen.'**
  String get einstBibGewechselt;

  /// No description provided for @einstBibHinzufuegenAuswahl.
  ///
  /// In de, this message translates to:
  /// **'Ordner einer bestehenden Bibliothek wählen – oder einen leeren Ordner für eine neue. Es wird nichts verschoben.'**
  String get einstBibHinzufuegenAuswahl;

  /// No description provided for @einstBibBestehendHinzugefuegt.
  ///
  /// In de, this message translates to:
  /// **'Bestehende Bibliothek hinzugefügt.'**
  String get einstBibBestehendHinzugefuegt;

  /// No description provided for @einstBibLeerHinzugefuegt.
  ///
  /// In de, this message translates to:
  /// **'Leerer Ordner hinzugefügt – beim Wechseln dorthin entsteht eine neue, leere Bibliothek.'**
  String get einstBibLeerHinzugefuegt;

  /// No description provided for @einstBibEntfernenTitel.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ aus der Liste entfernen?'**
  String einstBibEntfernenTitel(String name);

  /// No description provided for @einstBibEntfernenText.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek verschwindet nur aus dieser Liste. Fotos, Datenbank und Ordner bleiben unverändert erhalten und lassen sich jederzeit wieder hinzufügen.'**
  String get einstBibEntfernenText;

  /// No description provided for @einstBibNichtEntfernbar.
  ///
  /// In de, this message translates to:
  /// **'Dieser Eintrag lässt sich nicht entfernen.'**
  String get einstBibNichtEntfernbar;

  /// No description provided for @einstBibListe.
  ///
  /// In de, this message translates to:
  /// **'Bibliotheken'**
  String get einstBibListe;

  /// No description provided for @einstBibStandard.
  ///
  /// In de, this message translates to:
  /// **'Standard'**
  String get einstBibStandard;

  /// No description provided for @einstBibHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek hinzufügen…'**
  String get einstBibHinzufuegen;

  /// No description provided for @einstBibAusListeEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Aus der Liste entfernen (löscht keine Fotos)'**
  String get einstBibAusListeEntfernen;

  /// No description provided for @einstBibNichtGefunden.
  ///
  /// In de, this message translates to:
  /// **'Ordner nicht gefunden – Laufwerk eingebunden?'**
  String get einstBibNichtGefunden;

  /// No description provided for @einstBibWechselHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ein Wechsel biegt nur um, welche Bibliothek geöffnet wird – es werden keine Fotos verschoben. Zum Verlegen der aktuellen Bibliothek an einen anderen Ort dient „Speicherort ändern\" weiter unten.'**
  String get einstBibWechselHinweis;

  /// No description provided for @einstBibVorigeFassung.
  ///
  /// In de, this message translates to:
  /// **'Vorige Fassung wiederherstellen'**
  String get einstBibVorigeFassung;

  /// No description provided for @einstBibVorigeFassungStand.
  ///
  /// In de, this message translates to:
  /// **'Stand vom {datum}, bevor diese Fassung von Photo Vault die Bibliothek auf ein neues Format umgestellt hat.'**
  String einstBibVorigeFassungStand(String datum);

  /// No description provided for @einstBibVorigeFassungAktion.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellen'**
  String get einstBibVorigeFassungAktion;

  /// No description provided for @einstBibVorigeFassungTitel.
  ///
  /// In de, this message translates to:
  /// **'Vorige Fassung wiederherstellen?'**
  String get einstBibVorigeFassungTitel;

  /// No description provided for @einstBibVorigeFassungText.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek kehrt zum Stand vom {datum} zurück. Was seitdem geändert wurde, fehlt danach: neu importierte Fotos, Alben, Bewertungen, Schlagwörter, Personen und Bearbeitungen. Die Dateien seitdem importierter Fotos bleiben im Bibliotheksordner; die Bibliotheks-Integritätsprüfung unter Werkzeuge findet sie.\n\nDer jetzige Stand wird vorher als library.vor-wiederherstellung.sqlite neben die Bibliothek gelegt. Danach schließt sich die App. Beim nächsten Start stellt diese Fassung die Bibliothek erneut auf das neue Format um. Wer mit der vorigen Fassung von Photo Vault weiterarbeiten will, installiert sie vor dem nächsten Start.'**
  String einstBibVorigeFassungText(String datum);

  /// No description provided for @einstBibVorigeFassungLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Stelle die vorige Fassung wieder her …'**
  String get einstBibVorigeFassungLaeuft;

  /// No description provided for @einstBibVorigeFassungFertig.
  ///
  /// In de, this message translates to:
  /// **'Die vorige Fassung ist wiederhergestellt. Die App wird jetzt geschlossen – bitte danach manuell neu öffnen.'**
  String get einstBibVorigeFassungFertig;

  /// No description provided for @einstBibVorigeFassungFehler.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellen fehlgeschlagen'**
  String get einstBibVorigeFassungFehler;

  /// No description provided for @einstSpeicherortTitel.
  ///
  /// In de, this message translates to:
  /// **'Speicherort der aktiven Bibliothek'**
  String get einstSpeicherortTitel;

  /// No description provided for @einstSpeicherortWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Fotos, Videos, Thumbnails und die Datenbank werden in diesen Ordner verschoben. Bitte einen bereits vorhandenen Ordner wählen (falls nötig vorher im Finder anlegen).'**
  String get einstSpeicherortWaehlen;

  /// No description provided for @einstSpeicherortZuruecksetzenTitel.
  ///
  /// In de, this message translates to:
  /// **'Speicherort zurücksetzen?'**
  String get einstSpeicherortZuruecksetzenTitel;

  /// No description provided for @einstSpeicherortZuruecksetzenText.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek wird zurück in den Standard-App-Support-Ordner verschoben. Die App wird danach automatisch geschlossen – bitte anschließend neu öffnen.'**
  String get einstSpeicherortZuruecksetzenText;

  /// No description provided for @einstSpeicherortZuruecksetzenLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Setze Speicherort zurück …'**
  String get einstSpeicherortZuruecksetzenLaeuft;

  /// No description provided for @einstSpeicherortGeaendert.
  ///
  /// In de, this message translates to:
  /// **'Der Speicherort wurde geändert. Die App wird jetzt geschlossen – bitte danach manuell neu öffnen, damit sie die Bibliothek am neuen Ort lädt.'**
  String get einstSpeicherortGeaendert;

  /// No description provided for @einstImFinderAnzeigen.
  ///
  /// In de, this message translates to:
  /// **'Im Finder anzeigen'**
  String get einstImFinderAnzeigen;

  /// No description provided for @einstAendern.
  ///
  /// In de, this message translates to:
  /// **'Ändern…'**
  String get einstAendern;

  /// No description provided for @einstZuruecksetzen.
  ///
  /// In de, this message translates to:
  /// **'Zurücksetzen'**
  String get einstZuruecksetzen;

  /// No description provided for @einstWirdBerechnet.
  ///
  /// In de, this message translates to:
  /// **'wird berechnet …'**
  String get einstWirdBerechnet;

  /// No description provided for @einstUeberwachtTitel.
  ///
  /// In de, this message translates to:
  /// **'Überwachter Ordner'**
  String get einstUeberwachtTitel;

  /// No description provided for @einstUeberwachtKeiner.
  ///
  /// In de, this message translates to:
  /// **'Kein Ordner eingerichtet'**
  String get einstUeberwachtKeiner;

  /// No description provided for @einstUeberwachtErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Was in einem gewählten Ordner auftaucht, wird von selbst in die Bibliothek aufgenommen – alle fünf Minuten und bei jedem Start.'**
  String get einstUeberwachtErklaerung;

  /// No description provided for @einstUeberwachtAktiv.
  ///
  /// In de, this message translates to:
  /// **'Wird alle fünf Minuten geprüft. Eingelesen wird nur, was neu ist oder sich geändert hat; eine Datei, die gerade noch geschrieben wird, kommt beim nächsten Mal. Die Dateien bleiben dort liegen.'**
  String get einstUeberwachtAktiv;

  /// No description provided for @einstUeberwachtWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Ordner wählen…'**
  String get einstUeberwachtWaehlen;

  /// No description provided for @einstUeberwachtAndererWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Anderen Ordner…'**
  String get einstUeberwachtAndererWaehlen;

  /// No description provided for @einstUeberwachtBeenden.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr überwachen'**
  String get einstUeberwachtBeenden;

  /// No description provided for @einstUeberwachtAuswahl.
  ///
  /// In de, this message translates to:
  /// **'Ordner wählen, der laufend auf neue Fotos geprüft werden soll. Die Dateien bleiben dort liegen; sie werden nur zusätzlich in die Bibliothek aufgenommen.'**
  String get einstUeberwachtAuswahl;

  /// No description provided for @einstUeberwachtUebernommen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 neues Foto aus dem Ordner übernommen.} other{{anzahl} neue Fotos aus dem Ordner übernommen.}}'**
  String einstUeberwachtUebernommen(int anzahl);

  /// No description provided for @einstUrheberTitel.
  ///
  /// In de, this message translates to:
  /// **'Urheber und Copyright'**
  String get einstUrheberTitel;

  /// No description provided for @einstUrheberText.
  ///
  /// In de, this message translates to:
  /// **'Fotos, deren Datei weder Urheber noch Copyright nennt, bekommen beim Import diese Angaben. Was in der Datei oder in ihrer XMP-Beilage steht, bleibt unverändert. Exportierte Fotos und XMP-Beilagen tragen die Angaben mit; der Export ohne Metadaten lässt sie weg.'**
  String get einstUrheberText;

  /// No description provided for @einstUrheberFeld.
  ///
  /// In de, this message translates to:
  /// **'Urheber'**
  String get einstUrheberFeld;

  /// No description provided for @einstUrheberFeldHinweis.
  ///
  /// In de, this message translates to:
  /// **'Vor- und Nachname'**
  String get einstUrheberFeldHinweis;

  /// No description provided for @einstRechteFeld.
  ///
  /// In de, this message translates to:
  /// **'Copyright'**
  String get einstRechteFeld;

  /// No description provided for @einstRechteFeldHinweis.
  ///
  /// In de, this message translates to:
  /// **'© {platzhalter} Vor- und Nachname'**
  String einstRechteFeldHinweis(String platzhalter);

  /// No description provided for @einstRechteJahr.
  ///
  /// In de, this message translates to:
  /// **'{platzhalter} steht für das Aufnahmejahr des Fotos.'**
  String einstRechteJahr(String platzhalter);

  /// No description provided for @einstUrheberGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Vorlage gespeichert. Sie gilt für alle Fotos, die von jetzt an hereinkommen.'**
  String get einstUrheberGespeichert;

  /// No description provided for @einstUrheberAnwenden.
  ///
  /// In de, this message translates to:
  /// **'Auf vorhandene Fotos ohne Angabe anwenden'**
  String get einstUrheberAnwenden;

  /// No description provided for @einstUrheberAnwendenText.
  ///
  /// In de, this message translates to:
  /// **'Ergänzt Fotos der Bibliothek, die weder Urheber noch Copyright tragen. Vorhandene Angaben bleiben, gesperrte Fotos bleiben unberührt.'**
  String get einstUrheberAnwendenText;

  /// No description provided for @einstUrheberLiestDateien.
  ///
  /// In de, this message translates to:
  /// **'Lese zuerst, was die Dateien schon nennen …'**
  String get einstUrheberLiestDateien;

  /// No description provided for @einstUrheberAngewendet.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Kein Foto ohne Angabe gefunden.} =1{1 Foto ergänzt.} other{{anzahl} Fotos ergänzt.}}'**
  String einstUrheberAngewendet(int anzahl);

  /// No description provided for @einstUrheberAmServer.
  ///
  /// In de, this message translates to:
  /// **'Der Server ergänzt die Fotos; die Angaben kommen mit dem nächsten Abgleich.'**
  String get einstUrheberAmServer;

  /// No description provided for @einstUrheberKeineVorlage.
  ///
  /// In de, this message translates to:
  /// **'Erst eine Vorlage eintragen und speichern.'**
  String get einstUrheberKeineVorlage;

  /// No description provided for @einstUrheberFehler.
  ///
  /// In de, this message translates to:
  /// **'Fehlgeschlagen: {fehler}'**
  String einstUrheberFehler(String fehler);

  /// No description provided for @einstUrheberJeKamera.
  ///
  /// In de, this message translates to:
  /// **'Für einzelne Kameras abweichend'**
  String get einstUrheberJeKamera;

  /// No description provided for @einstUrheberJeKameraText.
  ///
  /// In de, this message translates to:
  /// **'In den Kamera-Presets lässt sich je Kamera ein eigener Urheber und ein eigenes Copyright eintragen. Sie ersetzen dann diese Vorlage.'**
  String get einstUrheberJeKameraText;

  /// No description provided for @einstKiHinweis.
  ///
  /// In de, this message translates to:
  /// **'Wie bei digiKam laufen alle KI-Funktionen offline auf diesem Rechner. Die Modelldateien werden nicht mitgeliefert, sondern bei Bedarf aus offiziellen Open-Source-Quellen heruntergeladen (einmalig, danach komplett offline nutzbar).'**
  String get einstKiHinweis;

  /// No description provided for @einstFormateStapelnTitel.
  ///
  /// In de, this message translates to:
  /// **'Gleiche Aufnahme in mehreren Formaten stapeln'**
  String get einstFormateStapelnTitel;

  /// No description provided for @einstFormateStapelnFehler.
  ///
  /// In de, this message translates to:
  /// **'Stapeln fehlgeschlagen: {fehler}'**
  String einstFormateStapelnFehler(String fehler);

  /// No description provided for @einstFormateStapelnText.
  ///
  /// In de, this message translates to:
  /// **'Liegt ein Foto zugleich als HEIC und JPG oder als RAW und JPG vor, zeigt die Zeitleiste nur eine Fassung. Ebenso kommt eine verkleinerte Kopie aus einem Messenger hinter ihr Original, erkannt am Bildinhalt. Die anderen bleiben dahinter erhalten. Ausschalten zeigt sie wieder einzeln.'**
  String get einstFormateStapelnText;

  /// No description provided for @einstAutoAnalyseTitel.
  ///
  /// In de, this message translates to:
  /// **'KI-Auswertung nach dem Import automatisch nachholen'**
  String get einstAutoAnalyseTitel;

  /// No description provided for @einstAutoAnalyseText.
  ///
  /// In de, this message translates to:
  /// **'Der Import legt die Fotos nur ab und bleibt dadurch schnell. Gesichter, Texterkennung, Bildsuche und Bildbeschreibung laufen danach im Hintergrund nach. Ausgeschaltet lässt sich das jederzeit unter Werkzeuge von Hand anstoßen.'**
  String get einstAutoAnalyseText;

  /// No description provided for @einstNurErkennung.
  ///
  /// In de, this message translates to:
  /// **'Nur Erkennung aktiv (Wiedererkennung: SFace-Modell fehlt noch)'**
  String get einstNurErkennung;

  /// No description provided for @einstAufgabenTitel.
  ///
  /// In de, this message translates to:
  /// **'Aufgaben-Übersicht'**
  String get einstAufgabenTitel;

  /// No description provided for @einstAufgabenText.
  ///
  /// In de, this message translates to:
  /// **'Alle Auswertungen mit Anzahl noch offener Fotos, einzeln anstoßbar'**
  String get einstAufgabenText;

  /// No description provided for @einstModellLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Modell löschen'**
  String get einstModellLoeschen;

  /// No description provided for @einstModellNichtGeladen.
  ///
  /// In de, this message translates to:
  /// **'{beschreibung}\n\nDas zugehörige Modell ist noch nicht geladen.'**
  String einstModellNichtGeladen(String beschreibung);

  /// No description provided for @einstVokabularText.
  ///
  /// In de, this message translates to:
  /// **'Begriffe, die automatisch per KI-Bildsuche-Modell (CLIP) auf neu importierte Fotos angewendet werden. Änderungen hier gelten nur für künftige Fotos – um sie rückwirkend auf die vorhandene Bibliothek anzuwenden, siehe Werkzeuge → „Aufgaben“ → „KI-Tags“ → „Alle“.'**
  String get einstVokabularText;

  /// No description provided for @einstBegriffHinzufuegenFeld.
  ///
  /// In de, this message translates to:
  /// **'Begriff hinzufügen …'**
  String get einstBegriffHinzufuegenFeld;

  /// No description provided for @einstBegriffHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Begriff hinzufügen'**
  String get einstBegriffHinzufuegen;

  /// No description provided for @einstOrteText.
  ///
  /// In de, this message translates to:
  /// **'Ordnet dem GPS-Ort eines Fotos Land, Bundesland/Provinz und Stadt zu – komplett lokal über die nächstgelegene bekannte Stadt (GeoNames-Datensatz), ohne Anfrage an einen Online-Kartendienst. Für die Land-/Bundesland-/Stadt-Filter in den Suchoptionen nötig.'**
  String get einstOrteText;

  /// No description provided for @einstGeoTitel.
  ///
  /// In de, this message translates to:
  /// **'GeoNames – Städte, Länder, Bundesländer'**
  String get einstGeoTitel;

  /// No description provided for @einstGeoText.
  ///
  /// In de, this message translates to:
  /// **'Städte ab 1000 Einwohnern weltweit (~10 MB). Lizenz: {lizenz}.'**
  String einstGeoText(String lizenz);

  /// No description provided for @einstGeoLoeschen.
  ///
  /// In de, this message translates to:
  /// **'GeoNames-Datensatz löschen'**
  String get einstGeoLoeschen;

  /// No description provided for @einstGesperrtText.
  ///
  /// In de, this message translates to:
  /// **'Verschlüsselt private Fotos mit AES-256 (echte Verschlüsselung, nicht nur ein Anzeige-Filter) und blendet sie überall sonst (Timeline, Suche, Alben, Personen, Karte, Backup) aus. Ohne den PIN gibt es keine Wiederherstellung.'**
  String get einstGesperrtText;

  /// No description provided for @einstGesperrtEntsperrt.
  ///
  /// In de, this message translates to:
  /// **'PIN eingerichtet – für diese Sitzung bereits entsperrt.'**
  String get einstGesperrtEntsperrt;

  /// No description provided for @einstGesperrtOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Öffnen'**
  String get einstGesperrtOeffnen;

  /// No description provided for @einstPinAendern.
  ///
  /// In de, this message translates to:
  /// **'PIN ändern'**
  String get einstPinAendern;

  /// No description provided for @einstGesperrtAufloesenText.
  ///
  /// In de, this message translates to:
  /// **'Alle Fotos im gesperrten Ordner werden entschlüsselt und wieder normal sichtbar (Timeline, Suche, Alben, Personen, Karte, Backup). Das lässt sich nicht rückgängig machen.'**
  String get einstGesperrtAufloesenText;

  /// No description provided for @einstBackupVerschluesselungTitel.
  ///
  /// In de, this message translates to:
  /// **'Backup-Verschlüsselung'**
  String get einstBackupVerschluesselungTitel;

  /// No description provided for @einstBackupVerschluesselungText.
  ///
  /// In de, this message translates to:
  /// **'Ermöglicht, manuelle und automatische Backups mit AES-256 zu verschlüsseln. Eigene Passphrase, unabhängig vom PIN des gesperrten Ordners – ein Backup landet oft extern und muss auch ohne diesen Rechner entschlüsselbar sein.'**
  String get einstBackupVerschluesselungText;

  /// No description provided for @einstBackupEntsperrt.
  ///
  /// In de, this message translates to:
  /// **'Eingerichtet – für diese Sitzung bereits entsperrt.'**
  String get einstBackupEntsperrt;

  /// No description provided for @einstBackupGesperrt.
  ///
  /// In de, this message translates to:
  /// **'Eingerichtet – wird beim nächsten Backup abgefragt.'**
  String get einstBackupGesperrt;

  /// No description provided for @einstBackupAendern.
  ///
  /// In de, this message translates to:
  /// **'Ändern'**
  String get einstBackupAendern;

  /// No description provided for @einstBackupNieGesichert.
  ///
  /// In de, this message translates to:
  /// **'Noch nie gesichert.'**
  String get einstBackupNieGesichert;

  /// No description provided for @einstBackupVerschluesseln.
  ///
  /// In de, this message translates to:
  /// **'Backup verschlüsseln'**
  String get einstBackupVerschluesseln;

  /// No description provided for @einstBackupPassphraseAbfrage.
  ///
  /// In de, this message translates to:
  /// **'Fragt bei Bedarf die Backup-Passphrase von oben ab.'**
  String get einstBackupPassphraseAbfrage;

  /// No description provided for @einstBackupZielWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Backup-Ziel wählen (z.B. dein Dropbox- oder Google-Drive-Ordner)'**
  String get einstBackupZielWaehlen;

  /// No description provided for @einstBackupOrdnerWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Backup-Ordner wählen (enthält \"PhotoVault-Backup\" bzw. \"originals\")'**
  String get einstBackupOrdnerWaehlen;

  /// No description provided for @einstBackupEntschluesselnTitel.
  ///
  /// In de, this message translates to:
  /// **'Backup-Verschlüsselung entfernen?'**
  String get einstBackupEntschluesselnTitel;

  /// No description provided for @einstBackupEntschluesselnText.
  ///
  /// In de, this message translates to:
  /// **'Neue Backups werden danach nicht mehr verschlüsselt. Bereits bestehende verschlüsselte Backups am Zielort bleiben unverändert und weiterhin nur mit der bisherigen Passphrase entschlüsselbar.'**
  String get einstBackupEntschluesselnText;

  /// No description provided for @einstBackupErgebnis.
  ///
  /// In de, this message translates to:
  /// **'Automatisches Backup: {text}'**
  String einstBackupErgebnis(String text);

  /// No description provided for @einstBackupFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Automatisches Backup fehlgeschlagen: {fehler}'**
  String einstBackupFehlgeschlagen(String fehler);

  /// No description provided for @einstBackupKeineNeuen.
  ///
  /// In de, this message translates to:
  /// **'Keine neuen Dateien – Datenbank-Schnappschuss wird aktualisiert.'**
  String get einstBackupKeineNeuen;

  /// No description provided for @einstBackupZielHinweis.
  ///
  /// In de, this message translates to:
  /// **'Wähle als Ziel z.B. deinen lokalen Dropbox- oder Google-Drive-Ordner – die Desktop-App des jeweiligen Anbieters lädt die Dateien dann automatisch in die Cloud hoch.'**
  String get einstBackupZielHinweis;

  /// No description provided for @einstBackupAutoHinweis.
  ///
  /// In de, this message translates to:
  /// **'Läuft nur, während die App geöffnet ist (kein Hintergrunddienst) – prüft beim Start und danach alle 30 Minuten, ob das Intervall abgelaufen ist. Sichert immer verschlüsselt, zusätzlich zu den Originaldateien auch einen Schnappschuss der gesamten Datenbank (Gesichter, Orte, Tags, Alben, Favoriten, …), damit sich bei Datenverlust der komplette Zustand wiederherstellen lässt. Löscht am Zielort nie etwas – lokale Löschungen werden bewusst nicht nachvollzogen.'**
  String get einstBackupAutoHinweis;

  /// No description provided for @einstBackupZuerstZiel.
  ///
  /// In de, this message translates to:
  /// **'Zuerst einen Zielordner wählen.'**
  String get einstBackupZuerstZiel;

  /// No description provided for @einstBackupKeinOrdner.
  ///
  /// In de, this message translates to:
  /// **'Kein Ordner gewählt.'**
  String get einstBackupKeinOrdner;

  /// No description provided for @einstBackupAutoZielWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Zielordner für automatisches Backup wählen'**
  String get einstBackupAutoZielWaehlen;

  /// No description provided for @einstWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Wählen…'**
  String get einstWaehlen;

  /// No description provided for @einstStuendlich.
  ///
  /// In de, this message translates to:
  /// **'Stündlich'**
  String get einstStuendlich;

  /// No description provided for @einstTaeglich.
  ///
  /// In de, this message translates to:
  /// **'Täglich'**
  String get einstTaeglich;

  /// No description provided for @einstWoechentlich.
  ///
  /// In de, this message translates to:
  /// **'Wöchentlich'**
  String get einstWoechentlich;

  /// No description provided for @einstBackupGrenzeText.
  ///
  /// In de, this message translates to:
  /// **'Begrenzt, wie viel pro Durchlauf ins Ziel geschrieben wird. Sinnvoll bei Cloud-Ordnern: Der Upload kommt sonst tagelang nicht hinterher. Der Rest folgt beim nächsten Intervall.'**
  String get einstBackupGrenzeText;

  /// No description provided for @einstNieAusgefuehrt.
  ///
  /// In de, this message translates to:
  /// **'Noch nie ausgeführt.'**
  String get einstNieAusgefuehrt;

  /// No description provided for @einstBackupPassphraseGesperrt.
  ///
  /// In de, this message translates to:
  /// **'Backup-Passphrase muss für diese Sitzung noch entsperrt werden, bevor das automatische Backup laufen kann – z.B. über \"Jetzt synchronisieren\".'**
  String get einstBackupPassphraseGesperrt;

  /// No description provided for @einstPapierkorbText.
  ///
  /// In de, this message translates to:
  /// **'Löscht in den Papierkorb verschobene Fotos/Videos nach Ablauf der gewählten Frist endgültig – unwiderruflich, auch aus dem PIN-geschützten Papierkorb des gesperrten Ordners. Standardmäßig deaktiviert.'**
  String get einstPapierkorbText;

  /// No description provided for @einstPapierkorbAus.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb-Ablauf ist standardmäßig ausgeschaltet.'**
  String get einstPapierkorbAus;

  /// No description provided for @einstResetText.
  ///
  /// In de, this message translates to:
  /// **'Löscht unwiderruflich ALLE Fotos, Videos und die gesamte Datenbank dieser Bibliothek und beginnt danach mit einer leeren Bibliothek neu. Heruntergeladene KI-Modelle und Geodaten bleiben erhalten (kein erneuter Download nötig).'**
  String get einstResetText;

  /// No description provided for @einstResetTitel.
  ///
  /// In de, this message translates to:
  /// **'Datenbank zurücksetzen'**
  String get einstResetTitel;

  /// No description provided for @einstResetKurz.
  ///
  /// In de, this message translates to:
  /// **'Löscht alle Medien und Metadaten – nicht rückgängig zu machen.'**
  String get einstResetKurz;

  /// No description provided for @einstResetKnopf.
  ///
  /// In de, this message translates to:
  /// **'Zurücksetzen…'**
  String get einstResetKnopf;

  /// No description provided for @einstResetBestaetigenTitel.
  ///
  /// In de, this message translates to:
  /// **'Datenbank wirklich zurücksetzen?'**
  String get einstResetBestaetigenTitel;

  /// No description provided for @einstResetBestaetigenText.
  ///
  /// In de, this message translates to:
  /// **'Löscht UNWIDERRUFLICH alle Fotos, Videos, Thumbnails und die gesamte Datenbank dieser Bibliothek (Alben, Personen, Tags, Orte, Favoriten, gesperrter Ordner, Papierkorb, gespeicherte Suchen, …). Heruntergeladene KI-Modelle und Geodaten bleiben erhalten. Erstelle vorher ein Backup, falls du dir nicht sicher bist – diese Aktion lässt sich NICHT rückgängig machen.'**
  String get einstResetBestaetigenText;

  /// No description provided for @einstResetWort.
  ///
  /// In de, this message translates to:
  /// **'ZURÜCKSETZEN'**
  String get einstResetWort;

  /// No description provided for @einstResetEndgueltig.
  ///
  /// In de, this message translates to:
  /// **'Endgültig zurücksetzen'**
  String get einstResetEndgueltig;

  /// No description provided for @einstResetLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Lösche Bibliothek …'**
  String get einstResetLaeuft;

  /// No description provided for @einstResetFertig.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek wurde vollständig gelöscht. Die App wird jetzt geschlossen – bitte danach manuell neu öffnen, um mit einer leeren Bibliothek neu zu beginnen.'**
  String get einstResetFertig;

  /// No description provided for @einstResetFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Zurücksetzen fehlgeschlagen'**
  String get einstResetFehlgeschlagen;

  /// No description provided for @einstResetTextVerbunden.
  ///
  /// In de, this message translates to:
  /// **'Diese Bibliothek ist die Kopie einer Bibliothek auf dem Server. Zurücksetzen leert nur die Kopie auf diesem Rechner und lädt sie danach vom Server neu; auf dem Server wird nichts gelöscht.'**
  String get einstResetTextVerbunden;

  /// No description provided for @einstResetKurzVerbunden.
  ///
  /// In de, this message translates to:
  /// **'Leert die lokale Kopie und lädt sie vom Server neu.'**
  String get einstResetKurzVerbunden;

  /// No description provided for @einstResetBestaetigenTextVerbunden.
  ///
  /// In de, this message translates to:
  /// **'Leert die Kopie dieser Bibliothek auf diesem Rechner – Datenbank, Vorschauen und zwischengespeicherte Originale – und lädt sie vom Server neu. Auf dem Server wird nichts gelöscht. Verbindung und Anmeldung bleiben bestehen, ebenso der PIN des gesperrten Ordners und die Einstellungen dieses Rechners. Änderungen, die der Server noch nicht übernommen hat, gehen verloren.'**
  String get einstResetBestaetigenTextVerbunden;

  /// No description provided for @einstResetLaeuftVerbunden.
  ///
  /// In de, this message translates to:
  /// **'Lade die Kopie vom Server neu …'**
  String get einstResetLaeuftVerbunden;

  /// No description provided for @einstResetFertigVerbunden.
  ///
  /// In de, this message translates to:
  /// **'Die Kopie wurde vom Server neu geladen. Die App wird jetzt geschlossen – bitte danach wieder öffnen.'**
  String get einstResetFertigVerbunden;

  /// No description provided for @einstUeberTitel.
  ///
  /// In de, this message translates to:
  /// **'Über diese App'**
  String get einstUeberTitel;

  /// No description provided for @einstKeineModelle.
  ///
  /// In de, this message translates to:
  /// **'Keine KI-Modelle geladen'**
  String get einstKeineModelle;

  /// No description provided for @einstModelleGeladen.
  ///
  /// In de, this message translates to:
  /// **'{geladen} von {gesamt} KI-Modellen geladen'**
  String einstModelleGeladen(int geladen, int gesamt);

  /// No description provided for @einstModelleUnbenutzt.
  ///
  /// In de, this message translates to:
  /// **'Die KI-Funktionen bleiben ohne sie unbenutzt.'**
  String get einstModelleUnbenutzt;

  /// No description provided for @einstAktualisierungHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die Prüfung fragt einmalig beim öffentlichen Veröffentlichungsverzeichnis nach der neuesten Versionsnummer. Es wird nichts über die Bibliothek übertragen, und es geschieht nur auf diesen Knopfdruck – nie von selbst.'**
  String get einstAktualisierungHinweis;

  /// No description provided for @einstAktualisierungAppStore.
  ///
  /// In de, this message translates to:
  /// **'Aktualisierungen kommen über den Mac App Store.'**
  String get einstAktualisierungAppStore;

  /// No description provided for @einstAktualisierungNeuer.
  ///
  /// In de, this message translates to:
  /// **'Neuere Fassung verfügbar: {version}'**
  String einstAktualisierungNeuer(String version);

  /// No description provided for @einstAktualisierungAktuell.
  ///
  /// In de, this message translates to:
  /// **'Diese Fassung ist aktuell.'**
  String get einstAktualisierungAktuell;

  /// No description provided for @einstAktualisierungFehler.
  ///
  /// In de, this message translates to:
  /// **'Prüfung fehlgeschlagen: {fehler}'**
  String einstAktualisierungFehler(String fehler);

  /// No description provided for @einstVerschiebenFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Verschieben fehlgeschlagen'**
  String get einstVerschiebenFehlgeschlagen;

  /// No description provided for @einstVerschiebenKeinZugriff.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault darf nicht in „{ordner}“ schreiben. Prüfe die Zugriffsrechte dieses Ordners und der Ordner darin oder wähle einen anderen. Die Bibliothek bleibt am bisherigen Ort.'**
  String einstVerschiebenKeinZugriff(String ordner);

  /// No description provided for @einstVerschiebenKeinPlatz.
  ///
  /// In de, this message translates to:
  /// **'In „{ordner}“ ist nicht genug Platz für die Bibliothek. Die Bibliothek bleibt am bisherigen Ort.'**
  String einstVerschiebenKeinPlatz(String ordner);

  /// No description provided for @einstVerschiebenKopieFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek konnte nicht vollständig nach „{ordner}“ kopiert werden ({grund}). Sie bleibt am bisherigen Ort.'**
  String einstVerschiebenKopieFehler(String ordner, String grund);

  /// No description provided for @einstVerschiebenDateiUnvollstaendig.
  ///
  /// In de, this message translates to:
  /// **'eine Datei kam nicht vollständig an'**
  String get einstVerschiebenDateiUnvollstaendig;

  /// No description provided for @einstWechselnFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Wechseln fehlgeschlagen'**
  String get einstWechselnFehlgeschlagen;

  /// No description provided for @einstNeustartTitel.
  ///
  /// In de, this message translates to:
  /// **'Neustart erforderlich'**
  String get einstNeustartTitel;

  /// No description provided for @einstNeustartNachFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Datenbank der Bibliothek war für diesen Vorgang schon geschlossen. Photo Vault muss deshalb neu gestartet werden – die App wird jetzt geschlossen, bitte danach manuell neu öffnen.'**
  String get einstNeustartNachFehler;

  /// No description provided for @einstUebersetzeBeschreibungTitel.
  ///
  /// In de, this message translates to:
  /// **'Bildbeschreibungen in die Oberflächensprache übersetzen'**
  String get einstUebersetzeBeschreibungTitel;

  /// No description provided for @einstUebersetzeBeschreibungText.
  ///
  /// In de, this message translates to:
  /// **'Das Beschreibungsmodell liefert nur Englisch – es gibt kein vergleichbar kleines deutsches. Ist das Modell „Übersetzung Englisch → Deutsch“ geladen, wird jede neue Beschreibung zusätzlich übersetzt. Das englische Original bleibt erhalten, die Suche findet beide.'**
  String get einstUebersetzeBeschreibungText;

  /// No description provided for @einstUebersetzeSucheTitel.
  ///
  /// In de, this message translates to:
  /// **'Suche und Schlagwörter übersetzen'**
  String get einstUebersetzeSucheTitel;

  /// No description provided for @einstUebersetzeSucheText.
  ///
  /// In de, this message translates to:
  /// **'Der Text-Teil des Bildsuche-Modells versteht nur Englisch, das Schlagwort-Vokabular ist aber deutsch. Eingeschaltet wandern Suchanfrage und Vokabelbegriffe vorher durch die Übersetzung. An 103 Fotos gemessen trifft das bei 33 von 56 Begriffen genauer, bei 19 schlechter – und es vergibt deutlich weniger Schlagwörter. Deshalb zum Ausprobieren, nicht als Vorgabe.'**
  String get einstUebersetzeSucheText;

  /// No description provided for @allgEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get allgEntfernen;

  /// No description provided for @allgEinrichten.
  ///
  /// In de, this message translates to:
  /// **'Einrichten'**
  String get allgEinrichten;

  /// No description provided for @allgHerunterladen.
  ///
  /// In de, this message translates to:
  /// **'Herunterladen'**
  String get allgHerunterladen;

  /// No description provided for @allgAktiv.
  ///
  /// In de, this message translates to:
  /// **'Aktiv'**
  String get allgAktiv;

  /// No description provided for @einstAbschnittErscheinungsbild.
  ///
  /// In de, this message translates to:
  /// **'Erscheinungsbild'**
  String get einstAbschnittErscheinungsbild;

  /// No description provided for @einstAbschnittModelle.
  ///
  /// In de, this message translates to:
  /// **'KI-Modelle (lokal & quelloffen)'**
  String get einstAbschnittModelle;

  /// No description provided for @einstAbschnittHintergrund.
  ///
  /// In de, this message translates to:
  /// **'Hintergrundaufgaben'**
  String get einstAbschnittHintergrund;

  /// No description provided for @einstAbschnittVokabular.
  ///
  /// In de, this message translates to:
  /// **'KI-Tagging-Vokabular'**
  String get einstAbschnittVokabular;

  /// No description provided for @einstAbschnittStandortdaten.
  ///
  /// In de, this message translates to:
  /// **'Standortdaten (lokal & quelloffen)'**
  String get einstAbschnittStandortdaten;

  /// No description provided for @einstAbschnittGesperrterOrdner.
  ///
  /// In de, this message translates to:
  /// **'Gesperrter Ordner'**
  String get einstAbschnittGesperrterOrdner;

  /// No description provided for @einstAbschnittManuellesBackup.
  ///
  /// In de, this message translates to:
  /// **'Manuelles Cloud-Backup'**
  String get einstAbschnittManuellesBackup;

  /// No description provided for @einstAbschnittAutoBackup.
  ///
  /// In de, this message translates to:
  /// **'Automatisches Backup'**
  String get einstAbschnittAutoBackup;

  /// No description provided for @einstAbschnittPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb'**
  String get einstAbschnittPapierkorb;

  /// No description provided for @einstAbschnittGefahrenzone.
  ///
  /// In de, this message translates to:
  /// **'Gefahrenzone'**
  String get einstAbschnittGefahrenzone;

  /// No description provided for @einstDesign.
  ///
  /// In de, this message translates to:
  /// **'Design'**
  String get einstDesign;

  /// No description provided for @einstDesignHell.
  ///
  /// In de, this message translates to:
  /// **'Hell'**
  String get einstDesignHell;

  /// No description provided for @einstDesignDunkel.
  ///
  /// In de, this message translates to:
  /// **'Dunkel'**
  String get einstDesignDunkel;

  /// No description provided for @einstDesignSystem.
  ///
  /// In de, this message translates to:
  /// **'System'**
  String get einstDesignSystem;

  /// No description provided for @einstUeberwachtNichtsNeues.
  ///
  /// In de, this message translates to:
  /// **'Ordner eingerichtet – nichts Neues gefunden.'**
  String get einstUeberwachtNichtsNeues;

  /// No description provided for @einstBibWechselnAktion.
  ///
  /// In de, this message translates to:
  /// **'Wechseln'**
  String get einstBibWechselnAktion;

  /// No description provided for @einstBibWechselnLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Wechsle Bibliothek …'**
  String get einstBibWechselnLaeuft;

  /// No description provided for @einstBibAktiv.
  ///
  /// In de, this message translates to:
  /// **'aktiv'**
  String get einstBibAktiv;

  /// No description provided for @einstBibImmerVorhanden.
  ///
  /// In de, this message translates to:
  /// **'immer vorhanden'**
  String get einstBibImmerVorhanden;

  /// No description provided for @einstSpeicherort.
  ///
  /// In de, this message translates to:
  /// **'Speicherort'**
  String get einstSpeicherort;

  /// No description provided for @einstSpeicherortVerschiebenLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Verschiebe Bibliothek …'**
  String get einstSpeicherortVerschiebenLaeuft;

  /// No description provided for @einstSpeicherortFortschritt.
  ///
  /// In de, this message translates to:
  /// **'{kopiert} von {gesamt} · {dateien} von {dateienGesamt} Dateien'**
  String einstSpeicherortFortschritt(
    String kopiert,
    String gesamt,
    int dateien,
    int dateienGesamt,
  );

  /// No description provided for @einstSpeicherbedarf.
  ///
  /// In de, this message translates to:
  /// **'Speicherbedarf'**
  String get einstSpeicherbedarf;

  /// No description provided for @belegung_originals.
  ///
  /// In de, this message translates to:
  /// **'Originale'**
  String get belegung_originals;

  /// No description provided for @belegung_previews.
  ///
  /// In de, this message translates to:
  /// **'Vorschauen'**
  String get belegung_previews;

  /// No description provided for @belegung_thumbnails.
  ///
  /// In de, this message translates to:
  /// **'Miniaturen'**
  String get belegung_thumbnails;

  /// No description provided for @belegung_developed.
  ///
  /// In de, this message translates to:
  /// **'Entwickelte Fassungen'**
  String get belegung_developed;

  /// No description provided for @belegung_restored.
  ///
  /// In de, this message translates to:
  /// **'Restaurierte Fassungen'**
  String get belegung_restored;

  /// No description provided for @belegung_trimmed.
  ///
  /// In de, this message translates to:
  /// **'Zugeschnittene Videos'**
  String get belegung_trimmed;

  /// No description provided for @belegung_masks.
  ///
  /// In de, this message translates to:
  /// **'Masken'**
  String get belegung_masks;

  /// No description provided for @belegung_faces.
  ///
  /// In de, this message translates to:
  /// **'Gesichtsausschnitte'**
  String get belegung_faces;

  /// No description provided for @belegung_tiere.
  ///
  /// In de, this message translates to:
  /// **'Tierausschnitte'**
  String get belegung_tiere;

  /// No description provided for @belegung_luts.
  ///
  /// In de, this message translates to:
  /// **'Farbtabellen'**
  String get belegung_luts;

  /// No description provided for @belegung_trash.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb'**
  String get belegung_trash;

  /// No description provided for @belegung_datenbank.
  ///
  /// In de, this message translates to:
  /// **'Datenbank'**
  String get belegung_datenbank;

  /// No description provided for @belegung_sonstiges.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get belegung_sonstiges;

  /// No description provided for @einstModellLaedt.
  ///
  /// In de, this message translates to:
  /// **'Lade „{titel}“ herunter …'**
  String einstModellLaedt(String titel);

  /// No description provided for @einstModellePruefenTitel.
  ///
  /// In de, this message translates to:
  /// **'Modelle nachrechnen'**
  String get einstModellePruefenTitel;

  /// No description provided for @einstModellePruefenText.
  ///
  /// In de, this message translates to:
  /// **'Rechnet die Prüfsumme jeder installierten Modelldatei neu und vergleicht sie mit dem Katalog. Dauert wenige Sekunden. Findet Dateien, die sich nach dem Herunterladen verändert haben – beim Herunterladen selbst wird ohnehin geprüft.'**
  String get einstModellePruefenText;

  /// No description provided for @einstModellePruefenLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Rechnet nach: {datei}'**
  String einstModellePruefenLaeuft(String datei);

  /// No description provided for @einstModellePruefenAlleGut.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Modelldatei geprüft, sie stimmt.} other{{anzahl} Modelldateien geprüft, alle stimmen.}}'**
  String einstModellePruefenAlleGut(int anzahl);

  /// No description provided for @einstModellePruefenNichtsDa.
  ///
  /// In de, this message translates to:
  /// **'Es ist kein Modell installiert.'**
  String get einstModellePruefenNichtsDa;

  /// No description provided for @einstModellePruefenBefundTitel.
  ///
  /// In de, this message translates to:
  /// **'Auffällige Modelldateien'**
  String get einstModellePruefenBefundTitel;

  /// No description provided for @einstModellePruefenBefundText.
  ///
  /// In de, this message translates to:
  /// **'Diese Dateien sind nicht die, die der Katalog nennt. Lösche das betroffene Modell und lade es neu – erst danach ist verlässlich, was es liefert.'**
  String get einstModellePruefenBefundText;

  /// No description provided for @einstModellZustandFehlt.
  ///
  /// In de, this message translates to:
  /// **'fehlt'**
  String get einstModellZustandFehlt;

  /// No description provided for @einstModellZustandZuKurz.
  ///
  /// In de, this message translates to:
  /// **'falsche Länge'**
  String get einstModellZustandZuKurz;

  /// No description provided for @einstModellZustandWeichtAb.
  ///
  /// In de, this message translates to:
  /// **'Inhalt weicht ab'**
  String get einstModellZustandWeichtAb;

  /// No description provided for @einstModelleBelegterPlatz.
  ///
  /// In de, this message translates to:
  /// **'Belegter Platz aller Modelle: {groesse}'**
  String einstModelleBelegterPlatz(String groesse);

  /// No description provided for @einstModellLizenzZeile.
  ///
  /// In de, this message translates to:
  /// **'Lizenz: {lizenz}'**
  String einstModellLizenzZeile(String lizenz);

  /// No description provided for @einstGesichtserkennungAktiv.
  ///
  /// In de, this message translates to:
  /// **'Gesichtserkennung aktiv'**
  String get einstGesichtserkennungAktiv;

  /// No description provided for @einstGesichtserkennungBeides.
  ///
  /// In de, this message translates to:
  /// **'Erkennung + Wiedererkennungs-Embeddings aktiv'**
  String get einstGesichtserkennungBeides;

  /// No description provided for @einstGesichtserkennungInaktiv.
  ///
  /// In de, this message translates to:
  /// **'Inaktiv – YuNet-Modell oben herunterladen'**
  String get einstGesichtserkennungInaktiv;

  /// No description provided for @einstGeoLaedt.
  ///
  /// In de, this message translates to:
  /// **'Lade Standortdaten herunter …'**
  String get einstGeoLaedt;

  /// No description provided for @einstPinEinrichten.
  ///
  /// In de, this message translates to:
  /// **'PIN einrichten'**
  String get einstPinEinrichten;

  /// No description provided for @einstGesperrterOrdner.
  ///
  /// In de, this message translates to:
  /// **'Gesperrter Ordner'**
  String get einstGesperrterOrdner;

  /// No description provided for @einstPinEingerichtet.
  ///
  /// In de, this message translates to:
  /// **'PIN eingerichtet.'**
  String get einstPinEingerichtet;

  /// No description provided for @einstPinEntfernen.
  ///
  /// In de, this message translates to:
  /// **'PIN entfernen'**
  String get einstPinEntfernen;

  /// No description provided for @einstGesperrtAufloesenTitel.
  ///
  /// In de, this message translates to:
  /// **'PIN-Schutz entfernen?'**
  String get einstGesperrtAufloesenTitel;

  /// No description provided for @einstSitzungSperren.
  ///
  /// In de, this message translates to:
  /// **'Sitzung jetzt sperren'**
  String get einstSitzungSperren;

  /// No description provided for @einstPassphraseEinrichten.
  ///
  /// In de, this message translates to:
  /// **'Passphrase einrichten'**
  String get einstPassphraseEinrichten;

  /// No description provided for @einstBackupPassphrase.
  ///
  /// In de, this message translates to:
  /// **'Backup-Passphrase'**
  String get einstBackupPassphrase;

  /// No description provided for @einstBackupPassphraseEingeben.
  ///
  /// In de, this message translates to:
  /// **'Backup-Passphrase eingeben'**
  String get einstBackupPassphraseEingeben;

  /// No description provided for @einstBackupSichertLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Sichere Bibliothek …'**
  String get einstBackupSichertLaeuft;

  /// No description provided for @einstBackupWiederherstellenLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Stelle Bibliothek wieder her …'**
  String get einstBackupWiederherstellenLaeuft;

  /// No description provided for @einstLetztesBackup.
  ///
  /// In de, this message translates to:
  /// **'Letztes Backup'**
  String get einstLetztesBackup;

  /// No description provided for @einstBackupZusammenfassung.
  ///
  /// In de, this message translates to:
  /// **'{datum} – {anzahl} Datei(en) nach {ziel}'**
  String einstBackupZusammenfassung(String datum, int anzahl, String ziel);

  /// No description provided for @einstJetztSichern.
  ///
  /// In de, this message translates to:
  /// **'Jetzt sichern'**
  String get einstJetztSichern;

  /// No description provided for @einstWiederherstellen.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellen'**
  String get einstWiederherstellen;

  /// No description provided for @einstBackupPruefen.
  ///
  /// In de, this message translates to:
  /// **'Backup prüfen'**
  String get einstBackupPruefen;

  /// No description provided for @einstBackupPruefungLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Prüfe Wiederherstellbarkeit …'**
  String get einstBackupPruefungLaeuft;

  /// No description provided for @einstBackupPruefungErfolgreich.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Datei(en) sind vollständig wiederherstellbar.'**
  String einstBackupPruefungErfolgreich(int anzahl);

  /// No description provided for @einstBackupPruefungFehler.
  ///
  /// In de, this message translates to:
  /// **'{gueltig} gültig, {fehlend} fehlend, {beschaedigt} beschädigt.'**
  String einstBackupPruefungFehler(int gueltig, int fehlend, int beschaedigt);

  /// No description provided for @einstZielordner.
  ///
  /// In de, this message translates to:
  /// **'Zielordner'**
  String get einstZielordner;

  /// No description provided for @einstIntervall.
  ///
  /// In de, this message translates to:
  /// **'Intervall'**
  String get einstIntervall;

  /// No description provided for @einstIntervallSechsStunden.
  ///
  /// In de, this message translates to:
  /// **'Alle 6 Stunden'**
  String get einstIntervallSechsStunden;

  /// No description provided for @einstMengeJeLauf.
  ///
  /// In de, this message translates to:
  /// **'Menge je Lauf'**
  String get einstMengeJeLauf;

  /// No description provided for @einstUnbegrenzt.
  ///
  /// In de, this message translates to:
  /// **'Unbegrenzt'**
  String get einstUnbegrenzt;

  /// No description provided for @einstLetzterLauf.
  ///
  /// In de, this message translates to:
  /// **'Letzter Lauf'**
  String get einstLetzterLauf;

  /// No description provided for @einstJetztSynchronisieren.
  ///
  /// In de, this message translates to:
  /// **'Jetzt synchronisieren'**
  String get einstJetztSynchronisieren;

  /// No description provided for @einstNachTagen.
  ///
  /// In de, this message translates to:
  /// **'Nach'**
  String get einstNachTagen;

  /// No description provided for @einstTageDropdown.
  ///
  /// In de, this message translates to:
  /// **'{tage} Tagen'**
  String einstTageDropdown(int tage);

  /// No description provided for @einstDatenbank.
  ///
  /// In de, this message translates to:
  /// **'Datenbank'**
  String get einstDatenbank;

  /// No description provided for @einstDatenbankStand.
  ///
  /// In de, this message translates to:
  /// **'Stand {version}'**
  String einstDatenbankStand(int version);

  /// No description provided for @einstBauZeile.
  ///
  /// In de, this message translates to:
  /// **'Bau {bau} · {system} {systemversion}'**
  String einstBauZeile(String bau, String system, String systemversion);

  /// No description provided for @einstLizenzen.
  ///
  /// In de, this message translates to:
  /// **'Lizenzen'**
  String get einstLizenzen;

  /// No description provided for @einstLizenzenText.
  ///
  /// In de, this message translates to:
  /// **'Die Lizenzen der mitgelieferten Schriften und aller verwendeten Bibliotheken.'**
  String get einstLizenzenText;

  /// No description provided for @einstUnterstuetzen.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault unterstützen'**
  String get einstUnterstuetzen;

  /// No description provided for @einstUnterstuetzenText.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault ist kostenlos und ohne Werbung. Wer die Arbeit daran unterstützen möchte, kann auf Ko-fi einen Kaffee spendieren.'**
  String get einstUnterstuetzenText;

  /// No description provided for @einstNachAktualisierungSuchen.
  ///
  /// In de, this message translates to:
  /// **'Nach Aktualisierung suchen'**
  String get einstNachAktualisierungSuchen;

  /// No description provided for @modellYunetTitel.
  ///
  /// In de, this message translates to:
  /// **'Gesichtserkennung – YuNet'**
  String get modellYunetTitel;

  /// No description provided for @modellYunetText.
  ///
  /// In de, this message translates to:
  /// **'Erkennt Gesichter (Bounding Boxes) in Fotos. Leichtgewichtiges CNN, Teil von OpenCV Zoo.'**
  String get modellYunetText;

  /// No description provided for @modellYunetLizenz.
  ///
  /// In de, this message translates to:
  /// **'Apache-2.0'**
  String get modellYunetLizenz;

  /// No description provided for @modellSfaceTitel.
  ///
  /// In de, this message translates to:
  /// **'Gesichts-Wiedererkennung – SFace'**
  String get modellSfaceTitel;

  /// No description provided for @modellSfaceText.
  ///
  /// In de, this message translates to:
  /// **'Berechnet ein Embedding pro Gesicht, um ähnliche/gleiche Gesichter beim manuellen Zuordnen leichter zu gruppieren. Teil von OpenCV Zoo.'**
  String get modellSfaceText;

  /// No description provided for @modellSfaceLizenz.
  ///
  /// In de, this message translates to:
  /// **'Apache-2.0'**
  String get modellSfaceLizenz;

  /// No description provided for @modellClipTitel.
  ///
  /// In de, this message translates to:
  /// **'KI-Bildsuche – CLIP ViT-B/32'**
  String get modellClipTitel;

  /// No description provided for @einstAlleModelleLaden.
  ///
  /// In de, this message translates to:
  /// **'Alle fehlenden laden ({anzahl})'**
  String einstAlleModelleLaden(int anzahl);

  /// No description provided for @einstAlleModelleDa.
  ///
  /// In de, this message translates to:
  /// **'Alle Modelle liegen bereit'**
  String get einstAlleModelleDa;

  /// No description provided for @einstAlleModelleLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Modell {nummer} von {gesamt}'**
  String einstAlleModelleLaeuft(int nummer, int gesamt);

  /// No description provided for @modellClipText.
  ///
  /// In de, this message translates to:
  /// **'Ermöglicht die Suche nach Fotos in natürlicher Sprache (z.B. \"Sonnenuntergang am Meer\"). OpenAI-Originalgewichte, als separate Bild-/Text-Encoder-ONNX-Graphen exportiert.'**
  String get modellClipText;

  /// No description provided for @modellClipLizenz.
  ///
  /// In de, this message translates to:
  /// **'MIT (Gewichte: OpenAI CLIP, siehe Quelle)'**
  String get modellClipLizenz;

  /// No description provided for @modellSamTitel.
  ///
  /// In de, this message translates to:
  /// **'KI-Objektmasken – SAM ViT-Base'**
  String get modellSamTitel;

  /// No description provided for @modellSamText.
  ///
  /// In de, this message translates to:
  /// **'Erlaubt gezielte Anpassungen nur auf einem ausgewählten Bereich (z.B. nur den Himmel aufhellen) im Entwickeln-Screen, statt jede Anpassung auf das ganze Bild anzuwenden. Nutzer setzt Vordergrund-/Hintergrund-Punkte, ein promptbares Segmentierungsmodell schlägt die passende Maske vor.'**
  String get modellSamText;

  /// No description provided for @modellSamLizenz.
  ///
  /// In de, this message translates to:
  /// **'Apache-2.0 (Gewichte: Meta Segment Anything, siehe Quelle)'**
  String get modellSamLizenz;

  /// No description provided for @modellCaptionTitel.
  ///
  /// In de, this message translates to:
  /// **'KI-Bildbeschreibung – Florence-2 (Englisch)'**
  String get modellCaptionTitel;

  /// No description provided for @modellCaptionText.
  ///
  /// In de, this message translates to:
  /// **'Erzeugt automatisch eine Bildunterschrift pro Foto – für die Suche und als schnelle Übersicht. Liest dabei auch Schrift im Bild, etwa Ladenschilder oder Ortstafeln. Ausgabe ist Englisch; auf Wunsch übersetzt die App sie ins Deutsche (eigenes Modell). Ein vergleichbar kleines mehrsprachiges Modell gibt es nicht – die mehrsprachigen liegen im Gigabyte-Bereich.'**
  String get modellCaptionText;

  /// No description provided for @modellCaptionLizenz.
  ///
  /// In de, this message translates to:
  /// **'MIT (Basis: microsoft/Florence-2-base-ft, ONNX-Port: onnx-community)'**
  String get modellCaptionLizenz;

  /// No description provided for @modellOcecTitel.
  ///
  /// In de, this message translates to:
  /// **'Geschlossene-Augen-Erkennung – OCEC'**
  String get modellOcecTitel;

  /// No description provided for @modellOcecText.
  ///
  /// In de, this message translates to:
  /// **'Markiert Gesichter mit geschlossenen Augen in der Sichtung – schnelleres Aussortieren von Fotos mit Blinzlern in Porträt-/Gruppenserien.'**
  String get modellOcecText;

  /// No description provided for @modellOcecLizenz.
  ///
  /// In de, this message translates to:
  /// **'MIT'**
  String get modellOcecLizenz;

  /// No description provided for @modellTiereTitel.
  ///
  /// In de, this message translates to:
  /// **'Tiere erkennen – YOLOX-S und DINOv2'**
  String get modellTiereTitel;

  /// No description provided for @modellTiereText.
  ///
  /// In de, this message translates to:
  /// **'Findet Hunde, Katzen und Pferde auf Fotos und erkennt dasselbe Tier auf anderen Fotos wieder. Benannt wird unter Personen › Tiere. Gesucht wird nur auf Fotos, auf denen die Bildsuche (CLIP) ein Tier vermutet; ohne CLIP sieht der Erkenner jedes Foto.'**
  String get modellTiereText;

  /// No description provided for @modellTiereLizenz.
  ///
  /// In de, this message translates to:
  /// **'Apache-2.0 (YOLOX: Megvii, über OpenCV Zoo; DINOv2: Meta, ONNX-Export: Xenova)'**
  String get modellTiereLizenz;

  /// No description provided for @modellEsrganTitel.
  ///
  /// In de, this message translates to:
  /// **'KI-Restaurierung – Real-ESRGAN x4'**
  String get modellEsrganTitel;

  /// No description provided for @modellEsrganText.
  ///
  /// In de, this message translates to:
  /// **'Skaliert ein Foto um Faktor 4 hoch und entrauscht dabei. Läuft als Hintergrund-Warteschlange (Einstellungen/Entwickeln) und dauert je nach Fotogröße mehrere Minuten. Auch „Hochskalieren …“ (2×, 3×, 4×) im Vollbild und im Entwickeln rechnet damit.'**
  String get modellEsrganText;

  /// No description provided for @modellNafnetTitel.
  ///
  /// In de, this message translates to:
  /// **'KI-Entrauschen (NAFNet)'**
  String get modellNafnetTitel;

  /// No description provided for @modellNafnetText.
  ///
  /// In de, this message translates to:
  /// **'Entfernt Bildrauschen aus Fotos mit hoher ISO, ohne die Auflösung zu ändern – im Entwickeln, mit einstellbarer Stärke. Trainiert auf echtem Sensorrauschen (SIDD). Rechnet auf dem Gerät, je Foto etwa eine halbe bis eine Minute.'**
  String get modellNafnetText;

  /// No description provided for @modellNafnetLizenz.
  ///
  /// In de, this message translates to:
  /// **'MIT (NAFNet, Megvii Research)'**
  String get modellNafnetLizenz;

  /// No description provided for @modellSchaerfenTitel.
  ///
  /// In de, this message translates to:
  /// **'KI-Schärfen (NAFNet)'**
  String get modellSchaerfenTitel;

  /// No description provided for @modellSchaerfenText.
  ///
  /// In de, this message translates to:
  /// **'Schärft verwackelte Fotos nach, ohne die Auflösung zu ändern; das Ergebnis kommt als Variante neben das Original. Trainiert auf Bewegungsunschärfe, gegen einen verfehlten Fokus hilft es nur wenig. Rechnet auf dem Gerät in der Warteschlange der KI-Restaurierung, je nach Größe einige Minuten.'**
  String get modellSchaerfenText;

  /// No description provided for @modellSchaerfenLizenz.
  ///
  /// In de, this message translates to:
  /// **'MIT (NAFNet, Megvii Research), Apache 2.0 (BasicSR)'**
  String get modellSchaerfenLizenz;

  /// No description provided for @entwEntrauschen.
  ///
  /// In de, this message translates to:
  /// **'KI-Entrauschen …'**
  String get entwEntrauschen;

  /// No description provided for @entwEntrauschenModellFehlt.
  ///
  /// In de, this message translates to:
  /// **'KI-Entrauschen: erst das Modell unter Einstellungen → KI-Modelle laden'**
  String get entwEntrauschenModellFehlt;

  /// No description provided for @entwEntrauschenTitel.
  ///
  /// In de, this message translates to:
  /// **'KI-Entrauschen'**
  String get entwEntrauschenTitel;

  /// No description provided for @entwEntrauschenText.
  ///
  /// In de, this message translates to:
  /// **'Das Foto geht in seiner jetzigen Entwicklung in voller Grösse durch ein Netz, das auf echtem Sensorrauschen trainiert ist. Das Ergebnis wird wie eine Restaurierung angezeigt und lässt sich mit „Restaurierung entfernen“ wieder zurücknehmen. Feine Strukturen glättet das Netz mit – mit der Stärke lässt sich davon etwas zurückholen.'**
  String get entwEntrauschenText;

  /// No description provided for @entwEntrauschenStaerke.
  ///
  /// In de, this message translates to:
  /// **'Stärke {prozent} %'**
  String entwEntrauschenStaerke(String prozent);

  /// No description provided for @entwEntrauschenLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Entrausche … {fertig} von {gesamt} Kacheln'**
  String entwEntrauschenLaeuft(int fertig, int gesamt);

  /// No description provided for @entwEntrauschenFertig.
  ///
  /// In de, this message translates to:
  /// **'Entrauscht.'**
  String get entwEntrauschenFertig;

  /// No description provided for @entwEntrauschenFehler.
  ///
  /// In de, this message translates to:
  /// **'Entrauschen fehlgeschlagen: {grund}'**
  String entwEntrauschenFehler(String grund);

  /// No description provided for @modellEsrganLizenz.
  ///
  /// In de, this message translates to:
  /// **'BSD-3-Clause (Real-ESRGAN-Originalgewichte)'**
  String get modellEsrganLizenz;

  /// No description provided for @modellEnDeTitel.
  ///
  /// In de, this message translates to:
  /// **'Übersetzung Englisch → Deutsch – OPUS-MT'**
  String get modellEnDeTitel;

  /// No description provided for @modellEnDeText.
  ///
  /// In de, this message translates to:
  /// **'Übersetzt die automatisch erzeugten Bildbeschreibungen ins Deutsche. Das Beschreibungsmodell selbst liefert nur Englisch; ohne diese Ergänzung muss man auf Englisch suchen, was man auf Deutsch sieht. Rund 100 MB.'**
  String get modellEnDeText;

  /// No description provided for @modellEnDeLizenz.
  ///
  /// In de, this message translates to:
  /// **'Apache-2.0 (Basis: Helsinki-NLP/opus-mt-en-de, ONNX-Port: Xenova)'**
  String get modellEnDeLizenz;

  /// No description provided for @modellDeEnTitel.
  ///
  /// In de, this message translates to:
  /// **'Übersetzung Deutsch → Englisch – OPUS-MT'**
  String get modellDeEnTitel;

  /// No description provided for @modellDeEnText.
  ///
  /// In de, this message translates to:
  /// **'Übersetzt deutsche Suchanfragen und Schlagwörter, bevor sie an die KI-Bildsuche gehen – deren Text-Encoder versteht nur Englisch. Rund 100 MB.'**
  String get modellDeEnText;

  /// No description provided for @modellDeEnLizenz.
  ///
  /// In de, this message translates to:
  /// **'Apache-2.0 (Basis: Helsinki-NLP/opus-mt-de-en, ONNX-Port: Xenova)'**
  String get modellDeEnLizenz;

  /// No description provided for @werkzKeineUnbewerteten.
  ///
  /// In de, this message translates to:
  /// **'Keine unbewerteten Fotos gefunden.'**
  String get werkzKeineUnbewerteten;

  /// No description provided for @werkzKeinePassenden.
  ///
  /// In de, this message translates to:
  /// **'Keine passenden Fotos gefunden.'**
  String get werkzKeinePassenden;

  /// No description provided for @werkzGesichterScannenTitel.
  ///
  /// In de, this message translates to:
  /// **'Gesichter scannen'**
  String get werkzGesichterScannenTitel;

  /// No description provided for @werkzScanneNeue.
  ///
  /// In de, this message translates to:
  /// **'Scanne neue Fotos …'**
  String get werkzScanneNeue;

  /// No description provided for @werkzScanneAlle.
  ///
  /// In de, this message translates to:
  /// **'Scanne alle Fotos erneut …'**
  String get werkzScanneAlle;

  /// No description provided for @werkzErstelleFehlende.
  ///
  /// In de, this message translates to:
  /// **'Erstelle fehlende Vorschaubilder …'**
  String get werkzErstelleFehlende;

  /// No description provided for @werkzErstelleAlle.
  ///
  /// In de, this message translates to:
  /// **'Erstelle alle Vorschaubilder neu …'**
  String get werkzErstelleAlle;

  /// No description provided for @werkzRendereNeu.
  ///
  /// In de, this message translates to:
  /// **'Rendere entwickelte Fotos neu …'**
  String get werkzRendereNeu;

  /// No description provided for @werkzKeineEntwickelten.
  ///
  /// In de, this message translates to:
  /// **'Keine entwickelten Fotos gefunden.'**
  String get werkzKeineEntwickelten;

  /// No description provided for @werkzRendernBilanz.
  ///
  /// In de, this message translates to:
  /// **'{getan} von {gesamt} neu gerendert – {uebersprungen, plural, =1{ein Foto blieb, wie es war} other{{uebersprungen} Fotos blieben, wie sie waren}}: Ihre Farbtabelle fehlt auf diesem Rechner, oder das Rendern scheiterte.'**
  String werkzRendernBilanz(int getan, int gesamt, int uebersprungen);

  /// No description provided for @werkzPruefeLivePhotos.
  ///
  /// In de, this message translates to:
  /// **'Prüfe auf Live-Photo-Paare …'**
  String get werkzPruefeLivePhotos;

  /// No description provided for @werkzKeineUnverknuepften.
  ///
  /// In de, this message translates to:
  /// **'Keine unverknüpften Fotos gefunden.'**
  String get werkzKeineUnverknuepften;

  /// No description provided for @werkzBerechneEmbeddings.
  ///
  /// In de, this message translates to:
  /// **'Berechne CLIP-Embeddings …'**
  String get werkzBerechneEmbeddings;

  /// No description provided for @werkzAlleHabenEmbedding.
  ///
  /// In de, this message translates to:
  /// **'Alle Fotos haben bereits ein Embedding.'**
  String get werkzAlleHabenEmbedding;

  /// No description provided for @werkzBerechneKiTags.
  ///
  /// In de, this message translates to:
  /// **'Berechne KI-Tags …'**
  String get werkzBerechneKiTags;

  /// No description provided for @werkzLeseOrte.
  ///
  /// In de, this message translates to:
  /// **'Lese Orte aus Fotos ein …'**
  String get werkzLeseOrte;

  /// No description provided for @werkzAlleHabenOrt.
  ///
  /// In de, this message translates to:
  /// **'Alle Fotos haben bereits einen Ort (oder keine EXIF-GPS-Daten).'**
  String get werkzAlleHabenOrt;

  /// No description provided for @werkzLoeseOrteAuf.
  ///
  /// In de, this message translates to:
  /// **'Löse Land/Bundesland/Stadt auf …'**
  String get werkzLoeseOrteAuf;

  /// No description provided for @werkzAlleAufgeloest.
  ///
  /// In de, this message translates to:
  /// **'Alle Fotos mit bekanntem Ort sind bereits aufgelöst.'**
  String get werkzAlleAufgeloest;

  /// No description provided for @werkzLeseKameradaten.
  ///
  /// In de, this message translates to:
  /// **'Lese Kameradaten aus Fotos ein …'**
  String get werkzLeseKameradaten;

  /// No description provided for @werkzAlleHabenKameradaten.
  ///
  /// In de, this message translates to:
  /// **'Alle Fotos haben bereits Kameradaten (oder keine passenden EXIF-Daten).'**
  String get werkzAlleHabenKameradaten;

  /// No description provided for @werkzSchreibeXmp.
  ///
  /// In de, this message translates to:
  /// **'Schreibe XMP-Sidecars …'**
  String get werkzSchreibeXmp;

  /// No description provided for @werkzXmpBilanz.
  ///
  /// In de, this message translates to:
  /// **'{geschrieben} von {gesamt} geschrieben, {uebersprungen} übersprungen (unlesbar oder doppelt)'**
  String werkzXmpBilanz(int geschrieben, int gesamt, int uebersprungen);

  /// No description provided for @werkzKeineFotosGesperrt.
  ///
  /// In de, this message translates to:
  /// **'Keine Fotos gefunden (gesperrte Fotos werden übersprungen).'**
  String get werkzKeineFotosGesperrt;

  /// No description provided for @werkzErkenneText.
  ///
  /// In de, this message translates to:
  /// **'Erkenne Text in Fotos …'**
  String get werkzErkenneText;

  /// No description provided for @werkzAlleTextDurchsucht.
  ///
  /// In de, this message translates to:
  /// **'Alle Fotos wurden bereits nach Text durchsucht.'**
  String get werkzAlleTextDurchsucht;

  /// No description provided for @werkzErzeugeBeschreibungen.
  ///
  /// In de, this message translates to:
  /// **'Erzeuge Bildbeschreibungen …'**
  String get werkzErzeugeBeschreibungen;

  /// No description provided for @werkzAlleHabenBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Alle Fotos haben bereits eine KI-Beschreibung.'**
  String get werkzAlleHabenBeschreibung;

  /// No description provided for @werkzBerechneUnschaerfe.
  ///
  /// In de, this message translates to:
  /// **'Berechne Unschärfe-Scores …'**
  String get werkzBerechneUnschaerfe;

  /// No description provided for @werkzAlleHabenUnschaerfe.
  ///
  /// In de, this message translates to:
  /// **'Für alle Fotos wurde bereits ein Unschärfe-Score berechnet.'**
  String get werkzAlleHabenUnschaerfe;

  /// No description provided for @werkzAbschnittStatistik.
  ///
  /// In de, this message translates to:
  /// **'Statistik'**
  String get werkzAbschnittStatistik;

  /// No description provided for @werkzAnalyseseiteTitel.
  ///
  /// In de, this message translates to:
  /// **'Analyseseite'**
  String get werkzAnalyseseiteTitel;

  /// No description provided for @werkzAnalyseseiteText.
  ///
  /// In de, this message translates to:
  /// **'Anzahl Fotos/Videos, Speicherplatz, Aufnahmen pro Jahr/Monat, häufigste Kameras'**
  String get werkzAnalyseseiteText;

  /// No description provided for @werkzAbschnittGesichtserkennung.
  ///
  /// In de, this message translates to:
  /// **'Gesichtserkennung'**
  String get werkzAbschnittGesichtserkennung;

  /// No description provided for @werkzSchwelleLabel.
  ///
  /// In de, this message translates to:
  /// **'Ähnlichkeitsschwelle für\n\"Ähnliche mit auswählen\"'**
  String get werkzSchwelleLabel;

  /// No description provided for @werkzSchwelleErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Höhere Werte = strengerer Abgleich (weniger, aber sicherere Treffer). Gilt für den Button \"Ähnliche mit auswählen\" im Personen-Tab bei \"Unbenannte Gesichter\".'**
  String get werkzSchwelleErklaerung;

  /// No description provided for @werkzAbschnittVorschau.
  ///
  /// In de, this message translates to:
  /// **'Vorschaubilder'**
  String get werkzAbschnittVorschau;

  /// No description provided for @werkzHeicTitel.
  ///
  /// In de, this message translates to:
  /// **'HEIC/HEIF & RAW-Unterstützung'**
  String get werkzHeicTitel;

  /// No description provided for @werkzHeicAktiv.
  ///
  /// In de, this message translates to:
  /// **'Aktiv – iPhone-Fotos (HEIC) und RAW-Dateien (DNG, CR2/CR3, NEF, ARW, RAF, ORF, RW2 & Co.) werden über die native macOS-Bildkonvertierung unterstützt.'**
  String get werkzHeicAktiv;

  /// No description provided for @werkzHeicInaktiv.
  ///
  /// In de, this message translates to:
  /// **'Inaktiv – native Swift-Datei muss noch ins Xcode-Projekt eingebunden werden (siehe README). JPG/PNG/WebP/GIF/BMP/TIFF funktionieren auch ohne das.'**
  String get werkzHeicInaktiv;

  /// Statuszeile der Bildumwandlung, wenn alle externen Werkzeuge da sind
  ///
  /// In de, this message translates to:
  /// **'Aktiv – iPhone-Fotos (HEIC) und RAW-Dateien (DNG, CR2/CR3, NEF, ARW, RAF, ORF, RW2 & Co.) werden über die mitgelieferten Werkzeuge unterstützt.'**
  String get werkzHeicWerkzeugeAktiv;

  /// Statuszeile der Bildumwandlung, wenn Werkzeuge fehlen
  ///
  /// In de, this message translates to:
  /// **'Eingeschränkt – es fehlen: {namen}. Die davon abhängigen Formate bleiben ohne Vorschau; JPG/PNG/WebP/GIF/BMP/TIFF funktionieren weiter.'**
  String werkzHeicWerkzeugeFehlen(String namen);

  /// No description provided for @werkzNeuRendernTitel.
  ///
  /// In de, this message translates to:
  /// **'Entwickelte Fotos neu rendern'**
  String get werkzNeuRendernTitel;

  /// No description provided for @werkzAbschnittOrte.
  ///
  /// In de, this message translates to:
  /// **'Orte'**
  String get werkzAbschnittOrte;

  /// No description provided for @werkzOrteAufloesenTitel.
  ///
  /// In de, this message translates to:
  /// **'Land/Bundesland/Stadt auflösen'**
  String get werkzOrteAufloesenTitel;

  /// No description provided for @werkzAbschnittKamera.
  ///
  /// In de, this message translates to:
  /// **'Kamera'**
  String get werkzAbschnittKamera;

  /// No description provided for @werkzPresetsTitel.
  ///
  /// In de, this message translates to:
  /// **'Kamera-Presets verwalten'**
  String get werkzPresetsTitel;

  /// No description provided for @werkzPresetsText.
  ///
  /// In de, this message translates to:
  /// **'Fotos einer bestimmten Kamera automatisch beim Import einem Album/Tag zuordnen oder favorisieren – analog zu Digikams \"Kamera für den Import voreinstellen\".'**
  String get werkzPresetsText;

  /// No description provided for @werkzRegelnTitel.
  ///
  /// In de, this message translates to:
  /// **'Automatisierungsregeln verwalten'**
  String get werkzRegelnTitel;

  /// No description provided for @werkzRegelnText.
  ///
  /// In de, this message translates to:
  /// **'Fotos automatisch anhand von Ort, KI-Tag oder Aufnahmedatum einem Album/Tag zuordnen oder favorisieren – wie Kamera-Presets, nur für andere Bedingungen.'**
  String get werkzRegelnText;

  /// No description provided for @werkzAllesNachholenTitel.
  ///
  /// In de, this message translates to:
  /// **'Alle Auswertungen jetzt nachholen'**
  String get werkzAllesNachholenTitel;

  /// No description provided for @werkzAllesNachholenText.
  ///
  /// In de, this message translates to:
  /// **'Startet alle rechenintensiven Schritte nacheinander im Hintergrund: Bildanalyse (Unschärfe, Gesichter, Bildsuche), Videobilder, Texterkennung, Schlagwörter, Tiere, Bildbeschreibung, Spracherkennung und Wiedererkennung benannter Personen. Jeder Schritt überspringt, was er schon hat – die App bleibt bedienbar.'**
  String get werkzAllesNachholenText;

  /// No description provided for @werkzAbschnittBibliothek.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek'**
  String get werkzAbschnittBibliothek;

  /// No description provided for @werkzSichtenTitel.
  ///
  /// In de, this message translates to:
  /// **'Unbewertete Fotos sichten'**
  String get werkzSichtenTitel;

  /// No description provided for @werkzSichtenText.
  ///
  /// In de, this message translates to:
  /// **'Öffnet alle noch unbewerteten Fotos/Videos im Vollbild-Sichtungs-Modus, zum schnellen Durchgehen und Bewerten.'**
  String get werkzSichtenText;

  /// No description provided for @werkzDuplikateTitel.
  ///
  /// In de, this message translates to:
  /// **'Duplikate & ähnliche Fotos suchen'**
  String get werkzDuplikateTitel;

  /// No description provided for @werkzDuplikateText.
  ///
  /// In de, this message translates to:
  /// **'Auf Basis der CLIP-Bild-Embeddings'**
  String get werkzDuplikateText;

  /// No description provided for @aufrTitel.
  ///
  /// In de, this message translates to:
  /// **'Aufräumen'**
  String get aufrTitel;

  /// No description provided for @aufrText.
  ///
  /// In de, this message translates to:
  /// **'Listen zum Durchsehen: Bildschirmfotos, Empfangenes, Unscharfes, die größten Videos und Monat für Monat. Je Foto behalten, ins Archiv oder in den Papierkorb.'**
  String get aufrText;

  /// No description provided for @aufrListeBildschirmfotos.
  ///
  /// In de, this message translates to:
  /// **'Bildschirmfotos'**
  String get aufrListeBildschirmfotos;

  /// No description provided for @aufrListeBildschirmfotosText.
  ///
  /// In de, this message translates to:
  /// **'Nach dem Dateinamen oder PNG ohne Kameradaten'**
  String get aufrListeBildschirmfotosText;

  /// No description provided for @aufrListeEmpfangen.
  ///
  /// In de, this message translates to:
  /// **'Empfangenes'**
  String get aufrListeEmpfangen;

  /// No description provided for @aufrListeEmpfangenText.
  ///
  /// In de, this message translates to:
  /// **'Bilder aus Messengern und Fotos ohne Kameradaten'**
  String get aufrListeEmpfangenText;

  /// No description provided for @aufrListeUnscharf.
  ///
  /// In de, this message translates to:
  /// **'Unscharfes'**
  String get aufrListeUnscharf;

  /// No description provided for @aufrListeUnscharfText.
  ///
  /// In de, this message translates to:
  /// **'Das unschärfste Foto zuerst'**
  String get aufrListeUnscharfText;

  /// No description provided for @aufrListeGrosseVideos.
  ///
  /// In de, this message translates to:
  /// **'Größte Videos'**
  String get aufrListeGrosseVideos;

  /// No description provided for @aufrListeGrosseVideosText.
  ///
  /// In de, this message translates to:
  /// **'Das größte Video zuerst'**
  String get aufrListeGrosseVideosText;

  /// No description provided for @aufrListeMonat.
  ///
  /// In de, this message translates to:
  /// **'Monat für Monat'**
  String get aufrListeMonat;

  /// No description provided for @aufrListeMonatText.
  ///
  /// In de, this message translates to:
  /// **'Alles aus einem Monat, der älteste zuerst'**
  String get aufrListeMonatText;

  /// No description provided for @aufrAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Aufnahme} other{{anzahl} Aufnahmen}} · {groesse}'**
  String aufrAnzahl(int anzahl, String groesse);

  /// No description provided for @aufrNichts.
  ///
  /// In de, this message translates to:
  /// **'Hier ist nichts mehr durchzusehen.'**
  String get aufrNichts;

  /// No description provided for @aufrDurchsehen.
  ///
  /// In de, this message translates to:
  /// **'Durchsehen'**
  String get aufrDurchsehen;

  /// No description provided for @aufrBehalten.
  ///
  /// In de, this message translates to:
  /// **'Behalten'**
  String get aufrBehalten;

  /// No description provided for @aufrArchiv.
  ///
  /// In de, this message translates to:
  /// **'Archiv'**
  String get aufrArchiv;

  /// No description provided for @aufrPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb'**
  String get aufrPapierkorb;

  /// No description provided for @aufrSpaeter.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get aufrSpaeter;

  /// No description provided for @aufrTasten.
  ///
  /// In de, this message translates to:
  /// **'Tasten: → behalten, ↑ Archiv, ← oder Entf Papierkorb, ↓ später, Z rückgängig. Oder wischen: rechts, oben, links.'**
  String get aufrTasten;

  /// No description provided for @aufrPosition.
  ///
  /// In de, this message translates to:
  /// **'{nummer} von {gesamt}'**
  String aufrPosition(int nummer, int gesamt);

  /// No description provided for @aufrVorgemerkt.
  ///
  /// In de, this message translates to:
  /// **'Für den Papierkorb vorgemerkt'**
  String get aufrVorgemerkt;

  /// No description provided for @aufrFertigTitel.
  ///
  /// In de, this message translates to:
  /// **'Durchgesehen'**
  String get aufrFertigTitel;

  /// No description provided for @aufrBilanz.
  ///
  /// In de, this message translates to:
  /// **'{behalten} behalten, {archiv} ins Archiv, {papierkorb} für den Papierkorb vorgemerkt.'**
  String aufrBilanz(int behalten, int archiv, int papierkorb);

  /// No description provided for @aufrPapierkorbFrage.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Aufnahme} other{{anzahl} Aufnahmen}} in den Papierkorb legen? Sobald er geleert ist, werden {groesse} frei.'**
  String aufrPapierkorbFrage(int anzahl, String groesse);

  /// No description provided for @aufrInDenPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'In den Papierkorb legen'**
  String get aufrInDenPapierkorb;

  /// No description provided for @aufrVerwerfen.
  ///
  /// In de, this message translates to:
  /// **'Vormerkungen verwerfen'**
  String get aufrVerwerfen;

  /// No description provided for @aufrWeiter.
  ///
  /// In de, this message translates to:
  /// **'Weiter durchsehen'**
  String get aufrWeiter;

  /// No description provided for @aufrGewonnen.
  ///
  /// In de, this message translates to:
  /// **'{groesse} gewonnen, sobald der Papierkorb geleert ist.'**
  String aufrGewonnen(String groesse);

  /// No description provided for @aufrNichtsGewonnen.
  ///
  /// In de, this message translates to:
  /// **'Kein Platz gewonnen: Nichts ging in den Papierkorb.'**
  String get aufrNichtsGewonnen;

  /// No description provided for @aufrInPapierkorbGelegt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Aufnahme} other{{anzahl} Aufnahmen}} in den Papierkorb gelegt.'**
  String aufrInPapierkorbGelegt(int anzahl);

  /// No description provided for @werkzStapelTitel.
  ///
  /// In de, this message translates to:
  /// **'Serienbilder gruppieren'**
  String get werkzStapelTitel;

  /// No description provided for @werkzStapelText.
  ///
  /// In de, this message translates to:
  /// **'Findet zeitlich nahe, ähnliche Fotos (z.B. Serienbilder) und fasst sie auf Wunsch zu einem Stapel mit einem Titelbild zusammen.'**
  String get werkzStapelText;

  /// No description provided for @werkzIntegritaetTitel.
  ///
  /// In de, this message translates to:
  /// **'Bibliotheks-Integritätsprüfung'**
  String get werkzIntegritaetTitel;

  /// No description provided for @werkzIntegritaetText.
  ///
  /// In de, this message translates to:
  /// **'Gleicht die Datenbank gegen die tatsächlichen Dateien auf der Platte ab: fehlende Dateien, verwaiste Dateien, optional Prüfsummen-Abweichungen.'**
  String get werkzIntegritaetText;

  /// No description provided for @werkzAbschnittInterop.
  ///
  /// In de, this message translates to:
  /// **'Interoperabilität'**
  String get werkzAbschnittInterop;

  /// No description provided for @werkzXmpSchreibenTitel.
  ///
  /// In de, this message translates to:
  /// **'XMP-Sidecars schreiben'**
  String get werkzXmpSchreibenTitel;

  /// No description provided for @werkzXmpLesenTitel.
  ///
  /// In de, this message translates to:
  /// **'XMP-Sidecars einlesen'**
  String get werkzXmpLesenTitel;

  /// No description provided for @werkzXmpLesenText.
  ///
  /// In de, this message translates to:
  /// **'Liest vorhandene .xmp-Dateien (z.B. extern in Lightroom/darktable/digiKam bearbeitet) und zeigt Abweichungen zur Datenbank – Bewertung, Farbmarkierung, Beschreibung, Tags, Standort.'**
  String get werkzXmpLesenText;

  /// No description provided for @sichtungHilfeleiste.
  ///
  /// In de, this message translates to:
  /// **'{aktuell} / {gesamt}   ·   0–5 Bewertung   ·   ⇧ + Ziffer: und weiter   ·   ⌫ Ablehnen   ·   ← → weiter'**
  String sichtungHilfeleiste(int aktuell, int gesamt);

  /// No description provided for @sichtungWeiterNachBewertung.
  ///
  /// In de, this message translates to:
  /// **'Nach dem Bewerten weiter: Ziffern gehen auch ohne Umschalt zum nächsten Foto'**
  String get sichtungWeiterNachBewertung;

  /// No description provided for @ansicht360.
  ///
  /// In de, this message translates to:
  /// **'360°-Ansicht'**
  String get ansicht360;

  /// Knopf unter den ausgewählten Gesichtern – knapper als der Dialogtitel.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} zuordnen'**
  String personenZuordnenKnopf(int anzahl);

  /// No description provided for @aufgStatus.
  ///
  /// In de, this message translates to:
  /// **'Status'**
  String get aufgStatus;

  /// No description provided for @aufgBereit.
  ///
  /// In de, this message translates to:
  /// **'Bereit'**
  String get aufgBereit;

  /// No description provided for @aufgLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Auswertung läuft im Hintergrund.'**
  String get aufgLaeuft;

  /// No description provided for @aufgServerWertetAus.
  ///
  /// In de, this message translates to:
  /// **'Diese Bibliothek ist mit dem Server verbunden – ausgewertet wird dort. Die Ergebnisse kommen mit dem Abgleich.'**
  String get aufgServerWertetAus;

  /// No description provided for @aufgJetztStarten.
  ///
  /// In de, this message translates to:
  /// **'Jetzt starten'**
  String get aufgJetztStarten;

  /// No description provided for @aufgWartend.
  ///
  /// In de, this message translates to:
  /// **'Wartend'**
  String get aufgWartend;

  /// No description provided for @aufgWenigerGleichzeitig.
  ///
  /// In de, this message translates to:
  /// **'Eine weniger'**
  String get aufgWenigerGleichzeitig;

  /// No description provided for @aufgMehrGleichzeitig.
  ///
  /// In de, this message translates to:
  /// **'Eine mehr'**
  String get aufgMehrGleichzeitig;

  /// No description provided for @aufgBetrifft.
  ///
  /// In de, this message translates to:
  /// **'Betrifft'**
  String get aufgBetrifft;

  /// No description provided for @aufgStufe.
  ///
  /// In de, this message translates to:
  /// **'{stufe} ({erledigt}/{gesamt}) – Stufe {nummer}/{stufenGesamt}'**
  String aufgStufe(
    String stufe,
    int erledigt,
    int gesamt,
    int nummer,
    int stufenGesamt,
  );

  /// No description provided for @aufgModellNoetig.
  ///
  /// In de, this message translates to:
  /// **'Dafür wird zuerst {modell} benötigt ({wo}).'**
  String aufgModellNoetig(String modell, String wo);

  /// No description provided for @aufgYunetModell.
  ///
  /// In de, this message translates to:
  /// **'das YuNet-Modell'**
  String get aufgYunetModell;

  /// No description provided for @aufgClipModell.
  ///
  /// In de, this message translates to:
  /// **'das CLIP-Modell'**
  String get aufgClipModell;

  /// No description provided for @aufgBeschreibungsmodell.
  ///
  /// In de, this message translates to:
  /// **'das Bildbeschreibungs-Modell'**
  String get aufgBeschreibungsmodell;

  /// No description provided for @aufgGeoDatensatz.
  ///
  /// In de, this message translates to:
  /// **'der GeoNames-Datensatz'**
  String get aufgGeoDatensatz;

  /// No description provided for @aufgWoModelle.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen → KI-Modelle'**
  String get aufgWoModelle;

  /// No description provided for @aufgWoStandortdaten.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen → Standortdaten'**
  String get aufgWoStandortdaten;

  /// No description provided for @aufgGesichterText.
  ///
  /// In de, this message translates to:
  /// **'Erkennt und ordnet Gesichter zu, sofern das YuNet-Modell installiert ist.'**
  String get aufgGesichterText;

  /// No description provided for @aufgVorschauText.
  ///
  /// In de, this message translates to:
  /// **'Erzeugt Miniaturen und Vorschauen für Fotos und Videos. Bei einem Video entsteht dabei ein Standbild aus der ersten Sekunde – erst damit kann es überhaupt ausgewertet werden (Beschreibung, Schlagwörter, Gesichter, Text). Nach diesem Lauf lohnen die übrigen Aufgaben einen Durchgang.'**
  String get aufgVorschauText;

  /// No description provided for @aufgFehlende.
  ///
  /// In de, this message translates to:
  /// **'Fehlende'**
  String get aufgFehlende;

  /// No description provided for @aufgModusDarktable.
  ///
  /// In de, this message translates to:
  /// **'Namen wie darktable'**
  String get aufgModusDarktable;

  /// No description provided for @aufgGesichtsschaerfeTitel.
  ///
  /// In de, this message translates to:
  /// **'Gesichtsschärfe'**
  String get aufgGesichtsschaerfeTitel;

  /// No description provided for @aufgGesichtsschaerfeText.
  ///
  /// In de, this message translates to:
  /// **'Misst für jedes erkannte Gesicht, wie scharf es ist – auf dem bereits gespeicherten Ausschnitt, ohne die Fotos erneut zu dekodieren. Beim Sichten warnt die App danach, wenn auch das schärfste Gesicht einer Aufnahme unscharf ist.'**
  String get aufgGesichtsschaerfeText;

  /// No description provided for @werkzBerechneGesichtsschaerfe.
  ///
  /// In de, this message translates to:
  /// **'Gesichtsschärfe berechnen'**
  String get werkzBerechneGesichtsschaerfe;

  /// No description provided for @aufgOcrTitel.
  ///
  /// In de, this message translates to:
  /// **'Text erkennen (OCR)'**
  String get aufgOcrTitel;

  /// No description provided for @aufgOcrText.
  ///
  /// In de, this message translates to:
  /// **'Erkennt sichtbaren Text in Fotos, rein lokal über Apples Vision-Framework.'**
  String get aufgOcrText;

  /// No description provided for @aufgBeschreibungenTitel.
  ///
  /// In de, this message translates to:
  /// **'Bildbeschreibungen'**
  String get aufgBeschreibungenTitel;

  /// No description provided for @aufgBeschreibungenText.
  ///
  /// In de, this message translates to:
  /// **'Erzeugt eine kurze, englische KI-Bildunterschrift pro Foto.'**
  String get aufgBeschreibungenText;

  /// No description provided for @aufgEmbeddingsTitel.
  ///
  /// In de, this message translates to:
  /// **'CLIP-Embeddings'**
  String get aufgEmbeddingsTitel;

  /// No description provided for @aufgEmbeddingsText.
  ///
  /// In de, this message translates to:
  /// **'Grundlage für KI-Bildsuche und Duplikatsuche.'**
  String get aufgEmbeddingsText;

  /// No description provided for @aufgTiereTitel.
  ///
  /// In de, this message translates to:
  /// **'Tiere finden'**
  String get aufgTiereTitel;

  /// No description provided for @aufgTiereText.
  ///
  /// In de, this message translates to:
  /// **'Sucht auf Fotos nach Hunden, Katzen und Pferden und schneidet sie für den Reiter „Tiere“ unter Personen aus. Mit der Bildsuche (CLIP) nur auf Fotos, auf denen sie ein Tier vermutet.'**
  String get aufgTiereText;

  /// No description provided for @aufgKiTagsTitel.
  ///
  /// In de, this message translates to:
  /// **'KI-Tags'**
  String get aufgKiTagsTitel;

  /// No description provided for @aufgKiTagsText.
  ///
  /// In de, this message translates to:
  /// **'Ordnet Fotos automatisch passende Tags aus dem Vokabular zu (auf CLIP-Basis).'**
  String get aufgKiTagsText;

  /// No description provided for @aufgUnschaerfeTitel.
  ///
  /// In de, this message translates to:
  /// **'Unschärfe'**
  String get aufgUnschaerfeTitel;

  /// No description provided for @aufgUnschaerfeText.
  ///
  /// In de, this message translates to:
  /// **'Ermöglicht den Suchfilter \"Nur unscharfe Fotos anzeigen\".'**
  String get aufgUnschaerfeText;

  /// No description provided for @aufgOrteTitel.
  ///
  /// In de, this message translates to:
  /// **'Orte einlesen'**
  String get aufgOrteTitel;

  /// No description provided for @aufgOrteText.
  ///
  /// In de, this message translates to:
  /// **'Liest EXIF-GPS-Daten aus Fotos nachträglich ein. Die Zahl ist die der Fotos ohne Ort – wie viele davon einen in der Datei tragen, weiss erst der Durchgang.'**
  String get aufgOrteText;

  /// No description provided for @aufgOrteAufloesenText.
  ///
  /// In de, this message translates to:
  /// **'Ordnet dem GPS-Ort eines Fotos Land, Bundesland/Provinz und Stadt zu.'**
  String get aufgOrteAufloesenText;

  /// No description provided for @aufgKameraTitel.
  ///
  /// In de, this message translates to:
  /// **'Kameradaten einlesen'**
  String get aufgKameraTitel;

  /// No description provided for @aufgKameraText.
  ///
  /// In de, this message translates to:
  /// **'Liest Kamera, Objektiv, Brennweite, Blende, ISO und Belichtungszeit aus den Metadaten ein – bei Fotos aus EXIF, bei Videos aus dem Container. Die Zahl ist die der Aufnahmen ohne Kameraangabe, nach dem ersten Lauf nur die seitdem dazugekommenen; was gar keine Metadaten trägt, bleibt darunter.'**
  String get aufgKameraText;

  /// No description provided for @aufgDateiartTitel.
  ///
  /// In de, this message translates to:
  /// **'Dateiarten prüfen'**
  String get aufgDateiartTitel;

  /// No description provided for @aufgDateiartText.
  ///
  /// In de, this message translates to:
  /// **'Manche Standbilder kommen unter einem Videonamen an – als Video geführt fallen sie aus jeder Auswertung heraus, bekommen kein Vorschaubild und keinen Ort. Der Lauf sieht in die Bytes und berichtigt die Art. Danach lohnt ein Durchgang der übrigen Aufgaben.'**
  String get aufgDateiartText;

  /// No description provided for @werkzPruefeDateiarten.
  ///
  /// In de, this message translates to:
  /// **'Prüfe Dateiarten …'**
  String get werkzPruefeDateiarten;

  /// No description provided for @werkzAlleArtenStimmen.
  ///
  /// In de, this message translates to:
  /// **'Alle Aufnahmen sind richtig eingeordnet.'**
  String get werkzAlleArtenStimmen;

  /// No description provided for @aufgLivePhotoTitel.
  ///
  /// In de, this message translates to:
  /// **'Live-Photo-Paare prüfen'**
  String get aufgLivePhotoTitel;

  /// No description provided for @aufgLivePhotoText.
  ///
  /// In de, this message translates to:
  /// **'Verknüpft HEIC/JPG-Standbilder mit gleichnamigen MOV-Videos und löst aus Motion Photos von Google und Samsung das Video, das im JPEG steckt. Falsch verknüpfte Paare – Foto und Video liegen zeitlich weit auseinander – löst sie wieder. Die Zahl ist die der Fotos ohne Partner – die allermeisten haben keinen und bekommen auch keinen. Nach dem ersten Lauf zählt sie nur noch, was seitdem dazugekommen ist.'**
  String get aufgLivePhotoText;

  /// No description provided for @aufgRendernText.
  ///
  /// In de, this message translates to:
  /// **'Rendert Fotos mit gespeicherten Entwicklungs-Anpassungen unverändert neu.'**
  String get aufgRendernText;

  /// No description provided for @aufgXmpText.
  ///
  /// In de, this message translates to:
  /// **'Legt für jedes Foto eine .xmp-Datei für Lightroom/darktable/digiKam daneben ab. Liegt dort schon eine von darktable oder Lightroom, kommen nur Sterne, Farbmarke, Beschreibung, Schlagwörter und Ort hinein – deren Bearbeitung bleibt.'**
  String get aufgXmpText;

  /// No description provided for @auswAufheben.
  ///
  /// In de, this message translates to:
  /// **'Auswahl aufheben'**
  String get auswAufheben;

  /// No description provided for @auswAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} ausgewählt'**
  String auswAnzahl(int anzahl);

  /// No description provided for @auswFavorisieren.
  ///
  /// In de, this message translates to:
  /// **'Favorisieren'**
  String get auswFavorisieren;

  /// No description provided for @auswZuAlbum.
  ///
  /// In de, this message translates to:
  /// **'Zu Album hinzufügen'**
  String get auswZuAlbum;

  /// No description provided for @auswTagHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Tag hinzufügen'**
  String get auswTagHinzufuegen;

  /// No description provided for @auswBewertungSetzen.
  ///
  /// In de, this message translates to:
  /// **'Bewertung setzen'**
  String get auswBewertungSetzen;

  /// No description provided for @auswFarbeSetzen.
  ///
  /// In de, this message translates to:
  /// **'Farbmarkierung setzen'**
  String get auswFarbeSetzen;

  /// No description provided for @auswMetadaten.
  ///
  /// In de, this message translates to:
  /// **'Metadaten bearbeiten'**
  String get auswMetadaten;

  /// No description provided for @auswEntwicklungUebertragen.
  ///
  /// In de, this message translates to:
  /// **'Kopierte Entwicklung übertragen'**
  String get auswEntwicklungUebertragen;

  /// No description provided for @auswExportieren.
  ///
  /// In de, this message translates to:
  /// **'Exportieren'**
  String get auswExportieren;

  /// No description provided for @allgLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get allgLoeschen;

  /// No description provided for @allgHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Hinzufügen'**
  String get allgHinzufuegen;

  /// No description provided for @allgWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Wählen'**
  String get allgWaehlen;

  /// No description provided for @auswBewertungTitel.
  ///
  /// In de, this message translates to:
  /// **'Bewertung für {anzahl} Foto(s)'**
  String auswBewertungTitel(int anzahl);

  /// No description provided for @auswKeineBewertung.
  ///
  /// In de, this message translates to:
  /// **'Keine Bewertung'**
  String get auswKeineBewertung;

  /// No description provided for @auswFarbeTitel.
  ///
  /// In de, this message translates to:
  /// **'Farbmarkierung für {anzahl} Foto(s)'**
  String auswFarbeTitel(int anzahl);

  /// No description provided for @auswKeineFarbe.
  ///
  /// In de, this message translates to:
  /// **'Keine Farbe'**
  String get auswKeineFarbe;

  /// No description provided for @auswMetadatenTitel.
  ///
  /// In de, this message translates to:
  /// **'Metadaten für {anzahl} Foto(s) bearbeiten'**
  String auswMetadatenTitel(int anzahl);

  /// No description provided for @auswBeschreibungFeld.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung (überschreibt bestehende)'**
  String get auswBeschreibungFeld;

  /// No description provided for @auswDatumUnveraendert.
  ///
  /// In de, this message translates to:
  /// **'Datum unverändert lassen'**
  String get auswDatumUnveraendert;

  /// No description provided for @auswDatumGesetzt.
  ///
  /// In de, this message translates to:
  /// **'Datum: {datum}'**
  String auswDatumGesetzt(String datum);

  /// No description provided for @auswOrtHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ort (unverändert lassen: nicht antippen)'**
  String get auswOrtHinweis;

  /// No description provided for @auswOrtEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Ort entfernen'**
  String get auswOrtEntfernen;

  /// No description provided for @auswKiUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Wo keine Beschreibung steht, die KI-Beschreibung übernehmen'**
  String get auswKiUebernehmen;

  /// No description provided for @auswTagTitel.
  ///
  /// In de, this message translates to:
  /// **'Tag zu {anzahl} Foto(s) hinzufügen'**
  String auswTagTitel(int anzahl);

  /// No description provided for @auswTagFeld.
  ///
  /// In de, this message translates to:
  /// **'Tag'**
  String get auswTagFeld;

  /// No description provided for @auswExportTitel.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Foto(s) exportieren'**
  String auswExportTitel(int anzahl);

  /// No description provided for @auswVorgabeAnwenden.
  ///
  /// In de, this message translates to:
  /// **'Vorgabe anwenden'**
  String get auswVorgabeAnwenden;

  /// No description provided for @auswVorgabeAnwendenTitel.
  ///
  /// In de, this message translates to:
  /// **'Vorgabe auf {anzahl} Foto(s) anwenden'**
  String auswVorgabeAnwendenTitel(int anzahl);

  /// No description provided for @auswUebertragenTitel.
  ///
  /// In de, this message translates to:
  /// **'Entwicklung auf {anzahl} Foto(s) übertragen?'**
  String auswUebertragenTitel(int anzahl);

  /// No description provided for @auswUebertragenText.
  ///
  /// In de, this message translates to:
  /// **'Übernommen wird alles, was für das ganze Bild gilt: Belichtung, Weissabgleich, Kontrast, Lichter, Schatten, Struktur, Klarheit, Dunst entfernen, Schärfe, Rauschunterdrückung, Vignettierung, Körnung, Farbsaum, Objektivkorrektur, Farbtabelle, Tonwertkurve und Farbmischer. Jedes Foto wird dabei neu gerendert.\n\nMasken werden nicht übertragen. Der bisherige Stand jedes Fotos bleibt in dessen Verlauf erhalten.'**
  String get auswUebertragenText;

  /// No description provided for @auswUebertragen.
  ///
  /// In de, this message translates to:
  /// **'Übertragen'**
  String get auswUebertragen;

  /// No description provided for @auswUebertrageLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Übertrage Entwicklung …'**
  String get auswUebertrageLaeuft;

  /// No description provided for @auswUebertragenGescheitert.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Foto wurde nicht übertragen} other{{anzahl} Fotos wurden nicht übertragen}} – das Original oder die Farbtabelle fehlt auf diesem Rechner, oder das Rendern scheiterte: {namen}'**
  String auswUebertragenGescheitert(int anzahl, String namen);

  /// No description provided for @auswKeineGeeigneten.
  ///
  /// In de, this message translates to:
  /// **'Keine geeigneten Fotos – gesperrte Fotos und Videos bleiben aussen vor.'**
  String get auswKeineGeeigneten;

  /// No description provided for @auswZielordner.
  ///
  /// In de, this message translates to:
  /// **'Zielordner für {anzahl} Foto(s) wählen'**
  String auswZielordner(int anzahl);

  /// No description provided for @auswExportiereLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Exportiere … ({erledigt} / {gesamt})'**
  String auswExportiereLaeuft(int erledigt, int gesamt);

  /// No description provided for @auswExportFertig.
  ///
  /// In de, this message translates to:
  /// **'{erledigt} von {gesamt} Foto(s) exportiert nach {ziel}'**
  String auswExportFertig(int erledigt, int gesamt, String ziel);

  /// No description provided for @auswExportWirdAbgebrochen.
  ///
  /// In de, this message translates to:
  /// **'Wird abgebrochen … ({erledigt} / {gesamt})'**
  String auswExportWirdAbgebrochen(int erledigt, int gesamt);

  /// No description provided for @auswExportAbgebrochen.
  ///
  /// In de, this message translates to:
  /// **'Export abgebrochen: {erledigt} von {gesamt} Foto(s) liegen vollständig in {ziel}'**
  String auswExportAbgebrochen(int erledigt, int gesamt, String ziel);

  /// No description provided for @exportOriginal.
  ///
  /// In de, this message translates to:
  /// **'Original'**
  String get exportOriginal;

  /// No description provided for @exportGross.
  ///
  /// In de, this message translates to:
  /// **'Gross – 4096 px'**
  String get exportGross;

  /// No description provided for @exportWeb.
  ///
  /// In de, this message translates to:
  /// **'Web – 2048 px'**
  String get exportWeb;

  /// No description provided for @exportEmail.
  ///
  /// In de, this message translates to:
  /// **'E-Mail – 1024 px'**
  String get exportEmail;

  /// No description provided for @exportUnveraendert.
  ///
  /// In de, this message translates to:
  /// **'Datei unverändert, mit XMP-Datei daneben'**
  String get exportUnveraendert;

  /// No description provided for @einstHdrAnzeigenTitel.
  ///
  /// In de, this message translates to:
  /// **'HDR anzeigen'**
  String get einstHdrAnzeigenTitel;

  /// No description provided for @einstHdrAnzeigenText.
  ///
  /// In de, this message translates to:
  /// **'Fotos mit Gain Map – die HDR-Aufnahmen neuerer Telefone – zeigt das Vollbild auf einem HDR-Bildschirm so hell wie die Fotos-App, solange sie nicht vergrössert sind und keine Rahmen darüber liegen. Gilt für diesen Mac.'**
  String get einstHdrAnzeigenText;

  /// No description provided for @exportHdrTitel.
  ///
  /// In de, this message translates to:
  /// **'HDR erhalten'**
  String get exportHdrTitel;

  /// No description provided for @exportHdrText.
  ///
  /// In de, this message translates to:
  /// **'Fotos mit Gain Map bleiben im JPEG hell. Gilt nicht für entwickelte oder restaurierte Fotos, mit Wasserzeichen und mit einem anderen Ausgabeprofil als „Eingebetteten Farbraum beibehalten“.'**
  String get exportHdrText;

  /// No description provided for @exportJpegKante.
  ///
  /// In de, this message translates to:
  /// **'Als JPEG, lange Kante höchstens {kante} px'**
  String exportJpegKante(int kante);

  /// No description provided for @allgUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get allgUebernehmen;

  /// No description provided for @allgAlle.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get allgAlle;

  /// No description provided for @suchoptTagsWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Tags auswählen'**
  String get suchoptTagsWaehlen;

  /// No description provided for @suchoptTagsFiltern.
  ///
  /// In de, this message translates to:
  /// **'Tags filtern …'**
  String get suchoptTagsFiltern;

  /// No description provided for @suchoptKeineTags.
  ///
  /// In de, this message translates to:
  /// **'Keine Tags gefunden.'**
  String get suchoptKeineTags;

  /// No description provided for @suchoptTitel.
  ///
  /// In de, this message translates to:
  /// **'Suchoptionen'**
  String get suchoptTitel;

  /// No description provided for @suchoptKeineTreffer.
  ///
  /// In de, this message translates to:
  /// **'Keine Fotos gefunden – diese Filterkombination liefert 0 Treffer.'**
  String get suchoptKeineTreffer;

  /// No description provided for @suchoptAllesLeeren.
  ///
  /// In de, this message translates to:
  /// **'Alles leeren'**
  String get suchoptAllesLeeren;

  /// No description provided for @suchoptSuchen.
  ///
  /// In de, this message translates to:
  /// **'Suche'**
  String get suchoptSuchen;

  /// No description provided for @suchoptPersonenFiltern.
  ///
  /// In de, this message translates to:
  /// **'Personen filtern'**
  String get suchoptPersonenFiltern;

  /// No description provided for @suchoptKeinePersonenBenannt.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Personen benannt.'**
  String get suchoptKeinePersonenBenannt;

  /// No description provided for @suchoptKeinePersonenGefunden.
  ///
  /// In de, this message translates to:
  /// **'Keine Personen gefunden.'**
  String get suchoptKeinePersonenGefunden;

  /// No description provided for @suchoptTypTitel.
  ///
  /// In de, this message translates to:
  /// **'Suche nach Typ'**
  String get suchoptTypTitel;

  /// No description provided for @suchoptTypKontext.
  ///
  /// In de, this message translates to:
  /// **'Kontext'**
  String get suchoptTypKontext;

  /// No description provided for @suchoptTypDateiname.
  ///
  /// In de, this message translates to:
  /// **'Dateiname'**
  String get suchoptTypDateiname;

  /// No description provided for @suchoptTypBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung'**
  String get suchoptTypBeschreibung;

  /// No description provided for @suchoptTypOcr.
  ///
  /// In de, this message translates to:
  /// **'Text im Foto (OCR)'**
  String get suchoptTypOcr;

  /// No description provided for @suchoptTypCaption.
  ///
  /// In de, this message translates to:
  /// **'KI-Beschreibung (Englisch)'**
  String get suchoptTypCaption;

  /// No description provided for @suchoptNachKontext.
  ///
  /// In de, this message translates to:
  /// **'Suche nach Kontext'**
  String get suchoptNachKontext;

  /// No description provided for @suchoptNachDateiname.
  ///
  /// In de, this message translates to:
  /// **'Suche nach Dateiname'**
  String get suchoptNachDateiname;

  /// No description provided for @suchoptNachBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Suche nach Beschreibung'**
  String get suchoptNachBeschreibung;

  /// No description provided for @suchoptNachOcr.
  ///
  /// In de, this message translates to:
  /// **'Suche nach erkanntem Text im Foto'**
  String get suchoptNachOcr;

  /// No description provided for @suchoptNachCaption.
  ///
  /// In de, this message translates to:
  /// **'Suche nach KI-Beschreibung (Englisch)'**
  String get suchoptNachCaption;

  /// No description provided for @suchoptHintKontext.
  ///
  /// In de, this message translates to:
  /// **'z.B. \"Sonnenaufgang am Strand\", \"Hund im Schnee\" …'**
  String get suchoptHintKontext;

  /// No description provided for @suchoptHintDateiname.
  ///
  /// In de, this message translates to:
  /// **'Dateiname …'**
  String get suchoptHintDateiname;

  /// No description provided for @suchoptHintBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung …'**
  String get suchoptHintBeschreibung;

  /// No description provided for @suchoptHintOcr.
  ///
  /// In de, this message translates to:
  /// **'Text im Foto …'**
  String get suchoptHintOcr;

  /// No description provided for @suchoptHintCaption.
  ///
  /// In de, this message translates to:
  /// **'z.B. \"dog\", \"sunset\" (Englisch) …'**
  String get suchoptHintCaption;

  /// No description provided for @suchoptClipFehlt.
  ///
  /// In de, this message translates to:
  /// **'KI-Bildsuche nicht verfügbar – Modell fehlt (siehe Einstellungen → KI-Modelle).'**
  String get suchoptClipFehlt;

  /// No description provided for @suchoptCaptionFehlt.
  ///
  /// In de, this message translates to:
  /// **'KI-Bildbeschreibung nicht verfügbar – Modell fehlt (siehe Einstellungen → KI-Modelle).'**
  String get suchoptCaptionFehlt;

  /// No description provided for @suchoptTagsTitel.
  ///
  /// In de, this message translates to:
  /// **'Tags'**
  String get suchoptTagsTitel;

  /// No description provided for @suchoptTagsHint.
  ///
  /// In de, this message translates to:
  /// **'Suche nach Tags …'**
  String get suchoptTagsHint;

  /// No description provided for @suchoptOhneTag.
  ///
  /// In de, this message translates to:
  /// **'Ohne Tag'**
  String get suchoptOhneTag;

  /// No description provided for @suchoptMindestbewertung.
  ///
  /// In de, this message translates to:
  /// **'Mindestbewertung'**
  String get suchoptMindestbewertung;

  /// No description provided for @suchoptFarbmarkierung.
  ///
  /// In de, this message translates to:
  /// **'Farbmarkierung'**
  String get suchoptFarbmarkierung;

  /// No description provided for @suchoptDateiformat.
  ///
  /// In de, this message translates to:
  /// **'Dateiformat'**
  String get suchoptDateiformat;

  /// No description provided for @suchoptNurRaw.
  ///
  /// In de, this message translates to:
  /// **'Nur RAW'**
  String get suchoptNurRaw;

  /// No description provided for @farbeRot.
  ///
  /// In de, this message translates to:
  /// **'Rot'**
  String get farbeRot;

  /// No description provided for @farbeGelb.
  ///
  /// In de, this message translates to:
  /// **'Gelb'**
  String get farbeGelb;

  /// No description provided for @farbeGruen.
  ///
  /// In de, this message translates to:
  /// **'Grün'**
  String get farbeGruen;

  /// No description provided for @farbeBlau.
  ///
  /// In de, this message translates to:
  /// **'Blau'**
  String get farbeBlau;

  /// No description provided for @farbeLila.
  ///
  /// In de, this message translates to:
  /// **'Lila'**
  String get farbeLila;

  /// No description provided for @suchoptAufnahmewerte.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmewerte'**
  String get suchoptAufnahmewerte;

  /// No description provided for @suchoptIsoVon.
  ///
  /// In de, this message translates to:
  /// **'ISO von'**
  String get suchoptIsoVon;

  /// No description provided for @suchoptIsoBis.
  ///
  /// In de, this message translates to:
  /// **'ISO bis'**
  String get suchoptIsoBis;

  /// No description provided for @suchoptBlendeVon.
  ///
  /// In de, this message translates to:
  /// **'Blende von (f/…)'**
  String get suchoptBlendeVon;

  /// No description provided for @suchoptBlendeBis.
  ///
  /// In de, this message translates to:
  /// **'Blende bis (f/…)'**
  String get suchoptBlendeBis;

  /// No description provided for @suchoptBrennweiteVon.
  ///
  /// In de, this message translates to:
  /// **'Brennweite von (mm)'**
  String get suchoptBrennweiteVon;

  /// No description provided for @suchoptBrennweiteBis.
  ///
  /// In de, this message translates to:
  /// **'Brennweite bis (mm)'**
  String get suchoptBrennweiteBis;

  /// No description provided for @suchoptNurUnscharfe.
  ///
  /// In de, this message translates to:
  /// **'Nur unscharfe Fotos anzeigen'**
  String get suchoptNurUnscharfe;

  /// No description provided for @suchoptMarke.
  ///
  /// In de, this message translates to:
  /// **'Marke'**
  String get suchoptMarke;

  /// No description provided for @suchoptModell.
  ///
  /// In de, this message translates to:
  /// **'Modell'**
  String get suchoptModell;

  /// No description provided for @suchoptObjektiv.
  ///
  /// In de, this message translates to:
  /// **'Objektiv'**
  String get suchoptObjektiv;

  /// No description provided for @suchoptOrtTitel.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get suchoptOrtTitel;

  /// No description provided for @suchoptLand.
  ///
  /// In de, this message translates to:
  /// **'Land'**
  String get suchoptLand;

  /// No description provided for @suchoptBundesland.
  ///
  /// In de, this message translates to:
  /// **'Bundesland'**
  String get suchoptBundesland;

  /// No description provided for @suchoptStadt.
  ///
  /// In de, this message translates to:
  /// **'Stadt'**
  String get suchoptStadt;

  /// No description provided for @suchoptGeoFehlt.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Orte aufgelöst – GeoNames-Datensatz herunterladen (Einstellungen → Standortdaten) und Fotos auflösen (Werkzeuge → Aufgaben, „Land/Bundesland/Stadt auflösen“).'**
  String get suchoptGeoFehlt;

  /// No description provided for @suchoptAnfangsdatum.
  ///
  /// In de, this message translates to:
  /// **'Anfangsdatum'**
  String get suchoptAnfangsdatum;

  /// No description provided for @suchoptEnddatum.
  ///
  /// In de, this message translates to:
  /// **'Enddatum'**
  String get suchoptEnddatum;

  /// No description provided for @suchoptDatumEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Datum entfernen'**
  String get suchoptDatumEntfernen;

  /// No description provided for @suchoptDatumPlatzhalter.
  ///
  /// In de, this message translates to:
  /// **'tt.mm.jjjj'**
  String get suchoptDatumPlatzhalter;

  /// No description provided for @suchoptMedientyp.
  ///
  /// In de, this message translates to:
  /// **'Medientyp'**
  String get suchoptMedientyp;

  /// No description provided for @suchoptBild.
  ///
  /// In de, this message translates to:
  /// **'Bild'**
  String get suchoptBild;

  /// No description provided for @suchoptVideo.
  ///
  /// In de, this message translates to:
  /// **'Video'**
  String get suchoptVideo;

  /// No description provided for @suchoptAnzeigeoptionen.
  ///
  /// In de, this message translates to:
  /// **'Anzeigeoptionen'**
  String get suchoptAnzeigeoptionen;

  /// No description provided for @suchoptInKeinemAlbum.
  ///
  /// In de, this message translates to:
  /// **'In keinem Album'**
  String get suchoptInKeinemAlbum;

  /// No description provided for @suchoptFavoriten.
  ///
  /// In de, this message translates to:
  /// **'Favoriten'**
  String get suchoptFavoriten;

  /// No description provided for @entwTitel.
  ///
  /// In de, this message translates to:
  /// **'Entwickeln'**
  String get entwTitel;

  /// No description provided for @entwVerlaufSitzung.
  ///
  /// In de, this message translates to:
  /// **'Diese Sitzung'**
  String get entwVerlaufSitzung;

  /// No description provided for @entwVerlaufGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert'**
  String get entwVerlaufGespeichert;

  /// No description provided for @entwVerlaufAusgangsstand.
  ///
  /// In de, this message translates to:
  /// **'Stand beim Öffnen'**
  String get entwVerlaufAusgangsstand;

  /// No description provided for @entwVerlaufOhneAenderung.
  ///
  /// In de, this message translates to:
  /// **'Ohne Änderung'**
  String get entwVerlaufOhneAenderung;

  /// No description provided for @entwVerlaufJetzt.
  ///
  /// In de, this message translates to:
  /// **'Aktueller Stand'**
  String get entwVerlaufJetzt;

  /// No description provided for @entwWerkzBelichtung.
  ///
  /// In de, this message translates to:
  /// **'Belichtung'**
  String get entwWerkzBelichtung;

  /// No description provided for @entwWerkzWeissabgleich.
  ///
  /// In de, this message translates to:
  /// **'Weissabgleich'**
  String get entwWerkzWeissabgleich;

  /// No description provided for @entwWerkzTemperatur.
  ///
  /// In de, this message translates to:
  /// **'Temperatur'**
  String get entwWerkzTemperatur;

  /// No description provided for @entwWerkzTint.
  ///
  /// In de, this message translates to:
  /// **'Farbstich'**
  String get entwWerkzTint;

  /// No description provided for @entwWerkzKontrast.
  ///
  /// In de, this message translates to:
  /// **'Kontrast'**
  String get entwWerkzKontrast;

  /// No description provided for @entwWerkzLichter.
  ///
  /// In de, this message translates to:
  /// **'Lichter'**
  String get entwWerkzLichter;

  /// No description provided for @entwWerkzSchatten.
  ///
  /// In de, this message translates to:
  /// **'Schatten'**
  String get entwWerkzSchatten;

  /// No description provided for @entwWerkzSchaerfe.
  ///
  /// In de, this message translates to:
  /// **'Schärfe'**
  String get entwWerkzSchaerfe;

  /// No description provided for @entwWerkzRauschen.
  ///
  /// In de, this message translates to:
  /// **'Rauschunterdrückung'**
  String get entwWerkzRauschen;

  /// No description provided for @entwWerkzKlarheit.
  ///
  /// In de, this message translates to:
  /// **'Klarheit'**
  String get entwWerkzKlarheit;

  /// No description provided for @entwWerkzVignettierung.
  ///
  /// In de, this message translates to:
  /// **'Vignettierung'**
  String get entwWerkzVignettierung;

  /// No description provided for @entwWerkzDunst.
  ///
  /// In de, this message translates to:
  /// **'Dunst entfernen'**
  String get entwWerkzDunst;

  /// No description provided for @entwWerkzStruktur.
  ///
  /// In de, this message translates to:
  /// **'Struktur'**
  String get entwWerkzStruktur;

  /// No description provided for @entwWerkzKoernung.
  ///
  /// In de, this message translates to:
  /// **'Körnung'**
  String get entwWerkzKoernung;

  /// No description provided for @entwWerkzFarbsaum.
  ///
  /// In de, this message translates to:
  /// **'Farbsaum'**
  String get entwWerkzFarbsaum;

  /// No description provided for @entwWerkzKurve.
  ///
  /// In de, this message translates to:
  /// **'Tonwertkurve'**
  String get entwWerkzKurve;

  /// No description provided for @entwWerkzFarbmischer.
  ///
  /// In de, this message translates to:
  /// **'Farbmischer'**
  String get entwWerkzFarbmischer;

  /// No description provided for @entwWerkzFarbtabelle.
  ///
  /// In de, this message translates to:
  /// **'Farbtabelle'**
  String get entwWerkzFarbtabelle;

  /// No description provided for @entwWerkzObjektiv.
  ///
  /// In de, this message translates to:
  /// **'Objektivkorrektur'**
  String get entwWerkzObjektiv;

  /// No description provided for @entwKeinVerlauf.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Verlauf vorhanden – ein Eintrag entsteht, sobald du nach einer ersten Anpassung erneut speicherst.'**
  String get entwKeinVerlauf;

  /// No description provided for @entwKopiert.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen kopiert. Sie lassen sich jetzt auf andere Fotos übertragen – auch ohne dieses hier zu speichern.'**
  String get entwKopiert;

  /// No description provided for @entwEingesetzt.
  ///
  /// In de, this message translates to:
  /// **'Kopierte Einstellungen eingesetzt – noch nicht gespeichert.'**
  String get entwEingesetzt;

  /// No description provided for @entwSpeichernFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Speichern fehlgeschlagen: Bild konnte nicht gerendert werden.'**
  String get entwSpeichernFehlgeschlagen;

  /// No description provided for @entwSpeichernServerFehlt.
  ///
  /// In de, this message translates to:
  /// **'Speichern fehlgeschlagen: Der Server ist nicht erreichbar – das entwickelte Bild muss zu ihm.'**
  String get entwSpeichernServerFehlt;

  /// No description provided for @entwRestaurierungLaeuft.
  ///
  /// In de, this message translates to:
  /// **'KI-Restaurierung'**
  String get entwRestaurierungLaeuft;

  /// No description provided for @entwRestaurierungEingereiht.
  ///
  /// In de, this message translates to:
  /// **'Zur Warteschlange für KI-Restaurierung hinzugefügt.'**
  String get entwRestaurierungEingereiht;

  /// No description provided for @entwRestaurierungFehler.
  ///
  /// In de, this message translates to:
  /// **'Konnte nicht zur Warteschlange hinzugefügt werden: {fehler}'**
  String entwRestaurierungFehler(String fehler);

  /// No description provided for @entwKiAuswahlLadefehler.
  ///
  /// In de, this message translates to:
  /// **'KI-Auswahl konnte nicht geladen werden: {fehler}'**
  String entwKiAuswahlLadefehler(String fehler);

  /// No description provided for @entwVorschauNichtDekodiert.
  ///
  /// In de, this message translates to:
  /// **'Vorschaubild konnte nicht für die Maskierung dekodiert werden.'**
  String get entwVorschauNichtDekodiert;

  /// No description provided for @entwKiAuswahlFehler.
  ///
  /// In de, this message translates to:
  /// **'KI-Auswahl fehlgeschlagen: {fehler}'**
  String entwKiAuswahlFehler(String fehler);

  /// No description provided for @entwMaskeNummer.
  ///
  /// In de, this message translates to:
  /// **'Maske {nummer}'**
  String entwMaskeNummer(int nummer);

  /// No description provided for @entwAufloesungUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'Bildauflösung unbekannt – Maske kann nicht gespeichert werden.'**
  String get entwAufloesungUnbekannt;

  /// No description provided for @entwRestaurierungEntfernen.
  ///
  /// In de, this message translates to:
  /// **'KI-Restaurierung entfernen'**
  String get entwRestaurierungEntfernen;

  /// No description provided for @entwRestaurierungModellFehlt.
  ///
  /// In de, this message translates to:
  /// **'Benötigt das Restaurierungs-Modell (Einstellungen → KI-Modelle)'**
  String get entwRestaurierungModellFehlt;

  /// No description provided for @entwRestaurierungAnwenden.
  ///
  /// In de, this message translates to:
  /// **'KI-Restaurierung anwenden (läuft im Hintergrund, dauert mehrere Minuten)'**
  String get entwRestaurierungAnwenden;

  /// No description provided for @entwMaskeHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Maske hinzufügen'**
  String get entwMaskeHinzufuegen;

  /// No description provided for @entwVerlauf.
  ///
  /// In de, this message translates to:
  /// **'Verlauf'**
  String get entwVerlauf;

  /// No description provided for @entwEinstellungenKopieren.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen kopieren (zum Übertragen auf andere Fotos)'**
  String get entwEinstellungenKopieren;

  /// No description provided for @entwEinstellungenEinsetzen.
  ///
  /// In de, this message translates to:
  /// **'Kopierte Einstellungen in die Regler setzen'**
  String get entwEinstellungenEinsetzen;

  /// No description provided for @entwOriginal.
  ///
  /// In de, this message translates to:
  /// **'Original'**
  String get entwOriginal;

  /// No description provided for @entwVergleichen.
  ///
  /// In de, this message translates to:
  /// **'Zum Vergleichen gedrückt halten'**
  String get entwVergleichen;

  /// No description provided for @entwVorher.
  ///
  /// In de, this message translates to:
  /// **'Vorher'**
  String get entwVorher;

  /// No description provided for @entwNachher.
  ///
  /// In de, this message translates to:
  /// **'Nachher'**
  String get entwNachher;

  /// No description provided for @entwTrennstrich.
  ///
  /// In de, this message translates to:
  /// **'Vorher/Nachher nebeneinander (Strich zum Ziehen)'**
  String get entwTrennstrich;

  /// No description provided for @entwTrennstrichWartet.
  ///
  /// In de, this message translates to:
  /// **'Das unbearbeitete Bild wird noch berechnet – einen Moment.'**
  String get entwTrennstrichWartet;

  /// No description provided for @entwMaskeErstellen.
  ///
  /// In de, this message translates to:
  /// **'Maske erstellen'**
  String get entwMaskeErstellen;

  /// No description provided for @entwFormKi.
  ///
  /// In de, this message translates to:
  /// **'KI'**
  String get entwFormKi;

  /// No description provided for @entwFormKiFehlt.
  ///
  /// In de, this message translates to:
  /// **'Benötigt das Segmentierungs-Modell (Einstellungen → KI-Modelle)'**
  String get entwFormKiFehlt;

  /// No description provided for @entwFormPinsel.
  ///
  /// In de, this message translates to:
  /// **'Pinsel'**
  String get entwFormPinsel;

  /// No description provided for @entwFormEllipse.
  ///
  /// In de, this message translates to:
  /// **'Ellipse'**
  String get entwFormEllipse;

  /// No description provided for @entwFormVerlauf.
  ///
  /// In de, this message translates to:
  /// **'Verlauf'**
  String get entwFormVerlauf;

  /// No description provided for @allgFertig.
  ///
  /// In de, this message translates to:
  /// **'Fertig'**
  String get allgFertig;

  /// No description provided for @entwKiHinweis.
  ///
  /// In de, this message translates to:
  /// **'Auf den Bereich tippen, den du anpassen möchtest. Mehrere Tipps verfeinern die Auswahl.'**
  String get entwKiHinweis;

  /// No description provided for @entwPunktHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Hinzufügen'**
  String get entwPunktHinzufuegen;

  /// No description provided for @entwPunktEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get entwPunktEntfernen;

  /// No description provided for @entwLetztenPunktEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Letzten Punkt entfernen'**
  String get entwLetztenPunktEntfernen;

  /// No description provided for @entwPinselHinweis.
  ///
  /// In de, this message translates to:
  /// **'Über den Bereich ziehen, den du anpassen möchtest.'**
  String get entwPinselHinweis;

  /// No description provided for @entwNeuZeichnen.
  ///
  /// In de, this message translates to:
  /// **'Neu zeichnen'**
  String get entwNeuZeichnen;

  /// No description provided for @entwEllipseHinweis.
  ///
  /// In de, this message translates to:
  /// **'Über den Bereich ziehen, um die Ellipse aufzuziehen.'**
  String get entwEllipseHinweis;

  /// No description provided for @entwVerlaufHinweis.
  ///
  /// In de, this message translates to:
  /// **'Von einer Kante zur anderen ziehen, um den Verlauf festzulegen.'**
  String get entwVerlaufHinweis;

  /// No description provided for @entwAnpassungFuer.
  ///
  /// In de, this message translates to:
  /// **'Anpassung für'**
  String get entwAnpassungFuer;

  /// No description provided for @entwGanzesBild.
  ///
  /// In de, this message translates to:
  /// **'Ganzes Bild'**
  String get entwGanzesBild;

  /// No description provided for @entwFormBearbeiten.
  ///
  /// In de, this message translates to:
  /// **'Form bearbeiten'**
  String get entwFormBearbeiten;

  /// No description provided for @entwAutoWeissabgleich.
  ///
  /// In de, this message translates to:
  /// **'Automatischer Weißabgleich'**
  String get entwAutoWeissabgleich;

  /// No description provided for @entwObjektivkorrektur.
  ///
  /// In de, this message translates to:
  /// **'Objektivkorrektur'**
  String get entwObjektivkorrektur;

  /// No description provided for @entwObjektivkorrekturHinweis.
  ///
  /// In de, this message translates to:
  /// **'Nur wirksam für RAW-Fotos, deren Kamera/Objektiv unterstützt wird.'**
  String get entwObjektivkorrekturHinweis;

  /// No description provided for @entwMaskenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Diese Anpassungen wirken nur innerhalb der ausgewählten Maske.'**
  String get entwMaskenHinweis;

  /// No description provided for @entwBelichtung.
  ///
  /// In de, this message translates to:
  /// **'Belichtung'**
  String get entwBelichtung;

  /// No description provided for @entwTemperatur.
  ///
  /// In de, this message translates to:
  /// **'Temperatur (K)'**
  String get entwTemperatur;

  /// No description provided for @entwTint.
  ///
  /// In de, this message translates to:
  /// **'Tint'**
  String get entwTint;

  /// No description provided for @entwKontrast.
  ///
  /// In de, this message translates to:
  /// **'Kontrast'**
  String get entwKontrast;

  /// No description provided for @entwBeschneidungWarnung.
  ///
  /// In de, this message translates to:
  /// **'Beschneidung anzeigen (Rot = ausgefressen, Blau = abgesoffen)'**
  String get entwBeschneidungWarnung;

  /// No description provided for @entwBeschneidungMitMasken.
  ///
  /// In de, this message translates to:
  /// **'Beschneidung anzeigen geht nicht, solange Masken im Bild liegen – die Markierung entsteht in der Shader-Vorschau, und die kann Masken nicht darstellen.'**
  String get entwBeschneidungMitMasken;

  /// No description provided for @entwVorgabeSichern.
  ///
  /// In de, this message translates to:
  /// **'Als Vorgabe sichern'**
  String get entwVorgabeSichern;

  /// No description provided for @entwVorgabeAnwenden.
  ///
  /// In de, this message translates to:
  /// **'Vorgabe anwenden'**
  String get entwVorgabeAnwenden;

  /// No description provided for @entwVorgabeWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Vorgabe wählen'**
  String get entwVorgabeWaehlen;

  /// No description provided for @entwVorgabeName.
  ///
  /// In de, this message translates to:
  /// **'Name der Vorgabe'**
  String get entwVorgabeName;

  /// No description provided for @entwKeineVorgaben.
  ///
  /// In de, this message translates to:
  /// **'Es gibt noch keine Entwicklungs-Vorgabe.'**
  String get entwKeineVorgaben;

  /// No description provided for @entwVorgabeGesichert.
  ///
  /// In de, this message translates to:
  /// **'Vorgabe „{name}“ gesichert'**
  String entwVorgabeGesichert(String name);

  /// No description provided for @entwVorgabeNameVergeben.
  ///
  /// In de, this message translates to:
  /// **'Es gibt bereits eine Vorgabe namens „{name}“.'**
  String entwVorgabeNameVergeben(String name);

  /// No description provided for @entwAutomatisch.
  ///
  /// In de, this message translates to:
  /// **'Belichtung und Kontrast automatisch'**
  String get entwAutomatisch;

  /// No description provided for @entwAutomatikOhneHistogramm.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Histogramm – einen Moment.'**
  String get entwAutomatikOhneHistogramm;

  /// No description provided for @entwTiefenmaske.
  ///
  /// In de, this message translates to:
  /// **'Maske aus der Tiefenkarte'**
  String get entwTiefenmaske;

  /// No description provided for @entwTiefenmaskeName.
  ///
  /// In de, this message translates to:
  /// **'Tiefe'**
  String get entwTiefenmaskeName;

  /// No description provided for @entwTiefenKeine.
  ///
  /// In de, this message translates to:
  /// **'Dieses Foto bringt keine Tiefenkarte mit. Nur Porträtaufnahmen neuerer iPhones tragen eine.'**
  String get entwTiefenKeine;

  /// No description provided for @entwTiefenNichtLesbar.
  ///
  /// In de, this message translates to:
  /// **'Die Tiefenkarte liess sich nicht auswerten.'**
  String get entwTiefenNichtLesbar;

  /// No description provided for @entwTiefenNurMacos.
  ///
  /// In de, this message translates to:
  /// **'Dieses Foto könnte eine Tiefenkarte mitbringen, aber das installierte Bildwerkzeug kann ihre Hilfsebene nicht lesen. Aktualisiere die mitgelieferte libheif-Werkzeugschicht.'**
  String get entwTiefenNurMacos;

  /// No description provided for @entwAutomasken.
  ///
  /// In de, this message translates to:
  /// **'Automatisch'**
  String get entwAutomasken;

  /// No description provided for @entwAutoMotiv.
  ///
  /// In de, this message translates to:
  /// **'Motiv'**
  String get entwAutoMotiv;

  /// No description provided for @entwAutoHimmel.
  ///
  /// In de, this message translates to:
  /// **'Himmel'**
  String get entwAutoHimmel;

  /// No description provided for @entwAutoHintergrund.
  ///
  /// In de, this message translates to:
  /// **'Hintergrund'**
  String get entwAutoHintergrund;

  /// No description provided for @entwAutoPersonen.
  ///
  /// In de, this message translates to:
  /// **'Personen'**
  String get entwAutoPersonen;

  /// No description provided for @entwAutoColorKey.
  ///
  /// In de, this message translates to:
  /// **'Color Key'**
  String get entwAutoColorKey;

  /// No description provided for @entwAutoColorKeyHinweis.
  ///
  /// In de, this message translates to:
  /// **'Hintergrund grau, das Motiv behält seine Farbe'**
  String get entwAutoColorKeyHinweis;

  /// No description provided for @entwAutoHinweis.
  ///
  /// In de, this message translates to:
  /// **'Wird im Foto gesucht – auch beim Übertragen der Entwicklung auf andere Fotos.'**
  String get entwAutoHinweis;

  /// No description provided for @entwAutoKeinePersonen.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Foto ist kein Gesicht erkannt. Die Maske findet Personen über ihre Gesichter.'**
  String get entwAutoKeinePersonen;

  /// No description provided for @entwAutoNichtGefunden.
  ///
  /// In de, this message translates to:
  /// **'{art}: Auf diesem Foto nichts gefunden.'**
  String entwAutoNichtGefunden(String art);

  /// No description provided for @entwAutoFehler.
  ///
  /// In de, this message translates to:
  /// **'Die automatische Maske ließ sich nicht berechnen: {fehler}'**
  String entwAutoFehler(String fehler);

  /// No description provided for @entwLichter.
  ///
  /// In de, this message translates to:
  /// **'Lichter'**
  String get entwLichter;

  /// No description provided for @entwSchatten.
  ///
  /// In de, this message translates to:
  /// **'Schatten'**
  String get entwSchatten;

  /// No description provided for @entwSchaerfe.
  ///
  /// In de, this message translates to:
  /// **'Schärfe'**
  String get entwSchaerfe;

  /// No description provided for @entwRauschunterdrueckung.
  ///
  /// In de, this message translates to:
  /// **'Rauschunterdrückung'**
  String get entwRauschunterdrueckung;

  /// No description provided for @entwStrichbreite.
  ///
  /// In de, this message translates to:
  /// **'Strichbreite'**
  String get entwStrichbreite;

  /// No description provided for @entwRotation.
  ///
  /// In de, this message translates to:
  /// **'Rotation (°)'**
  String get entwRotation;

  /// No description provided for @entwWeichzeichnung.
  ///
  /// In de, this message translates to:
  /// **'Weichzeichnung'**
  String get entwWeichzeichnung;

  /// No description provided for @entwGesperrt.
  ///
  /// In de, this message translates to:
  /// **'Entwickeln ist für Fotos im gesperrten Ordner nicht verfügbar.'**
  String get entwGesperrt;

  /// No description provided for @entwVorschauFehlt.
  ///
  /// In de, this message translates to:
  /// **'Vorschau konnte nicht erzeugt werden – native Bildkonvertierung nicht verfügbar?'**
  String get entwVorschauFehlt;

  /// No description provided for @entwModellLaedt.
  ///
  /// In de, this message translates to:
  /// **'Modell für die KI-Auswahl wird geladen …'**
  String get entwModellLaedt;

  /// No description provided for @entwBildWirdVorbereitet.
  ///
  /// In de, this message translates to:
  /// **'Bild wird für die Maskierung vorbereitet …'**
  String get entwBildWirdVorbereitet;

  /// No description provided for @allgOder.
  ///
  /// In de, this message translates to:
  /// **'— oder —'**
  String get allgOder;

  /// No description provided for @albumBestehendes.
  ///
  /// In de, this message translates to:
  /// **'Bestehendes Album'**
  String get albumBestehendes;

  /// No description provided for @albumNeuAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Neues Album anlegen'**
  String get albumNeuAnlegen;

  /// No description provided for @personZuordnenTitel.
  ///
  /// In de, this message translates to:
  /// **'Person zuordnen'**
  String get personZuordnenTitel;

  /// No description provided for @personAktuell.
  ///
  /// In de, this message translates to:
  /// **'Aktuell: {name}'**
  String personAktuell(String name);

  /// No description provided for @personZuordnenAktion.
  ///
  /// In de, this message translates to:
  /// **'Zuordnen'**
  String get personZuordnenAktion;

  /// No description provided for @bestaetigEndgueltigLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Endgültig löschen'**
  String get bestaetigEndgueltigLoeschen;

  /// No description provided for @bestaetigTippeVor.
  ///
  /// In de, this message translates to:
  /// **'Tippe zur Bestätigung '**
  String get bestaetigTippeVor;

  /// No description provided for @bestaetigTippeNach.
  ///
  /// In de, this message translates to:
  /// **' ein:'**
  String get bestaetigTippeNach;

  /// No description provided for @fortschrittFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Fehlgeschlagen: {fehler}'**
  String fortschrittFehlgeschlagen(String fehler);

  /// No description provided for @sterneStern.
  ///
  /// In de, this message translates to:
  /// **'Stern {nummer} von 5'**
  String sterneStern(int nummer);

  /// No description provided for @sterneSternVoll.
  ///
  /// In de, this message translates to:
  /// **'Stern {nummer} von 5, ausgefüllt'**
  String sterneSternVoll(int nummer);

  /// No description provided for @sterneSetzen.
  ///
  /// In de, this message translates to:
  /// **'Bewertung: {nummer} von 5 Sternen setzen'**
  String sterneSetzen(int nummer);

  /// No description provided for @sterneBewertungAnzeige.
  ///
  /// In de, this message translates to:
  /// **'Bewertung {nummer} von 5 Sternen'**
  String sterneBewertungAnzeige(int nummer);

  /// No description provided for @scrubberTooltip.
  ///
  /// In de, this message translates to:
  /// **'Schnellnavigation zum Datum'**
  String get scrubberTooltip;

  /// No description provided for @farbeViolett.
  ///
  /// In de, this message translates to:
  /// **'Violett'**
  String get farbeViolett;

  /// No description provided for @farbeAusgewaehlt.
  ///
  /// In de, this message translates to:
  /// **'{farbe}, ausgewählt'**
  String farbeAusgewaehlt(String farbe);

  /// No description provided for @farbeSetzen.
  ///
  /// In de, this message translates to:
  /// **'Farbmarkierung {farbe} setzen'**
  String farbeSetzen(String farbe);

  /// No description provided for @histogrammTitel.
  ///
  /// In de, this message translates to:
  /// **'Histogramm'**
  String get histogrammTitel;

  /// No description provided for @histogrammKeineVorschau.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Vorschau'**
  String get histogrammKeineVorschau;

  /// No description provided for @histogrammHelligkeit.
  ///
  /// In de, this message translates to:
  /// **'Helligkeit'**
  String get histogrammHelligkeit;

  /// No description provided for @livePhotoHalten.
  ///
  /// In de, this message translates to:
  /// **'Gedrückt halten zum Abspielen'**
  String get livePhotoHalten;

  /// No description provided for @metaBelichtungBeispiel.
  ///
  /// In de, this message translates to:
  /// **'z.B. 1/125 oder 0.5'**
  String get metaBelichtungBeispiel;

  /// No description provided for @karteTippenFuerOrt.
  ///
  /// In de, this message translates to:
  /// **'Tippen, um einen Ort festzulegen'**
  String get karteTippenFuerOrt;

  /// No description provided for @rasterFotoNichtGefunden.
  ///
  /// In de, this message translates to:
  /// **'Foto nicht in der Timeline gefunden.'**
  String get rasterFotoNichtGefunden;

  /// No description provided for @kameraImportTitel.
  ///
  /// In de, this message translates to:
  /// **'Von Kamera/SD-Karte importieren'**
  String get kameraImportTitel;

  /// No description provided for @kameraKeinDatentraeger.
  ///
  /// In de, this message translates to:
  /// **'Kein Datenträger mit Fotos/Videos gefunden. Kamera oder SD-Karte per USB einstecken – die Liste aktualisiert sich automatisch, sobald sie erkannt wird.'**
  String get kameraKeinDatentraeger;

  /// No description provided for @kameraWechselmedienRecht.
  ///
  /// In de, this message translates to:
  /// **'Steckt die Karte, erscheint aber nicht? Dann braucht Photo Vault das Recht für Wechselmedien: Systemeinstellungen → Datenschutz & Sicherheit → Dateien und Ordner.'**
  String get kameraWechselmedienRecht;

  /// No description provided for @mischerTitel.
  ///
  /// In de, this message translates to:
  /// **'Farbmischer'**
  String get mischerTitel;

  /// No description provided for @mischerColorKey.
  ///
  /// In de, this message translates to:
  /// **'Color Key'**
  String get mischerColorKey;

  /// No description provided for @mischerColorKeyHinweis.
  ///
  /// In de, this message translates to:
  /// **'Alles grau außer {band}'**
  String mischerColorKeyHinweis(String band);

  /// No description provided for @mischerFarbton.
  ///
  /// In de, this message translates to:
  /// **'Farbton'**
  String get mischerFarbton;

  /// No description provided for @mischerSaettigung.
  ///
  /// In de, this message translates to:
  /// **'Sättigung'**
  String get mischerSaettigung;

  /// No description provided for @mischerHelligkeit.
  ///
  /// In de, this message translates to:
  /// **'Helligkeit'**
  String get mischerHelligkeit;

  /// No description provided for @mischerHinweis.
  ///
  /// In de, this message translates to:
  /// **'Wirkt nur auf farbige Bildbereiche – Graustufen bleiben unberührt.'**
  String get mischerHinweis;

  /// No description provided for @farbeDynamik.
  ///
  /// In de, this message translates to:
  /// **'Dynamik'**
  String get farbeDynamik;

  /// No description provided for @toenungTitel.
  ///
  /// In de, this message translates to:
  /// **'Tönung'**
  String get toenungTitel;

  /// No description provided for @toenungSchatten.
  ///
  /// In de, this message translates to:
  /// **'Schatten'**
  String get toenungSchatten;

  /// No description provided for @toenungMitten.
  ///
  /// In de, this message translates to:
  /// **'Mitten'**
  String get toenungMitten;

  /// No description provided for @toenungLichter.
  ///
  /// In de, this message translates to:
  /// **'Lichter'**
  String get toenungLichter;

  /// No description provided for @toenungStaerke.
  ///
  /// In de, this message translates to:
  /// **'Stärke'**
  String get toenungStaerke;

  /// No description provided for @entwFormHelligkeit.
  ///
  /// In de, this message translates to:
  /// **'Helligkeit'**
  String get entwFormHelligkeit;

  /// No description provided for @entwHelligkeitHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ausgewählt wird alles im eingestellten Helligkeitsbereich. Rot zeigt die Auswahl.'**
  String get entwHelligkeitHinweis;

  /// No description provided for @entwHelligkeitVon.
  ///
  /// In de, this message translates to:
  /// **'Von'**
  String get entwHelligkeitVon;

  /// No description provided for @entwHelligkeitBis.
  ///
  /// In de, this message translates to:
  /// **'Bis'**
  String get entwHelligkeitBis;

  /// No description provided for @entwGraupunkt.
  ///
  /// In de, this message translates to:
  /// **'Graupunkt wählen'**
  String get entwGraupunkt;

  /// No description provided for @entwGraupunktAktiv.
  ///
  /// In de, this message translates to:
  /// **'Klicke auf etwas, das grau oder weiss sein soll'**
  String get entwGraupunktAktiv;

  /// No description provided for @entwGraupunktUngeeignet.
  ///
  /// In de, this message translates to:
  /// **'Diese Stelle ist zu dunkel oder ausgebrannt. Wähle eine andere.'**
  String get entwGraupunktUngeeignet;

  /// No description provided for @bandRot.
  ///
  /// In de, this message translates to:
  /// **'Rot'**
  String get bandRot;

  /// No description provided for @bandOrange.
  ///
  /// In de, this message translates to:
  /// **'Orange'**
  String get bandOrange;

  /// No description provided for @bandGelb.
  ///
  /// In de, this message translates to:
  /// **'Gelb'**
  String get bandGelb;

  /// No description provided for @bandGruen.
  ///
  /// In de, this message translates to:
  /// **'Grün'**
  String get bandGruen;

  /// No description provided for @bandAqua.
  ///
  /// In de, this message translates to:
  /// **'Aqua'**
  String get bandAqua;

  /// No description provided for @bandBlau.
  ///
  /// In de, this message translates to:
  /// **'Blau'**
  String get bandBlau;

  /// No description provided for @bandViolett.
  ///
  /// In de, this message translates to:
  /// **'Violett'**
  String get bandViolett;

  /// No description provided for @bandMagenta.
  ///
  /// In de, this message translates to:
  /// **'Magenta'**
  String get bandMagenta;

  /// No description provided for @kurveTitel.
  ///
  /// In de, this message translates to:
  /// **'Tonwertkurve'**
  String get kurveTitel;

  /// No description provided for @kurveHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ziehen setzt oder verschiebt einen Punkt, langes Drücken entfernt ihn.'**
  String get kurveHinweis;

  /// No description provided for @pinFeld.
  ///
  /// In de, this message translates to:
  /// **'PIN'**
  String get pinFeld;

  /// No description provided for @pinFestlegenTitel.
  ///
  /// In de, this message translates to:
  /// **'PIN festlegen'**
  String get pinFestlegenTitel;

  /// No description provided for @pinNeuFeld.
  ///
  /// In de, this message translates to:
  /// **'Neuer PIN (8-10 Ziffern)'**
  String get pinNeuFeld;

  /// No description provided for @pinWiederholen.
  ///
  /// In de, this message translates to:
  /// **'PIN wiederholen'**
  String get pinWiederholen;

  /// No description provided for @pinWarnung.
  ///
  /// In de, this message translates to:
  /// **'Wichtig: Fotos im gesperrten Ordner werden echt verschlüsselt (AES-256). Ohne diesen PIN gibt es KEINE Möglichkeit, sie wiederherzustellen – auch nicht durch Zurücksetzen der App.'**
  String get pinWarnung;

  /// No description provided for @pinZiffernFehler.
  ///
  /// In de, this message translates to:
  /// **'PIN muss aus 8-10 Ziffern bestehen.'**
  String get pinZiffernFehler;

  /// No description provided for @pinUngleich.
  ///
  /// In de, this message translates to:
  /// **'PINs stimmen nicht überein.'**
  String get pinUngleich;

  /// No description provided for @allgFestlegen.
  ///
  /// In de, this message translates to:
  /// **'Festlegen'**
  String get allgFestlegen;

  /// No description provided for @pinEingebenTitel.
  ///
  /// In de, this message translates to:
  /// **'PIN eingeben'**
  String get pinEingebenTitel;

  /// No description provided for @pinFalsch.
  ///
  /// In de, this message translates to:
  /// **'Falscher PIN.'**
  String get pinFalsch;

  /// No description provided for @passphraseFeld.
  ///
  /// In de, this message translates to:
  /// **'Passphrase'**
  String get passphraseFeld;

  /// No description provided for @passphraseFestlegenTitel.
  ///
  /// In de, this message translates to:
  /// **'Backup-Passphrase festlegen'**
  String get passphraseFestlegenTitel;

  /// No description provided for @passphraseNeuFeld.
  ///
  /// In de, this message translates to:
  /// **'Neue Passphrase (mind. 8 Zeichen)'**
  String get passphraseNeuFeld;

  /// No description provided for @passphraseWiederholen.
  ///
  /// In de, this message translates to:
  /// **'Passphrase wiederholen'**
  String get passphraseWiederholen;

  /// No description provided for @passphraseWarnung.
  ///
  /// In de, this message translates to:
  /// **'Wichtig: Backups werden echt verschlüsselt (AES-256). Ohne diese Passphrase gibt es KEINE Möglichkeit, sie wiederherzustellen – auch nicht auf einem anderen Rechner. Am besten zusätzlich an einem sicheren Ort notieren.'**
  String get passphraseWarnung;

  /// No description provided for @passphraseUngleich.
  ///
  /// In de, this message translates to:
  /// **'Passphrasen stimmen nicht überein.'**
  String get passphraseUngleich;

  /// No description provided for @passphraseFalsch.
  ///
  /// In de, this message translates to:
  /// **'Falsche Passphrase.'**
  String get passphraseFalsch;

  /// No description provided for @allgFoto.
  ///
  /// In de, this message translates to:
  /// **'Foto'**
  String get allgFoto;

  /// No description provided for @allgVideo.
  ///
  /// In de, this message translates to:
  /// **'Video'**
  String get allgVideo;

  /// No description provided for @kachelFavorisiert.
  ///
  /// In de, this message translates to:
  /// **'favorisiert'**
  String get kachelFavorisiert;

  /// No description provided for @kachelBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'{typ} {name}, {datum}'**
  String kachelBeschreibung(String typ, String name, String datum);

  /// No description provided for @albumFotosLoeschenTitel.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Foto(s) löschen?'**
  String albumFotosLoeschenTitel(int anzahl);

  /// No description provided for @albumFotosLoeschenText.
  ///
  /// In de, this message translates to:
  /// **'Diese Fotos werden aus dem Album entfernt und in den Papierkorb verschoben.'**
  String get albumFotosLoeschenText;

  /// No description provided for @albumZielordner.
  ///
  /// In de, this message translates to:
  /// **'Zielordner für \"{album}\" wählen'**
  String albumZielordner(String album);

  /// No description provided for @albumExportieren.
  ///
  /// In de, this message translates to:
  /// **'Album exportieren'**
  String get albumExportieren;

  /// No description provided for @albumLeer.
  ///
  /// In de, this message translates to:
  /// **'Dieses Album enthält noch keine Fotos.'**
  String get albumLeer;

  /// No description provided for @albumRitualTaeglich.
  ///
  /// In de, this message translates to:
  /// **'Fotoritual: jeden Tag um {uhrzeit}'**
  String albumRitualTaeglich(String uhrzeit);

  /// No description provided for @albumRitualWoche.
  ///
  /// In de, this message translates to:
  /// **'Fotoritual: {tage} um {uhrzeit}'**
  String albumRitualWoche(String tage, String uhrzeit);

  /// No description provided for @albumRitualMonat.
  ///
  /// In de, this message translates to:
  /// **'Fotoritual: jeden Monat am {tag}. um {uhrzeit}'**
  String albumRitualMonat(int tag, String uhrzeit);

  /// No description provided for @albumRitualJahr.
  ///
  /// In de, this message translates to:
  /// **'Fotoritual: jedes Jahr am {datum} um {uhrzeit}'**
  String albumRitualJahr(String datum, String uhrzeit);

  /// No description provided for @albumFotosHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Fotos hinzufügen'**
  String get albumFotosHinzufuegen;

  /// No description provided for @albumTitelbildSetzen.
  ///
  /// In de, this message translates to:
  /// **'Als Titelbild'**
  String get albumTitelbildSetzen;

  /// No description provided for @albumTitelbildGesetzt.
  ///
  /// In de, this message translates to:
  /// **'Titelbild gesetzt'**
  String get albumTitelbildGesetzt;

  /// No description provided for @albumBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung'**
  String get albumBeschreibung;

  /// No description provided for @albumBeschreibungBearbeiten.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung bearbeiten'**
  String get albumBeschreibungBearbeiten;

  /// No description provided for @albumBeschreibungGeaendert.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung geändert'**
  String get albumBeschreibungGeaendert;

  /// No description provided for @albumEigeneReihenfolge.
  ///
  /// In de, this message translates to:
  /// **'Eigene Reihenfolge'**
  String get albumEigeneReihenfolge;

  /// No description provided for @albumReihenfolgeZiehen.
  ///
  /// In de, this message translates to:
  /// **'Fotos lassen sich jetzt an ihren Platz ziehen.'**
  String get albumReihenfolgeZiehen;

  /// No description provided for @albumReihenfolgeGeaendert.
  ///
  /// In de, this message translates to:
  /// **'Reihenfolge geändert'**
  String get albumReihenfolgeGeaendert;

  /// No description provided for @albumFotosWaehlenTitel.
  ///
  /// In de, this message translates to:
  /// **'Fotos für „{album}“'**
  String albumFotosWaehlenTitel(String album);

  /// No description provided for @regelLoeschenTitel.
  ///
  /// In de, this message translates to:
  /// **'Regel löschen?'**
  String get regelLoeschenTitel;

  /// No description provided for @regelLoeschenText.
  ///
  /// In de, this message translates to:
  /// **'Die Regel \"{name}\" wirklich löschen? Bereits angewendete Aktionen bleiben erhalten.'**
  String regelLoeschenText(String name);

  /// No description provided for @regelOrtUnvollstaendig.
  ///
  /// In de, this message translates to:
  /// **'Ort: unvollständig konfiguriert'**
  String get regelOrtUnvollstaendig;

  /// No description provided for @regelDatumUnvollstaendig.
  ///
  /// In de, this message translates to:
  /// **'Datumsbereich: unvollständig konfiguriert'**
  String get regelDatumUnvollstaendig;

  /// No description provided for @regelTitel.
  ///
  /// In de, this message translates to:
  /// **'Automatisierungsregeln'**
  String get regelTitel;

  /// No description provided for @regelNeu.
  ///
  /// In de, this message translates to:
  /// **'Neue Regel'**
  String get regelNeu;

  /// No description provided for @regelLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Automatisierungsregeln.\n\nLege eine Regel an, um Fotos automatisch anhand von Ort, KI-Tag oder Aufnahmedatum einem Album/Tag zuzuordnen oder zu favorisieren – wie Kamera-Presets, nur für andere Bedingungen.'**
  String get regelLeer;

  /// No description provided for @allgBearbeiten.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get allgBearbeiten;

  /// No description provided for @regelNameNoetig.
  ///
  /// In de, this message translates to:
  /// **'Ein Name für die Regel ist erforderlich.'**
  String get regelNameNoetig;

  /// No description provided for @regelKoordinatenUngueltig.
  ///
  /// In de, this message translates to:
  /// **'Breiten- und Längengrad müssen gültige Zahlen sein.'**
  String get regelKoordinatenUngueltig;

  /// No description provided for @regelBreitengradBereich.
  ///
  /// In de, this message translates to:
  /// **'Der Breitengrad muss zwischen -90 und 90 liegen.'**
  String get regelBreitengradBereich;

  /// No description provided for @regelLaengengradBereich.
  ///
  /// In de, this message translates to:
  /// **'Der Längengrad muss zwischen -180 und 180 liegen.'**
  String get regelLaengengradBereich;

  /// No description provided for @regelTagWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen KI-Tag-Begriff wählen.'**
  String get regelTagWaehlen;

  /// No description provided for @regelDatumWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Bitte Start- und Enddatum wählen.'**
  String get regelDatumWaehlen;

  /// No description provided for @regelDatumReihenfolge.
  ///
  /// In de, this message translates to:
  /// **'Das Startdatum muss vor dem Enddatum liegen.'**
  String get regelDatumReihenfolge;

  /// No description provided for @regelBreitengrad.
  ///
  /// In de, this message translates to:
  /// **'Breitengrad'**
  String get regelBreitengrad;

  /// No description provided for @regelLaengengrad.
  ///
  /// In de, this message translates to:
  /// **'Längengrad'**
  String get regelLaengengrad;

  /// No description provided for @regelKeinVokabular.
  ///
  /// In de, this message translates to:
  /// **'Kein KI-Tag-Vokabular vorhanden (Einstellungen → KI-Tagging-Vokabular).'**
  String get regelKeinVokabular;

  /// No description provided for @regelTagBegriff.
  ///
  /// In de, this message translates to:
  /// **'KI-Tag-Begriff'**
  String get regelTagBegriff;

  /// No description provided for @regelNameFeld.
  ///
  /// In de, this message translates to:
  /// **'Name (z.B. \"Urlaub Italien\")'**
  String get regelNameFeld;

  /// No description provided for @regelBedingung.
  ///
  /// In de, this message translates to:
  /// **'Bedingung'**
  String get regelBedingung;

  /// No description provided for @presetZielalbum.
  ///
  /// In de, this message translates to:
  /// **'Zielalbum (optional)'**
  String get presetZielalbum;

  /// No description provided for @presetKeinAlbum.
  ///
  /// In de, this message translates to:
  /// **'Kein Album'**
  String get presetKeinAlbum;

  /// No description provided for @presetNeuesAlbum.
  ///
  /// In de, this message translates to:
  /// **'oder: neues Album anlegen'**
  String get presetNeuesAlbum;

  /// No description provided for @presetFavorisieren.
  ///
  /// In de, this message translates to:
  /// **'Automatisch favorisieren'**
  String get presetFavorisieren;

  /// No description provided for @presetTagsWaehlenPlatzhalter.
  ///
  /// In de, this message translates to:
  /// **'Tags auswählen …'**
  String get presetTagsWaehlenPlatzhalter;

  /// No description provided for @presetKeineTags.
  ///
  /// In de, this message translates to:
  /// **'Keine Tags vorhanden.'**
  String get presetKeineTags;

  /// No description provided for @presetLoeschenTitel.
  ///
  /// In de, this message translates to:
  /// **'Preset löschen?'**
  String get presetLoeschenTitel;

  /// No description provided for @presetLoeschenText.
  ///
  /// In de, this message translates to:
  /// **'Das Kamera-Preset für \"{kamera}\" wirklich löschen? Bereits importierte Fotos bleiben unverändert.'**
  String presetLoeschenText(String kamera);

  /// No description provided for @presetTitel.
  ///
  /// In de, this message translates to:
  /// **'Kamera-Presets'**
  String get presetTitel;

  /// No description provided for @presetNeu.
  ///
  /// In de, this message translates to:
  /// **'Neues Preset'**
  String get presetNeu;

  /// No description provided for @presetLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Kamera-Presets.\n\nLege ein Preset für eine bestimmte Kamera an, um künftig importierte Fotos dieser Kamera automatisch einem Album/Tag zuzuordnen – auch schon bevor das erste Foto dieser Kamera importiert wurde.'**
  String get presetLeer;

  /// No description provided for @presetHerstellerModellNoetig.
  ///
  /// In de, this message translates to:
  /// **'Hersteller und Modell sind beide erforderlich.'**
  String get presetHerstellerModellNoetig;

  /// No description provided for @presetBekannteKamera.
  ///
  /// In de, this message translates to:
  /// **'Bekannte Kamera übernehmen (optional)'**
  String get presetBekannteKamera;

  /// No description provided for @presetHersteller.
  ///
  /// In de, this message translates to:
  /// **'Hersteller (z.B. Canon, Apple)'**
  String get presetHersteller;

  /// No description provided for @presetModell.
  ///
  /// In de, this message translates to:
  /// **'Modell (z.B. EOS R5, iPhone 15 Pro)'**
  String get presetModell;

  /// No description provided for @allgClipNoetigKurz.
  ///
  /// In de, this message translates to:
  /// **'Benötigt das CLIP-Modell (Einstellungen → KI-Modelle).'**
  String get allgClipNoetigKurz;

  /// No description provided for @duplNichtsLoeschbar.
  ///
  /// In de, this message translates to:
  /// **'Nichts automatisch löschbar: In allen Gruppen sind mehrere Fotos favorisiert oder bewertet – die bitte von Hand durchsehen.'**
  String get duplNichtsLoeschbar;

  /// No description provided for @duplNichtsZuLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Nichts zu löschen.'**
  String get duplNichtsZuLoeschen;

  /// No description provided for @duplPapierkorbTitel.
  ///
  /// In de, this message translates to:
  /// **'Kopien in den Papierkorb?'**
  String get duplPapierkorbTitel;

  /// No description provided for @duplPapierkorbAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{fotos} Foto(s) aus {gruppen} Gruppe(n) werden in den Papierkorb verschoben.'**
  String duplPapierkorbAnzahl(int fotos, int gruppen);

  /// No description provided for @duplBehaltenRegel.
  ///
  /// In de, this message translates to:
  /// **'Behalten wird je Gruppe: Favorit, sonst höchste Bewertung, sonst die Fassung in voller Auflösung (keine verkleinerte Kopie, RAW vor anderen Formaten), sonst das schärfste, sonst das mit den meisten Pixeln.'**
  String get duplBehaltenRegel;

  /// No description provided for @duplUebersprungen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Gruppe(n) bleiben unangetastet, weil dort mehrere Fotos favorisiert oder bewertet sind.'**
  String duplUebersprungen(int anzahl);

  /// No description provided for @duplRueckgaengig.
  ///
  /// In de, this message translates to:
  /// **'Rückgängig: über den Papierkorb wiederherstellbar.'**
  String get duplRueckgaengig;

  /// No description provided for @duplInPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'In den Papierkorb'**
  String get duplInPapierkorb;

  /// No description provided for @duplVerschoben.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Foto(s) in den Papierkorb verschoben.'**
  String duplVerschoben(int anzahl);

  /// No description provided for @duplTitel.
  ///
  /// In de, this message translates to:
  /// **'Duplikate & ähnliche Fotos'**
  String get duplTitel;

  /// No description provided for @duplZweiteBibliothek.
  ///
  /// In de, this message translates to:
  /// **'Zweite Bibliothek'**
  String get duplZweiteBibliothek;

  /// No description provided for @duplAehnlichkeit.
  ///
  /// In de, this message translates to:
  /// **'Ähnlichkeit:'**
  String get duplAehnlichkeit;

  /// No description provided for @duplSchwelleHinweis.
  ///
  /// In de, this message translates to:
  /// **'Höhere Werte = nur sehr ähnliche Fotos werden als Gruppe erkannt. Niedrigere Werte finden mehr, aber auch weniger sichere Treffer.'**
  String get duplSchwelleHinweis;

  /// No description provided for @duplKeineGruppen.
  ///
  /// In de, this message translates to:
  /// **'Keine ähnlichen Fotogruppen gefunden.'**
  String get duplKeineGruppen;

  /// No description provided for @duplZusammengefuehrt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Foto(s) zusammengeführt und in den Papierkorb verschoben.'**
  String duplZusammengefuehrt(int anzahl);

  /// No description provided for @clusterTitel.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge prüfen'**
  String get clusterTitel;

  /// No description provided for @clusterFertig.
  ///
  /// In de, this message translates to:
  /// **'Alle Vorschläge durchgesehen.'**
  String get clusterFertig;

  /// No description provided for @clusterAehnlichZu.
  ///
  /// In de, this message translates to:
  /// **'Ähnlich zu: {name}'**
  String clusterAehnlichZu(String name);

  /// No description provided for @clusterUeberspringen.
  ///
  /// In de, this message translates to:
  /// **'Überspringen'**
  String get clusterUeberspringen;

  /// No description provided for @gesichtUmbenennen.
  ///
  /// In de, this message translates to:
  /// **'Person umbenennen/ändern'**
  String get gesichtUmbenennen;

  /// No description provided for @gesichtNeuBenennen.
  ///
  /// In de, this message translates to:
  /// **'Neues Gesicht benennen'**
  String get gesichtNeuBenennen;

  /// No description provided for @gesichtGesperrt.
  ///
  /// In de, this message translates to:
  /// **'Gesichts-Bearbeitung ist für Fotos im gesperrten Ordner nicht verfügbar.'**
  String get gesichtGesperrt;

  /// No description provided for @gesichtManuellHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Gesicht manuell hinzufügen'**
  String get gesichtManuellHinzufuegen;

  /// No description provided for @gesichtHinzufuegenBeenden.
  ///
  /// In de, this message translates to:
  /// **'Hinzufügen beenden'**
  String get gesichtHinzufuegenBeenden;

  /// No description provided for @gesichtRechteckHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ziehe ein Rechteck über ein Gesicht, um es manuell zu markieren.'**
  String get gesichtRechteckHinweis;

  /// No description provided for @bearbBildNichtLesbar.
  ///
  /// In de, this message translates to:
  /// **'Bild konnte nicht gelesen werden.'**
  String get bearbBildNichtLesbar;

  /// No description provided for @bearbBildNichtLesbarFehler.
  ///
  /// In de, this message translates to:
  /// **'Bild konnte nicht gelesen werden: {fehler}'**
  String bearbBildNichtLesbarFehler(String fehler);

  /// No description provided for @bearbSpeichernTitel.
  ///
  /// In de, this message translates to:
  /// **'Änderungen speichern?'**
  String get bearbSpeichernTitel;

  /// No description provided for @bearbSpeichernText.
  ///
  /// In de, this message translates to:
  /// **'Das Foto zeigt danach die bearbeitete Fassung. Das bisherige Original bleibt als Variante im selben Stapel erhalten.'**
  String get bearbSpeichernText;

  /// No description provided for @bearbNichtFinalisiert.
  ///
  /// In de, this message translates to:
  /// **'Bild konnte nicht finalisiert werden.'**
  String get bearbNichtFinalisiert;

  /// No description provided for @bearbZuschneidenAnwenden.
  ///
  /// In de, this message translates to:
  /// **'Zuschneiden anwenden'**
  String get bearbZuschneidenAnwenden;

  /// No description provided for @bearbTitel.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get bearbTitel;

  /// No description provided for @importWasTitel.
  ///
  /// In de, this message translates to:
  /// **'Was möchtest du importieren?'**
  String get importWasTitel;

  /// No description provided for @importWasText.
  ///
  /// In de, this message translates to:
  /// **'Wähle einzelne Fotos/Videos aus, importiere einen kompletten Ordner (inkl. aller Unterordner), oder importiere direkt von einer angeschlossenen Kamera/SD-Karte.'**
  String get importWasText;

  /// No description provided for @importEinzelneDateien.
  ///
  /// In de, this message translates to:
  /// **'Einzelne Dateien wählen'**
  String get importEinzelneDateien;

  /// No description provided for @importGanzerOrdner.
  ///
  /// In de, this message translates to:
  /// **'Ganzen Ordner wählen'**
  String get importGanzerOrdner;

  /// No description provided for @importVonKamera.
  ///
  /// In de, this message translates to:
  /// **'Von Kamera/SD-Karte'**
  String get importVonKamera;

  /// No description provided for @importOrdnerWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Ordner zum Importieren wählen'**
  String get importOrdnerWaehlen;

  /// No description provided for @importNichtsImOrdner.
  ///
  /// In de, this message translates to:
  /// **'Keine unterstützten Fotos/Videos in diesem Ordner gefunden.'**
  String get importNichtsImOrdner;

  /// No description provided for @importNichtsAufDatentraeger.
  ///
  /// In de, this message translates to:
  /// **'Keine unterstützten Fotos/Videos auf diesem Datenträger gefunden.'**
  String get importNichtsAufDatentraeger;

  /// No description provided for @importAbgeschlossen.
  ///
  /// In de, this message translates to:
  /// **'Import abgeschlossen'**
  String get importAbgeschlossen;

  /// No description provided for @importBilanzNeu.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 neu hereingekommen} other{{anzahl} neu hereingekommen}}'**
  String importBilanzNeu(int anzahl);

  /// No description provided for @importBilanzDuplikate.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 lag schon in der Bibliothek und wurde übersprungen} other{{anzahl} lagen schon in der Bibliothek und wurden übersprungen}}'**
  String importBilanzDuplikate(int anzahl);

  /// No description provided for @importBilanzFehler.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 kam nicht herein} other{{anzahl} kamen nicht herein}}'**
  String importBilanzFehler(int anzahl);

  /// No description provided for @importFehlerWarum.
  ///
  /// In de, this message translates to:
  /// **'Warum?'**
  String get importFehlerWarum;

  /// No description provided for @importFehlerUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'Grund unbekannt'**
  String get importFehlerUnbekannt;

  /// No description provided for @importFehlerKeineVerbindung.
  ///
  /// In de, this message translates to:
  /// **'Server nicht erreichbar'**
  String get importFehlerKeineVerbindung;

  /// No description provided for @importFehlerServer.
  ///
  /// In de, this message translates to:
  /// **'Server antwortete mit {status}: {text}'**
  String importFehlerServer(int status, String text);

  /// No description provided for @importFehlerQuelleGeaendert.
  ///
  /// In de, this message translates to:
  /// **'Die Datei hat sich seit der Prüfung verändert'**
  String get importFehlerQuelleGeaendert;

  /// No description provided for @importErneutVersuchen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Datei erneut versuchen} other{{anzahl} Dateien erneut versuchen}}'**
  String importErneutVersuchen(int anzahl);

  /// No description provided for @importLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Importiere Fotos & Videos …'**
  String get importLaeuft;

  /// No description provided for @importJetztSichten.
  ///
  /// In de, this message translates to:
  /// **'Jetzt sichten'**
  String get importJetztSichten;

  /// No description provided for @importImHintergrund.
  ///
  /// In de, this message translates to:
  /// **'Im Hintergrund weiter'**
  String get importImHintergrund;

  /// No description provided for @importAbgebrochen.
  ///
  /// In de, this message translates to:
  /// **'Import abgebrochen'**
  String get importAbgebrochen;

  /// No description provided for @importAnzeigen.
  ///
  /// In de, this message translates to:
  /// **'Anzeigen'**
  String get importAnzeigen;

  /// No description provided for @integPruefungFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Prüfung fehlgeschlagen: {fehler}'**
  String integPruefungFehlgeschlagen(String fehler);

  /// No description provided for @integOriginalFehlt.
  ///
  /// In de, this message translates to:
  /// **'Das Original fehlt auf der Platte – das gesamte Foto/Video wird aus der Bibliothek entfernt.'**
  String get integOriginalFehlt;

  /// No description provided for @integMaskeFehlt.
  ///
  /// In de, this message translates to:
  /// **'Die Maskendatei fehlt – der Maskeneintrag wird entfernt.'**
  String get integMaskeFehlt;

  /// No description provided for @integCropFehlt.
  ///
  /// In de, this message translates to:
  /// **'Der Gesichts-Crop fehlt – nur die Vorschau wird entfernt, die Zuordnung zur Person bleibt erhalten.'**
  String get integCropFehlt;

  /// No description provided for @integPfadEntfernt.
  ///
  /// In de, this message translates to:
  /// **'Der Datei-Pfad wird aus der Datenbank entfernt – die Datei lässt sich unter Werkzeuge → Aufgaben („Vorschaubilder erzeugen“) wieder herstellen.'**
  String get integPfadEntfernt;

  /// No description provided for @integDateiLoeschenTitel.
  ///
  /// In de, this message translates to:
  /// **'Datei löschen?'**
  String get integDateiLoeschenTitel;

  /// No description provided for @integDateiLoeschenText.
  ///
  /// In de, this message translates to:
  /// **'{pfad} wird unwiderruflich von der Platte gelöscht.'**
  String integDateiLoeschenText(String pfad);

  /// No description provided for @integErneutPruefen.
  ///
  /// In de, this message translates to:
  /// **'Erneut prüfen'**
  String get integErneutPruefen;

  /// No description provided for @integPruefsummen.
  ///
  /// In de, this message translates to:
  /// **'Prüfsummen prüfen'**
  String get integPruefsummen;

  /// No description provided for @integPruefsummenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Liest jede Originaldatei komplett ein und vergleicht sie mit der beim Import gespeicherten Prüfsumme – bei großen Bibliotheken deutlich langsamer als die reine Existenz-/Verwaisten-Prüfung.'**
  String get integPruefsummenHinweis;

  /// No description provided for @integKeineProbleme.
  ///
  /// In de, this message translates to:
  /// **'Keine Probleme gefunden ({anzahl} Dateien geprüft).'**
  String integKeineProbleme(int anzahl);

  /// No description provided for @integAusDbEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Aus DB entfernen'**
  String get integAusDbEntfernen;

  /// No description provided for @integVerbundenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Diese Bibliothek ist mit einem Server verbunden. Originale und Vorschauen liegen dort; was hier fehlt, holt die App bei Bedarf. Geprüft wird deshalb nur, was hier liegt.'**
  String get integVerbundenHinweis;

  /// No description provided for @integDateiLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Datei löschen'**
  String get integDateiLoeschen;

  /// No description provided for @integAbweichungen.
  ///
  /// In de, this message translates to:
  /// **'Prüfsummen-Abweichungen ({anzahl})'**
  String integAbweichungen(int anzahl);

  /// No description provided for @integInhaltGeaendert.
  ///
  /// In de, this message translates to:
  /// **'Inhalt hat sich seit dem Import geändert'**
  String get integInhaltGeaendert;

  /// No description provided for @integAnsehen.
  ///
  /// In de, this message translates to:
  /// **'Ansehen'**
  String get integAnsehen;

  /// No description provided for @integVorschauTitel.
  ///
  /// In de, this message translates to:
  /// **'Vorschau'**
  String get integVorschauTitel;

  /// No description provided for @integKeineVorschau.
  ///
  /// In de, this message translates to:
  /// **'Für diese Datei lässt sich keine Vorschau zeigen.'**
  String get integKeineVorschau;

  /// No description provided for @integVorschauVerschluesselt.
  ///
  /// In de, this message translates to:
  /// **'Das Foto ist gesperrt – die Vorschau wurde nur zum Ansehen entschlüsselt.'**
  String get integVorschauVerschluesselt;

  /// No description provided for @integFotoOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Foto öffnen'**
  String get integFotoOeffnen;

  /// No description provided for @integHeaderProbleme.
  ///
  /// In de, this message translates to:
  /// **'Verschlüsselte Dateien mit ungültigem Header ({anzahl})'**
  String integHeaderProbleme(int anzahl);

  /// No description provided for @integBeschaedigt.
  ///
  /// In de, this message translates to:
  /// **'Datei ist evtl. beschädigt – keine gültige verschlüsselte Datei'**
  String get integBeschaedigt;

  /// No description provided for @gesperrtLeer.
  ///
  /// In de, this message translates to:
  /// **'Keine gesperrten Fotos. In der Vollbildansicht eines Fotos lässt es sich über das Schloss-Symbol oben rechts hierher verschieben (dabei verschlüsselt).'**
  String get gesperrtLeer;

  /// No description provided for @gesperrtEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Aus dem gesperrten Ordner entfernen (entschlüsseln)'**
  String get gesperrtEntfernen;

  /// No description provided for @gesperrtEndgueltigTitel.
  ///
  /// In de, this message translates to:
  /// **'Endgültig löschen?'**
  String get gesperrtEndgueltigTitel;

  /// No description provided for @gesperrtEndgueltigText.
  ///
  /// In de, this message translates to:
  /// **'Die Datei wird unwiderruflich gelöscht – auch mit dem richtigen PIN gibt es danach keine Wiederherstellung mehr.'**
  String get gesperrtEndgueltigText;

  /// No description provided for @gesperrtPapierkorbLeer.
  ///
  /// In de, this message translates to:
  /// **'Der gesperrte Papierkorb ist leer.\n\nAus dem gesperrten Ordner gelöschte Fotos landen hier statt im normalen (ungeschützten) Papierkorb.'**
  String get gesperrtPapierkorbLeer;

  /// No description provided for @gesperrtWiederherstellen.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellen (bleibt gesperrt)'**
  String get gesperrtWiederherstellen;

  /// No description provided for @personKeineGesichter.
  ///
  /// In de, this message translates to:
  /// **'Keine Gesichter dieser Person vorhanden.'**
  String get personKeineGesichter;

  /// No description provided for @personProfilbildWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Profilbild auswählen'**
  String get personProfilbildWaehlen;

  /// No description provided for @personProfilbildAendern.
  ///
  /// In de, this message translates to:
  /// **'Profilbild ändern'**
  String get personProfilbildAendern;

  /// No description provided for @personKeineFotos.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Fotos für diese Person.'**
  String get personKeineFotos;

  /// No description provided for @personDoppelklickHinweis.
  ///
  /// In de, this message translates to:
  /// **'Doppelklick auf ein Foto öffnet es zur Kontrolle mit allen erkannten Gesichtern.'**
  String get personDoppelklickHinweis;

  /// No description provided for @personGelerntesVerworfen.
  ///
  /// In de, this message translates to:
  /// **'Gelerntes verworfen – es gilt wieder die allgemeine Schwelle.'**
  String get personGelerntesVerworfen;

  /// No description provided for @personSchwelleAngepasst.
  ///
  /// In de, this message translates to:
  /// **'angepasst auf {schwelle} statt {allgemein}'**
  String personSchwelleAngepasst(String schwelle, String allgemein);

  /// No description provided for @personSchwelleWiderspruch.
  ///
  /// In de, this message translates to:
  /// **'weiterhin {allgemein} – die Entscheidungen widersprechen sich, ein abgelehntes Gesicht war ähnlicher als ein bestätigtes'**
  String personSchwelleWiderspruch(String allgemein);

  /// No description provided for @personSchwelleWirdAngepasst.
  ///
  /// In de, this message translates to:
  /// **'ab {anzahl} Entscheidungen wird angepasst'**
  String personSchwelleWirdAngepasst(int anzahl);

  /// No description provided for @personVerwerfen.
  ///
  /// In de, this message translates to:
  /// **'Verwerfen'**
  String get personVerwerfen;

  /// No description provided for @restaurWartet.
  ///
  /// In de, this message translates to:
  /// **'Wartet in der Warteschlange'**
  String get restaurWartet;

  /// No description provided for @restaurProzentLaeuft.
  ///
  /// In de, this message translates to:
  /// **'KI-Restaurierung läuft – {prozent} %'**
  String restaurProzentLaeuft(int prozent);

  /// No description provided for @restaurProzentMitRest.
  ///
  /// In de, this message translates to:
  /// **'KI-Restaurierung läuft – {prozent} %, noch etwa {rest}'**
  String restaurProzentMitRest(int prozent, String rest);

  /// No description provided for @restaurProzentMitWarteschlange.
  ///
  /// In de, this message translates to:
  /// **'KI-Restaurierung läuft – {prozent} %, {wartend} in Warteschlange'**
  String restaurProzentMitWarteschlange(int prozent, int wartend);

  /// No description provided for @restaurZeileLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Läuft – {prozent} %'**
  String restaurZeileLaeuft(int prozent);

  /// No description provided for @restaurZeileMitRest.
  ///
  /// In de, this message translates to:
  /// **'Läuft – {prozent} %, noch etwa {rest}'**
  String restaurZeileMitRest(int prozent, String rest);

  /// No description provided for @restaurDauerMinuten.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{eine Minute} other{{anzahl} Minuten}}'**
  String restaurDauerMinuten(int anzahl);

  /// No description provided for @restaurDauerSekunden.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{eine Sekunde} other{{anzahl} Sekunden}}'**
  String restaurDauerSekunden(int anzahl);

  /// No description provided for @restaurWasPassiert.
  ///
  /// In de, this message translates to:
  /// **'Real-ESRGAN rechnet das Foto auf die vierfache Kantenlänge hoch und glättet dabei Rauschen und Kompressionsspuren. Das Original bleibt unangetastet; das Ergebnis liegt daneben und lässt sich jederzeit wieder entfernen.'**
  String get restaurWasPassiert;

  /// No description provided for @restaurTitel.
  ///
  /// In de, this message translates to:
  /// **'KI-Restaurierung – Warteschlange'**
  String get restaurTitel;

  /// No description provided for @restaurLeer.
  ///
  /// In de, this message translates to:
  /// **'Keine Restaurierungs-Aufträge vorhanden.\nIm Entwickeln-Screen eines Fotos lässt sich eine KI-Restaurierung anstoßen.'**
  String get restaurLeer;

  /// No description provided for @restaurAusListe.
  ///
  /// In de, this message translates to:
  /// **'Aus der Liste entfernen'**
  String get restaurAusListe;

  /// No description provided for @restaurFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Fehlgeschlagen: {grund}'**
  String restaurFehlgeschlagen(String grund);

  /// No description provided for @restaurFehlgeschlagenKurz.
  ///
  /// In de, this message translates to:
  /// **'Fehlgeschlagen'**
  String get restaurFehlgeschlagenKurz;

  /// No description provided for @zweitOrdnerWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Ordner der zweiten PhotoVault-Bibliothek wählen'**
  String get zweitOrdnerWaehlen;

  /// No description provided for @zweitTitel.
  ///
  /// In de, this message translates to:
  /// **'Zweite Bibliothek vergleichen'**
  String get zweitTitel;

  /// No description provided for @allgErneutVersuchen.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get allgErneutVersuchen;

  /// No description provided for @zweitErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Vergleicht die eigene Bibliothek gegen eine zweite, unabhängige PhotoVault-Bibliothek (z.B. auf einer externen Platte oder einem alten Rechner) per KI-Bildähnlichkeit – findet Fotos, die dort schon liegen, bevor du sie erneut importierst.\n\nGesperrte Fotos der zweiten Bibliothek werden dabei nie einbezogen, ohne dass deren PIN gebraucht wird.'**
  String get zweitErklaerung;

  /// No description provided for @zweitOrdnerKnopf.
  ///
  /// In de, this message translates to:
  /// **'Ordner der zweiten Bibliothek wählen'**
  String get zweitOrdnerKnopf;

  /// No description provided for @zweitSchwelleHinweis.
  ///
  /// In de, this message translates to:
  /// **'Höhere Werte = nur sehr ähnliche Fotos gelten als Übereinstimmung.'**
  String get zweitSchwelleHinweis;

  /// No description provided for @zweitKeineTreffer.
  ///
  /// In de, this message translates to:
  /// **'Keine ähnlichen Fotos in der zweiten Bibliothek gefunden.'**
  String get zweitKeineTreffer;

  /// No description provided for @zweitTreffer.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} mögliche Übereinstimmung(en)'**
  String zweitTreffer(int anzahl);

  /// No description provided for @zweitAndererOrdner.
  ///
  /// In de, this message translates to:
  /// **'Anderer Ordner'**
  String get zweitAndererOrdner;

  /// No description provided for @zweitAehnlichProzent.
  ///
  /// In de, this message translates to:
  /// **'{prozent} % ähnlich'**
  String zweitAehnlichProzent(String prozent);

  /// No description provided for @zweitBibliothek.
  ///
  /// In de, this message translates to:
  /// **'zweite Bibliothek'**
  String get zweitBibliothek;

  /// No description provided for @aehnlTitel.
  ///
  /// In de, this message translates to:
  /// **'Ähnliche Fotos'**
  String get aehnlTitel;

  /// No description provided for @aehnlClipFehlt.
  ///
  /// In de, this message translates to:
  /// **'KI-Bildsuche nicht verfügbar – CLIP-Modell fehlt (siehe Einstellungen → KI-Modelle).'**
  String get aehnlClipFehlt;

  /// No description provided for @aehnlKeineTreffer.
  ///
  /// In de, this message translates to:
  /// **'Für dieses Foto liegt noch kein KI-Embedding vor (der Durchgang steht unter Werkzeuge → Aufgaben („CLIP-Embeddings“)), oder es gibt keine ähnlichen Fotos in der Bibliothek.'**
  String get aehnlKeineTreffer;

  /// No description provided for @stapelErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Fotos, die sich ähneln UND innerhalb weniger Sekunden aufgenommen wurden, werden hier als Serie vorgeschlagen. \"Übernehmen\" fasst eine Gruppe zu einem Stapel zusammen – nur das Titelbild bleibt danach in der Übersicht sichtbar, nichts wird gelöscht.'**
  String get stapelErklaerung;

  /// No description provided for @stapelAlleUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Alle {anzahl} übernehmen'**
  String stapelAlleUebernehmen(int anzahl);

  /// No description provided for @stapelAlleFrageTitel.
  ///
  /// In de, this message translates to:
  /// **'Alle Serien übernehmen?'**
  String get stapelAlleFrageTitel;

  /// No description provided for @stapelAlleFrage.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Gruppen werden zu Stapeln zusammengefasst. Titelbild ist jeweils das schärfste Foto. Nichts geht dabei verloren – „Serie auflösen“ im Info-Blatt nimmt jede Gruppierung wieder zurück.'**
  String stapelAlleFrage(int anzahl);

  /// No description provided for @werkzStapelGefunden.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Keine Serien gefunden} =1{1 Serie wartet} other{{anzahl} Serien warten}}'**
  String werkzStapelGefunden(int anzahl);

  /// No description provided for @serienvergleichTitel.
  ///
  /// In de, this message translates to:
  /// **'Serie vergleichen'**
  String get serienvergleichTitel;

  /// No description provided for @serienvergleichErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Dieselben Gesichter nebeneinander. Auf einem ganzen Foto sieht man nicht, wer blinzelt – auf den Ausschnitten sofort. Der Rahmen markiert die Aufnahme mit dem schärfsten Gesicht; das ist ein Vorschlag, keine Entscheidung.'**
  String get serienvergleichErklaerung;

  /// No description provided for @serienvergleichOhneGesichter.
  ///
  /// In de, this message translates to:
  /// **'Auf diesen Aufnahmen wurde kein Gesicht erkannt – verglichen werden nur die Bilder selbst.'**
  String get serienvergleichOhneGesichter;

  /// No description provided for @serienvergleichSchaerfstes.
  ///
  /// In de, this message translates to:
  /// **'Schärfstes Gesicht der Serie'**
  String get serienvergleichSchaerfstes;

  /// No description provided for @serienvergleichSchaerfe.
  ///
  /// In de, this message translates to:
  /// **'Schärfe {wert}'**
  String serienvergleichSchaerfe(int wert);

  /// No description provided for @serienvergleichAugen.
  ///
  /// In de, this message translates to:
  /// **'Augen offen: {prozent} %'**
  String serienvergleichAugen(int prozent);

  /// No description provided for @serienvergleichOhneWert.
  ///
  /// In de, this message translates to:
  /// **'Schärfe noch nicht gemessen'**
  String get serienvergleichOhneWert;

  /// No description provided for @serienvergleichOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Gesichter vergleichen'**
  String get serienvergleichOeffnen;

  /// No description provided for @serienvergleichZuKurz.
  ///
  /// In de, this message translates to:
  /// **'Zum Vergleichen braucht es mindestens zwei Aufnahmen.'**
  String get serienvergleichZuKurz;

  /// No description provided for @variantenvergleichTitel.
  ///
  /// In de, this message translates to:
  /// **'Varianten vergleichen'**
  String get variantenvergleichTitel;

  /// No description provided for @variantenvergleichErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Fassungen derselben Aufnahme nebeneinander. Die Hauptversion ist in den Übersichten sichtbar; alle Varianten bleiben als eigenständige Dateien erhalten.'**
  String get variantenvergleichErklaerung;

  /// No description provided for @variantenvergleichOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Varianten vergleichen'**
  String get variantenvergleichOeffnen;

  /// No description provided for @variantenvergleichHaupt.
  ///
  /// In de, this message translates to:
  /// **'Hauptversion'**
  String get variantenvergleichHaupt;

  /// No description provided for @variantenvergleichAlsHaupt.
  ///
  /// In de, this message translates to:
  /// **'Als Hauptversion verwenden'**
  String get variantenvergleichAlsHaupt;

  /// No description provided for @stapelKeine.
  ///
  /// In de, this message translates to:
  /// **'Keine Serienbilder gefunden.'**
  String get stapelKeine;

  /// No description provided for @allgVerwerfen.
  ///
  /// In de, this message translates to:
  /// **'Verwerfen'**
  String get allgVerwerfen;

  /// No description provided for @statTitel.
  ///
  /// In de, this message translates to:
  /// **'Statistik'**
  String get statTitel;

  /// No description provided for @allgAktualisieren.
  ///
  /// In de, this message translates to:
  /// **'Aktualisieren'**
  String get allgAktualisieren;

  /// No description provided for @statLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Fotos oder Videos in der Bibliothek.'**
  String get statLeer;

  /// No description provided for @statProJahr.
  ///
  /// In de, this message translates to:
  /// **'Fotos & Videos pro Jahr'**
  String get statProJahr;

  /// No description provided for @statSaisonalitaet.
  ///
  /// In de, this message translates to:
  /// **'Saisonalität – Aufnahmen pro Monat'**
  String get statSaisonalitaet;

  /// No description provided for @statKameras.
  ///
  /// In de, this message translates to:
  /// **'Häufigste Kameras'**
  String get statKameras;

  /// No description provided for @statInsgesamt.
  ///
  /// In de, this message translates to:
  /// **'Medien insgesamt'**
  String get statInsgesamt;

  /// No description provided for @statFotos.
  ///
  /// In de, this message translates to:
  /// **'Fotos'**
  String get statFotos;

  /// No description provided for @statVideos.
  ///
  /// In de, this message translates to:
  /// **'Videos'**
  String get statVideos;

  /// No description provided for @statSpeicherplatz.
  ///
  /// In de, this message translates to:
  /// **'Speicherplatz'**
  String get statSpeicherplatz;

  /// No description provided for @statImPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'Im Papierkorb'**
  String get statImPapierkorb;

  /// No description provided for @statDiagrammJahr.
  ///
  /// In de, this message translates to:
  /// **'Balkendiagramm, Fotos und Videos pro Jahr: {werte}'**
  String statDiagrammJahr(String werte);

  /// No description provided for @statDiagrammMonat.
  ///
  /// In de, this message translates to:
  /// **'Balkendiagramm, Saisonalität pro Monat: {werte}'**
  String statDiagrammMonat(String werte);

  /// No description provided for @papierkorbTitel.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb'**
  String get papierkorbTitel;

  /// No description provided for @papierkorbEndgueltigTitel.
  ///
  /// In de, this message translates to:
  /// **'Endgültig löschen?'**
  String get papierkorbEndgueltigTitel;

  /// No description provided for @papierkorbEndgueltigText.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Datei(en) unwiderruflich löschen.'**
  String papierkorbEndgueltigText(int anzahl);

  /// No description provided for @papierkorbAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{ein Foto} other{{anzahl} Fotos}}'**
  String papierkorbAnzahl(int anzahl);

  /// No description provided for @papierkorbUmfang.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{ein Foto} other{{anzahl} Fotos}} · {platz}'**
  String papierkorbUmfang(int anzahl, String platz);

  /// No description provided for @papierkorbLeer.
  ///
  /// In de, this message translates to:
  /// **'Der Papierkorb ist leer.'**
  String get papierkorbLeer;

  /// No description provided for @papierkorbLeeren.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb leeren'**
  String get papierkorbLeeren;

  /// No description provided for @papierkorbLeerenText.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Foto} other{{anzahl} Fotos}} unwiderruflich löschen? Im verbundenen Betrieb gilt das auf allen Geräten.'**
  String papierkorbLeerenText(int anzahl);

  /// No description provided for @papierkorbServerZuAlt.
  ///
  /// In de, this message translates to:
  /// **'Der Server kann noch nicht endgültig löschen. Bitte erst den Server aktualisieren.'**
  String get papierkorbServerZuAlt;

  /// No description provided for @papierkorbLoeschenFehler.
  ///
  /// In de, this message translates to:
  /// **'Endgültig löschen fehlgeschlagen: {fehler}'**
  String papierkorbLoeschenFehler(String fehler);

  /// No description provided for @videoNichtGeoeffnet.
  ///
  /// In de, this message translates to:
  /// **'Video konnte nicht geöffnet werden.'**
  String get videoNichtGeoeffnet;

  /// No description provided for @videoZuschneidenFehler.
  ///
  /// In de, this message translates to:
  /// **'Das Video ließ sich nicht bearbeiten.'**
  String get videoZuschneidenFehler;

  /// No description provided for @videoZuschneiden.
  ///
  /// In de, this message translates to:
  /// **'Video bearbeiten'**
  String get videoZuschneiden;

  /// No description provided for @xmpAlleUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Alle übernehmen'**
  String get xmpAlleUebernehmen;

  /// No description provided for @xmpErneutEinlesen.
  ///
  /// In de, this message translates to:
  /// **'Erneut einlesen'**
  String get xmpErneutEinlesen;

  /// No description provided for @xmpKeineAbweichungen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Sidecar(s) geprüft – keine Abweichungen zur Datenbank gefunden.'**
  String xmpKeineAbweichungen(int anzahl);

  /// No description provided for @restaurWirdGestartet.
  ///
  /// In de, this message translates to:
  /// **'Wird gestartet …'**
  String get restaurWirdGestartet;

  /// No description provided for @restaurAbgebrochen.
  ///
  /// In de, this message translates to:
  /// **'Abgebrochen'**
  String get restaurAbgebrochen;

  /// No description provided for @restaurGrundModellLaedtNicht.
  ///
  /// In de, this message translates to:
  /// **'Das Restaurierungs-Modell liess sich nicht laden.'**
  String get restaurGrundModellLaedtNicht;

  /// No description provided for @restaurGrundModellWeg.
  ///
  /// In de, this message translates to:
  /// **'Modell nicht mehr verfügbar.'**
  String get restaurGrundModellWeg;

  /// No description provided for @restaurGrundFotoWeg.
  ///
  /// In de, this message translates to:
  /// **'Foto wurde inzwischen gelöscht.'**
  String get restaurGrundFotoWeg;

  /// No description provided for @restaurGrundGesperrt.
  ///
  /// In de, this message translates to:
  /// **'KI-Restaurierung ist für gesperrte Fotos nicht verfügbar.'**
  String get restaurGrundGesperrt;

  /// No description provided for @restaurGrundAufloesung.
  ///
  /// In de, this message translates to:
  /// **'Bildauflösung unbekannt.'**
  String get restaurGrundAufloesung;

  /// No description provided for @restaurGrundNichtGerendert.
  ///
  /// In de, this message translates to:
  /// **'Bild konnte nicht gerendert werden.'**
  String get restaurGrundNichtGerendert;

  /// No description provided for @restaurGrundNichtDekodiert.
  ///
  /// In de, this message translates to:
  /// **'Gerendertes Bild konnte nicht dekodiert werden.'**
  String get restaurGrundNichtDekodiert;

  /// No description provided for @restaurNichtVerfuegbar.
  ///
  /// In de, this message translates to:
  /// **'KI-Restaurierung ist nicht verfügbar – Modell nicht installiert.'**
  String get restaurNichtVerfuegbar;

  /// No description provided for @hochskalierenMenue.
  ///
  /// In de, this message translates to:
  /// **'Hochskalieren …'**
  String get hochskalierenMenue;

  /// No description provided for @freistellenMenue.
  ///
  /// In de, this message translates to:
  /// **'Motiv freistellen …'**
  String get freistellenMenue;

  /// No description provided for @freistellenTitel.
  ///
  /// In de, this message translates to:
  /// **'Motiv freistellen'**
  String get freistellenTitel;

  /// No description provided for @freistellenText.
  ///
  /// In de, this message translates to:
  /// **'Das Motiv wird mit der Motiv-Maske des Entwickelns erkannt und als PNG in den Stapel des Fotos gelegt. Das Foto selbst bleibt unverändert.'**
  String get freistellenText;

  /// No description provided for @freistellenDurchsichtig.
  ///
  /// In de, this message translates to:
  /// **'Durchsichtig'**
  String get freistellenDurchsichtig;

  /// No description provided for @freistellenWeiss.
  ///
  /// In de, this message translates to:
  /// **'Weiß'**
  String get freistellenWeiss;

  /// No description provided for @freistellenSchwarz.
  ///
  /// In de, this message translates to:
  /// **'Schwarz'**
  String get freistellenSchwarz;

  /// No description provided for @freistellenStarten.
  ///
  /// In de, this message translates to:
  /// **'Freistellen'**
  String get freistellenStarten;

  /// No description provided for @freistellenDateizusatz.
  ///
  /// In de, this message translates to:
  /// **'freigestellt'**
  String get freistellenDateizusatz;

  /// No description provided for @freistellenSamModell.
  ///
  /// In de, this message translates to:
  /// **'das Segmentierungsmodell (SAM)'**
  String get freistellenSamModell;

  /// No description provided for @freistellenLaeuftSchon.
  ///
  /// In de, this message translates to:
  /// **'Es wird schon ein Motiv freigestellt.'**
  String get freistellenLaeuftSchon;

  /// No description provided for @freistellenFertig.
  ///
  /// In de, this message translates to:
  /// **'Das freigestellte Motiv liegt im Stapel des Fotos.'**
  String get freistellenFertig;

  /// No description provided for @freistellenUnlesbar.
  ///
  /// In de, this message translates to:
  /// **'Das Foto ließ sich nicht lesen.'**
  String get freistellenUnlesbar;

  /// No description provided for @freistellenNichtsGefunden.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Foto ließ sich kein Motiv erkennen.'**
  String get freistellenNichtsGefunden;

  /// No description provided for @freistellenFehler.
  ///
  /// In de, this message translates to:
  /// **'Freistellen fehlgeschlagen: {grund}'**
  String freistellenFehler(String grund);

  /// No description provided for @hochskalierenTitel.
  ///
  /// In de, this message translates to:
  /// **'Hochskalieren'**
  String get hochskalierenTitel;

  /// No description provided for @hochskalierenText.
  ///
  /// In de, this message translates to:
  /// **'Real-ESRGAN rechnet das Foto so, wie seine Entwicklung gespeichert ist, auf die vierfache Kantenlänge hoch; für 2× und 3× wird das Ergebnis danach verkleinert. Es kommt als eigene Variante neben das Original, das unverändert Hauptbild bleibt. Gerechnet wird in der Warteschlange der KI-Restaurierung, sobald die App eine Weile ruht – je nach Größe mehrere Minuten.'**
  String get hochskalierenText;

  /// No description provided for @hochskalierenQuelle.
  ///
  /// In de, this message translates to:
  /// **'Jetzt {breite} × {hoehe} px ({megapixel} MP)'**
  String hochskalierenQuelle(int breite, int hoehe, double megapixel);

  /// No description provided for @hochskalierenFaktor.
  ///
  /// In de, this message translates to:
  /// **'{faktor}×'**
  String hochskalierenFaktor(int faktor);

  /// No description provided for @hochskalierenZiel.
  ///
  /// In de, this message translates to:
  /// **'{breite} × {hoehe} px · {megapixel} MP'**
  String hochskalierenZiel(int breite, int hoehe, double megapixel);

  /// No description provided for @hochskalierenGesperrtKante.
  ///
  /// In de, this message translates to:
  /// **'Gesperrt: Die längste Kante läge über {kante} px.'**
  String hochskalierenGesperrtKante(int kante);

  /// No description provided for @hochskalierenGesperrtPixel.
  ///
  /// In de, this message translates to:
  /// **'Gesperrt: Das Ergebnis hätte mehr als {megapixel} Megapixel.'**
  String hochskalierenGesperrtPixel(int megapixel);

  /// No description provided for @hochskalierenModellFehlt.
  ///
  /// In de, this message translates to:
  /// **'Hochskalieren braucht das Modell „KI-Restaurierung – Real-ESRGAN x4“. Es lässt sich unter Einstellungen → KI-Modelle laden.'**
  String get hochskalierenModellFehlt;

  /// No description provided for @hochskalierenEingereiht.
  ///
  /// In de, this message translates to:
  /// **'Zum Hochskalieren eingereiht. Das Ergebnis erscheint als Variante neben dem Original.'**
  String get hochskalierenEingereiht;

  /// No description provided for @hochskalierenAuftrag.
  ///
  /// In de, this message translates to:
  /// **'Hochskalieren ({faktor}×)'**
  String hochskalierenAuftrag(int faktor);

  /// No description provided for @hochskalierenAuftragName.
  ///
  /// In de, this message translates to:
  /// **'{name} – hochskalieren ({faktor}×)'**
  String hochskalierenAuftragName(String name, int faktor);

  /// No description provided for @hochskalierenBand.
  ///
  /// In de, this message translates to:
  /// **'{auftrag}: {stand}'**
  String hochskalierenBand(String auftrag, String stand);

  /// No description provided for @hochskalierenWartend.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto wartet aufs Hochskalieren} other{{anzahl} Fotos warten aufs Hochskalieren}}'**
  String hochskalierenWartend(int anzahl);

  /// No description provided for @restaurGrundZuGross.
  ///
  /// In de, this message translates to:
  /// **'Das Ergebnis wäre zu groß – höchstens {kante} px Kantenlänge und {megapixel} Megapixel.'**
  String restaurGrundZuGross(int kante, int megapixel);

  /// No description provided for @restaurGrundKeinFoto.
  ///
  /// In de, this message translates to:
  /// **'Nur Fotos lassen sich hochskalieren.'**
  String get restaurGrundKeinFoto;

  /// No description provided for @restaurGrundUnbekannteArt.
  ///
  /// In de, this message translates to:
  /// **'Diese Art von Auftrag kennt diese Fassung der App nicht.'**
  String get restaurGrundUnbekannteArt;

  /// No description provided for @hochskalierenVorlageRestaurierung.
  ///
  /// In de, this message translates to:
  /// **'Vergrößert wird das KI-Entrauschen, das das Foto gerade zeigt.'**
  String get hochskalierenVorlageRestaurierung;

  /// No description provided for @hochskalierenRestaurierungUebergangen.
  ///
  /// In de, this message translates to:
  /// **'Die KI-Restaurierung dieses Fotos ist schon vergrößert und wird nicht verwendet; gerechnet wird die gespeicherte Entwicklung.'**
  String get hochskalierenRestaurierungUebergangen;

  /// No description provided for @hochskalierenUngespeichert.
  ///
  /// In de, this message translates to:
  /// **'Noch nicht gespeicherte Änderungen zählen nicht – gerechnet wird die zuletzt gespeicherte Entwicklung.'**
  String get hochskalierenUngespeichert;

  /// No description provided for @schaerfenMenue.
  ///
  /// In de, this message translates to:
  /// **'KI-Schärfen'**
  String get schaerfenMenue;

  /// No description provided for @schaerfenModellFehlt.
  ///
  /// In de, this message translates to:
  /// **'KI-Schärfen braucht das Modell „KI-Schärfen (NAFNet)“. Es lässt sich unter Einstellungen → KI-Modelle laden.'**
  String get schaerfenModellFehlt;

  /// No description provided for @schaerfenEingereiht.
  ///
  /// In de, this message translates to:
  /// **'Zum KI-Schärfen eingereiht. Das Ergebnis erscheint als Variante neben dem Original.'**
  String get schaerfenEingereiht;

  /// No description provided for @schaerfenAuftrag.
  ///
  /// In de, this message translates to:
  /// **'KI-Schärfen'**
  String get schaerfenAuftrag;

  /// No description provided for @schaerfenAuftragName.
  ///
  /// In de, this message translates to:
  /// **'{name} – KI-Schärfen'**
  String schaerfenAuftragName(String name);

  /// No description provided for @personSchwelleWieAllgemein.
  ///
  /// In de, this message translates to:
  /// **'weiterhin {allgemein}'**
  String personSchwelleWieAllgemein(String allgemein);

  /// No description provided for @personWiedererkennung.
  ///
  /// In de, this message translates to:
  /// **'Wiedererkennung: {erklaerung}. Aus {bestaetigt, plural, =1{einer Bestätigung} other{{bestaetigt} Bestätigungen}} und {abgelehnt, plural, =1{einer Korrektur} other{{abgelehnt} Korrekturen}}.'**
  String personWiedererkennung(
    String erklaerung,
    int bestaetigt,
    int abgelehnt,
  );

  /// No description provided for @infoKeineUnbenannten.
  ///
  /// In de, this message translates to:
  /// **'Keine unbenannten Gesichter auf diesem Foto gefunden – falls noch keine Gesichtserkennung gelaufen ist, siehe Werkzeuge → Gesichter scannen.'**
  String get infoKeineUnbenannten;

  /// No description provided for @infoTitel.
  ///
  /// In de, this message translates to:
  /// **'Info'**
  String get infoTitel;

  /// No description provided for @infoHerkunftPartner.
  ///
  /// In de, this message translates to:
  /// **'Aus der Bibliothek von {name}'**
  String infoHerkunftPartner(String name);

  /// No description provided for @infoHerkunftAlbum.
  ///
  /// In de, this message translates to:
  /// **'Aus dem Album „{album}“ von {name}'**
  String infoHerkunftAlbum(String album, String name);

  /// No description provided for @infoHerkunftAm.
  ///
  /// In de, this message translates to:
  /// **'Übernommen am {tag}'**
  String infoHerkunftAm(String tag);

  /// No description provided for @infoGesperrtNurLesen.
  ///
  /// In de, this message translates to:
  /// **'Im gesperrten Ordner lassen sich die Angaben nur ansehen. Zum Bearbeiten das Foto zuerst aus dem gesperrten Ordner nehmen.'**
  String get infoGesperrtNurLesen;

  /// No description provided for @infoVideoStandbild.
  ///
  /// In de, this message translates to:
  /// **'Die Beschreibung beruht auf einem Standbild aus der ersten Sekunde. Bildsuche, Schlagwörter und Gesichter werten bei Videos ab 10 Sekunden zusätzlich bis zu fünf Standbilder aus dem ganzen Film aus.'**
  String get infoVideoStandbild;

  /// No description provided for @infoBeschreibungHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung hinzufügen'**
  String get infoBeschreibungHinzufuegen;

  /// No description provided for @infoKiBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'KI-Beschreibung'**
  String get infoKiBeschreibung;

  /// No description provided for @infoErkannterText.
  ///
  /// In de, this message translates to:
  /// **'Erkannter Text'**
  String get infoErkannterText;

  /// No description provided for @infoTextKopieren.
  ///
  /// In de, this message translates to:
  /// **'Text kopieren'**
  String get infoTextKopieren;

  /// No description provided for @infoTextKopiert.
  ///
  /// In de, this message translates to:
  /// **'Text in die Zwischenablage kopiert'**
  String get infoTextKopiert;

  /// No description provided for @infoTextStellen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Textstelle im Bild} other{{anzahl} Textstellen im Bild}}'**
  String infoTextStellen(int anzahl);

  /// No description provided for @infoBewertung.
  ///
  /// In de, this message translates to:
  /// **'Bewertung'**
  String get infoBewertung;

  /// No description provided for @infoNiemandZugeordnet.
  ///
  /// In de, this message translates to:
  /// **'Noch niemand zugeordnet.'**
  String get infoNiemandZugeordnet;

  /// No description provided for @infoDetails.
  ///
  /// In de, this message translates to:
  /// **'Details'**
  String get infoDetails;

  /// No description provided for @infoStandortBekannt.
  ///
  /// In de, this message translates to:
  /// **'Standort bekannt'**
  String get infoStandortBekannt;

  /// No description provided for @infoOrtOhneKoordinaten.
  ///
  /// In de, this message translates to:
  /// **'ohne Koordinaten'**
  String get infoOrtOhneKoordinaten;

  /// No description provided for @infoOrtNichtAufgeloest.
  ///
  /// In de, this message translates to:
  /// **'Ort noch nicht aufgelöst (Werkzeuge → Aufgaben, „Land/Bundesland/Stadt auflösen“)'**
  String get infoOrtNichtAufgeloest;

  /// No description provided for @infoOrtEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Ort entfernen'**
  String get infoOrtEntfernen;

  /// No description provided for @infoBearbeitet.
  ///
  /// In de, this message translates to:
  /// **'Bearbeitet'**
  String get infoBearbeitet;

  /// No description provided for @infoBearbeitetEntwickelt.
  ///
  /// In de, this message translates to:
  /// **'entwickelt'**
  String get infoBearbeitetEntwickelt;

  /// No description provided for @infoBearbeitetRestauriert.
  ///
  /// In de, this message translates to:
  /// **'restauriert'**
  String get infoBearbeitetRestauriert;

  /// No description provided for @infoBearbeitetZugeschnitten.
  ///
  /// In de, this message translates to:
  /// **'zugeschnitten'**
  String get infoBearbeitetZugeschnitten;

  /// No description provided for @infoOriginalUnberuehrt.
  ///
  /// In de, this message translates to:
  /// **'{arten} – die Originaldatei ist unverändert'**
  String infoOriginalUnberuehrt(String arten);

  /// No description provided for @infoOriginalHerstellen.
  ///
  /// In de, this message translates to:
  /// **'Original wiederherstellen'**
  String get infoOriginalHerstellen;

  /// No description provided for @infoOriginalHerstellenFrage.
  ///
  /// In de, this message translates to:
  /// **'Alle Bearbeitungen dieser Aufnahme zurücknehmen? Die abgeleiteten Dateien werden gelöscht; das Original bleibt, wie es ist.'**
  String get infoOriginalHerstellenFrage;

  /// No description provided for @infoOriginalHergestellt.
  ///
  /// In de, this message translates to:
  /// **'Original wiederhergestellt.'**
  String get infoOriginalHergestellt;

  /// No description provided for @infoSerie.
  ///
  /// In de, this message translates to:
  /// **'Serie: {anzahl} Fotos'**
  String infoSerie(int anzahl);

  /// No description provided for @infoFormate.
  ///
  /// In de, this message translates to:
  /// **'Formate: {liste} – nur das Titelbild ist in der Übersicht sichtbar'**
  String infoFormate(String liste);

  /// No description provided for @infoFassungExportieren.
  ///
  /// In de, this message translates to:
  /// **'{name} exportieren'**
  String infoFassungExportieren(String name);

  /// No description provided for @infoNurTitelbild.
  ///
  /// In de, this message translates to:
  /// **'Nur das Titelbild ist in der Übersicht sichtbar'**
  String get infoNurTitelbild;

  /// No description provided for @infoSerieAufloesen.
  ///
  /// In de, this message translates to:
  /// **'Serie auflösen'**
  String get infoSerieAufloesen;

  /// No description provided for @infoVarianten.
  ///
  /// In de, this message translates to:
  /// **'Varianten: {anzahl} Fassungen'**
  String infoVarianten(int anzahl);

  /// No description provided for @infoVariantenAufloesen.
  ///
  /// In de, this message translates to:
  /// **'Varianten einzeln zeigen'**
  String get infoVariantenAufloesen;

  /// No description provided for @infoTagHinzufuegenPlatzhalter.
  ///
  /// In de, this message translates to:
  /// **'Tag hinzufügen …'**
  String get infoTagHinzufuegenPlatzhalter;

  /// No description provided for @infoTagUmbenennen.
  ///
  /// In de, this message translates to:
  /// **'Tag umbenennen'**
  String get infoTagUmbenennen;

  /// No description provided for @infoTagUmbenennenFeld.
  ///
  /// In de, this message translates to:
  /// **'Neuer Name – gilt für alle Fotos mit diesem Tag'**
  String get infoTagUmbenennenFeld;

  /// No description provided for @infoTagUmbenennenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Antippen zum Umbenennen'**
  String get infoTagUmbenennenHinweis;

  /// No description provided for @infoTagVorhanden.
  ///
  /// In de, this message translates to:
  /// **'Einen Tag „{name}“ gibt es schon.'**
  String infoTagVorhanden(String name);

  /// No description provided for @stufeBildanalyse.
  ///
  /// In de, this message translates to:
  /// **'Bildanalyse'**
  String get stufeBildanalyse;

  /// No description provided for @stufeTexterkennung.
  ///
  /// In de, this message translates to:
  /// **'Texterkennung'**
  String get stufeTexterkennung;

  /// No description provided for @stufeSchlagwoerter.
  ///
  /// In de, this message translates to:
  /// **'Schlagwörter'**
  String get stufeSchlagwoerter;

  /// No description provided for @stufeTiere.
  ///
  /// In de, this message translates to:
  /// **'Tiere'**
  String get stufeTiere;

  /// No description provided for @stufeBildbeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Bildbeschreibung'**
  String get stufeBildbeschreibung;

  /// No description provided for @aktualisierungKeineVeroeffentlichungen.
  ///
  /// In de, this message translates to:
  /// **'Keine Veröffentlichungen gefunden.'**
  String get aktualisierungKeineVeroeffentlichungen;

  /// No description provided for @aktualisierungKeineVersion.
  ///
  /// In de, this message translates to:
  /// **'Keine Versionsangabe in der Antwort gefunden.'**
  String get aktualisierungKeineVersion;

  /// No description provided for @backupGrenzeErreicht.
  ///
  /// In de, this message translates to:
  /// **'Grenze erreicht – {anzahl} Datei(en) ({menge}) folgen beim nächsten Lauf'**
  String backupGrenzeErreicht(int anzahl, String menge);

  /// No description provided for @backupUebernommen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Einträge aus dem Datenbank-Schnappschuss übernommen (Personen, Stammbaum, Reisen, Aktivitäten …)'**
  String backupUebernommen(int anzahl);

  /// No description provided for @backupAusschnitteNeu.
  ///
  /// In de, this message translates to:
  /// **'Gesichtsausschnitte werden neu gezeichnet …'**
  String get backupAusschnitteNeu;

  /// No description provided for @ausschnitteFarbigLauf.
  ///
  /// In de, this message translates to:
  /// **'Graue Gesichtsausschnitte werden farbig neu gezeichnet'**
  String get ausschnitteFarbigLauf;

  /// No description provided for @ausschnitteFarbigLeer.
  ///
  /// In de, this message translates to:
  /// **'Es gab keine grauen Gesichtsausschnitte.'**
  String get ausschnitteFarbigLeer;

  /// No description provided for @ausschnitteFarbigFertig.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein grauer Gesichtsausschnitt wurde farbig neu gezeichnet.} other{{anzahl} graue Gesichtsausschnitte wurden farbig neu gezeichnet.}}'**
  String ausschnitteFarbigFertig(int anzahl);

  /// No description provided for @einstBackupManuellHinweis.
  ///
  /// In de, this message translates to:
  /// **'Eine Sicherung mit Passphrase nimmt zusätzlich einen verschlüsselten Schnappschuss der Datenbank mit – Personen, Stammbaum, Reisen, Aktivitäten und gespeicherte Suchen kommen damit beim Wiederherstellen zurück. Ohne Passphrase enthält die Sicherung nur die Originale und die Beilagen daneben (Beschreibung, Sterne, Farbmarke, Ort, Schlagwörter, Alben, Serien und Varianten, Paare der Live Photos, eigene Bildbeschreibungen); alles Übrige liesse sich danach nicht wiederherstellen.'**
  String get einstBackupManuellHinweis;

  /// No description provided for @backupNichtGesichert.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Datei(en) konnten nicht gesichert werden – sie werden beim nächsten Lauf erneut versucht'**
  String backupNichtGesichert(int anzahl);

  /// No description provided for @backupPassphraseNoetig.
  ///
  /// In de, this message translates to:
  /// **'Dieses Backup ist verschlüsselt – eine Passphrase wird benötigt.'**
  String get backupPassphraseNoetig;

  /// No description provided for @backupOrdnerFehlt.
  ///
  /// In de, this message translates to:
  /// **'Im gewählten Ordner liegt kein Backup.'**
  String get backupOrdnerFehlt;

  /// No description provided for @backupManifestFehlt.
  ///
  /// In de, this message translates to:
  /// **'Im Ordner fehlt das Dateiverzeichnis eines Backups (metadata.json) – er enthält kein Backup von Photo Vault.'**
  String get backupManifestFehlt;

  /// No description provided for @backupManifestUnlesbar.
  ///
  /// In de, this message translates to:
  /// **'Das Dateiverzeichnis des Backups (metadata.json) ist beschädigt oder hat kein gültiges Format.'**
  String get backupManifestUnlesbar;

  /// No description provided for @backupManifestLeer.
  ///
  /// In de, this message translates to:
  /// **'Das Backup enthält keine Dateien, die sich prüfen ließen.'**
  String get backupManifestLeer;

  /// No description provided for @entschluesselnFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Eine verschlüsselte Datei ließ sich nicht entschlüsseln – sie ist beschädigt oder gehört zu einem anderen Schlüssel.'**
  String get entschluesselnFehlgeschlagen;

  /// No description provided for @downloadPruefsummeFehler.
  ///
  /// In de, this message translates to:
  /// **'Prüfsumme von {datei} stimmt nicht mit der erwarteten SHA-256 überein (erhalten {erhalten}, erwartet {erwartet}) – Download verworfen. Die Datei am Server hat sich möglicherweise geändert oder wurde beim Transfer verändert.'**
  String downloadPruefsummeFehler(
    String datei,
    String erhalten,
    String erwartet,
  );

  /// No description provided for @downloadFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Download von {datei} fehlgeschlagen: {fehler}'**
  String downloadFehlgeschlagen(String datei, String fehler);

  /// No description provided for @downloadEntpackenFehler.
  ///
  /// In de, this message translates to:
  /// **'Entpacken von {datei} fehlgeschlagen: {fehler}'**
  String downloadEntpackenFehler(String datei, String fehler);

  /// No description provided for @downloadZuGross.
  ///
  /// In de, this message translates to:
  /// **'{datei} überschreitet die erlaubte Größe von {grenze} Byte.'**
  String downloadZuGross(String datei, int grenze);

  /// No description provided for @downloadNichtImZip.
  ///
  /// In de, this message translates to:
  /// **'{datei} nicht im Zip gefunden.'**
  String downloadNichtImZip(String datei);

  /// No description provided for @regelAusloeserOrt.
  ///
  /// In de, this message translates to:
  /// **'Ort (Umkreis)'**
  String get regelAusloeserOrt;

  /// No description provided for @regelAusloeserTag.
  ///
  /// In de, this message translates to:
  /// **'KI-Tag'**
  String get regelAusloeserTag;

  /// No description provided for @regelAusloeserDatum.
  ///
  /// In de, this message translates to:
  /// **'Datumsbereich'**
  String get regelAusloeserDatum;

  /// No description provided for @regelUmkreisUm.
  ///
  /// In de, this message translates to:
  /// **'Umkreis {km} km um {breite}, {laenge}'**
  String regelUmkreisUm(String km, String breite, String laenge);

  /// No description provided for @regelTagWert.
  ///
  /// In de, this message translates to:
  /// **'KI-Tag: {begriff}'**
  String regelTagWert(String begriff);

  /// No description provided for @regelDatumBereich.
  ///
  /// In de, this message translates to:
  /// **'{von} – {bis}'**
  String regelDatumBereich(String von, String bis);

  /// No description provided for @regelUmkreis.
  ///
  /// In de, this message translates to:
  /// **'Umkreis: {km} km'**
  String regelUmkreis(String km);

  /// No description provided for @regelAlbumTeil.
  ///
  /// In de, this message translates to:
  /// **'Album: {name}'**
  String regelAlbumTeil(String name);

  /// No description provided for @regelTagsTeil.
  ///
  /// In de, this message translates to:
  /// **'Tags: {namen}'**
  String regelTagsTeil(String namen);

  /// No description provided for @duplGruppe.
  ///
  /// In de, this message translates to:
  /// **'Gruppe {nummer} · {anzahl} Fotos'**
  String duplGruppe(int nummer, int anzahl);

  /// No description provided for @stapelSerie.
  ///
  /// In de, this message translates to:
  /// **'Serie {nummer} · {anzahl} Fotos'**
  String stapelSerie(int nummer, int anzahl);

  /// No description provided for @clusterGesichterZuordnen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Gesichter zuordnen'**
  String clusterGesichterZuordnen(int anzahl);

  /// No description provided for @clusterGesichterAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Gesichter'**
  String clusterGesichterAnzahl(int anzahl);

  /// No description provided for @gesichtEmbeddingFehler.
  ///
  /// In de, this message translates to:
  /// **'Wiedererkennungs-Embedding fehlgeschlagen: {fehler}'**
  String gesichtEmbeddingFehler(String fehler);

  /// No description provided for @bearbSpeichernFehler.
  ///
  /// In de, this message translates to:
  /// **'Speichern fehlgeschlagen: {fehler}'**
  String bearbSpeichernFehler(String fehler);

  /// No description provided for @integFehlendeDateien.
  ///
  /// In de, this message translates to:
  /// **'Fehlende Dateien ({anzahl})'**
  String integFehlendeDateien(int anzahl);

  /// No description provided for @integVerwaisteDateien.
  ///
  /// In de, this message translates to:
  /// **'Verwaiste Dateien ({anzahl})'**
  String integVerwaisteDateien(int anzahl);

  /// No description provided for @viewerKugelSchwenken.
  ///
  /// In de, this message translates to:
  /// **'3D-Kugel statt flachem Schwenken'**
  String get viewerKugelSchwenken;

  /// No description provided for @regelNeuTitel.
  ///
  /// In de, this message translates to:
  /// **'Neue Automatisierungsregel'**
  String get regelNeuTitel;

  /// No description provided for @regelBearbeitenTitel.
  ///
  /// In de, this message translates to:
  /// **'Regel bearbeiten'**
  String get regelBearbeitenTitel;

  /// No description provided for @presetZeileAlbum.
  ///
  /// In de, this message translates to:
  /// **'Album: {album}'**
  String presetZeileAlbum(String album);

  /// No description provided for @presetZeileTags.
  ///
  /// In de, this message translates to:
  /// **'Tags: {tags}'**
  String presetZeileTags(String tags);

  /// No description provided for @presetZeileUrheber.
  ///
  /// In de, this message translates to:
  /// **'Urheber: {urheber}'**
  String presetZeileUrheber(String urheber);

  /// No description provided for @presetZeileRechte.
  ///
  /// In de, this message translates to:
  /// **'Copyright: {rechte}'**
  String presetZeileRechte(String rechte);

  /// No description provided for @presetUrheber.
  ///
  /// In de, this message translates to:
  /// **'Urheber (optional)'**
  String get presetUrheber;

  /// No description provided for @presetRechte.
  ///
  /// In de, this message translates to:
  /// **'Copyright (optional)'**
  String get presetRechte;

  /// No description provided for @presetUrheberText.
  ///
  /// In de, this message translates to:
  /// **'Ersetzt für diese Kamera die Vorlage aus den Einstellungen unter „Urheber und Copyright“. {platzhalter} steht für das Aufnahmejahr.'**
  String presetUrheberText(String platzhalter);

  /// No description provided for @presetKeineAktion.
  ///
  /// In de, this message translates to:
  /// **'Keine Aktion konfiguriert'**
  String get presetKeineAktion;

  /// No description provided for @presetNeuTitel.
  ///
  /// In de, this message translates to:
  /// **'Neues Kamera-Preset'**
  String get presetNeuTitel;

  /// No description provided for @presetBearbeitenTitel.
  ///
  /// In de, this message translates to:
  /// **'Kamera-Preset bearbeiten'**
  String get presetBearbeitenTitel;

  /// No description provided for @allgSucheFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Suche fehlgeschlagen: {fehler}'**
  String allgSucheFehlgeschlagen(String fehler);

  /// No description provided for @allgUnbekannterFehler.
  ///
  /// In de, this message translates to:
  /// **'Unbekannter Fehler'**
  String get allgUnbekannterFehler;

  /// No description provided for @erkundenVorJahren.
  ///
  /// In de, this message translates to:
  /// **'{jahre, plural, =1{Vor 1 Jahr} other{Vor {jahre} Jahren}}'**
  String erkundenVorJahren(int jahre);

  /// No description provided for @erkundenImMonatVorJahren.
  ///
  /// In de, this message translates to:
  /// **'{jahre, plural, =1{Im {monat} vor 1 Jahr} other{Im {monat} vor {jahre} Jahren}}'**
  String erkundenImMonatVorJahren(String monat, int jahre);

  /// No description provided for @gesichtBenennen.
  ///
  /// In de, this message translates to:
  /// **'Gesicht benennen'**
  String get gesichtBenennen;

  /// No description provided for @gesichtUnbenannt.
  ///
  /// In de, this message translates to:
  /// **'Unbenannt'**
  String get gesichtUnbenannt;

  /// No description provided for @gesichtImFoto.
  ///
  /// In de, this message translates to:
  /// **'Im Foto zeigen'**
  String get gesichtImFoto;

  /// No description provided for @bearbZuschneiden.
  ///
  /// In de, this message translates to:
  /// **'Zuschneiden'**
  String get bearbZuschneiden;

  /// No description provided for @bearbLinksDrehen.
  ///
  /// In de, this message translates to:
  /// **'Nach links drehen'**
  String get bearbLinksDrehen;

  /// No description provided for @bearbRechtsDrehen.
  ///
  /// In de, this message translates to:
  /// **'Nach rechts drehen'**
  String get bearbRechtsDrehen;

  /// No description provided for @bearbHorizontalSpiegeln.
  ///
  /// In de, this message translates to:
  /// **'Horizontal spiegeln'**
  String get bearbHorizontalSpiegeln;

  /// No description provided for @bearbVertikalSpiegeln.
  ///
  /// In de, this message translates to:
  /// **'Vertikal spiegeln'**
  String get bearbVertikalSpiegeln;

  /// No description provided for @integAusDbEntfernenTitel.
  ///
  /// In de, this message translates to:
  /// **'Aus Datenbank entfernen?'**
  String get integAusDbEntfernenTitel;

  /// No description provided for @integArtOriginal.
  ///
  /// In de, this message translates to:
  /// **'Original'**
  String get integArtOriginal;

  /// No description provided for @integArtThumbnail.
  ///
  /// In de, this message translates to:
  /// **'Thumbnail'**
  String get integArtThumbnail;

  /// No description provided for @integArtVorschau.
  ///
  /// In de, this message translates to:
  /// **'Vorschau'**
  String get integArtVorschau;

  /// No description provided for @integArtEntwickelt.
  ///
  /// In de, this message translates to:
  /// **'Entwickeltes Bild'**
  String get integArtEntwickelt;

  /// No description provided for @integArtRestauriert.
  ///
  /// In de, this message translates to:
  /// **'KI-restauriertes Bild'**
  String get integArtRestauriert;

  /// No description provided for @integArtVideoZuschnitt.
  ///
  /// In de, this message translates to:
  /// **'Geschnittenes Video'**
  String get integArtVideoZuschnitt;

  /// No description provided for @integArtGesichtsCrop.
  ///
  /// In de, this message translates to:
  /// **'Gesichts-Crop'**
  String get integArtGesichtsCrop;

  /// No description provided for @integArtMaske.
  ///
  /// In de, this message translates to:
  /// **'KI-Maske'**
  String get integArtMaske;

  /// No description provided for @integAlleVerwaistenLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Alle löschen'**
  String get integAlleVerwaistenLoeschen;

  /// No description provided for @integAlleVerwaistenTitel.
  ///
  /// In de, this message translates to:
  /// **'Alle verwaisten Dateien löschen?'**
  String get integAlleVerwaistenTitel;

  /// No description provided for @integAlleVerwaistenText.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Dateien mit zusammen {groesse} werden unwiderruflich von der Platte gelöscht. Sie sind in keiner Datenbankzeile verzeichnet – die Bibliothek verliert dadurch nichts, was sie anzeigen könnte.'**
  String integAlleVerwaistenText(int anzahl, String groesse);

  /// No description provided for @integVerwaisteGeloescht.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} verwaiste Dateien gelöscht.'**
  String integVerwaisteGeloescht(int anzahl);

  /// No description provided for @integWeitereEintraege.
  ///
  /// In de, this message translates to:
  /// **'… und {anzahl} weitere. Die Liste zeigt nur die ersten {gezeigt}; „Alle löschen“ räumt auch den Rest weg.'**
  String integWeitereEintraege(int anzahl, int gezeigt);

  /// No description provided for @gesperrtTabFotos.
  ///
  /// In de, this message translates to:
  /// **'Fotos'**
  String get gesperrtTabFotos;

  /// No description provided for @gesperrtTabPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb'**
  String get gesperrtTabPapierkorb;

  /// No description provided for @karteHell.
  ///
  /// In de, this message translates to:
  /// **'Hell'**
  String get karteHell;

  /// No description provided for @karteDunkel.
  ///
  /// In de, this message translates to:
  /// **'Dunkel'**
  String get karteDunkel;

  /// No description provided for @karteTopografie.
  ///
  /// In de, this message translates to:
  /// **'Topografie'**
  String get karteTopografie;

  /// No description provided for @karteGlobus.
  ///
  /// In de, this message translates to:
  /// **'Globus'**
  String get karteGlobus;

  /// No description provided for @zweitVergleichFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Vergleich fehlgeschlagen: {fehler}'**
  String zweitVergleichFehlgeschlagen(String fehler);

  /// No description provided for @zweitKeineBibliothek.
  ///
  /// In de, this message translates to:
  /// **'Kein Photo-Vault-Ordner: library.sqlite fehlt unter „{ordner}“.'**
  String zweitKeineBibliothek(String ordner);

  /// No description provided for @xmpEinlesenFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Einlesen fehlgeschlagen: {fehler}'**
  String xmpEinlesenFehlgeschlagen(String fehler);

  /// No description provided for @xmpFeldBewertung.
  ///
  /// In de, this message translates to:
  /// **'Bewertung'**
  String get xmpFeldBewertung;

  /// No description provided for @darktableGeoeffnet.
  ///
  /// In de, this message translates to:
  /// **'In darktable geöffnet. Exportiere das Ergebnis als JPEG und übernimm es dann über das Kontextmenü.'**
  String get darktableGeoeffnet;

  /// No description provided for @darktableNichtGestartet.
  ///
  /// In de, this message translates to:
  /// **'darktable liess sich nicht starten. Der Ordner mit der Arbeitskopie ist geöffnet.'**
  String get darktableNichtGestartet;

  /// No description provided for @darktableKeinErgebnis.
  ///
  /// In de, this message translates to:
  /// **'Noch kein JPEG gefunden. Exportiere das Foto in darktable als JPEG in den vorgeschlagenen Ordner.'**
  String get darktableKeinErgebnis;

  /// No description provided for @darktableUebernommen.
  ///
  /// In de, this message translates to:
  /// **'Übernommen. Das Original liegt als Variante dahinter.'**
  String get darktableUebernommen;

  /// No description provided for @darktableFehler.
  ///
  /// In de, this message translates to:
  /// **'darktable: {fehler}'**
  String darktableFehler(String fehler);

  /// No description provided for @viewerBearbeitenIn.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten in'**
  String get viewerBearbeitenIn;

  /// No description provided for @viewerAnderesProgramm.
  ///
  /// In de, this message translates to:
  /// **'Anderes Programm …'**
  String get viewerAnderesProgramm;

  /// No description provided for @viewerErgebnisAus.
  ///
  /// In de, this message translates to:
  /// **'Ergebnis aus {programm} übernehmen'**
  String viewerErgebnisAus(String programm);

  /// No description provided for @fremdProgrammWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Programm zum Bearbeiten wählen'**
  String get fremdProgrammWaehlen;

  /// No description provided for @fremdGeoeffnet.
  ///
  /// In de, this message translates to:
  /// **'In {programm} geöffnet. Speichere das Ergebnis als JPEG, TIFF oder PNG im Ordner der Arbeitskopie und übernimm es dann über das Kontextmenü.'**
  String fremdGeoeffnet(String programm);

  /// No description provided for @fremdGeoeffnetOn1.
  ///
  /// In de, this message translates to:
  /// **'In ON1 Photo RAW geöffnet. ON1 hält die Bearbeitung in einer .on1-Datei fest; exportiere das Ergebnis über „Exportieren“ als JPEG oder TIFF in den Ordner der Arbeitskopie und übernimm es dann über das Kontextmenü.'**
  String get fremdGeoeffnetOn1;

  /// No description provided for @fremdNichtGestartet.
  ///
  /// In de, this message translates to:
  /// **'{programm} liess sich nicht starten. Der Ordner mit der Arbeitskopie ist geöffnet.'**
  String fremdNichtGestartet(String programm);

  /// No description provided for @fremdKeinErgebnis.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Ergebnis gefunden. Speichere das Bild in {programm} als JPEG, TIFF oder PNG im geöffneten Ordner.'**
  String fremdKeinErgebnis(String programm);

  /// No description provided for @fremdKeinErgebnisOn1.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Ergebnis gefunden. Die .on1-Datei enthält nur die Bearbeitung – exportiere das Bild in ON1 Photo RAW als JPEG oder TIFF in den geöffneten Ordner.'**
  String get fremdKeinErgebnisOn1;

  /// No description provided for @fremdNurUnlesbar.
  ///
  /// In de, this message translates to:
  /// **'„{datei}“ kann Photo Vault nicht lesen. Speichere das Ergebnis zusätzlich als JPEG oder TIFF im geöffneten Ordner.'**
  String fremdNurUnlesbar(String datei);

  /// No description provided for @fremdErgebnisUnlesbar.
  ///
  /// In de, this message translates to:
  /// **'„{datei}“ liess sich nicht lesen. Speichere das Ergebnis als JPEG im geöffneten Ordner.'**
  String fremdErgebnisUnlesbar(String datei);

  /// No description provided for @fremdUebernommen.
  ///
  /// In de, this message translates to:
  /// **'Übernommen. Das Original liegt als Variante dahinter.'**
  String get fremdUebernommen;

  /// No description provided for @fremdFehler.
  ///
  /// In de, this message translates to:
  /// **'{programm}: {fehler}'**
  String fremdFehler(String programm, String fehler);

  /// No description provided for @viewerArbeitsdateienAus.
  ///
  /// In de, this message translates to:
  /// **'Arbeitsdateien aus {programm} zeigen'**
  String viewerArbeitsdateienAus(String programm);

  /// No description provided for @fremdErgebnisUnvollstaendig.
  ///
  /// In de, this message translates to:
  /// **'„{datei}“ ist unvollständig – vermutlich wurde das Speichern abgebrochen. Speichere das Ergebnis noch einmal im geöffneten Ordner.'**
  String fremdErgebnisUnvollstaendig(String datei);

  /// No description provided for @fremdErgebnisZuGross.
  ///
  /// In de, this message translates to:
  /// **'„{datei}“ hat {megapixel} Megapixel. Ohne die Bildwerkzeuge des Systems wandelt Photo Vault höchstens {grenze} Megapixel um; speichere das Ergebnis als JPEG im geöffneten Ordner.'**
  String fremdErgebnisZuGross(String datei, int megapixel, int grenze);

  /// No description provided for @fremdErgebnisNurMitWerkzeug.
  ///
  /// In de, this message translates to:
  /// **'„{datei}“ lässt sich ohne die Bildwerkzeuge des Systems (unter Linux und Windows libvips) nicht zuverlässig umwandeln: Kompression, Farbtiefe oder Farbprofil liest Photo Vault selbst nicht richtig. Speichere das Ergebnis als JPEG oder als unkomprimiertes TIFF im geöffneten Ordner.'**
  String fremdErgebnisNurMitWerkzeug(String datei);

  /// No description provided for @fremdNochNichtFertig.
  ///
  /// In de, this message translates to:
  /// **'„{datei}“ wird gerade noch geschrieben. Übernimm das Ergebnis gleich noch einmal, wenn das Programm mit dem Speichern fertig ist.'**
  String fremdNochNichtFertig(String datei);

  /// No description provided for @fremdNeuereArbeitsdateiTitel.
  ///
  /// In de, this message translates to:
  /// **'Neuere Arbeitsdatei'**
  String get fremdNeuereArbeitsdateiTitel;

  /// No description provided for @fremdNeuereArbeitsdatei.
  ///
  /// In de, this message translates to:
  /// **'„{arbeitsdatei}“ wurde nach „{ergebnis}“ gespeichert. Vermutlich steckt der letzte Stand nur darin, und diese Datei kann Photo Vault nicht lesen. Speichere ihn zusätzlich als JPEG oder TIFF – oder übernimm den älteren Stand.'**
  String fremdNeuereArbeitsdatei(String arbeitsdatei, String ergebnis);

  /// No description provided for @fremdAelterenUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Älteren Stand übernehmen'**
  String get fremdAelterenUebernehmen;

  /// No description provided for @fremdUebernommenArbeitsdateien.
  ///
  /// In de, this message translates to:
  /// **'Übernommen. Das Original liegt als Variante dahinter. Die übrigen Dateien aus {programm} bleiben im Arbeitsordner; das Rechtsklick-Menü zeigt ihn.'**
  String fremdUebernommenArbeitsdateien(String programm);

  /// No description provided for @fremdArbeitsdateienGeblieben.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault hat seine Arbeitskopien entfernt. Was ein anderes Programm aus dem Foto gespeichert hat, liegt noch unter {ordner} – lösche es dort selbst, wenn es nicht bleiben soll.'**
  String fremdArbeitsdateienGeblieben(String ordner);

  /// No description provided for @einstBearbeitenInEntfernenTitel.
  ///
  /// In de, this message translates to:
  /// **'{programm} entfernen'**
  String einstBearbeitenInEntfernenTitel(String programm);

  /// No description provided for @einstBearbeitenInEntfernenText.
  ///
  /// In de, this message translates to:
  /// **'Unter {ordner} liegen noch Arbeitskopien für {programm}. Sollen sie mit entfernt werden? Was das Programm selbst gespeichert hat, bleibt liegen.'**
  String einstBearbeitenInEntfernenText(String ordner, String programm);

  /// No description provided for @einstBearbeitenInNurProgramm.
  ///
  /// In de, this message translates to:
  /// **'Nur das Programm'**
  String get einstBearbeitenInNurProgramm;

  /// No description provided for @einstBearbeitenInMitKopien.
  ///
  /// In de, this message translates to:
  /// **'Auch die Kopien'**
  String get einstBearbeitenInMitKopien;

  /// No description provided for @einstAbschnittBearbeitenIn.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten in anderen Programmen'**
  String get einstAbschnittBearbeitenIn;

  /// No description provided for @einstBeschrBearbeitenIn.
  ///
  /// In de, this message translates to:
  /// **'Welche Programme das Vollbild unter „Bearbeiten in“ anbietet – darktable, Photoshop, GIMP, Affinity, ON1 oder ein eigenes'**
  String get einstBeschrBearbeitenIn;

  /// No description provided for @einstAbschnittZuletzt.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt angesehen und geteilt'**
  String get einstAbschnittZuletzt;

  /// No description provided for @einstBeschrZuletzt.
  ///
  /// In de, this message translates to:
  /// **'Ob dieser Rechner sich merkt, was du ansiehst und teilst – und den Verlauf leeren'**
  String get einstBeschrZuletzt;

  /// No description provided for @einstBearbeitenInText.
  ///
  /// In de, this message translates to:
  /// **'Das Programm bekommt eine Kopie des Fotos in einem eigenen Ordner, die Bibliothek bleibt unberührt. Das Ergebnis holst du im Vollbild über das Rechtsklick-Menü ab; das Original bleibt als Variante dahinter.'**
  String get einstBearbeitenInText;

  /// No description provided for @einstBearbeitenInNichtGefunden.
  ///
  /// In de, this message translates to:
  /// **'Nicht gefunden'**
  String get einstBearbeitenInNichtGefunden;

  /// No description provided for @einstBearbeitenInHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Programm hinzufügen …'**
  String get einstBearbeitenInHinzufuegen;

  /// No description provided for @einstBearbeitenInEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get einstBearbeitenInEntfernen;

  /// No description provided for @einstBearbeitenInFlatpak.
  ///
  /// In de, this message translates to:
  /// **'Als Flatpak kann Photo Vault keine anderen Programme starten. Es legt die Arbeitskopie bereit und öffnet ihren Ordner; dort öffnest du sie selbst im Programm.'**
  String get einstBearbeitenInFlatpak;

  /// No description provided for @einstBearbeitenInOrdner.
  ///
  /// In de, this message translates to:
  /// **'Arbeitskopien liegen unter {ordner}.'**
  String einstBearbeitenInOrdner(String ordner);

  /// No description provided for @xmpOrdnerWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Aus Ordner einlesen'**
  String get xmpOrdnerWaehlen;

  /// No description provided for @xmpFeldAbgelehnt.
  ///
  /// In de, this message translates to:
  /// **'Abgelehnt, kommt in den Papierkorb'**
  String get xmpFeldAbgelehnt;

  /// No description provided for @xmpFeldFarbmarkierung.
  ///
  /// In de, this message translates to:
  /// **'Farbmarkierung'**
  String get xmpFeldFarbmarkierung;

  /// No description provided for @xmpFeldBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung'**
  String get xmpFeldBeschreibung;

  /// No description provided for @xmpFeldNeueTags.
  ///
  /// In de, this message translates to:
  /// **'Neue Tags'**
  String get xmpFeldNeueTags;

  /// No description provided for @xmpFeldStandort.
  ///
  /// In de, this message translates to:
  /// **'Standort'**
  String get xmpFeldStandort;

  /// No description provided for @xmpFeldGesichter.
  ///
  /// In de, this message translates to:
  /// **'Namen für erkannte Gesichter'**
  String get xmpFeldGesichter;

  /// No description provided for @xmpGesichterOhneNamen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Gesicht ohne Namen} other{{anzahl} Gesichter ohne Namen}}'**
  String xmpGesichterOhneNamen(int anzahl);

  /// No description provided for @xmpKeineSidecars.
  ///
  /// In de, this message translates to:
  /// **'Keine XMP-Sidecars gefunden.'**
  String get xmpKeineSidecars;

  /// No description provided for @liveWiedergabeStoppen.
  ///
  /// In de, this message translates to:
  /// **'Wiedergabe stoppen'**
  String get liveWiedergabeStoppen;

  /// No description provided for @liveDauerschleife.
  ///
  /// In de, this message translates to:
  /// **'In Dauerschleife abspielen'**
  String get liveDauerschleife;

  /// No description provided for @liveEffekte.
  ///
  /// In de, this message translates to:
  /// **'Live-Effekte'**
  String get liveEffekte;

  /// No description provided for @liveLangzeitbelichtung.
  ///
  /// In de, this message translates to:
  /// **'Langzeitbelichtung'**
  String get liveLangzeitbelichtung;

  /// No description provided for @liveAbpraller.
  ///
  /// In de, this message translates to:
  /// **'Abpraller'**
  String get liveAbpraller;

  /// No description provided for @liveLaufLangzeit.
  ///
  /// In de, this message translates to:
  /// **'Langzeitbelichtung rechnen'**
  String get liveLaufLangzeit;

  /// No description provided for @liveLaufAbpraller.
  ///
  /// In de, this message translates to:
  /// **'Abpraller schreiben'**
  String get liveLaufAbpraller;

  /// No description provided for @liveFertigLangzeit.
  ///
  /// In de, this message translates to:
  /// **'Die Langzeitbelichtung liegt im Stapel des Live Photos.'**
  String get liveFertigLangzeit;

  /// No description provided for @liveFertigAbpraller.
  ///
  /// In de, this message translates to:
  /// **'Der Abpraller liegt als Video im Stapel des Live Photos.'**
  String get liveFertigAbpraller;

  /// No description provided for @liveLaeuftSchon.
  ///
  /// In de, this message translates to:
  /// **'Es wird schon ein Live-Effekt gerechnet. Der nächste lässt sich starten, sobald er fertig ist.'**
  String get liveLaeuftSchon;

  /// No description provided for @liveFehlerOhneVideo.
  ///
  /// In de, this message translates to:
  /// **'Zu diesem Live Photo gibt es kein Video mehr.'**
  String get liveFehlerOhneVideo;

  /// No description provided for @liveFehlerUnlesbar.
  ///
  /// In de, this message translates to:
  /// **'Das Video des Live Photos ließ sich nicht lesen.'**
  String get liveFehlerUnlesbar;

  /// No description provided for @liveFehlerKeinVideoschreiber.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Rechner lässt sich kein Video schreiben: ffmpeg fehlt.'**
  String get liveFehlerKeinVideoschreiber;

  /// No description provided for @liveFehlerAllgemein.
  ///
  /// In de, this message translates to:
  /// **'Der Live-Effekt ist gescheitert: {fehler}'**
  String liveFehlerAllgemein(String fehler);

  /// No description provided for @metaHersteller.
  ///
  /// In de, this message translates to:
  /// **'Kamera-Hersteller'**
  String get metaHersteller;

  /// No description provided for @metaModell.
  ///
  /// In de, this message translates to:
  /// **'Kamera-Modell'**
  String get metaModell;

  /// No description provided for @metaObjektiv.
  ///
  /// In de, this message translates to:
  /// **'Objektiv'**
  String get metaObjektiv;

  /// No description provided for @metaBrennweite.
  ///
  /// In de, this message translates to:
  /// **'Brennweite (mm)'**
  String get metaBrennweite;

  /// No description provided for @metaBlende.
  ///
  /// In de, this message translates to:
  /// **'Blende (f/…)'**
  String get metaBlende;

  /// No description provided for @metaBelichtungszeit.
  ///
  /// In de, this message translates to:
  /// **'Belichtungszeit'**
  String get metaBelichtungszeit;

  /// No description provided for @passphraseZuKurz.
  ///
  /// In de, this message translates to:
  /// **'Die Passphrase muss mindestens {anzahl} Zeichen lang sein.'**
  String passphraseZuKurz(int anzahl);

  /// No description provided for @exportVorgabenTitel.
  ///
  /// In de, this message translates to:
  /// **'Export-Voreinstellungen'**
  String get exportVorgabenTitel;

  /// No description provided for @exportVorgabenLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Voreinstellung. Eine Voreinstellung merkt sich Grösse, Qualität und Dateibenennung – für alles, was Sie öfter als einmal exportieren.'**
  String get exportVorgabenLeer;

  /// No description provided for @exportVorgabeNeu.
  ///
  /// In de, this message translates to:
  /// **'Neue Voreinstellung'**
  String get exportVorgabeNeu;

  /// No description provided for @exportVorgabeNeuTitel.
  ///
  /// In de, this message translates to:
  /// **'Neue Export-Voreinstellung'**
  String get exportVorgabeNeuTitel;

  /// No description provided for @exportVorgabeBearbeitenTitel.
  ///
  /// In de, this message translates to:
  /// **'Voreinstellung bearbeiten'**
  String get exportVorgabeBearbeitenTitel;

  /// No description provided for @exportVorgabeName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get exportVorgabeName;

  /// No description provided for @exportVorgabeNameNoetig.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Namen vergeben.'**
  String get exportVorgabeNameNoetig;

  /// No description provided for @exportVorgabeNachJpeg.
  ///
  /// In de, this message translates to:
  /// **'Neu rendern'**
  String get exportVorgabeNachJpeg;

  /// No description provided for @exportVorgabeNachJpegHinweis.
  ///
  /// In de, this message translates to:
  /// **'Als JPEG oder 16-Bit-TIFF in der gewählten Grösse. Ohne das wird die Datei unverändert kopiert – der einzige Weg, der RAW und Videos unangetastet lässt.'**
  String get exportVorgabeNachJpegHinweis;

  /// No description provided for @exportVorgabeKante.
  ///
  /// In de, this message translates to:
  /// **'Längere Kante (Pixel)'**
  String get exportVorgabeKante;

  /// No description provided for @exportVorgabeKanteLeer.
  ///
  /// In de, this message translates to:
  /// **'leer = volle Auflösung'**
  String get exportVorgabeKanteLeer;

  /// No description provided for @exportVorgabeKanteUngueltig.
  ///
  /// In de, this message translates to:
  /// **'Die Kantenlänge muss zwischen 64 und 20000 liegen.'**
  String get exportVorgabeKanteUngueltig;

  /// No description provided for @exportVorgabeQualitaet.
  ///
  /// In de, this message translates to:
  /// **'JPEG-Qualität: {prozent} %'**
  String exportVorgabeQualitaet(int prozent);

  /// No description provided for @exportVorgabeMuster.
  ///
  /// In de, this message translates to:
  /// **'Namensmuster'**
  String get exportVorgabeMuster;

  /// No description provided for @exportVorgabeMusterNoetig.
  ///
  /// In de, this message translates to:
  /// **'Das Namensmuster darf nicht leer sein.'**
  String get exportVorgabeMusterNoetig;

  /// No description provided for @exportVorgabeMusterHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die Endung wird immer selbst ergänzt. Die laufende Nummer zählt innerhalb eines Export-Laufs und wird vierstellig aufgefüllt.'**
  String get exportVorgabeMusterHinweis;

  /// No description provided for @exportVorgabeXmp.
  ///
  /// In de, this message translates to:
  /// **'XMP-Beistelldatei mitschreiben'**
  String get exportVorgabeXmp;

  /// No description provided for @exportVorgabeXmpHinweis.
  ///
  /// In de, this message translates to:
  /// **'Bewertung, Schlagwörter und benannte Gesichter für andere Programme – als eigene Datei neben dem Foto. Den Ort enthält sie wie das Foto selbst nur, wenn die Datei unverändert kopiert wird oder „Ort mitgeben“ an ist.'**
  String get exportVorgabeXmpHinweis;

  /// No description provided for @exportVorgabeOrt.
  ///
  /// In de, this message translates to:
  /// **'Ort mitgeben'**
  String get exportVorgabeOrt;

  /// No description provided for @exportVorgabeOrtHinweis.
  ///
  /// In de, this message translates to:
  /// **'Schreibt die GPS-Position ins Bild und in die XMP-Beilage. Ohne den Schalter geht kein Ort mit.'**
  String get exportVorgabeOrtHinweis;

  /// No description provided for @exportVorgabeJpegVoll.
  ///
  /// In de, this message translates to:
  /// **'JPEG, volle Auflösung, {prozent} %'**
  String exportVorgabeJpegVoll(int prozent);

  /// No description provided for @exportVorgabeJpegKante.
  ///
  /// In de, this message translates to:
  /// **'JPEG, lange Kante {kante} px, {prozent} %'**
  String exportVorgabeJpegKante(int kante, int prozent);

  /// No description provided for @exportVorgabeMitOrt.
  ///
  /// In de, this message translates to:
  /// **'mit Ort'**
  String get exportVorgabeMitOrt;

  /// No description provided for @exportVorgabeOhneXmp.
  ///
  /// In de, this message translates to:
  /// **'ohne XMP'**
  String get exportVorgabeOhneXmp;

  /// No description provided for @exportVorgabeMitWasserzeichen.
  ///
  /// In de, this message translates to:
  /// **'mit Wasserzeichen'**
  String get exportVorgabeMitWasserzeichen;

  /// No description provided for @wasserzeichen.
  ///
  /// In de, this message translates to:
  /// **'Wasserzeichen'**
  String get wasserzeichen;

  /// No description provided for @wasserzeichenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Wird in jedes exportierte Foto eingerechnet.'**
  String get wasserzeichenHinweis;

  /// No description provided for @wasserzeichenNurGerendert.
  ///
  /// In de, this message translates to:
  /// **'Nur mit „Neu rendern“: Unverändert kopierte Originale bekommen kein Wasserzeichen.'**
  String get wasserzeichenNurGerendert;

  /// No description provided for @wasserzeichenArtText.
  ///
  /// In de, this message translates to:
  /// **'Text'**
  String get wasserzeichenArtText;

  /// No description provided for @wasserzeichenArtLogo.
  ///
  /// In de, this message translates to:
  /// **'Logo'**
  String get wasserzeichenArtLogo;

  /// No description provided for @wasserzeichenText.
  ///
  /// In de, this message translates to:
  /// **'Text des Wasserzeichens'**
  String get wasserzeichenText;

  /// No description provided for @wasserzeichenTextBeispiel.
  ///
  /// In de, this message translates to:
  /// **'z. B. © 2026 Name'**
  String get wasserzeichenTextBeispiel;

  /// No description provided for @wasserzeichenLogoWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Logo wählen …'**
  String get wasserzeichenLogoWaehlen;

  /// No description provided for @wasserzeichenLogoHinweis.
  ///
  /// In de, this message translates to:
  /// **'PNG mit transparentem Hintergrund. Große Logos werden auf 1600 Pixel verkleinert.'**
  String get wasserzeichenLogoHinweis;

  /// No description provided for @wasserzeichenLogoUngueltig.
  ///
  /// In de, this message translates to:
  /// **'Diese Datei lässt sich nicht als Logo verwenden. Bitte ein PNG wählen.'**
  String get wasserzeichenLogoUngueltig;

  /// No description provided for @wasserzeichenLage.
  ///
  /// In de, this message translates to:
  /// **'Position'**
  String get wasserzeichenLage;

  /// No description provided for @wasserzeichenLageObenLinks.
  ///
  /// In de, this message translates to:
  /// **'Oben links'**
  String get wasserzeichenLageObenLinks;

  /// No description provided for @wasserzeichenLageOben.
  ///
  /// In de, this message translates to:
  /// **'Oben'**
  String get wasserzeichenLageOben;

  /// No description provided for @wasserzeichenLageObenRechts.
  ///
  /// In de, this message translates to:
  /// **'Oben rechts'**
  String get wasserzeichenLageObenRechts;

  /// No description provided for @wasserzeichenLageLinks.
  ///
  /// In de, this message translates to:
  /// **'Links'**
  String get wasserzeichenLageLinks;

  /// No description provided for @wasserzeichenLageMitte.
  ///
  /// In de, this message translates to:
  /// **'Mitte'**
  String get wasserzeichenLageMitte;

  /// No description provided for @wasserzeichenLageRechts.
  ///
  /// In de, this message translates to:
  /// **'Rechts'**
  String get wasserzeichenLageRechts;

  /// No description provided for @wasserzeichenLageUntenLinks.
  ///
  /// In de, this message translates to:
  /// **'Unten links'**
  String get wasserzeichenLageUntenLinks;

  /// No description provided for @wasserzeichenLageUnten.
  ///
  /// In de, this message translates to:
  /// **'Unten'**
  String get wasserzeichenLageUnten;

  /// No description provided for @wasserzeichenLageUntenRechts.
  ///
  /// In de, this message translates to:
  /// **'Unten rechts'**
  String get wasserzeichenLageUntenRechts;

  /// No description provided for @wasserzeichenGroesse.
  ///
  /// In de, this message translates to:
  /// **'Größe: {prozent} % der Bildbreite'**
  String wasserzeichenGroesse(int prozent);

  /// No description provided for @wasserzeichenDeckkraft.
  ///
  /// In de, this message translates to:
  /// **'Deckkraft: {prozent} %'**
  String wasserzeichenDeckkraft(int prozent);

  /// No description provided for @wasserzeichenRand.
  ///
  /// In de, this message translates to:
  /// **'Randabstand: {prozent} % der Bildbreite'**
  String wasserzeichenRand(int prozent);

  /// No description provided for @wasserzeichenVorschau.
  ///
  /// In de, this message translates to:
  /// **'Vorschau'**
  String get wasserzeichenVorschau;

  /// No description provided for @wasserzeichenFehlt.
  ///
  /// In de, this message translates to:
  /// **'Für das Wasserzeichen fehlt noch ein Text oder ein Logo.'**
  String get wasserzeichenFehlt;

  /// No description provided for @exportVorgabeLoeschenTitel.
  ///
  /// In de, this message translates to:
  /// **'Voreinstellung löschen?'**
  String get exportVorgabeLoeschenTitel;

  /// No description provided for @exportVorgabeLoeschenText.
  ///
  /// In de, this message translates to:
  /// **'„{name}\" wird entfernt. Bereits exportierte Dateien bleiben unberührt.'**
  String exportVorgabeLoeschenText(String name);

  /// No description provided for @exportEigeneVorgaben.
  ///
  /// In de, this message translates to:
  /// **'Eigene Voreinstellungen'**
  String get exportEigeneVorgaben;

  /// No description provided for @exportVorgabenVerwalten.
  ///
  /// In de, this message translates to:
  /// **'Voreinstellungen verwalten …'**
  String get exportVorgabenVerwalten;

  /// No description provided for @werkzExportVorgabenTitel.
  ///
  /// In de, this message translates to:
  /// **'Export-Voreinstellungen'**
  String get werkzExportVorgabenTitel;

  /// No description provided for @werkzExportVorgabenText.
  ///
  /// In de, this message translates to:
  /// **'Benannte Ausgabe-Vorgaben für den Export: Grösse, JPEG-Qualität, Dateibenennung und ob eine XMP-Beistelldatei mitgeschrieben wird.'**
  String get werkzExportVorgabenText;

  /// No description provided for @exportVorgabeNameVergeben.
  ///
  /// In de, this message translates to:
  /// **'Diesen Namen gibt es schon.'**
  String get exportVorgabeNameVergeben;

  /// No description provided for @entwObjektivkorrekturKeinRaw.
  ///
  /// In de, this message translates to:
  /// **'Kein RAW – die Kamera hat Verzeichnung und Vignettierung bereits korrigiert.'**
  String get entwObjektivkorrekturKeinRaw;

  /// No description provided for @entwObjektivkorrekturVerfuegbar.
  ///
  /// In de, this message translates to:
  /// **'Kamera und Objektiv sind bekannt: Verzeichnung und Vignettierung werden korrigiert.'**
  String get entwObjektivkorrekturVerfuegbar;

  /// No description provided for @entwObjektivkorrekturUnbekanntesObjektiv.
  ///
  /// In de, this message translates to:
  /// **'Für diese Kamera gibt es kein Profil. Bei ProRAW-Aufnahmen ist das kein Mangel – die Korrektur steckt schon in der Datei.'**
  String get entwObjektivkorrekturUnbekanntesObjektiv;

  /// No description provided for @entwObjektivkorrekturAusDerDatei.
  ///
  /// In de, this message translates to:
  /// **'Die Kamera hat ihre Korrekturdaten in die Datei geschrieben: Die Verzeichnung wird danach korrigiert.'**
  String get entwObjektivkorrekturAusDerDatei;

  /// No description provided for @entwObjektivkorrekturNichtLesbar.
  ///
  /// In de, this message translates to:
  /// **'Die RAW-Daten dieser Datei lassen sich nicht öffnen. Auch die übrigen Regler wirken deshalb nur auf die eingebettete Vorschau.'**
  String get entwObjektivkorrekturNichtLesbar;

  /// No description provided for @einstSuche.
  ///
  /// In de, this message translates to:
  /// **'Suche nach Einstellungen'**
  String get einstSuche;

  /// No description provided for @einstNichtsGefunden.
  ///
  /// In de, this message translates to:
  /// **'Keine Einstellung passt zu dieser Suche.'**
  String get einstNichtsGefunden;

  /// No description provided for @einstBeschrErscheinungsbild.
  ///
  /// In de, this message translates to:
  /// **'Hell, dunkel oder wie das System'**
  String get einstBeschrErscheinungsbild;

  /// No description provided for @einstBeschrSprache.
  ///
  /// In de, this message translates to:
  /// **'Sprache der Oberfläche und der Schlagwörter'**
  String get einstBeschrSprache;

  /// No description provided for @einstBeschrUeberwacht.
  ///
  /// In de, this message translates to:
  /// **'Ordner, aus denen neue Fotos von selbst hereinkommen'**
  String get einstBeschrUeberwacht;

  /// No description provided for @einstBeschrUrheber.
  ///
  /// In de, this message translates to:
  /// **'Wer die Fotos gemacht hat und wem die Rechte gehören – beim Import und im Export'**
  String get einstBeschrUrheber;

  /// No description provided for @einstBeschrBibliotheken.
  ///
  /// In de, this message translates to:
  /// **'Zwischen mehreren Bibliotheken wechseln'**
  String get einstBeschrBibliotheken;

  /// No description provided for @einstBeschrSpeicherort.
  ///
  /// In de, this message translates to:
  /// **'Wo die Bibliothek liegt und wie viel Platz sie braucht'**
  String get einstBeschrSpeicherort;

  /// No description provided for @einstBeschrModelle.
  ///
  /// In de, this message translates to:
  /// **'Herunterladen und entfernen der lokalen Modelle; ob nach dem Import automatisch ausgewertet wird'**
  String get einstBeschrModelle;

  /// No description provided for @einstBeschrHintergrund.
  ///
  /// In de, this message translates to:
  /// **'Alle Auswertungen mit Anzahl noch offener Fotos'**
  String get einstBeschrHintergrund;

  /// No description provided for @einstBeschrVokabular.
  ///
  /// In de, this message translates to:
  /// **'Die Begriffe, nach denen Fotos beschlagwortet werden'**
  String get einstBeschrVokabular;

  /// No description provided for @einstAbschnittKarte.
  ///
  /// In de, this message translates to:
  /// **'Karte'**
  String get einstAbschnittKarte;

  /// No description provided for @einstBeschrKarte.
  ///
  /// In de, this message translates to:
  /// **'Kachelquelle der dunklen Karte'**
  String get einstBeschrKarte;

  /// No description provided for @einstAbschnittKalender.
  ///
  /// In de, this message translates to:
  /// **'Familienkalender'**
  String get einstAbschnittKalender;

  /// No description provided for @einstBeschrKalender.
  ///
  /// In de, this message translates to:
  /// **'Termine geben Tagen, Reisen und Alben ihre Namen'**
  String get einstBeschrKalender;

  /// No description provided for @einstKalenderText.
  ///
  /// In de, this message translates to:
  /// **'Termine aus einem Kalender (ICS) benennen die Tage in der Zeitleiste, Reisevorschläge und Erinnerungen, schlagen Alben vor, und die Suche findet Fotos über den Termintitel. Es zählen nur Termine, an denen Fotos entstanden sind. Die Termine sieht nur dieses Konto.'**
  String get einstKalenderText;

  /// No description provided for @einstKalenderKeiner.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Kalender eingerichtet.'**
  String get einstKalenderKeiner;

  /// No description provided for @einstKalenderTermineMitFotos.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Noch kein Termin mit Fotos} =1{Ein Termin mit Fotos} other{{anzahl} Termine mit Fotos}}'**
  String einstKalenderTermineMitFotos(int anzahl);

  /// No description provided for @einstKalenderDatei.
  ///
  /// In de, this message translates to:
  /// **'ICS-Datei einlesen …'**
  String get einstKalenderDatei;

  /// No description provided for @einstKalenderNurDatei.
  ///
  /// In de, this message translates to:
  /// **'Ohne Server lässt sich eine ICS-Datei einlesen, die der Kalender exportiert hat. Abo-Adressen, die sich selbst aktualisieren, gibt es mit einem Photo-Vault-Server.'**
  String get einstKalenderNurDatei;

  /// No description provided for @einstKalenderAboFeld.
  ///
  /// In de, this message translates to:
  /// **'Abo-Adresse'**
  String get einstKalenderAboFeld;

  /// No description provided for @einstKalenderAboFeldHinweis.
  ///
  /// In de, this message translates to:
  /// **'https://… oder webcal://…'**
  String get einstKalenderAboFeldHinweis;

  /// No description provided for @einstKalenderAboText.
  ///
  /// In de, this message translates to:
  /// **'Die Adresse liegt verschlüsselt auf dem Server, wird nicht wieder angezeigt und alle sechs Stunden abgerufen. Wer sie kennt, kann den ganzen Kalender lesen – geben Sie sie nicht weiter.'**
  String get einstKalenderAboText;

  /// No description provided for @einstKalenderAbonnieren.
  ///
  /// In de, this message translates to:
  /// **'Abonnieren'**
  String get einstKalenderAbonnieren;

  /// No description provided for @einstKalenderEintraege.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Eintrag} other{{anzahl} Einträge}}'**
  String einstKalenderEintraege(int anzahl);

  /// No description provided for @einstKalenderAbgerufen.
  ///
  /// In de, this message translates to:
  /// **'abgerufen {wann}'**
  String einstKalenderAbgerufen(String wann);

  /// No description provided for @einstKalenderAbrufen.
  ///
  /// In de, this message translates to:
  /// **'Jetzt abrufen'**
  String get einstKalenderAbrufen;

  /// No description provided for @einstKalenderEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Kalender entfernen'**
  String get einstKalenderEntfernen;

  /// No description provided for @einstKalenderEntfernenFrage.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ entfernen? Die Titel seiner Termine verschwinden überall.'**
  String einstKalenderEntfernenFrage(String name);

  /// No description provided for @einstKalenderHinzugefuegt.
  ///
  /// In de, this message translates to:
  /// **'Kalender „{name}“ eingerichtet'**
  String einstKalenderHinzugefuegt(String name);

  /// No description provided for @einstKalenderAusschlussFeld.
  ///
  /// In de, this message translates to:
  /// **'Ausschlusswörter'**
  String get einstKalenderAusschlussFeld;

  /// No description provided for @einstKalenderAusschlussHinweis.
  ///
  /// In de, this message translates to:
  /// **'Termine mit einem dieser Wörter im Titel bleiben unbeachtet, durch Komma getrennt – z. B. Zahnarzt, Müllabfuhr'**
  String get einstKalenderAusschlussHinweis;

  /// No description provided for @einstKalenderAusschlussGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Ausschlusswörter gespeichert'**
  String get einstKalenderAusschlussGespeichert;

  /// No description provided for @einstKalenderAnPartner.
  ///
  /// In de, this message translates to:
  /// **'Termine auch Partnern zeigen'**
  String get einstKalenderAnPartner;

  /// No description provided for @einstKalenderAnPartnerText.
  ///
  /// In de, this message translates to:
  /// **'Wer Ihre Bibliothek als Partner sieht, bekommt die Titel der Termine mit Fotos dazu – nicht die Kalender selbst.'**
  String get einstKalenderAnPartnerText;

  /// No description provided for @kalenderFehlerKeinKalender.
  ///
  /// In de, this message translates to:
  /// **'Das ist keine Kalenderdatei (ICS).'**
  String get kalenderFehlerKeinKalender;

  /// No description provided for @kalenderFehlerZuGross.
  ///
  /// In de, this message translates to:
  /// **'Der Kalender ist zu groß (höchstens 4 MB).'**
  String get kalenderFehlerZuGross;

  /// No description provided for @kalenderFehlerZuViele.
  ///
  /// In de, this message translates to:
  /// **'Mehr als 20 Kalender gehen nicht.'**
  String get kalenderFehlerZuViele;

  /// No description provided for @kalenderFehlerNurHttps.
  ///
  /// In de, this message translates to:
  /// **'Nur Adressen mit https:// oder webcal:// gehen.'**
  String get kalenderFehlerNurHttps;

  /// No description provided for @kalenderFehlerAdresse.
  ///
  /// In de, this message translates to:
  /// **'Das ist keine Adresse.'**
  String get kalenderFehlerAdresse;

  /// No description provided for @kalenderFehlerAbruf.
  ///
  /// In de, this message translates to:
  /// **'Der Kalender ließ sich nicht abrufen.'**
  String get kalenderFehlerAbruf;

  /// No description provided for @kalenderFehlerVerweigert.
  ///
  /// In de, this message translates to:
  /// **'Der Kalenderdienst kennt die Adresse nicht oder verweigert den Zugriff.'**
  String get kalenderFehlerVerweigert;

  /// No description provided for @kalenderFehlerAllgemein.
  ///
  /// In de, this message translates to:
  /// **'Das ging nicht ({kennung}).'**
  String kalenderFehlerAllgemein(String kennung);

  /// No description provided for @einstKartenNetzHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die Karte holt ihre Kacheln beim Anzeigen von OpenStreetMap, OpenTopoMap, Esri und – beim Gelände – von AWS Open Data. Deren Server erfahren dabei, welchen Ausschnitt du ansiehst, und damit ungefähr, wo deine Fotos entstanden sind. Ohne Karte verlässt nichts davon den Rechner: Land, Region und Stadt zu einem GPS-Ort schlägt die App im heruntergeladenen Ortsverzeichnis nach.'**
  String get einstKartenNetzHinweis;

  /// No description provided for @einstCartoText.
  ///
  /// In de, this message translates to:
  /// **'Die dunkle Karte zeichnet von Haus aus umgefärbte OpenStreetMap-Kacheln – ohne Anmeldung und ohne Schlüssel. Wer den feineren CARTO-Schnitt möchte, trägt hier einen Schlüssel ein.'**
  String get einstCartoText;

  /// No description provided for @einstCartoAktiv.
  ///
  /// In de, this message translates to:
  /// **'CARTO Dark Matter, bis Zoomstufe 20.'**
  String get einstCartoAktiv;

  /// No description provided for @einstCartoOhne.
  ///
  /// In de, this message translates to:
  /// **'Umgefärbte OpenStreetMap-Kacheln, bis Zoomstufe 19.'**
  String get einstCartoOhne;

  /// No description provided for @einstCartoFeld.
  ///
  /// In de, this message translates to:
  /// **'CARTO-Schlüssel'**
  String get einstCartoFeld;

  /// No description provided for @einstCartoFeldHinweis.
  ///
  /// In de, this message translates to:
  /// **'Leer lassen für OpenStreetMap'**
  String get einstCartoFeldHinweis;

  /// No description provided for @einstCartoQuelle.
  ///
  /// In de, this message translates to:
  /// **'Kostenlos und ohne Konto unter carto.com/basemaps/apikey. CARTO stellt seine Rasterkacheln nach eigener Aussage ein – ohne Schlüssel bleibt die Karte davon unberührt.'**
  String get einstCartoQuelle;

  /// No description provided for @einstCartoGespeichert.
  ///
  /// In de, this message translates to:
  /// **'CARTO-Schlüssel gespeichert'**
  String get einstCartoGespeichert;

  /// No description provided for @einstCartoEntfernt.
  ///
  /// In de, this message translates to:
  /// **'CARTO-Schlüssel entfernt – die Karte nutzt wieder OpenStreetMap'**
  String get einstCartoEntfernt;

  /// No description provided for @einstBeschrStandortdaten.
  ///
  /// In de, this message translates to:
  /// **'Ortsnamen zu GPS-Koordinaten, offline'**
  String get einstBeschrStandortdaten;

  /// No description provided for @einstBeschrGesperrt.
  ///
  /// In de, this message translates to:
  /// **'PIN, Verschlüsselung und was darin liegt'**
  String get einstBeschrGesperrt;

  /// No description provided for @einstBeschrBackupSchluessel.
  ///
  /// In de, this message translates to:
  /// **'Passphrase für verschlüsselte Sicherungen'**
  String get einstBeschrBackupSchluessel;

  /// No description provided for @einstBeschrBackupManuell.
  ///
  /// In de, this message translates to:
  /// **'Eine Sicherung von Hand anstoßen'**
  String get einstBeschrBackupManuell;

  /// No description provided for @einstBeschrBackupAuto.
  ///
  /// In de, this message translates to:
  /// **'Regelmäßig sichern, ohne daran zu denken'**
  String get einstBeschrBackupAuto;

  /// No description provided for @einstBeschrPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'Gelöschte Fotos ansehen, zurückholen, endgültig entfernen'**
  String get einstBeschrPapierkorb;

  /// No description provided for @einstBeschrGefahr.
  ///
  /// In de, this message translates to:
  /// **'Schritte, die sich nicht rückgängig machen lassen'**
  String get einstBeschrGefahr;

  /// No description provided for @einstBeschrUeber.
  ///
  /// In de, this message translates to:
  /// **'Version, Lizenzen und Aktualisierungen'**
  String get einstBeschrUeber;

  /// No description provided for @allgRueckgaengig.
  ///
  /// In de, this message translates to:
  /// **'Rückgängig'**
  String get allgRueckgaengig;

  /// No description provided for @personenIgnoriertTab.
  ///
  /// In de, this message translates to:
  /// **'Ignoriert'**
  String get personenIgnoriertTab;

  /// Reiterbeschriftung mit der Zahl der darin liegenden Einträge. Als Textbaustein und nicht im Quelltext zusammengesetzt, weil nicht jede Sprache runde Klammern dafür verwendet.
  ///
  /// In de, this message translates to:
  /// **'{beschriftung} ({anzahl})'**
  String tabMitZahl(String beschriftung, int anzahl);

  /// No description provided for @personenIgnorierenTooltip.
  ///
  /// In de, this message translates to:
  /// **'Ausgewählte Gesichter ignorieren'**
  String get personenIgnorierenTooltip;

  /// No description provided for @personenZugeordnetMeldung.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Gesicht „{name}“ zugeordnet.} other{{anzahl} Gesichter „{name}“ zugeordnet.}}'**
  String personenZugeordnetMeldung(int anzahl, String name);

  /// No description provided for @personenIgnoriertMeldung.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Gesicht ignoriert.} other{{anzahl} Gesichter ignoriert.}}'**
  String personenIgnoriertMeldung(int anzahl);

  /// No description provided for @personenIgnoriertLeer.
  ///
  /// In de, this message translates to:
  /// **'Keine ignorierten Gesichter. Was du unter „Unbenannte Gesichter“ beiseitelegst – Plakate, Spiegelungen, Statuen –, sammelt sich hier und lässt sich jederzeit zurückholen.'**
  String get personenIgnoriertLeer;

  /// No description provided for @personenIgnoriertHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ignorierte Gesichter erscheinen nicht mehr im Raster und werden nicht mehr gruppiert. Doppelklick öffnet das ganze Foto.'**
  String get personenIgnoriertHinweis;

  /// No description provided for @personenIgnoriertTeilHinweis.
  ///
  /// In de, this message translates to:
  /// **'{gezeigt} von {gesamt} ignorierten Gesichtern. Doppelklick öffnet das ganze Foto.'**
  String personenIgnoriertTeilHinweis(int gezeigt, int gesamt);

  /// No description provided for @personenZurueckholenKnopf.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} zurückholen'**
  String personenZurueckholenKnopf(int anzahl);

  /// No description provided for @clusterPhaseLaden.
  ///
  /// In de, this message translates to:
  /// **'Gesichter werden geladen …'**
  String get clusterPhaseLaden;

  /// No description provided for @clusterPhaseVergleichen.
  ///
  /// In de, this message translates to:
  /// **'Gesichter werden verglichen …'**
  String get clusterPhaseVergleichen;

  /// No description provided for @clusterPhaseVorschlaege.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge werden vorbereitet …'**
  String get clusterPhaseVorschlaege;

  /// No description provided for @clusterOhneProzent.
  ///
  /// In de, this message translates to:
  /// **'Läuft …'**
  String get clusterOhneProzent;

  /// No description provided for @clusterFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Die automatische Gruppierung ist fehlgeschlagen: {fehler}'**
  String clusterFehlgeschlagen(String fehler);

  /// No description provided for @clusterIgnorierenTooltip.
  ///
  /// In de, this message translates to:
  /// **'Ganze Gruppe ignorieren'**
  String get clusterIgnorierenTooltip;

  /// No description provided for @gesichtIgnorieren.
  ///
  /// In de, this message translates to:
  /// **'Ignorieren'**
  String get gesichtIgnorieren;

  /// No description provided for @gesichtIgnoriert.
  ///
  /// In de, this message translates to:
  /// **'Ignoriert'**
  String get gesichtIgnoriert;

  /// No description provided for @gesichtZurueckgeholt.
  ///
  /// In de, this message translates to:
  /// **'Gesicht wird wieder berücksichtigt.'**
  String get gesichtZurueckgeholt;

  /// No description provided for @gesichtAutomatisch.
  ///
  /// In de, this message translates to:
  /// **'Automatisch zugeordnet'**
  String get gesichtAutomatisch;

  /// No description provided for @gesichtAutomatischBestaetigen.
  ///
  /// In de, this message translates to:
  /// **'Automatisch zugeordnet – zum Bestätigen antippen'**
  String get gesichtAutomatischBestaetigen;

  /// No description provided for @gesichtAutomatischBestaetigt.
  ///
  /// In de, this message translates to:
  /// **'Zuordnung bestätigt.'**
  String get gesichtAutomatischBestaetigt;

  /// No description provided for @gesichtPosition.
  ///
  /// In de, this message translates to:
  /// **'{nummer} von {gesamt}'**
  String gesichtPosition(int nummer, int gesamt);

  /// No description provided for @gesichtVoriges.
  ///
  /// In de, this message translates to:
  /// **'Vorheriges Foto (Pfeil links)'**
  String get gesichtVoriges;

  /// No description provided for @gesichtNaechstes.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Foto (Pfeil rechts)'**
  String get gesichtNaechstes;

  /// No description provided for @clusterUnerwartetBeendet.
  ///
  /// In de, this message translates to:
  /// **'Die automatische Gruppierung wurde unerwartet beendet.'**
  String get clusterUnerwartetBeendet;

  /// No description provided for @aufgAktiv.
  ///
  /// In de, this message translates to:
  /// **'Aktiv'**
  String get aufgAktiv;

  /// No description provided for @aufgStufeKurz.
  ///
  /// In de, this message translates to:
  /// **'Stufe {nummer}/{gesamt}'**
  String aufgStufeKurz(int nummer, int gesamt);

  /// No description provided for @personenAlleIgnorieren.
  ///
  /// In de, this message translates to:
  /// **'Alle unbenannten Gesichter ignorieren'**
  String get personenAlleIgnorieren;

  /// No description provided for @personenAlleIgnorierenHinweis.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Nichts mehr offen} =1{Ein Gesicht wandert nach „Ignoriert“} other{{anzahl} Gesichter wandern nach „Ignoriert“}}'**
  String personenAlleIgnorierenHinweis(int anzahl);

  /// No description provided for @personenAlleIgnoriertMeldung.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Es war nichts zu ignorieren.} =1{Ein Gesicht ignoriert. Unter „Ignoriert“ holst du einzelne zurück.} other{{anzahl} Gesichter ignoriert. Unter „Ignoriert“ holst du einzelne zurück.}}'**
  String personenAlleIgnoriertMeldung(int anzahl);

  /// No description provided for @personenAlleErkennungenLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Alle unbenannten Erkennungen löschen'**
  String get personenAlleErkennungenLoeschen;

  /// No description provided for @personenAlleErkennungenLoeschenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Gibt Platz frei, kommt beim nächsten Scan aber wieder'**
  String get personenAlleErkennungenLoeschenHinweis;

  /// No description provided for @personenErkennungenLoeschenTitel.
  ///
  /// In de, this message translates to:
  /// **'Erkennungen wirklich löschen?'**
  String get personenErkennungenLoeschenTitel;

  /// No description provided for @personenErkennungenLoeschenText.
  ///
  /// In de, this message translates to:
  /// **'Alle unbenannten Erkennungen werden samt ihrer Ausschnitte von der Platte gelöscht – auch die bereits ignorierten. Benannte Personen bleiben unberührt.\n\nDas ist nicht dauerhaft: Der nächste Gesichts-Scan findet dieselben Stellen wieder. Wenn du sie dauerhaft loswerden willst, nimm stattdessen „Alle unbenannten Gesichter ignorieren“ – das überlebt auch einen erneuten Scan.'**
  String get personenErkennungenLoeschenText;

  /// No description provided for @personenErkennungenGeloeschtMeldung.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Es gab keine Erkennungen zum Löschen.} =1{Eine Erkennung gelöscht.} other{{anzahl} Erkennungen gelöscht.}}'**
  String personenErkennungenGeloeschtMeldung(int anzahl);

  /// No description provided for @gesichtZuordnungLoesen.
  ///
  /// In de, this message translates to:
  /// **'Zuordnung lösen'**
  String get gesichtZuordnungLoesen;

  /// No description provided for @gesichtNichtMehrIgnorieren.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr ignorieren'**
  String get gesichtNichtMehrIgnorieren;

  /// No description provided for @gesichtFotoLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Foto löschen'**
  String get gesichtFotoLoeschen;

  /// No description provided for @zeitraumName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get zeitraumName;

  /// No description provided for @zeitraumArt.
  ///
  /// In de, this message translates to:
  /// **'Art'**
  String get zeitraumArt;

  /// No description provided for @zeitraumZaehlt.
  ///
  /// In de, this message translates to:
  /// **'Fotos werden gezählt …'**
  String get zeitraumZaehlt;

  /// No description provided for @zeitraumFotos.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =0{Kein Foto in diesem Zeitraum} =1{1 Foto in diesem Zeitraum} other{{n} Fotos in diesem Zeitraum}}'**
  String zeitraumFotos(int n);

  /// No description provided for @reisenSelbstAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Reise von Hand anlegen'**
  String get reisenSelbstAnlegen;

  /// No description provided for @reisenSelbstAngelegt.
  ///
  /// In de, this message translates to:
  /// **'Reise „{name}\" angelegt.'**
  String reisenSelbstAngelegt(String name);

  /// No description provided for @aktivitaetenSelbstAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Aktivität von Hand anlegen'**
  String get aktivitaetenSelbstAnlegen;

  /// No description provided for @aktivitaetenSelbstAngelegt.
  ///
  /// In de, this message translates to:
  /// **'Aktivität „{name}\" angelegt.'**
  String aktivitaetenSelbstAngelegt(String name);

  /// No description provided for @infoOrtSuchen.
  ///
  /// In de, this message translates to:
  /// **'Ort suchen'**
  String get infoOrtSuchen;

  /// No description provided for @infoOrtSuchenBeispiel.
  ///
  /// In de, this message translates to:
  /// **'z. B. Goslar'**
  String get infoOrtSuchenBeispiel;

  /// No description provided for @infoOrtKeinVerzeichnis.
  ///
  /// In de, this message translates to:
  /// **'Dafür fehlt das Ortsverzeichnis. Es lässt sich unter Einstellungen → Standortdaten laden.'**
  String get infoOrtKeinVerzeichnis;

  /// No description provided for @infoOrtNichtGefunden.
  ///
  /// In de, this message translates to:
  /// **'Kein Ort namens „{name}\" im Verzeichnis.'**
  String infoOrtNichtGefunden(String name);

  /// No description provided for @infoOrtGesetzt.
  ///
  /// In de, this message translates to:
  /// **'Ort auf {ort} gesetzt.'**
  String infoOrtGesetzt(String ort);

  /// No description provided for @infoOrtGesetztMehrdeutig.
  ///
  /// In de, this message translates to:
  /// **'Ort auf {ort} gesetzt – es gibt {weitere} weitere gleichen Namens.'**
  String infoOrtGesetztMehrdeutig(String ort, int weitere);

  /// No description provided for @gesichtNichtMehrDurchsuchen.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr nach Gesichtern durchsuchen'**
  String get gesichtNichtMehrDurchsuchen;

  /// No description provided for @gesichtWiederDurchsuchen.
  ///
  /// In de, this message translates to:
  /// **'Wieder nach Gesichtern durchsuchen'**
  String get gesichtWiederDurchsuchen;

  /// No description provided for @gesichtNichtMehrDurchsuchtHinweis.
  ///
  /// In de, this message translates to:
  /// **'Dieses Foto wird beim erneuten Durchsuchen übersprungen. Erkannte Gesichter bleiben.'**
  String get gesichtNichtMehrDurchsuchtHinweis;

  /// No description provided for @gesichtWiederDurchsuchtHinweis.
  ///
  /// In de, this message translates to:
  /// **'Dieses Foto wird wieder mitdurchsucht.'**
  String get gesichtWiederDurchsuchtHinweis;

  /// No description provided for @gesichtInGesperrtemOrdner.
  ///
  /// In de, this message translates to:
  /// **'Das Foto liegt jetzt im gesperrten Ordner.'**
  String get gesichtInGesperrtemOrdner;

  /// No description provided for @gesichtFavoritGesetzt.
  ///
  /// In de, this message translates to:
  /// **'Als Favorit gesetzt.'**
  String get gesichtFavoritGesetzt;

  /// No description provided for @gesichtFavoritEntfernt.
  ///
  /// In de, this message translates to:
  /// **'Favorit entfernt.'**
  String get gesichtFavoritEntfernt;

  /// No description provided for @gesichtSperrenFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'Das Foto konnte nicht in den gesperrten Ordner gelegt werden.'**
  String get gesichtSperrenFehlgeschlagen;

  /// No description provided for @gesichtErkennungLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Erkennung löschen'**
  String get gesichtErkennungLoeschen;

  /// No description provided for @gesichtAlleUnbenanntenIgnorieren.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Keine unbenannten Gesichter} =1{Unbenanntes Gesicht ignorieren} other{{anzahl} unbenannte Gesichter ignorieren}}'**
  String gesichtAlleUnbenanntenIgnorieren(int anzahl);

  /// No description provided for @gesichtAlleUnbenanntenLoeschen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Keine unbenannten Erkennungen} =1{Unbenannte Erkennung löschen} other{{anzahl} unbenannte Erkennungen löschen}}'**
  String gesichtAlleUnbenanntenLoeschen(int anzahl);

  /// No description provided for @gesichtUnbenannteLoeschenFrage.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Die unbenannte Erkennung auf diesem Foto löschen? Benannte Gesichter bleiben.} other{Die {anzahl} unbenannten Erkennungen auf diesem Foto löschen? Benannte Gesichter bleiben.}}'**
  String gesichtUnbenannteLoeschenFrage(int anzahl);

  /// No description provided for @personWeitereFotosSuchen.
  ///
  /// In de, this message translates to:
  /// **'Weitere Fotos suchen'**
  String get personWeitereFotosSuchen;

  /// No description provided for @vorschlagTitel.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge für {name}'**
  String vorschlagTitel(String name);

  /// No description provided for @vorschlagHinweis.
  ///
  /// In de, this message translates to:
  /// **'Alles ist ausgewählt. Nimm heraus, was nicht stimmt – auch das lernt die Erkennung: Eine Ablehnung schiebt die Schwelle für diese Person nach oben.'**
  String get vorschlagHinweis;

  /// No description provided for @vorschlagAlleWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Alle wählen'**
  String get vorschlagAlleWaehlen;

  /// No description provided for @vorschlagKeineWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Keine wählen'**
  String get vorschlagKeineWaehlen;

  /// No description provided for @vorschlagUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Nichts ausgewählt} =1{Ein Gesicht zuordnen} other{{anzahl} Gesichter zuordnen}}'**
  String vorschlagUebernehmen(int anzahl);

  /// No description provided for @vorschlagUebernommenMeldung.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Nichts übernommen – die Rückmeldung ist trotzdem gespeichert.} =1{Ein Foto hinzugefügt.} other{{anzahl} Fotos hinzugefügt.}}'**
  String vorschlagUebernommenMeldung(int anzahl);

  /// No description provided for @vorschlagKeineEmbeddings.
  ///
  /// In de, this message translates to:
  /// **'Für diese Person gibt es noch keine Wiedererkennungs-Daten. Sie entstehen beim Gesichts-Scan, sobald das SFace-Modell installiert ist.'**
  String get vorschlagKeineEmbeddings;

  /// No description provided for @vorschlagKeineKandidaten.
  ///
  /// In de, this message translates to:
  /// **'Es gibt keine unbenannten Gesichter, die vorgeschlagen werden könnten.'**
  String get vorschlagKeineKandidaten;

  /// No description provided for @vorschlagNichtsGefunden.
  ///
  /// In de, this message translates to:
  /// **'Kein unbenanntes Gesicht liegt über der Schwelle {schwelle} dieser Person.'**
  String vorschlagNichtsGefunden(String schwelle);

  /// No description provided for @gesichtRahmenAusblenden.
  ///
  /// In de, this message translates to:
  /// **'Rahmen ausblenden'**
  String get gesichtRahmenAusblenden;

  /// No description provided for @gesichtRahmenEinblenden.
  ///
  /// In de, this message translates to:
  /// **'Rahmen einblenden'**
  String get gesichtRahmenEinblenden;

  /// No description provided for @entwKlarheit.
  ///
  /// In de, this message translates to:
  /// **'Klarheit'**
  String get entwKlarheit;

  /// No description provided for @entwVignettierung.
  ///
  /// In de, this message translates to:
  /// **'Vignettierung'**
  String get entwVignettierung;

  /// No description provided for @entwDunst.
  ///
  /// In de, this message translates to:
  /// **'Dunst entfernen'**
  String get entwDunst;

  /// No description provided for @entwStruktur.
  ///
  /// In de, this message translates to:
  /// **'Struktur'**
  String get entwStruktur;

  /// No description provided for @entwKoernung.
  ///
  /// In de, this message translates to:
  /// **'Körnung'**
  String get entwKoernung;

  /// No description provided for @entwFarbsaumViolett.
  ///
  /// In de, this message translates to:
  /// **'Farbsaum Violett'**
  String get entwFarbsaumViolett;

  /// No description provided for @entwFarbsaumGruen.
  ///
  /// In de, this message translates to:
  /// **'Farbsaum Grün'**
  String get entwFarbsaumGruen;

  /// No description provided for @entwObjektivVerzeichnung.
  ///
  /// In de, this message translates to:
  /// **'Verzeichnung'**
  String get entwObjektivVerzeichnung;

  /// No description provided for @entwObjektivRandabdunklung.
  ///
  /// In de, this message translates to:
  /// **'Randabdunklung'**
  String get entwObjektivRandabdunklung;

  /// No description provided for @entwObjektivRot.
  ///
  /// In de, this message translates to:
  /// **'Farbquerfehler Rot'**
  String get entwObjektivRot;

  /// No description provided for @entwObjektivBlau.
  ///
  /// In de, this message translates to:
  /// **'Farbquerfehler Blau'**
  String get entwObjektivBlau;

  /// No description provided for @entwObjektivTeilVerzeichnung.
  ///
  /// In de, this message translates to:
  /// **'Verzeichnung'**
  String get entwObjektivTeilVerzeichnung;

  /// No description provided for @entwObjektivTeilFarbquerfehler.
  ///
  /// In de, this message translates to:
  /// **'Farbquerfehler'**
  String get entwObjektivTeilFarbquerfehler;

  /// No description provided for @entwObjektivTeilRandabdunklung.
  ///
  /// In de, this message translates to:
  /// **'Randabdunklung'**
  String get entwObjektivTeilRandabdunklung;

  /// No description provided for @entwObjektivHandHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die Regler darunter korrigieren von Hand – zusätzlich zum Profil oder ohne eines.'**
  String get entwObjektivHandHinweis;

  /// No description provided for @entwObjektivprofilGefunden.
  ///
  /// In de, this message translates to:
  /// **'Profil aus Lensfun: {objektiv} an {kamera}. Korrigiert: {teile}.'**
  String entwObjektivprofilGefunden(
    String objektiv,
    String kamera,
    String teile,
  );

  /// No description provided for @entwObjektivprofilOhneVerzeichnung.
  ///
  /// In de, this message translates to:
  /// **'Die Verzeichnung korrigieren die Daten der Kamera, Farbquerfehler und Randabdunklung das Profil.'**
  String get entwObjektivprofilOhneVerzeichnung;

  /// No description provided for @entwObjektivprofilKeineDatenbank.
  ///
  /// In de, this message translates to:
  /// **'Kein Objektivprofil: Die Objektivprofile (Lensfun) sind nicht geladen – unter Einstellungen → KI-Modelle.'**
  String get entwObjektivprofilKeineDatenbank;

  /// No description provided for @entwObjektivprofilKeineAngaben.
  ///
  /// In de, this message translates to:
  /// **'Kein Objektivprofil: Die Datei nennt die Kamera nicht.'**
  String get entwObjektivprofilKeineAngaben;

  /// No description provided for @entwObjektivprofilKameraUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'Kein Objektivprofil: Lensfun kennt die Kamera {kamera} nicht.'**
  String entwObjektivprofilKameraUnbekannt(String kamera);

  /// No description provided for @entwObjektivprofilObjektivUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'Kein Objektivprofil: Lensfun kennt das Objektiv {objektiv} an dieser Kamera nicht.'**
  String entwObjektivprofilObjektivUnbekannt(String objektiv);

  /// No description provided for @entwObjektivprofilOhneObjektivname.
  ///
  /// In de, this message translates to:
  /// **'Kein Objektivprofil: Die Datei nennt das Objektiv nicht.'**
  String get entwObjektivprofilOhneObjektivname;

  /// No description provided for @entwObjektivprofilKeineBrennweite.
  ///
  /// In de, this message translates to:
  /// **'Kein Objektivprofil: Die Datei nennt die Brennweite nicht.'**
  String get entwObjektivprofilKeineBrennweite;

  /// No description provided for @entwLutKeine.
  ///
  /// In de, this message translates to:
  /// **'Keine Farbtabelle'**
  String get entwLutKeine;

  /// No description provided for @entwLutWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Farbtabelle wählen (.cube)'**
  String get entwLutWaehlen;

  /// No description provided for @entwLutEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Farbtabelle entfernen'**
  String get entwLutEntfernen;

  /// No description provided for @entwLutStaerke.
  ///
  /// In de, this message translates to:
  /// **'Stärke'**
  String get entwLutStaerke;

  /// No description provided for @entwLutFehlt.
  ///
  /// In de, this message translates to:
  /// **'Die Farbtabelle „{name}“ fehlt auf diesem Rechner oder lässt sich nicht lesen. Das Bild erscheint ohne sie, sie bleibt aber eingetragen.'**
  String entwLutFehlt(String name);

  /// No description provided for @entwLutFehltSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Die Farbtabelle „{name}“ fehlt auf diesem Rechner. Ohne sie verlöre das Bild seinen Look – entferne sie, wenn du ohne sie speichern willst.'**
  String entwLutFehltSpeichern(String name);

  /// No description provided for @entwLutNichtAbgelegt.
  ///
  /// In de, this message translates to:
  /// **'Der Server hat die Farbtabelle nicht angenommen – sie ist nicht gespeichert.'**
  String get entwLutNichtAbgelegt;

  /// No description provided for @entwLutNichtLesbar.
  ///
  /// In de, this message translates to:
  /// **'Die Datei lässt sich nicht lesen: {fehler}'**
  String entwLutNichtLesbar(String fehler);

  /// No description provided for @entwLutEindimensional.
  ///
  /// In de, this message translates to:
  /// **'Das ist eine eindimensionale Tabelle – sie beschreibt eine Kurve, keinen Farbraum. Dafür gibt es hier die Tonwertkurve.'**
  String get entwLutEindimensional;

  /// No description provided for @entwLutOhneGroesse.
  ///
  /// In de, this message translates to:
  /// **'In der Datei fehlt die Angabe LUT_3D_SIZE.'**
  String get entwLutOhneGroesse;

  /// No description provided for @entwLutGroesse.
  ///
  /// In de, this message translates to:
  /// **'Die Kantenlänge in Zeile {zeile} liegt außerhalb des Erlaubten (2 bis 256).'**
  String entwLutGroesse(int zeile);

  /// No description provided for @entwLutZeilenzahl.
  ///
  /// In de, this message translates to:
  /// **'Die Datei enthält nicht so viele Werte, wie ihre Kantenlänge verlangt.'**
  String get entwLutZeilenzahl;

  /// No description provided for @entwLutZeile.
  ///
  /// In de, this message translates to:
  /// **'Zeile {zeile} lässt sich nicht lesen.'**
  String entwLutZeile(int zeile);

  /// No description provided for @histogrammWaveform.
  ///
  /// In de, this message translates to:
  /// **'Waveform'**
  String get histogrammWaveform;

  /// No description provided for @histogrammParade.
  ///
  /// In de, this message translates to:
  /// **'Parade'**
  String get histogrammParade;

  /// No description provided for @entwFormRechteck.
  ///
  /// In de, this message translates to:
  /// **'Rechteck'**
  String get entwFormRechteck;

  /// No description provided for @entwFormFarbe.
  ///
  /// In de, this message translates to:
  /// **'Farbe'**
  String get entwFormFarbe;

  /// No description provided for @entwRechteckHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ziehe ein Rechteck auf. Drehung und weiche Kante stellst du darunter ein.'**
  String get entwRechteckHinweis;

  /// No description provided for @entwFarbauswahlHinweis.
  ///
  /// In de, this message translates to:
  /// **'Tippe auf eine Farbe im Bild. Ausgewählt wird alles, was ihr ähnlich genug ist – auch heller oder dunkler, denn Farbe zählt mehr als Helligkeit.'**
  String get entwFarbauswahlHinweis;

  /// No description provided for @entwFarbeAufgenommen.
  ///
  /// In de, this message translates to:
  /// **'R {rot} · G {gruen} · B {blau}'**
  String entwFarbeAufgenommen(int rot, int gruen, int blau);

  /// No description provided for @entwToleranz.
  ///
  /// In de, this message translates to:
  /// **'Toleranz'**
  String get entwToleranz;

  /// No description provided for @vergleichTitel.
  ///
  /// In de, this message translates to:
  /// **'Zwei Fotos vergleichen'**
  String get vergleichTitel;

  /// No description provided for @vergleichNebeneinander.
  ///
  /// In de, this message translates to:
  /// **'Nebeneinander'**
  String get vergleichNebeneinander;

  /// No description provided for @vergleichUebereinander.
  ///
  /// In de, this message translates to:
  /// **'Übereinander'**
  String get vergleichUebereinander;

  /// No description provided for @vergleichKoppeln.
  ///
  /// In de, this message translates to:
  /// **'Ansichten koppeln'**
  String get vergleichKoppeln;

  /// No description provided for @vergleichEntkoppeln.
  ///
  /// In de, this message translates to:
  /// **'Ansichten entkoppeln'**
  String get vergleichEntkoppeln;

  /// No description provided for @vergleichZuruecksetzen.
  ///
  /// In de, this message translates to:
  /// **'Zoom zurücksetzen'**
  String get vergleichZuruecksetzen;

  /// No description provided for @auswVergleichen.
  ///
  /// In de, this message translates to:
  /// **'Die zwei ausgewählten Fotos vergleichen'**
  String get auswVergleichen;

  /// No description provided for @auswVariantenBilden.
  ///
  /// In de, this message translates to:
  /// **'Auswahl als Varianten stapeln'**
  String get auswVariantenBilden;

  /// No description provided for @variantenDialogTitel.
  ///
  /// In de, this message translates to:
  /// **'Hauptversion wählen'**
  String get variantenDialogTitel;

  /// No description provided for @variantenDialogText.
  ///
  /// In de, this message translates to:
  /// **'Die Hauptversion bleibt in Übersichten sichtbar. Alle ausgewählten Fassungen bleiben vollständig erhalten.'**
  String get variantenDialogText;

  /// No description provided for @variantenSchonGestapelt.
  ///
  /// In de, this message translates to:
  /// **'Mindestens eine Aufnahme gehört bereits zu einem Stapel. Löse diesen zuerst auf.'**
  String get variantenSchonGestapelt;

  /// No description provided for @variantenGebildet.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =2{2 Fassungen als Varianten gestapelt} other{{anzahl} Fassungen als Varianten gestapelt}}'**
  String variantenGebildet(int anzahl);

  /// No description provided for @listeOhneKamera.
  ///
  /// In de, this message translates to:
  /// **'Ohne Kameraangabe'**
  String get listeOhneKamera;

  /// No description provided for @zeitleisteGroesser.
  ///
  /// In de, this message translates to:
  /// **'Grössere Kacheln'**
  String get zeitleisteGroesser;

  /// No description provided for @zeitleisteKleiner.
  ///
  /// In de, this message translates to:
  /// **'Kleinere Kacheln – mehr Monate auf einmal'**
  String get zeitleisteKleiner;

  /// No description provided for @zeitleisteFormReihen.
  ///
  /// In de, this message translates to:
  /// **'Bündige Reihen – jedes Foto in seinem Format'**
  String get zeitleisteFormReihen;

  /// No description provided for @zeitleisteFormQuadrate.
  ///
  /// In de, this message translates to:
  /// **'Quadratisches Raster'**
  String get zeitleisteFormQuadrate;

  /// No description provided for @listeSpalten.
  ///
  /// In de, this message translates to:
  /// **'Spalten'**
  String get listeSpalten;

  /// No description provided for @listeSpalteDateiname.
  ///
  /// In de, this message translates to:
  /// **'Dateiname'**
  String get listeSpalteDateiname;

  /// No description provided for @listeSpalteDatum.
  ///
  /// In de, this message translates to:
  /// **'Aufgenommen'**
  String get listeSpalteDatum;

  /// No description provided for @listeSpalteKamera.
  ///
  /// In de, this message translates to:
  /// **'Kamera'**
  String get listeSpalteKamera;

  /// No description provided for @listeSpalteObjektiv.
  ///
  /// In de, this message translates to:
  /// **'Objektiv'**
  String get listeSpalteObjektiv;

  /// No description provided for @listeSpalteBelichtung.
  ///
  /// In de, this message translates to:
  /// **'Belichtung'**
  String get listeSpalteBelichtung;

  /// No description provided for @listeSpalteBewertung.
  ///
  /// In de, this message translates to:
  /// **'Bewertung'**
  String get listeSpalteBewertung;

  /// No description provided for @listeSpalteFarbe.
  ///
  /// In de, this message translates to:
  /// **'Farbe'**
  String get listeSpalteFarbe;

  /// No description provided for @listeSpalteMasse.
  ///
  /// In de, this message translates to:
  /// **'Masse'**
  String get listeSpalteMasse;

  /// No description provided for @listeSpalteGroesse.
  ///
  /// In de, this message translates to:
  /// **'Dateigrösse'**
  String get listeSpalteGroesse;

  /// No description provided for @listeSpalteArt.
  ///
  /// In de, this message translates to:
  /// **'Art'**
  String get listeSpalteArt;

  /// No description provided for @listeSpalteOrt.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get listeSpalteOrt;

  /// No description provided for @listeSpalteBreiteAendern.
  ///
  /// In de, this message translates to:
  /// **'Breite ändern'**
  String get listeSpalteBreiteAendern;

  /// No description provided for @ansichtRaster.
  ///
  /// In de, this message translates to:
  /// **'Raster'**
  String get ansichtRaster;

  /// No description provided for @ansichtListe.
  ///
  /// In de, this message translates to:
  /// **'Liste'**
  String get ansichtListe;

  /// No description provided for @gruppeMonat.
  ///
  /// In de, this message translates to:
  /// **'Nach Monat'**
  String get gruppeMonat;

  /// No description provided for @gruppeTag.
  ///
  /// In de, this message translates to:
  /// **'Nach Tag'**
  String get gruppeTag;

  /// No description provided for @zeitleisteNachTagen.
  ///
  /// In de, this message translates to:
  /// **'Nach Tagen gliedern – kleine Tage nebeneinander'**
  String get zeitleisteNachTagen;

  /// No description provided for @zeitleisteNachMonaten.
  ///
  /// In de, this message translates to:
  /// **'Nur nach Monaten gliedern'**
  String get zeitleisteNachMonaten;

  /// No description provided for @zeitleisteOhneEmpfangene.
  ///
  /// In de, this message translates to:
  /// **'Empfangenes ausblenden – Bildschirmfotos, Bilder aus Messengern und Fotos ohne Kameradaten'**
  String get zeitleisteOhneEmpfangene;

  /// No description provided for @zeitleisteMitEmpfangenen.
  ///
  /// In de, this message translates to:
  /// **'Empfangenes wieder zeigen'**
  String get zeitleisteMitEmpfangenen;

  /// No description provided for @zeitleisteEmpfangeneFuerSprung.
  ///
  /// In de, this message translates to:
  /// **'Empfangenes wird wieder gezeigt, damit das Foto zu sehen ist.'**
  String get zeitleisteEmpfangeneFuerSprung;

  /// No description provided for @tagHeute.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get tagHeute;

  /// No description provided for @tagGestern.
  ///
  /// In de, this message translates to:
  /// **'Gestern'**
  String get tagGestern;

  /// No description provided for @gruppeKamera.
  ///
  /// In de, this message translates to:
  /// **'Nach Kamera'**
  String get gruppeKamera;

  /// No description provided for @gruppeKeine.
  ///
  /// In de, this message translates to:
  /// **'Ohne Gliederung'**
  String get gruppeKeine;

  /// No description provided for @sortReihenfolge.
  ///
  /// In de, this message translates to:
  /// **'Reihenfolge'**
  String get sortReihenfolge;

  /// No description provided for @sortAufnahmeNeu.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmedatum, neueste zuerst'**
  String get sortAufnahmeNeu;

  /// No description provided for @sortAufnahmeAlt.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmedatum, älteste zuerst'**
  String get sortAufnahmeAlt;

  /// No description provided for @sortImportNeu.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt hinzugefügt'**
  String get sortImportNeu;

  /// No description provided for @sortName.
  ///
  /// In de, this message translates to:
  /// **'Dateiname, A–Z'**
  String get sortName;

  /// No description provided for @sortBewertung.
  ///
  /// In de, this message translates to:
  /// **'Bewertung, beste zuerst'**
  String get sortBewertung;

  /// No description provided for @sortGroesse.
  ///
  /// In de, this message translates to:
  /// **'Dateigrösse, grösste zuerst'**
  String get sortGroesse;

  /// No description provided for @sortFundreihenfolge.
  ///
  /// In de, this message translates to:
  /// **'Fundreihenfolge'**
  String get sortFundreihenfolge;

  /// No description provided for @bearbGeradeziehen.
  ///
  /// In de, this message translates to:
  /// **'Geradeziehen'**
  String get bearbGeradeziehen;

  /// No description provided for @bearbPerspektive.
  ///
  /// In de, this message translates to:
  /// **'Perspektive'**
  String get bearbPerspektive;

  /// No description provided for @bearbPerspektiveAnwenden.
  ///
  /// In de, this message translates to:
  /// **'Entzerren'**
  String get bearbPerspektiveAnwenden;

  /// No description provided for @modellLamaTitel.
  ///
  /// In de, this message translates to:
  /// **'Objektentfernung (LaMa)'**
  String get modellLamaTitel;

  /// No description provided for @modellLamaText.
  ///
  /// In de, this message translates to:
  /// **'Füllt eine markierte Stelle aus der Umgebung neu auf – für Staubflecken, Passanten oder den Mülleimer am Bildrand. Mit 208 MB das grösste Modell hier; ein Durchgang dauert rund eine Sekunde.'**
  String get modellLamaText;

  /// No description provided for @modellLamaLizenz.
  ///
  /// In de, this message translates to:
  /// **'Apache 2.0 (Samsung Research), ONNX-Export von Carve'**
  String get modellLamaLizenz;

  /// No description provided for @bearbRetusche.
  ///
  /// In de, this message translates to:
  /// **'Objekt entfernen'**
  String get bearbRetusche;

  /// No description provided for @aufgLamaModell.
  ///
  /// In de, this message translates to:
  /// **'das LaMa-Modell'**
  String get aufgLamaModell;

  /// No description provided for @bearbRetuscheNichtsMarkiert.
  ///
  /// In de, this message translates to:
  /// **'Nichts markiert – male über das, was verschwinden soll.'**
  String get bearbRetuscheNichtsMarkiert;

  /// No description provided for @bearbRetuscheAnwenden.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get bearbRetuscheAnwenden;

  /// No description provided for @bearbRetuscheZurueck.
  ///
  /// In de, this message translates to:
  /// **'Letzten Strich zurücknehmen'**
  String get bearbRetuscheZurueck;

  /// No description provided for @bearbPinselbreite.
  ///
  /// In de, this message translates to:
  /// **'Pinselbreite'**
  String get bearbPinselbreite;

  /// No description provided for @bearbRetuscheFehler.
  ///
  /// In de, this message translates to:
  /// **'Das Entfernen ist fehlgeschlagen: {fehler}'**
  String bearbRetuscheFehler(String fehler);

  /// No description provided for @stammbaumTitel.
  ///
  /// In de, this message translates to:
  /// **'Stammbaum'**
  String get stammbaumTitel;

  /// No description provided for @stammbaumTitelVon.
  ///
  /// In de, this message translates to:
  /// **'Stammbaum: {name}'**
  String stammbaumTitelVon(String name);

  /// No description provided for @stammbaumElternteilHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Elternteil hinzufügen'**
  String get stammbaumElternteilHinzufuegen;

  /// No description provided for @stammbaumPartnerHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Partner hinzufügen'**
  String get stammbaumPartnerHinzufuegen;

  /// No description provided for @stammbaumKindHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Kind hinzufügen'**
  String get stammbaumKindHinzufuegen;

  /// No description provided for @stammbaumInDieMitte.
  ///
  /// In de, this message translates to:
  /// **'In die Mitte rücken'**
  String get stammbaumInDieMitte;

  /// No description provided for @stammbaumLebensdaten.
  ///
  /// In de, this message translates to:
  /// **'Lebensdaten …'**
  String get stammbaumLebensdaten;

  /// No description provided for @stammbaumFotosZeigen.
  ///
  /// In de, this message translates to:
  /// **'Fotos dieser Person'**
  String get stammbaumFotosZeigen;

  /// No description provided for @stammbaumVerbindungEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Verbindung entfernen'**
  String get stammbaumVerbindungEntfernen;

  /// No description provided for @stammbaumVerbindungEntfernenFrage.
  ///
  /// In de, this message translates to:
  /// **'Die Verwandtschaft zwischen {eine} und {andere} wird gelöst. Beide Personen und ihre Fotos bleiben erhalten.'**
  String stammbaumVerbindungEntfernenFrage(String eine, String andere);

  /// No description provided for @stammbaumFehlerSelbst.
  ///
  /// In de, this message translates to:
  /// **'Eine Person kann nicht mit sich selbst verwandt sein.'**
  String get stammbaumFehlerSelbst;

  /// No description provided for @stammbaumFehlerKreis.
  ///
  /// In de, this message translates to:
  /// **'Das ginge im Kreis: Die Person steht bereits weiter unten im selben Zweig.'**
  String get stammbaumFehlerKreis;

  /// No description provided for @stammbaumFehlerVorhanden.
  ///
  /// In de, this message translates to:
  /// **'Diese Verwandtschaft ist schon eingetragen.'**
  String get stammbaumFehlerVorhanden;

  /// No description provided for @stammbaumZuVieleHaushalte.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein weiterer Haushalt passt nicht ins Bild.} other{{anzahl} weitere Haushalte passen nicht ins Bild.}}'**
  String stammbaumZuVieleHaushalte(int anzahl);

  /// No description provided for @stammbaumLeer.
  ///
  /// In de, this message translates to:
  /// **'Für diese Person ist noch keine Verwandtschaft eingetragen. Oben rechts lassen sich Eltern, Partner und Kinder hinzufügen – entweder aus den bereits benannten Personen oder als neuer Name, auch ohne ein einziges Foto.'**
  String get stammbaumLeer;

  /// No description provided for @stammbaumPersonFehlt.
  ///
  /// In de, this message translates to:
  /// **'Diese Person gibt es nicht mehr.'**
  String get stammbaumPersonFehlt;

  /// No description provided for @stammbaumGeboren.
  ///
  /// In de, this message translates to:
  /// **'Geboren'**
  String get stammbaumGeboren;

  /// No description provided for @stammbaumGestorben.
  ///
  /// In de, this message translates to:
  /// **'Gestorben'**
  String get stammbaumGestorben;

  /// No description provided for @stammbaumUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'unbekannt'**
  String get stammbaumUnbekannt;

  /// No description provided for @stammbaumNurJahrHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ist nur das Jahr bekannt, wähle einen beliebigen Tag darin – angezeigt wird ohnehin nur die Jahreszahl.'**
  String get stammbaumNurJahrHinweis;

  /// No description provided for @gradSelbst.
  ///
  /// In de, this message translates to:
  /// **'diese Person'**
  String get gradSelbst;

  /// No description provided for @gradEltern.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Mutter} m{Vater} other{Elternteil}}'**
  String gradEltern(String geschlecht);

  /// No description provided for @gradGrosseltern.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Großmutter} m{Großvater} other{Großelternteil}}'**
  String gradGrosseltern(String geschlecht);

  /// No description provided for @gradUrgrosseltern.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Urgroßmutter} m{Urgroßvater} other{Urgroßelternteil}}'**
  String gradUrgrosseltern(String geschlecht);

  /// No description provided for @gradUrurgrosseltern.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Ururgroßmutter} m{Ururgroßvater} other{Ururgroßelternteil}}'**
  String gradUrurgrosseltern(String geschlecht);

  /// No description provided for @gradVorfahreN.
  ///
  /// In de, this message translates to:
  /// **'Vorfahre der {stufe}. Generation'**
  String gradVorfahreN(int stufe);

  /// No description provided for @gradKind.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Tochter} m{Sohn} other{Kind}}'**
  String gradKind(String geschlecht);

  /// No description provided for @gradEnkel.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Enkelin} m{Enkel} other{Enkelkind}}'**
  String gradEnkel(String geschlecht);

  /// No description provided for @gradUrenkel.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Urenkelin} m{Urenkel} other{Urenkelkind}}'**
  String gradUrenkel(String geschlecht);

  /// No description provided for @gradUrurenkel.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Ururenkelin} m{Ururenkel} other{Ururenkelkind}}'**
  String gradUrurenkel(String geschlecht);

  /// No description provided for @gradNachkommeN.
  ///
  /// In de, this message translates to:
  /// **'Nachkomme der {stufe}. Generation'**
  String gradNachkommeN(int stufe);

  /// No description provided for @gradGeschwister.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Schwester} m{Bruder} other{Geschwister}}'**
  String gradGeschwister(String geschlecht);

  /// No description provided for @gradHalbgeschwister.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Halbschwester} m{Halbbruder} other{Halbgeschwister}}'**
  String gradHalbgeschwister(String geschlecht);

  /// No description provided for @gradNeffeNichte.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Nichte} m{Neffe} other{Geschwisterkind}}'**
  String gradNeffeNichte(String geschlecht);

  /// No description provided for @gradGrossneffeNichte.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Großnichte} m{Großneffe} other{Großgeschwisterkind}}'**
  String gradGrossneffeNichte(String geschlecht);

  /// No description provided for @gradGeschwisterNachkommeN.
  ///
  /// In de, this message translates to:
  /// **'Nachkomme eines Geschwisters, {stufe} Stufen entfernt'**
  String gradGeschwisterNachkommeN(int stufe);

  /// No description provided for @gradOnkelTante.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Tante} m{Onkel} other{Elterngeschwister}}'**
  String gradOnkelTante(String geschlecht);

  /// No description provided for @gradGrossonkelTante.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Großtante} m{Großonkel} other{Großelterngeschwister}}'**
  String gradGrossonkelTante(String geschlecht);

  /// No description provided for @gradVorfahrengeschwisterN.
  ///
  /// In de, this message translates to:
  /// **'Geschwister eines Vorfahren der {stufe}. Generation'**
  String gradVorfahrengeschwisterN(int stufe);

  /// No description provided for @gradCousin.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Cousine} m{Cousin} other{Cousin/Cousine}} {stufe}. Grades'**
  String gradCousin(String geschlecht, int stufe);

  /// No description provided for @gradEntfernt.
  ///
  /// In de, this message translates to:
  /// **'{bezeichnung}, {stufe}-fach entfernt'**
  String gradEntfernt(int stufe, String bezeichnung);

  /// No description provided for @gradPartner.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Partnerin} m{Partner} other{Partner}}'**
  String gradPartner(String geschlecht);

  /// No description provided for @gradSchwager.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Schwägerin} m{Schwager} other{Schwager/Schwägerin}}'**
  String gradSchwager(String geschlecht);

  /// No description provided for @gradSchwiegereltern.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Schwiegermutter} m{Schwiegervater} other{Schwiegerelternteil}}'**
  String gradSchwiegereltern(String geschlecht);

  /// No description provided for @gradSchwiegerkind.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Schwiegertochter} m{Schwiegersohn} other{Schwiegerkind}}'**
  String gradSchwiegerkind(String geschlecht);

  /// No description provided for @gradStiefeltern.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Stiefmutter} m{Stiefvater} other{Stiefelternteil}}'**
  String gradStiefeltern(String geschlecht);

  /// No description provided for @gradStiefkind.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Stieftochter} m{Stiefsohn} other{Stiefkind}}'**
  String gradStiefkind(String geschlecht);

  /// No description provided for @gradStiefgeschwister.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Stiefschwester} m{Stiefbruder} other{Stiefgeschwister}}'**
  String gradStiefgeschwister(String geschlecht);

  /// No description provided for @gradAngeheiratet.
  ///
  /// In de, this message translates to:
  /// **'angeheiratet'**
  String get gradAngeheiratet;

  /// Für Verwandte, die kein eigenes Wort haben – „Mutter von Schwager Michael". schritt ist die Beziehung zur Zwischenperson, bezug deren Beziehung zur Person in der Mitte.
  ///
  /// In de, this message translates to:
  /// **'{schritt} von {bezug} {name}'**
  String gradUeberWeg(String schritt, String bezug, String name);

  /// No description provided for @gradKeine.
  ///
  /// In de, this message translates to:
  /// **'nicht verwandt'**
  String get gradKeine;

  /// No description provided for @navStammbaum.
  ///
  /// In de, this message translates to:
  /// **'Stammbaum'**
  String get navStammbaum;

  /// No description provided for @stammbaumAndereWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Andere Person in die Mitte'**
  String get stammbaumAndereWaehlen;

  /// No description provided for @stammbaumAnsichtBaum.
  ///
  /// In de, this message translates to:
  /// **'Baum'**
  String get stammbaumAnsichtBaum;

  /// No description provided for @stammbaumAnsichtListe.
  ///
  /// In de, this message translates to:
  /// **'Verwandte'**
  String get stammbaumAnsichtListe;

  /// No description provided for @stammbaumListeKopf.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Person ist mit {name} verwandt.} other{{anzahl} Personen sind mit {name} verwandt – von den nächsten zu den entferntesten.}}'**
  String stammbaumListeKopf(String name, int anzahl);

  /// No description provided for @stammbaumKeinePersonen.
  ///
  /// In de, this message translates to:
  /// **'Es sind noch keine Personen angelegt. Benenne im Tab „Personen\" ein paar Gesichter, oder lege hier über „Andere Person in die Mitte\" jemanden von Hand an.'**
  String get stammbaumKeinePersonen;

  /// No description provided for @stammbaumGeschlecht.
  ///
  /// In de, this message translates to:
  /// **'Geschlecht'**
  String get stammbaumGeschlecht;

  /// No description provided for @stammbaumGeschlechtWeiblich.
  ///
  /// In de, this message translates to:
  /// **'weiblich'**
  String get stammbaumGeschlechtWeiblich;

  /// No description provided for @stammbaumGeschlechtMaennlich.
  ///
  /// In de, this message translates to:
  /// **'männlich'**
  String get stammbaumGeschlechtMaennlich;

  /// No description provided for @stammbaumGeschlechtDivers.
  ///
  /// In de, this message translates to:
  /// **'divers'**
  String get stammbaumGeschlechtDivers;

  /// No description provided for @stammbaumGeschlechtOffen.
  ///
  /// In de, this message translates to:
  /// **'keine Angabe'**
  String get stammbaumGeschlechtOffen;

  /// No description provided for @stammbaumGeschlechtHinweis.
  ///
  /// In de, this message translates to:
  /// **'Wird nur für die Verwandtschaftsbezeichnungen gebraucht – ohne Angabe steht dort „Geschwister\" statt „Schwester\".'**
  String get stammbaumGeschlechtHinweis;

  /// No description provided for @stammbaumAngaben.
  ///
  /// In de, this message translates to:
  /// **'Angaben zur Person'**
  String get stammbaumAngaben;

  /// No description provided for @stammbaumAnsichtFaecher.
  ///
  /// In de, this message translates to:
  /// **'Fächer'**
  String get stammbaumAnsichtFaecher;

  /// No description provided for @stammbaumAnsichtNachfahren.
  ///
  /// In de, this message translates to:
  /// **'Nachfahren'**
  String get stammbaumAnsichtNachfahren;

  /// No description provided for @stammbaumKeineVorfahren.
  ///
  /// In de, this message translates to:
  /// **'Für diese Person sind noch keine Vorfahren eingetragen. Der Fächer zeigt Eltern, Großeltern und Urgroßeltern – füge oben rechts einen Elternteil hinzu, und er füllt sich von innen nach außen.'**
  String get stammbaumKeineVorfahren;

  /// No description provided for @stammbaumKeineNachfahren.
  ///
  /// In de, this message translates to:
  /// **'Für diese Person sind noch keine Kinder eingetragen. Die Gliederung zeigt alle Nachkommen, eingerückt nach Generation.'**
  String get stammbaumKeineNachfahren;

  /// No description provided for @stammbaumFamilienfotos.
  ///
  /// In de, this message translates to:
  /// **'Fotos der Familie'**
  String get stammbaumFamilienfotos;

  /// No description provided for @stammbaumFamilienfotosVon.
  ///
  /// In de, this message translates to:
  /// **'Fotos der Familie von {name}'**
  String stammbaumFamilienfotosVon(String name);

  /// No description provided for @stammbaumGedcomImport.
  ///
  /// In de, this message translates to:
  /// **'GEDCOM einlesen …'**
  String get stammbaumGedcomImport;

  /// No description provided for @gedcomImportTitel.
  ///
  /// In de, this message translates to:
  /// **'In der Datei steht'**
  String get gedcomImportTitel;

  /// No description provided for @gedcomImportGefunden.
  ///
  /// In de, this message translates to:
  /// **'{personen} Personen, {kanten} Verwandtschaften und {ereignisse} Ereignisse.'**
  String gedcomImportGefunden(int personen, int kanten, int ereignisse);

  /// No description provided for @gedcomImportNeuHinweis.
  ///
  /// In de, this message translates to:
  /// **'Alle werden neu angelegt. Nichts Bestehendes wird verändert oder zusammengeführt.'**
  String get gedcomImportNeuHinweis;

  /// No description provided for @gedcomImportUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Einlesen'**
  String get gedcomImportUebernehmen;

  /// No description provided for @gedcomImportFertig.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Person eingelesen.} other{{anzahl} Personen eingelesen.}}'**
  String gedcomImportFertig(int anzahl);

  /// No description provided for @gedcomFehlerTitel.
  ///
  /// In de, this message translates to:
  /// **'Datei nicht lesbar'**
  String get gedcomFehlerTitel;

  /// No description provided for @gedcomFehlerKeinKopf.
  ///
  /// In de, this message translates to:
  /// **'Die Datei beginnt nicht mit einem GEDCOM-Kopf. Vermutlich ist es keine GEDCOM-Datei.'**
  String get gedcomFehlerKeinKopf;

  /// No description provided for @gedcomFehlerKodierung.
  ///
  /// In de, this message translates to:
  /// **'Die Datei ist in {kodierung} geschrieben. Diese Kodierung lässt sich nicht sicher entziffern, und halb entzifferte Namen wären schlimmer als ein ehrliches Nein. Bitte im Herkunftsprogramm noch einmal als UTF-8 ausgeben.'**
  String gedcomFehlerKodierung(String kodierung);

  /// No description provided for @gedcomFehlerKeinePersonen.
  ///
  /// In de, this message translates to:
  /// **'In der Datei steht keine einzige Person.'**
  String get gedcomFehlerKeinePersonen;

  /// No description provided for @gedcomBerichtTitel.
  ///
  /// In de, this message translates to:
  /// **'Was beim Einlesen auffiel'**
  String get gedcomBerichtTitel;

  /// No description provided for @gedcomBerichtSauber.
  ///
  /// In de, this message translates to:
  /// **'Nichts zu beanstanden.'**
  String get gedcomBerichtSauber;

  /// No description provided for @gedcomBerichtDoppelte.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Person könnte es schon geben.} other{{anzahl} Personen könnte es schon geben.}}'**
  String gedcomBerichtDoppelte(int anzahl);

  /// No description provided for @gedcomBerichtDoppelteHinweis.
  ///
  /// In de, this message translates to:
  /// **'Zusammengeführt wurde nichts. Wer wirklich dieselbe Person ist, entscheidest du im Personen-Bildschirm.'**
  String get gedcomBerichtDoppelteHinweis;

  /// No description provided for @gedcomBerichtUngenaueDaten.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Datum war nur ungefähr angegeben und blieb deshalb leer.} other{{anzahl} Daten waren nur ungefähr angegeben und blieben deshalb leer.}}'**
  String gedcomBerichtUngenaueDaten(int anzahl);

  /// No description provided for @gedcomBerichtUebersprungen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Eintrag gehört zu etwas, das diese App nicht führt.} other{{anzahl} Einträge gehören zu etwas, das diese App nicht führt.}}'**
  String gedcomBerichtUebersprungen(int anzahl);

  /// No description provided for @gedcomBerichtKreise.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Verwandtschaft hätte einen Kreis geschlossen und blieb weg.} other{{anzahl} Verwandtschaften hätten einen Kreis geschlossen und blieben weg.}}'**
  String gedcomBerichtKreise(int anzahl);

  /// No description provided for @gedcomBerichtOhneNamen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Person stand ohne Namen in der Datei.} other{{anzahl} Personen standen ohne Namen in der Datei.}}'**
  String gedcomBerichtOhneNamen(int anzahl);

  /// No description provided for @gedcomOrtGeburt.
  ///
  /// In de, this message translates to:
  /// **'Geburtsort'**
  String get gedcomOrtGeburt;

  /// No description provided for @gedcomOrtTod.
  ///
  /// In de, this message translates to:
  /// **'Sterbeort'**
  String get gedcomOrtTod;

  /// No description provided for @gedcomOrtTaufe.
  ///
  /// In de, this message translates to:
  /// **'Taufe'**
  String get gedcomOrtTaufe;

  /// No description provided for @gedcomOrtBestattung.
  ///
  /// In de, this message translates to:
  /// **'Bestattung'**
  String get gedcomOrtBestattung;

  /// No description provided for @gedcomOhneNamen.
  ///
  /// In de, this message translates to:
  /// **'Ohne Namen'**
  String get gedcomOhneNamen;

  /// No description provided for @stammbaumZeitleisteOhneDaten.
  ///
  /// In de, this message translates to:
  /// **'Auf der Zeitleiste steht noch nichts: Bei keiner Person dieser Familie ist ein Datum eingetragen.'**
  String get stammbaumZeitleisteOhneDaten;

  /// No description provided for @stammbaumAnsichtZeitleiste.
  ///
  /// In de, this message translates to:
  /// **'Zeitleiste'**
  String get stammbaumAnsichtZeitleiste;

  /// No description provided for @zeitleisteOhneDatum.
  ///
  /// In de, this message translates to:
  /// **'kein Datum bekannt'**
  String get zeitleisteOhneDatum;

  /// No description provided for @zeitleisteEreignisse.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{ein Ereignis} other{{anzahl} Ereignisse}}'**
  String zeitleisteEreignisse(int anzahl);

  /// No description provided for @stammbaumFamilienstatistik.
  ///
  /// In de, this message translates to:
  /// **'Familienstatistik'**
  String get stammbaumFamilienstatistik;

  /// No description provided for @famstatAufFotos.
  ///
  /// In de, this message translates to:
  /// **'Auf den Fotos'**
  String get famstatAufFotos;

  /// No description provided for @famstatAusLebensdaten.
  ///
  /// In de, this message translates to:
  /// **'Aus den Lebensdaten'**
  String get famstatAusLebensdaten;

  /// No description provided for @famstatAufnahmenGesamt.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmen'**
  String get famstatAufnahmenGesamt;

  /// No description provided for @famstatImBild.
  ///
  /// In de, this message translates to:
  /// **'Im Bild'**
  String get famstatImBild;

  /// No description provided for @famstatZeitraum.
  ///
  /// In de, this message translates to:
  /// **'Zeitraum'**
  String get famstatZeitraum;

  /// No description provided for @famstatOhneBild.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Person ist auf keinem Bild} other{{anzahl} Personen sind auf keinem Bild}}'**
  String famstatOhneBild(int anzahl);

  /// No description provided for @famstatAufnahmenJeJahr.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmen je Jahr'**
  String get famstatAufnahmenJeJahr;

  /// No description provided for @famstatOftZusammen.
  ///
  /// In de, this message translates to:
  /// **'Oft zusammen im Bild'**
  String get famstatOftZusammen;

  /// No description provided for @famstatVonBis.
  ///
  /// In de, this message translates to:
  /// **'{von} bis {bis}'**
  String famstatVonBis(String von, String bis);

  /// No description provided for @famstatAlterVonBis.
  ///
  /// In de, this message translates to:
  /// **'{von} bis {bis} Jahre alt'**
  String famstatAlterVonBis(int von, int bis);

  /// No description provided for @famstatInJahren.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{in einem Jahr} other{in {anzahl} Jahren}}'**
  String famstatInJahren(int anzahl);

  /// No description provided for @famstatFehlendeLebensdaten.
  ///
  /// In de, this message translates to:
  /// **'Sterbealter, Heiratsalter und Alter je Generation stehen erst da, wenn Sterbe- und Hochzeitsdaten eingetragen sind. Photo Vault schätzt sie nicht.'**
  String get famstatFehlendeLebensdaten;

  /// No description provided for @famstatKeineFotos.
  ///
  /// In de, this message translates to:
  /// **'Von dieser Familie ist noch niemand auf einem Foto erkannt worden.'**
  String get famstatKeineFotos;

  /// No description provided for @famstatLeer.
  ///
  /// In de, this message translates to:
  /// **'Zu dieser Familie ist niemand eingetragen.'**
  String get famstatLeer;

  /// No description provided for @famstatPersonen.
  ///
  /// In de, this message translates to:
  /// **'Personen'**
  String get famstatPersonen;

  /// No description provided for @famstatLebensalter.
  ///
  /// In de, this message translates to:
  /// **'Lebensalter'**
  String get famstatLebensalter;

  /// No description provided for @famstatHeiratsalter.
  ///
  /// In de, this message translates to:
  /// **'Heiratsalter'**
  String get famstatHeiratsalter;

  /// No description provided for @famstatHaeufigsterName.
  ///
  /// In de, this message translates to:
  /// **'Häufigster Nachname'**
  String get famstatHaeufigsterName;

  /// No description provided for @famstatJahre.
  ///
  /// In de, this message translates to:
  /// **'{jahre} Jahre'**
  String famstatJahre(String jahre);

  /// No description provided for @famstatSpanne.
  ///
  /// In de, this message translates to:
  /// **'{von} bis {bis} Jahre'**
  String famstatSpanne(int von, int bis);

  /// No description provided for @famstatOhneWert.
  ///
  /// In de, this message translates to:
  /// **'keine Angabe'**
  String get famstatOhneWert;

  /// No description provided for @famstatEingerechnet.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{eine Person eingerechnet} other{{anzahl} Personen eingerechnet}}'**
  String famstatEingerechnet(int anzahl);

  /// No description provided for @famstatOhneSterbedatum.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Person ohne Sterbedatum ist nicht eingerechnet.} other{{anzahl} Personen ohne Sterbedatum sind nicht eingerechnet.}}'**
  String famstatOhneSterbedatum(int anzahl);

  /// No description provided for @famstatWarumOhneSterbedatum.
  ///
  /// In de, this message translates to:
  /// **'Wer noch lebt, hat kein Sterbedatum. Als „null Jahre“ mitgezählt käme ein Durchschnitt heraus, der plausibel aussieht und grob falsch ist.'**
  String get famstatWarumOhneSterbedatum;

  /// No description provided for @famstatOhneGeburtsdatum.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Bei einer Hochzeit fehlt das Geburtsdatum; sie ist nicht eingerechnet.} other{Bei {anzahl} Hochzeiten fehlt das Geburtsdatum; sie sind nicht eingerechnet.}}'**
  String famstatOhneGeburtsdatum(int anzahl);

  /// No description provided for @famstatAlterJeGeneration.
  ///
  /// In de, this message translates to:
  /// **'Lebensalter über die Generationen'**
  String get famstatAlterJeGeneration;

  /// No description provided for @famstatGeneration.
  ///
  /// In de, this message translates to:
  /// **'{nummer}. Generation'**
  String famstatGeneration(int nummer);

  /// No description provided for @famstatGenerationKurz.
  ///
  /// In de, this message translates to:
  /// **'{nummer}.'**
  String famstatGenerationKurz(int nummer);

  /// No description provided for @famstatGenerationHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die erste ist die älteste, die in dieser Familie vorkommt. Generationen, aus denen niemand verstorben ist, fehlen.'**
  String get famstatGenerationHinweis;

  /// No description provided for @famstatKinderzahl.
  ///
  /// In de, this message translates to:
  /// **'Kinder je Person'**
  String get famstatKinderzahl;

  /// No description provided for @famstatKinderHinweis.
  ///
  /// In de, this message translates to:
  /// **'Eine Verteilung, kein Durchschnitt: Die jüngste Generation steht bei null, weil sie ihre Kinder noch vor sich hat. Gezählt werden nur Kinder, die in dieser Familie auch stehen.'**
  String get famstatKinderHinweis;

  /// No description provided for @famstatKinderAchse.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{ohne Kinder} =1{ein Kind} other{{anzahl} Kinder}}'**
  String famstatKinderAchse(int anzahl);

  /// No description provided for @famstatNachnamen.
  ///
  /// In de, this message translates to:
  /// **'Nachnamen'**
  String get famstatNachnamen;

  /// No description provided for @famstatVornamen.
  ///
  /// In de, this message translates to:
  /// **'Vornamen'**
  String get famstatVornamen;

  /// No description provided for @famstatDiagrammGenerationen.
  ///
  /// In de, this message translates to:
  /// **'Lebensalter über die Generationen: {inhalt}'**
  String famstatDiagrammGenerationen(String inhalt);

  /// No description provided for @famstatDiagrammKinder.
  ///
  /// In de, this message translates to:
  /// **'Kinder je Person: {inhalt}'**
  String famstatDiagrammKinder(String inhalt);

  /// No description provided for @erkundenReisen.
  ///
  /// In de, this message translates to:
  /// **'Reisen'**
  String get erkundenReisen;

  /// No description provided for @erkundenAktivitaeten.
  ///
  /// In de, this message translates to:
  /// **'Aktivitäten'**
  String get erkundenAktivitaeten;

  /// No description provided for @gelaendeKarte.
  ///
  /// In de, this message translates to:
  /// **'Karte auf der Landschaft'**
  String get gelaendeKarte;

  /// No description provided for @kalenderGanzesJahr.
  ///
  /// In de, this message translates to:
  /// **'Ganzes Jahr'**
  String get kalenderGanzesJahr;

  /// No description provided for @einstSchwebeVorschauTitel.
  ///
  /// In de, this message translates to:
  /// **'Videos beim Schweben abspielen'**
  String get einstSchwebeVorschauTitel;

  /// No description provided for @einstSchwebeVorschauText.
  ///
  /// In de, this message translates to:
  /// **'Bleibt die Maus einen Augenblick über einem Video oder einem Live Photo stehen, läuft es in der Kachel an – ohne Ton und in Dauerschleife, bis der Zeiger weiterwandert. Es läuft immer nur eines. Gesperrte Aufnahmen bleiben still: Sie abzuspielen hiesse, sie nebenbei zu entschlüsseln. Ausgeschaltet bleiben die Kacheln Standbilder.'**
  String get einstSchwebeVorschauText;

  /// No description provided for @gelaendeStimmung.
  ///
  /// In de, this message translates to:
  /// **'Tageszeit'**
  String get gelaendeStimmung;

  /// No description provided for @einstKarteScharfTitel.
  ///
  /// In de, this message translates to:
  /// **'Karte in doppelter Auflösung'**
  String get einstKarteScharfTitel;

  /// No description provided for @einstKarteScharfText.
  ///
  /// In de, this message translates to:
  /// **'Auf einem Bildschirm mit doppelter Punktdichte holt die Karte vier Kacheln der nächsttieferen Stufe und setzt sie an die Stelle einer: viermal so viele Bildpunkte, Hausnummern und Ladennamen werden lesbar. Der Preis sind rund zweieinhalbmal so viele Kacheln je Bildschirm – auf einer langsameren Maschine ruckelt das Zoomen dadurch spürbar. Ausgeschaltet zeichnet die Karte wie zuvor.'**
  String get einstKarteScharfText;

  /// No description provided for @routeVergroessern.
  ///
  /// In de, this message translates to:
  /// **'Karte vergrössern'**
  String get routeVergroessern;

  /// No description provided for @routeVerkleinern.
  ///
  /// In de, this message translates to:
  /// **'Karte verkleinern'**
  String get routeVerkleinern;

  /// No description provided for @reisenTitel.
  ///
  /// In de, this message translates to:
  /// **'Reisen'**
  String get reisenTitel;

  /// No description provided for @reisenLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Reise. Photo Vault trägt sie nicht ein, sondern erkennt sie: Sobald genug verortete Aufnahmen aus der Ferne beisammen sind, erscheint hier ein Vorschlag zum Bestätigen.'**
  String get reisenLeer;

  /// No description provided for @reisenSuchtNoch.
  ///
  /// In de, this message translates to:
  /// **'Sucht nach Reisen …'**
  String get reisenSuchtNoch;

  /// No description provided for @reisenVorschlaege.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge'**
  String get reisenVorschlaege;

  /// No description provided for @reisenBestaetigte.
  ///
  /// In de, this message translates to:
  /// **'Deine Reisen'**
  String get reisenBestaetigte;

  /// No description provided for @reisenIstEineReise.
  ///
  /// In de, this message translates to:
  /// **'War eine Reise'**
  String get reisenIstEineReise;

  /// No description provided for @reisenKeineReise.
  ///
  /// In de, this message translates to:
  /// **'Keine Reise'**
  String get reisenKeineReise;

  /// No description provided for @reisenBenennen.
  ///
  /// In de, this message translates to:
  /// **'Reise benennen'**
  String get reisenBenennen;

  /// No description provided for @reisenName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get reisenName;

  /// No description provided for @reisenNotiz.
  ///
  /// In de, this message translates to:
  /// **'Notiz'**
  String get reisenNotiz;

  /// No description provided for @reisenTagesnotiz.
  ///
  /// In de, this message translates to:
  /// **'Notiz zu diesem Tag'**
  String get reisenTagesnotiz;

  /// No description provided for @reisenTagesnotizTitel.
  ///
  /// In de, this message translates to:
  /// **'{datum}'**
  String reisenTagesnotizTitel(String datum);

  /// No description provided for @reisenTagesnotizSchreiben.
  ///
  /// In de, this message translates to:
  /// **'Notiz zu diesem Tag schreiben'**
  String get reisenTagesnotizSchreiben;

  /// No description provided for @reisenTagesnotizAendern.
  ///
  /// In de, this message translates to:
  /// **'Notiz zu diesem Tag ändern'**
  String get reisenTagesnotizAendern;

  /// No description provided for @reisenUmbenennen.
  ///
  /// In de, this message translates to:
  /// **'Umbenennen'**
  String get reisenUmbenennen;

  /// No description provided for @reisenLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Reise entfernen'**
  String get reisenLoeschen;

  /// No description provided for @reisenLoeschenFrage.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ entfernen? Die Aufnahmen bleiben, wo sie sind.'**
  String reisenLoeschenFrage(String name);

  /// No description provided for @reisenOhneOrt.
  ///
  /// In de, this message translates to:
  /// **'Unbekannte Gegend'**
  String get reisenOhneOrt;

  /// No description provided for @reisenSpanne.
  ///
  /// In de, this message translates to:
  /// **'{von} bis {bis}'**
  String reisenSpanne(String von, String bis);

  /// No description provided for @reisenNaechte.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{eine Nacht} other{{anzahl} Nächte}}'**
  String reisenNaechte(int anzahl);

  /// No description provided for @reisenAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{keine Reise} =1{eine Reise} other{{anzahl} Reisen}}'**
  String reisenAnzahl(int anzahl);

  /// No description provided for @ortsbezugOrte.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{ein Ort} other{{anzahl} Orte}}'**
  String ortsbezugOrte(int anzahl);

  /// No description provided for @ortsbezugWeitere.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{ein weiterer Ort} other{{anzahl} weitere Orte}}'**
  String ortsbezugWeitere(int anzahl);

  /// No description provided for @aktivitaetenAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{keine Aktivität} =1{eine Aktivität} other{{anzahl} Aktivitäten}}'**
  String aktivitaetenAnzahl(int anzahl);

  /// No description provided for @aktivitaetenMitReise.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{eine mit Reise} other{{anzahl} mit Reise}}'**
  String aktivitaetenMitReise(int anzahl);

  /// No description provided for @aktivitaetenOhneReiseZahl.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{eine einzelne} other{{anzahl} einzelne}}'**
  String aktivitaetenOhneReiseZahl(int anzahl);

  /// No description provided for @reisenAufnahmen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{eine Aufnahme} other{{anzahl} Aufnahmen}}'**
  String reisenAufnahmen(int anzahl);

  /// No description provided for @reisenOrte.
  ///
  /// In de, this message translates to:
  /// **'Besuchte Orte'**
  String get reisenOrte;

  /// No description provided for @reisenAktualisieren.
  ///
  /// In de, this message translates to:
  /// **'Erneut suchen'**
  String get reisenAktualisieren;

  /// No description provided for @reisenRoute.
  ///
  /// In de, this message translates to:
  /// **'Route'**
  String get reisenRoute;

  /// No description provided for @reisenKeineRoute.
  ///
  /// In de, this message translates to:
  /// **'Ohne verortete Aufnahme gibt es keine Strecke.'**
  String get reisenKeineRoute;

  /// No description provided for @reisenAlsTitelbild.
  ///
  /// In de, this message translates to:
  /// **'Als Titelbild'**
  String get reisenAlsTitelbild;

  /// No description provided for @reisenTitelbildGesetzt.
  ///
  /// In de, this message translates to:
  /// **'Titelbild gesetzt.'**
  String get reisenTitelbildGesetzt;

  /// No description provided for @reisenTag.
  ///
  /// In de, this message translates to:
  /// **'{datum}'**
  String reisenTag(String datum);

  /// No description provided for @fortschrittLaender.
  ///
  /// In de, this message translates to:
  /// **'{besucht} von {gesamt} Ländern'**
  String fortschrittLaender(int besucht, int gesamt);

  /// No description provided for @fortschrittRegionen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{eine Region} other{{anzahl} Regionen}}'**
  String fortschrittRegionen(int anzahl);

  /// No description provided for @fortschrittOrte.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{ein Ort} other{{anzahl} Orte}}'**
  String fortschrittOrte(int anzahl);

  /// No description provided for @fortschrittOhneGeodaten.
  ///
  /// In de, this message translates to:
  /// **'Ohne den GeoNames-Datensatz lässt sich keine Aufnahme einem Land zuordnen. Er wird unter „Werkzeuge“ geladen.'**
  String get fortschrittOhneGeodaten;

  /// No description provided for @fortschrittHinweis.
  ///
  /// In de, this message translates to:
  /// **'Gezählt wird gegen die {gesamt} Länder und Gebiete des GeoNames-Datensatzes – Überseegebiete eingeschlossen, nicht nur die 195 souveränen Staaten. Eine eigene, gepflegte Liste wäre eine zweite Wahrheit neben der, nach der die Fotos tatsächlich eingeordnet werden.'**
  String fortschrittHinweis(int gesamt);

  /// No description provided for @weltkarteTitel.
  ///
  /// In de, this message translates to:
  /// **'Weltkarte'**
  String get weltkarteTitel;

  /// No description provided for @weltkarteEbenen.
  ///
  /// In de, this message translates to:
  /// **'Ebenen'**
  String get weltkarteEbenen;

  /// No description provided for @weltkarteLaender.
  ///
  /// In de, this message translates to:
  /// **'Länder'**
  String get weltkarteLaender;

  /// No description provided for @weltkarteRegionen.
  ///
  /// In de, this message translates to:
  /// **'Regionen'**
  String get weltkarteRegionen;

  /// No description provided for @weltkarteOrte.
  ///
  /// In de, this message translates to:
  /// **'Orte'**
  String get weltkarteOrte;

  /// No description provided for @weltkarteKeinOrt.
  ///
  /// In de, this message translates to:
  /// **'An dieser Stelle kennt der Datensatz keinen Ort.'**
  String get weltkarteKeinOrt;

  /// No description provided for @weltkarteMarkeGesetzt.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ ist markiert.'**
  String weltkarteMarkeGesetzt(String name);

  /// No description provided for @weltkarteOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Weltkarte'**
  String get weltkarteOeffnen;

  /// No description provided for @laenderTitel.
  ///
  /// In de, this message translates to:
  /// **'Länderliste'**
  String get laenderTitel;

  /// No description provided for @laenderKopf.
  ///
  /// In de, this message translates to:
  /// **'{gesamt} Länder · {besucht} besucht · {teilweise} teilweise'**
  String laenderKopf(int gesamt, int besucht, int teilweise);

  /// No description provided for @laenderSuchen.
  ///
  /// In de, this message translates to:
  /// **'Land oder Hauptstadt suchen'**
  String get laenderSuchen;

  /// No description provided for @laenderFilter.
  ///
  /// In de, this message translates to:
  /// **'Filtern nach'**
  String get laenderFilter;

  /// No description provided for @laenderAlle.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get laenderAlle;

  /// No description provided for @laenderLegende.
  ///
  /// In de, this message translates to:
  /// **'Legende'**
  String get laenderLegende;

  /// No description provided for @laenderAusFotos.
  ///
  /// In de, this message translates to:
  /// **'Durch Fotos belegt'**
  String get laenderAusFotos;

  /// No description provided for @laenderNurVonHand.
  ///
  /// In de, this message translates to:
  /// **'Von Hand ausgewählt'**
  String get laenderNurVonHand;

  /// No description provided for @laenderVollstaendig.
  ///
  /// In de, this message translates to:
  /// **'Vollständig'**
  String get laenderVollstaendig;

  /// No description provided for @laenderTeilweise.
  ///
  /// In de, this message translates to:
  /// **'Teilweise'**
  String get laenderTeilweise;

  /// No description provided for @laenderNichtBesucht.
  ///
  /// In de, this message translates to:
  /// **'Nicht besucht'**
  String get laenderNichtBesucht;

  /// No description provided for @laenderBesucht.
  ///
  /// In de, this message translates to:
  /// **'Besucht'**
  String get laenderBesucht;

  /// No description provided for @laenderGeplant.
  ///
  /// In de, this message translates to:
  /// **'Geplant'**
  String get laenderGeplant;

  /// No description provided for @laenderVerbleibend.
  ///
  /// In de, this message translates to:
  /// **'Verbleibend'**
  String get laenderVerbleibend;

  /// No description provided for @laenderRegionen.
  ///
  /// In de, this message translates to:
  /// **'{besucht} von {gesamt} Regionen'**
  String laenderRegionen(int besucht, int gesamt);

  /// No description provided for @laenderOhneRegionen.
  ///
  /// In de, this message translates to:
  /// **'Keine Regionen verzeichnet'**
  String get laenderOhneRegionen;

  /// No description provided for @laenderAufnahmen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{keine Aufnahme} =1{eine Aufnahme} other{{anzahl} Aufnahmen}}'**
  String laenderAufnahmen(int anzahl);

  /// No description provided for @laenderNichtsGefunden.
  ///
  /// In de, this message translates to:
  /// **'Kein Land passt zur Suche.'**
  String get laenderNichtsGefunden;

  /// No description provided for @laenderMarkeBesucht.
  ///
  /// In de, this message translates to:
  /// **'Als besucht markieren'**
  String get laenderMarkeBesucht;

  /// No description provided for @laenderMarkeGeplant.
  ///
  /// In de, this message translates to:
  /// **'Als geplant markieren'**
  String get laenderMarkeGeplant;

  /// No description provided for @laenderMarkeWeg.
  ///
  /// In de, this message translates to:
  /// **'Marke entfernen'**
  String get laenderMarkeWeg;

  /// No description provided for @laenderVonHand.
  ///
  /// In de, this message translates to:
  /// **'von Hand'**
  String get laenderVonHand;

  /// No description provided for @laenderOhneGeodaten.
  ///
  /// In de, this message translates to:
  /// **'Ohne den GeoNames-Datensatz gibt es kein Länderverzeichnis. Er wird unter „Werkzeuge“ geladen.'**
  String get laenderOhneGeodaten;

  /// No description provided for @laenderHinweisMarke.
  ///
  /// In de, this message translates to:
  /// **'Was die Fotos belegen, steht hier von selbst. Von Hand markiert wird, wovon es kein Bild gibt – die Reise vor der ersten Digitalkamera oder das Ziel für nächstes Jahr.'**
  String get laenderHinweisMarke;

  /// No description provided for @erdteilEU.
  ///
  /// In de, this message translates to:
  /// **'Europa'**
  String get erdteilEU;

  /// No description provided for @erdteilAS.
  ///
  /// In de, this message translates to:
  /// **'Asien'**
  String get erdteilAS;

  /// No description provided for @erdteilNA.
  ///
  /// In de, this message translates to:
  /// **'Nordamerika'**
  String get erdteilNA;

  /// No description provided for @erdteilSA.
  ///
  /// In de, this message translates to:
  /// **'Südamerika'**
  String get erdteilSA;

  /// No description provided for @erdteilAF.
  ///
  /// In de, this message translates to:
  /// **'Afrika'**
  String get erdteilAF;

  /// No description provided for @erdteilOC.
  ///
  /// In de, this message translates to:
  /// **'Ozeanien'**
  String get erdteilOC;

  /// No description provided for @erdteilAN.
  ///
  /// In de, this message translates to:
  /// **'Antarktis'**
  String get erdteilAN;

  /// No description provided for @erdteilUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'Ohne Erdteil'**
  String get erdteilUnbekannt;

  /// No description provided for @werkzGpxTitel.
  ///
  /// In de, this message translates to:
  /// **'Aus einer GPX-Spur verorten'**
  String get werkzGpxTitel;

  /// No description provided for @werkzGpxText.
  ///
  /// In de, this message translates to:
  /// **'Eine Aufzeichnung trägt Zeitstempel. Damit bekommen auch Aufnahmen aus Kameras ohne GPS ihren Ort.'**
  String get werkzGpxText;

  /// No description provided for @gpxTitel.
  ///
  /// In de, this message translates to:
  /// **'Aus GPX oder Zeitachse verorten'**
  String get gpxTitel;

  /// No description provided for @gpxDateiWaehlen.
  ///
  /// In de, this message translates to:
  /// **'GPX-Datei oder Google-Zeitachse wählen …'**
  String get gpxDateiWaehlen;

  /// No description provided for @gpxErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Wähle eine Aufzeichnung: eine GPX-Datei, die Zeitachse aus Google Maps (JSON aus Takeout oder vom Telefon exportiert) oder eine Strecke, die die Handy-App aufgezeichnet hat. Photo Vault legt die Aufnahmezeiten deiner Fotos gegen die Spur und trägt die Koordinate nach – nur bei Aufnahmen, die noch keine haben.'**
  String get gpxErklaerung;

  /// No description provided for @gpxSpur.
  ///
  /// In de, this message translates to:
  /// **'{punkte} Punkte · {von} bis {bis}'**
  String gpxSpur(int punkte, String von, String bis);

  /// No description provided for @gpxVersatz.
  ///
  /// In de, this message translates to:
  /// **'Zeitversatz'**
  String get gpxVersatz;

  /// No description provided for @gpxVersatzHinweis.
  ///
  /// In de, this message translates to:
  /// **'EXIF schreibt die Aufnahmezeit ohne Zeitzone, GPX schreibt UTC. Der Vorschlag ist der Versatz, bei dem die meisten Aufnahmen auf die Spur passen – er fängt auch eine falsch gehende Kamerauhr ab.'**
  String get gpxVersatzHinweis;

  /// No description provided for @gpxTreffer.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Keine Aufnahme passt auf die Spur.} =1{Eine Aufnahme bekommt einen Ort.} other{{anzahl} Aufnahmen bekommen einen Ort.}}'**
  String gpxTreffer(int anzahl);

  /// No description provided for @gpxVerorten.
  ///
  /// In de, this message translates to:
  /// **'Verorten'**
  String get gpxVerorten;

  /// No description provided for @gpxFertig.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Aufnahme verortet.} other{{anzahl} Aufnahmen verortet.}}'**
  String gpxFertig(int anzahl);

  /// No description provided for @gpxKeineKandidaten.
  ///
  /// In de, this message translates to:
  /// **'Im Zeitraum dieser Spur hat jede Aufnahme schon einen Ort.'**
  String get gpxKeineKandidaten;

  /// No description provided for @gpxFehlerKeinGpx.
  ///
  /// In de, this message translates to:
  /// **'Das ist keine GPX-Datei.'**
  String get gpxFehlerKeinGpx;

  /// No description provided for @gpxFehlerOhneZeit.
  ///
  /// In de, this message translates to:
  /// **'In dieser Spur trägt kein Punkt einen Zeitstempel. Ohne Zeit lässt sich keine Aufnahme zuordnen.'**
  String get gpxFehlerOhneZeit;

  /// No description provided for @gpxFehlerLeer.
  ///
  /// In de, this message translates to:
  /// **'Die Datei enthält keinen einzigen Punkt.'**
  String get gpxFehlerLeer;

  /// No description provided for @gpxFehlerUnlesbar.
  ///
  /// In de, this message translates to:
  /// **'Die Datei lässt sich nicht lesen. Eine GPX-Datei ist eine Textdatei (UTF-8).'**
  String get gpxFehlerUnlesbar;

  /// No description provided for @stammbaumKeineFamilienfotos.
  ///
  /// In de, this message translates to:
  /// **'Auf keinem Foto wurde bisher jemand aus dieser Familie erkannt.'**
  String get stammbaumKeineFamilienfotos;

  /// No description provided for @stammbaumGedcomExport.
  ///
  /// In de, this message translates to:
  /// **'Als GEDCOM ausgeben …'**
  String get stammbaumGedcomExport;

  /// No description provided for @stammbaumGedcomFertig.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Person ausgegeben.} other{{anzahl} Personen ausgegeben.}}'**
  String stammbaumGedcomFertig(int anzahl);

  /// No description provided for @gradAdoptiveltern.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Adoptivmutter} m{Adoptivvater} other{Adoptivelternteil}}'**
  String gradAdoptiveltern(String geschlecht);

  /// No description provided for @gradPflegeeltern.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Pflegemutter} m{Pflegevater} other{Pflegeelternteil}}'**
  String gradPflegeeltern(String geschlecht);

  /// No description provided for @gradAdoptivkind.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Adoptivtochter} m{Adoptivsohn} other{Adoptivkind}}'**
  String gradAdoptivkind(String geschlecht);

  /// No description provided for @gradPflegekind.
  ///
  /// In de, this message translates to:
  /// **'{geschlecht, select, w{Pflegetochter} m{Pflegesohn} other{Pflegekind}}'**
  String gradPflegekind(String geschlecht);

  /// No description provided for @stammbaumLeiblich.
  ///
  /// In de, this message translates to:
  /// **'Leiblich'**
  String get stammbaumLeiblich;

  /// No description provided for @stammbaumAdoptiv.
  ///
  /// In de, this message translates to:
  /// **'Adoptiv'**
  String get stammbaumAdoptiv;

  /// No description provided for @stammbaumPflege.
  ///
  /// In de, this message translates to:
  /// **'Pflege'**
  String get stammbaumPflege;

  /// No description provided for @stammbaumAnsichtSanduhr.
  ///
  /// In de, this message translates to:
  /// **'Sanduhr'**
  String get stammbaumAnsichtSanduhr;

  /// No description provided for @stammbaumSeitenlinien.
  ///
  /// In de, this message translates to:
  /// **'Seitenlinie'**
  String get stammbaumSeitenlinien;

  /// No description provided for @stammbaumSeitenlinienHinweis.
  ///
  /// In de, this message translates to:
  /// **'Geschwister neben der Person, deren Kinder darunter – so werden auch Neffen, Nichten und Schwäger sichtbar.'**
  String get stammbaumSeitenlinienHinweis;

  /// No description provided for @lebenslaufVon.
  ///
  /// In de, this message translates to:
  /// **'Lebenslauf: {name}'**
  String lebenslaufVon(String name);

  /// No description provided for @lebenslaufHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Ereignis hinzufügen'**
  String get lebenslaufHinzufuegen;

  /// No description provided for @lebenslaufLeer.
  ///
  /// In de, this message translates to:
  /// **'Für diese Person ist noch nichts eingetragen. Geburt und Tod stehen bei den Angaben zur Person; hier kommen Hochzeit, Umzug, Beruf und alles Weitere hin.'**
  String get lebenslaufLeer;

  /// No description provided for @lebenslaufGeburt.
  ///
  /// In de, this message translates to:
  /// **'Geboren'**
  String get lebenslaufGeburt;

  /// No description provided for @lebenslaufTod.
  ///
  /// In de, this message translates to:
  /// **'Gestorben'**
  String get lebenslaufTod;

  /// No description provided for @lebenslaufHochzeit.
  ///
  /// In de, this message translates to:
  /// **'Hochzeit'**
  String get lebenslaufHochzeit;

  /// No description provided for @lebenslaufUmzug.
  ///
  /// In de, this message translates to:
  /// **'Umzug'**
  String get lebenslaufUmzug;

  /// No description provided for @lebenslaufBeruf.
  ///
  /// In de, this message translates to:
  /// **'Beruf'**
  String get lebenslaufBeruf;

  /// No description provided for @lebenslaufAusbildung.
  ///
  /// In de, this message translates to:
  /// **'Ausbildung'**
  String get lebenslaufAusbildung;

  /// No description provided for @lebenslaufSonstiges.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get lebenslaufSonstiges;

  /// No description provided for @lebenslaufOhneDatum.
  ///
  /// In de, this message translates to:
  /// **'ohne Datum'**
  String get lebenslaufOhneDatum;

  /// No description provided for @lebenslaufOrt.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get lebenslaufOrt;

  /// No description provided for @lebenslaufOrtAufKarte.
  ///
  /// In de, this message translates to:
  /// **'Ort auf der Karte'**
  String get lebenslaufOrtAufKarte;

  /// No description provided for @lebenslaufOrtErkannt.
  ///
  /// In de, this message translates to:
  /// **'Auf der Karte gefunden – tippen, um den Punkt zu berichtigen.'**
  String get lebenslaufOrtErkannt;

  /// No description provided for @lebenslaufOrtUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'Dieser Ort ist im Ortsverzeichnis nicht enthalten. Tippen Sie auf die Karte, um ihn selbst zu setzen.'**
  String get lebenslaufOrtUnbekannt;

  /// No description provided for @lebenslaufOrtEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Verortung entfernen'**
  String get lebenslaufOrtEntfernen;

  /// No description provided for @lebenslaufOrtOhneVerzeichnis.
  ///
  /// In de, this message translates to:
  /// **'Ohne das Ortsverzeichnis lassen sich Orte nicht automatisch finden. Ein Punkt lässt sich trotzdem von Hand setzen.'**
  String get lebenslaufOrtOhneVerzeichnis;

  /// No description provided for @lebenslaufNotiz.
  ///
  /// In de, this message translates to:
  /// **'Notiz'**
  String get lebenslaufNotiz;

  /// No description provided for @stammbaumLebenslauf.
  ///
  /// In de, this message translates to:
  /// **'Lebenslauf …'**
  String get stammbaumLebenslauf;

  /// No description provided for @orteIch.
  ///
  /// In de, this message translates to:
  /// **'Diese Person'**
  String get orteIch;

  /// No description provided for @orteVorfahren.
  ///
  /// In de, this message translates to:
  /// **'Vorfahren'**
  String get orteVorfahren;

  /// No description provided for @orteNachkommen.
  ///
  /// In de, this message translates to:
  /// **'Nachkommen'**
  String get orteNachkommen;

  /// No description provided for @orteSeitenlinie.
  ///
  /// In de, this message translates to:
  /// **'Seitenlinie'**
  String get orteSeitenlinie;

  /// No description provided for @orteAngeheiratet.
  ///
  /// In de, this message translates to:
  /// **'Angeheiratet'**
  String get orteAngeheiratet;

  /// No description provided for @orteEreignisse.
  ///
  /// In de, this message translates to:
  /// **'Ereignisse'**
  String get orteEreignisse;

  /// No description provided for @orteNichtsGewaehlt.
  ///
  /// In de, this message translates to:
  /// **'Keine Gruppe ausgewählt.'**
  String get orteNichtsGewaehlt;

  /// No description provided for @stammbaumFamilienorte.
  ///
  /// In de, this message translates to:
  /// **'Orte der Familie'**
  String get stammbaumFamilienorte;

  /// No description provided for @stammbaumMenue.
  ///
  /// In de, this message translates to:
  /// **'Mehr zu dieser Person'**
  String get stammbaumMenue;

  /// No description provided for @stammbaumVerbindungsart.
  ///
  /// In de, this message translates to:
  /// **'Art der Verbindung …'**
  String get stammbaumVerbindungsart;

  /// No description provided for @stammbaumVerbindungsartTitel.
  ///
  /// In de, this message translates to:
  /// **'Wie ist {kind} mit {elternteil} verbunden?'**
  String stammbaumVerbindungsartTitel(String kind, String elternteil);

  /// No description provided for @stammbaumVerbindungsartHinweis.
  ///
  /// In de, this message translates to:
  /// **'Adoptiv- und Pflegeeltern zählen überall als Eltern – nur die Bezeichnung und die gestrichelte Linie unterscheiden sie.'**
  String get stammbaumVerbindungsartHinweis;

  /// No description provided for @stammbaumNichtsEntfernt.
  ///
  /// In de, this message translates to:
  /// **'Diese Verbindung war schon gelöst.'**
  String get stammbaumNichtsEntfernt;

  /// No description provided for @stammbaumWeitereVerwandte.
  ///
  /// In de, this message translates to:
  /// **'Weitere Verwandte'**
  String get stammbaumWeitereVerwandte;

  /// No description provided for @stammbaumVerwandtenHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Verwandten hinzufügen …'**
  String get stammbaumVerwandtenHinzufuegen;

  /// No description provided for @stammbaumGruppeVorfahren.
  ///
  /// In de, this message translates to:
  /// **'Vorfahren'**
  String get stammbaumGruppeVorfahren;

  /// No description provided for @stammbaumGruppeNachkommen.
  ///
  /// In de, this message translates to:
  /// **'Nachkommen'**
  String get stammbaumGruppeNachkommen;

  /// No description provided for @stammbaumGruppeSeitenlinie.
  ///
  /// In de, this message translates to:
  /// **'Seitenlinie'**
  String get stammbaumGruppeSeitenlinie;

  /// No description provided for @stammbaumGruppeAngeheiratet.
  ///
  /// In de, this message translates to:
  /// **'Angeheiratet'**
  String get stammbaumGruppeAngeheiratet;

  /// No description provided for @stammbaumGradGrosselternteil.
  ///
  /// In de, this message translates to:
  /// **'Großelternteil'**
  String get stammbaumGradGrosselternteil;

  /// No description provided for @stammbaumGradUrgrosselternteil.
  ///
  /// In de, this message translates to:
  /// **'Urgroßelternteil'**
  String get stammbaumGradUrgrosselternteil;

  /// No description provided for @stammbaumGradEnkelkind.
  ///
  /// In de, this message translates to:
  /// **'Enkelkind'**
  String get stammbaumGradEnkelkind;

  /// No description provided for @stammbaumGradUrenkelkind.
  ///
  /// In de, this message translates to:
  /// **'Urenkelkind'**
  String get stammbaumGradUrenkelkind;

  /// No description provided for @stammbaumGradGeschwisterkind.
  ///
  /// In de, this message translates to:
  /// **'Geschwisterkind'**
  String get stammbaumGradGeschwisterkind;

  /// No description provided for @stammbaumGradHalbgeschwisterkind.
  ///
  /// In de, this message translates to:
  /// **'Halbgeschwisterkind'**
  String get stammbaumGradHalbgeschwisterkind;

  /// No description provided for @stammbaumGradOnkelTante.
  ///
  /// In de, this message translates to:
  /// **'Onkel oder Tante'**
  String get stammbaumGradOnkelTante;

  /// No description provided for @stammbaumGradNeffeNichte.
  ///
  /// In de, this message translates to:
  /// **'Neffe oder Nichte'**
  String get stammbaumGradNeffeNichte;

  /// No description provided for @stammbaumGradCousin.
  ///
  /// In de, this message translates to:
  /// **'Cousin oder Cousine'**
  String get stammbaumGradCousin;

  /// No description provided for @stammbaumGradSchwiegerelternteil.
  ///
  /// In de, this message translates to:
  /// **'Schwiegerelternteil'**
  String get stammbaumGradSchwiegerelternteil;

  /// No description provided for @stammbaumGradSchwiegerkind.
  ///
  /// In de, this message translates to:
  /// **'Schwiegerkind'**
  String get stammbaumGradSchwiegerkind;

  /// No description provided for @stammbaumGradSchwager.
  ///
  /// In de, this message translates to:
  /// **'Schwager oder Schwägerin'**
  String get stammbaumGradSchwager;

  /// No description provided for @stammbaumGradStiefelternteil.
  ///
  /// In de, this message translates to:
  /// **'Stiefelternteil'**
  String get stammbaumGradStiefelternteil;

  /// No description provided for @stammbaumGradStiefkind.
  ///
  /// In de, this message translates to:
  /// **'Stiefkind'**
  String get stammbaumGradStiefkind;

  /// No description provided for @stammbaumFehltElternteil.
  ///
  /// In de, this message translates to:
  /// **'Dafür braucht {name} zuerst einen Elternteil.'**
  String stammbaumFehltElternteil(String name);

  /// No description provided for @stammbaumFehltGrosselternteil.
  ///
  /// In de, this message translates to:
  /// **'Dafür braucht {name} zuerst Großeltern.'**
  String stammbaumFehltGrosselternteil(String name);

  /// No description provided for @stammbaumFehltKind.
  ///
  /// In de, this message translates to:
  /// **'Dafür braucht {name} zuerst ein Kind.'**
  String stammbaumFehltKind(String name);

  /// No description provided for @stammbaumFehltEnkelkind.
  ///
  /// In de, this message translates to:
  /// **'Dafür braucht {name} zuerst ein Enkelkind.'**
  String stammbaumFehltEnkelkind(String name);

  /// No description provided for @stammbaumFehltGeschwister.
  ///
  /// In de, this message translates to:
  /// **'Dafür braucht {name} zuerst ein Geschwisterkind.'**
  String stammbaumFehltGeschwister(String name);

  /// No description provided for @stammbaumFehltOnkelTante.
  ///
  /// In de, this message translates to:
  /// **'Dafür braucht {name} zuerst einen Onkel oder eine Tante.'**
  String stammbaumFehltOnkelTante(String name);

  /// No description provided for @stammbaumFehltPartner.
  ///
  /// In de, this message translates to:
  /// **'Dafür braucht {name} zuerst einen Partner.'**
  String stammbaumFehltPartner(String name);

  /// No description provided for @stammbaumFehltGeschwisterOderPartner.
  ///
  /// In de, this message translates to:
  /// **'Dafür braucht {name} zuerst ein Geschwisterkind oder einen Partner.'**
  String stammbaumFehltGeschwisterOderPartner(String name);

  /// No description provided for @stammbaumUeberWen.
  ///
  /// In de, this message translates to:
  /// **'{grad} – über wen?'**
  String stammbaumUeberWen(String grad);

  /// No description provided for @stammbaumErstElternVon.
  ///
  /// In de, this message translates to:
  /// **'Erst die Eltern von {name} eintragen'**
  String stammbaumErstElternVon(String name);

  /// No description provided for @stammbaumVerbindungenVon.
  ///
  /// In de, this message translates to:
  /// **'Verbindungen von {name} …'**
  String stammbaumVerbindungenVon(String name);

  /// No description provided for @stammbaumVerbindungenVonTitel.
  ///
  /// In de, this message translates to:
  /// **'Verbindungen von {name}'**
  String stammbaumVerbindungenVonTitel(String name);

  /// No description provided for @stammbaumVerbindungenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Welche Verbindung soll gelöst werden? Beide Personen und ihre Fotos bleiben erhalten.'**
  String get stammbaumVerbindungenHinweis;

  /// No description provided for @stammbaumKanteElternteil.
  ///
  /// In de, this message translates to:
  /// **'Elternteil · {art}'**
  String stammbaumKanteElternteil(String art);

  /// No description provided for @stammbaumKanteKind.
  ///
  /// In de, this message translates to:
  /// **'Kind'**
  String get stammbaumKanteKind;

  /// No description provided for @stammbaumKantePartner.
  ///
  /// In de, this message translates to:
  /// **'Partner'**
  String get stammbaumKantePartner;

  /// No description provided for @stammbaumVerwandterEingetragen.
  ///
  /// In de, this message translates to:
  /// **'{name} ist eingetragen – {bezeichnung}.'**
  String stammbaumVerwandterEingetragen(String name, String bezeichnung);

  /// No description provided for @stammbaumNurEintragbares.
  ///
  /// In de, this message translates to:
  /// **'Gezeigt wird, was sich für {name} eintragen lässt. Grau bedeutet: Dafür fehlt noch eine Zwischenperson.'**
  String stammbaumNurEintragbares(String name);

  /// No description provided for @stammbaumFamilienorteVon.
  ///
  /// In de, this message translates to:
  /// **'Orte der Familie von {name}'**
  String stammbaumFamilienorteVon(String name);

  /// No description provided for @stammbaumKeineFamilienorte.
  ///
  /// In de, this message translates to:
  /// **'Von dieser Familie ist kein Foto mit Ortsangabe vorhanden.'**
  String get stammbaumKeineFamilienorte;

  /// No description provided for @stammbaumZierbaumDrucken.
  ///
  /// In de, this message translates to:
  /// **'Zierbaum als PDF …'**
  String get stammbaumZierbaumDrucken;

  /// No description provided for @stammbaumTafelDrucken.
  ///
  /// In de, this message translates to:
  /// **'Tafel als PDF …'**
  String get stammbaumTafelDrucken;

  /// No description provided for @stammbaumTafelFertig.
  ///
  /// In de, this message translates to:
  /// **'Die Tafel wurde geschrieben.'**
  String get stammbaumTafelFertig;

  /// No description provided for @stammbaumNichtGeschrieben.
  ///
  /// In de, this message translates to:
  /// **'Die Datei ließ sich dort nicht schreiben. Wähle einen anderen Ort.'**
  String get stammbaumNichtGeschrieben;

  /// No description provided for @aufgWirdErmittelt.
  ///
  /// In de, this message translates to:
  /// **'Wird ermittelt …'**
  String get aufgWirdErmittelt;

  /// No description provided for @aufgAbgebrochenBei.
  ///
  /// In de, this message translates to:
  /// **'Abgebrochen bei {erledigt} von {gesamt}'**
  String aufgAbgebrochenBei(int erledigt, int gesamt);

  /// No description provided for @aufgFertigMit.
  ///
  /// In de, this message translates to:
  /// **'Fertig – {gesamt} bearbeitet'**
  String aufgFertigMit(int gesamt);

  /// No description provided for @beendenTitel.
  ///
  /// In de, this message translates to:
  /// **'Es wird noch ausgewertet'**
  String get beendenTitel;

  /// No description provided for @beendenText.
  ///
  /// In de, this message translates to:
  /// **'Beim Beenden geht die gerade bearbeitete Datei verloren; alles bereits Ausgewertete bleibt erhalten. Noch am Laufen:'**
  String get beendenText;

  /// No description provided for @beendenTrotzdem.
  ///
  /// In de, this message translates to:
  /// **'Trotzdem beenden'**
  String get beendenTrotzdem;

  /// No description provided for @beendenWeiterlaufen.
  ///
  /// In de, this message translates to:
  /// **'Weiterlaufen lassen'**
  String get beendenWeiterlaufen;

  /// No description provided for @aufgUebersetzenTitel.
  ///
  /// In de, this message translates to:
  /// **'Beschreibungen übersetzen'**
  String get aufgUebersetzenTitel;

  /// No description provided for @aufgUebersetzenText.
  ///
  /// In de, this message translates to:
  /// **'Überträgt die vorhandenen englischen KI-Bildunterschriften ins Deutsche – ohne das Beschreibungsmodell erneut laufen zu lassen.'**
  String get aufgUebersetzenText;

  /// No description provided for @aufgUebersetzungsmodell.
  ///
  /// In de, this message translates to:
  /// **'das Übersetzungsmodell Englisch → Deutsch'**
  String get aufgUebersetzungsmodell;

  /// No description provided for @werkzUebersetzeBeschreibungen.
  ///
  /// In de, this message translates to:
  /// **'Übersetze Bildbeschreibungen …'**
  String get werkzUebersetzeBeschreibungen;

  /// No description provided for @werkzAlleUebersetzt.
  ///
  /// In de, this message translates to:
  /// **'Alle Beschreibungen sind übersetzt.'**
  String get werkzAlleUebersetzt;

  /// No description provided for @aufgLaeuftSchon.
  ///
  /// In de, this message translates to:
  /// **'Diese Auswertung läuft bereits.'**
  String get aufgLaeuftSchon;

  /// No description provided for @infoKiBeschreibungVonHand.
  ///
  /// In de, this message translates to:
  /// **'KI-Beschreibung, von Hand geändert'**
  String get infoKiBeschreibungVonHand;

  /// No description provided for @infoKiVonHandHinweis.
  ///
  /// In de, this message translates to:
  /// **'Bleibt bei „Alle“ erhalten. Zum Neuberechnen das Feld leeren.'**
  String get infoKiVonHandHinweis;

  /// No description provided for @infoSpracheDe.
  ///
  /// In de, this message translates to:
  /// **'DE'**
  String get infoSpracheDe;

  /// No description provided for @infoSpracheEn.
  ///
  /// In de, this message translates to:
  /// **'EN'**
  String get infoSpracheEn;

  /// No description provided for @infoKiPlatzhalterDe.
  ///
  /// In de, this message translates to:
  /// **'Deutsche Fassung eintragen'**
  String get infoKiPlatzhalterDe;

  /// No description provided for @infoKiPlatzhalterEn.
  ///
  /// In de, this message translates to:
  /// **'Englische Fassung eintragen'**
  String get infoKiPlatzhalterEn;

  /// No description provided for @infoKiAlsBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Als Beschreibung übernehmen'**
  String get infoKiAlsBeschreibung;

  /// No description provided for @infoKiAlsBeschreibungHinweis.
  ///
  /// In de, this message translates to:
  /// **'Kopiert diese Fassung in die eigene Beschreibung – nur die geht in XMP, Export, Fotobuch und Sicherung.'**
  String get infoKiAlsBeschreibungHinweis;

  /// No description provided for @infoKiErsetzenTitel.
  ///
  /// In de, this message translates to:
  /// **'Eigene Beschreibung ersetzen?'**
  String get infoKiErsetzenTitel;

  /// No description provided for @infoKiErsetzenText.
  ///
  /// In de, this message translates to:
  /// **'Das Foto hat schon eine eigene Beschreibung. Sie wird durch die KI-Beschreibung ersetzt.'**
  String get infoKiErsetzenText;

  /// No description provided for @infoKiErsetzen.
  ///
  /// In de, this message translates to:
  /// **'Ersetzen'**
  String get infoKiErsetzen;

  /// No description provided for @infoKiBearbeitbar.
  ///
  /// In de, this message translates to:
  /// **'Bearbeitbar – hineinklicken und ändern'**
  String get infoKiBearbeitbar;

  /// No description provided for @duplGefunden.
  ///
  /// In de, this message translates to:
  /// **'{gruppen} Gruppen mit {fotos} Fotos'**
  String duplGefunden(int gruppen, int fotos);

  /// No description provided for @duplNichtsGefunden.
  ///
  /// In de, this message translates to:
  /// **'Keine Gruppen gefunden'**
  String get duplNichtsGefunden;

  /// No description provided for @duplGruppeIgnorieren.
  ///
  /// In de, this message translates to:
  /// **'Keine Duplikate'**
  String get duplGruppeIgnorieren;

  /// No description provided for @duplGruppeIgnoriert.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Fotos werden bei der Duplikatsuche künftig übergangen.'**
  String duplGruppeIgnoriert(int anzahl);

  /// No description provided for @duplAusnahmenZahl.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} übergangen'**
  String duplAusnahmenZahl(int anzahl);

  /// No description provided for @duplAusnahmenTitel.
  ///
  /// In de, this message translates to:
  /// **'Übergangene wieder anzeigen'**
  String get duplAusnahmenTitel;

  /// No description provided for @duplAusnahmenFrage.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Paare sind von der Suche ausgenommen. Sollen alle wieder berücksichtigt werden?'**
  String duplAusnahmenFrage(int anzahl);

  /// No description provided for @duplAusnahmenLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Alle wieder anzeigen'**
  String get duplAusnahmenLoeschen;

  /// No description provided for @entwNurMitCoreImage.
  ///
  /// In de, this message translates to:
  /// **'Schärfe, Rauschunterdrückung, Klarheit und Vignettierung brauchen Rechenschritte, die es nur unter macOS gibt. Die übrigen Regler wirken hier vollständig.'**
  String get entwNurMitCoreImage;

  /// No description provided for @modellOcrTitel.
  ///
  /// In de, this message translates to:
  /// **'Texterkennung (PaddleOCR)'**
  String get modellOcrTitel;

  /// No description provided for @modellOcrText.
  ///
  /// In de, this message translates to:
  /// **'Findet Text in Fotos und liest ihn – zwei Modelle, zusammen 12,8 MB. Deckt das lateinische Alphabet samt Umlauten und ß ab. Unter macOS nicht nötig: Dort erledigt das Apples Vision-Framework ohne Download.'**
  String get modellOcrText;

  /// No description provided for @modellOcrLizenz.
  ///
  /// In de, this message translates to:
  /// **'Apache 2.0 (PaddleOCR)'**
  String get modellOcrLizenz;

  /// No description provided for @modellLensfunTitel.
  ///
  /// In de, this message translates to:
  /// **'Objektivprofile (Lensfun)'**
  String get modellLensfunTitel;

  /// No description provided for @modellLensfunText.
  ///
  /// In de, this message translates to:
  /// **'Verzeichnung, Farbquerfehler und Randabdunklung von gut 1500 Objektiven an über 1000 Kameras, für RAW-Fotos im Entwickeln – vor allem unter Linux und Windows; am Mac nur, wo Core Image das Objektiv nicht selbst kennt. 56 Dateien, zusammen 5,2 MB. Ein fester Stand der Lensfun-Datenbank, der mit Photo Vault aktualisiert wird.'**
  String get modellLensfunText;

  /// No description provided for @modellLensfunLizenz.
  ///
  /// In de, this message translates to:
  /// **'CC BY-SA 3.0 (Lensfun-Projekt)'**
  String get modellLensfunLizenz;

  /// No description provided for @aufgOcrModell.
  ///
  /// In de, this message translates to:
  /// **'das Texterkennungs-Modell'**
  String get aufgOcrModell;

  /// No description provided for @werkzDatumTitel.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmedatum aus RAW und Videos nachtragen'**
  String get werkzDatumTitel;

  /// No description provided for @werkzDatumFrageTitel.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmedatum richtigstellen?'**
  String get werkzDatumFrageTitel;

  /// No description provided for @werkzDatumFrage.
  ///
  /// In de, this message translates to:
  /// **'Fotos, deren Aufnahmedatum bisher vom Dateizeitstempel stammte, bekommen das echte Datum aus der RAW-Datei. Sie rücken damit in der Zeitleiste und im Kalender an die richtige Stelle und werden auf der Festplatte in den passenden Monatsordner verschoben.\n\nDie Fotos selbst werden nicht verändert. Rückgängig machen lässt sich der Lauf nicht.'**
  String get werkzDatumFrage;

  /// No description provided for @werkzDatumStarten.
  ///
  /// In de, this message translates to:
  /// **'Richtigstellen'**
  String get werkzDatumStarten;

  /// No description provided for @werkzKorrigiereDatum.
  ///
  /// In de, this message translates to:
  /// **'Lese Aufnahmedaten aus RAW und Videos …'**
  String get werkzKorrigiereDatum;

  /// No description provided for @werkzKeineRawFotos.
  ///
  /// In de, this message translates to:
  /// **'Keine RAW-Aufnahmen und keine Videos in der Bibliothek.'**
  String get werkzKeineRawFotos;

  /// No description provided for @karteGlobusZoomHinweis.
  ///
  /// In de, this message translates to:
  /// **'Weiter heranzoomen zeigt keine zusätzlichen Details – die Erdtextur ist ein einzelnes Bild. Tippe auf einen Pin, um an dieser Stelle in die Karte zu wechseln.'**
  String get karteGlobusZoomHinweis;

  /// No description provided for @karteHineinzoomen.
  ///
  /// In de, this message translates to:
  /// **'Näher heran'**
  String get karteHineinzoomen;

  /// No description provided for @karteHerauszoomen.
  ///
  /// In de, this message translates to:
  /// **'Weiter weg'**
  String get karteHerauszoomen;

  /// No description provided for @zoomEinpassen.
  ///
  /// In de, this message translates to:
  /// **'Ganz zeigen'**
  String get zoomEinpassen;

  /// No description provided for @karteEreignisseEinblenden.
  ///
  /// In de, this message translates to:
  /// **'Lebensereignisse einblenden'**
  String get karteEreignisseEinblenden;

  /// No description provided for @karteEreignisseAusblenden.
  ///
  /// In de, this message translates to:
  /// **'Lebensereignisse ausblenden'**
  String get karteEreignisseAusblenden;

  /// No description provided for @karteStandortZeigen.
  ///
  /// In de, this message translates to:
  /// **'Mein Standort'**
  String get karteStandortZeigen;

  /// No description provided for @karteStandortNichtErmittelbar.
  ///
  /// In de, this message translates to:
  /// **'Standort nicht ermittelbar. Prüfe unter Systemeinstellungen → Datenschutz & Sicherheit → Ortungsdienste, ob Photo Vault fragen darf.'**
  String get karteStandortNichtErmittelbar;

  /// No description provided for @karteStandortSuche.
  ///
  /// In de, this message translates to:
  /// **'Standort wird ermittelt …'**
  String get karteStandortSuche;

  /// No description provided for @karteNurUeberServer.
  ///
  /// In de, this message translates to:
  /// **'Die Karte kommt über den Server. Er liefert gerade keine Kacheln.'**
  String get karteNurUeberServer;

  /// No description provided for @gelaendeWanderobjekteNurUeberServer.
  ///
  /// In de, this message translates to:
  /// **'Gipfel, Hütten und Quellen kommen über den Server. Er liefert gerade keine.'**
  String get gelaendeWanderobjekteNurUeberServer;

  /// No description provided for @weltkarteKlickMarkiert.
  ///
  /// In de, this message translates to:
  /// **'Ein Klick markiert'**
  String get weltkarteKlickMarkiert;

  /// No description provided for @weltkarteMarkeWeggenommen.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ ist nicht mehr markiert.'**
  String weltkarteMarkeWeggenommen(String name);

  /// No description provided for @weltkarteSchonBelegt.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ belegen deine Fotos bereits.'**
  String weltkarteSchonBelegt(String name);

  /// No description provided for @weltkarteLegende.
  ///
  /// In de, this message translates to:
  /// **'Woher eine Marke stammt'**
  String get weltkarteLegende;

  /// No description provided for @weltkarteLegendeFotos.
  ///
  /// In de, this message translates to:
  /// **'Ausgefüllt, durchgezogener Rand: durch verortete Aufnahmen belegt.'**
  String get weltkarteLegendeFotos;

  /// No description provided for @weltkarteLegendeHand.
  ///
  /// In de, this message translates to:
  /// **'Blass, gepunkteter Rand: von Hand markiert, ohne Foto.'**
  String get weltkarteLegendeHand;

  /// No description provided for @weltkarteLegendeGeplant.
  ///
  /// In de, this message translates to:
  /// **'Fast leer, gestrichelter Rand: geplant – zählt nicht als besucht.'**
  String get weltkarteLegendeGeplant;

  /// No description provided for @weltkarteOhneUmriss.
  ///
  /// In de, this message translates to:
  /// **'Für kleine Gebiete wie den Vatikan liegt kein Umriss vor; sie bleiben ein Punkt.'**
  String get weltkarteOhneUmriss;

  /// No description provided for @ortRegionen.
  ///
  /// In de, this message translates to:
  /// **'Regionen · {besucht} von {gesamt}'**
  String ortRegionen(int besucht, int gesamt);

  /// No description provided for @ortOrte.
  ///
  /// In de, this message translates to:
  /// **'Orte · {besucht} von {gesamt}'**
  String ortOrte(int besucht, int gesamt);

  /// No description provided for @ortFotos.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Foto} other{{anzahl} Fotos}}'**
  String ortFotos(int anzahl);

  /// No description provided for @ortNichtsHier.
  ///
  /// In de, this message translates to:
  /// **'Von hier gibt es noch nichts – kein Foto, und der Datensatz kennt keine weitere Ebene darunter.'**
  String get ortNichtsHier;

  /// No description provided for @meldungenTitel.
  ///
  /// In de, this message translates to:
  /// **'Meldungen'**
  String get meldungenTitel;

  /// No description provided for @meldungenKeine.
  ///
  /// In de, this message translates to:
  /// **'Bisher nichts zu melden.'**
  String get meldungenKeine;

  /// No description provided for @meldungenGlocke.
  ///
  /// In de, this message translates to:
  /// **'Meldungen ansehen'**
  String get meldungenGlocke;

  /// No description provided for @meldungSchliessen.
  ///
  /// In de, this message translates to:
  /// **'Meldung schliessen'**
  String get meldungSchliessen;

  /// No description provided for @meldungenAlleSchliessen.
  ///
  /// In de, this message translates to:
  /// **'Alle ausblenden'**
  String get meldungenAlleSchliessen;

  /// No description provided for @meldungenVerlaufLeeren.
  ///
  /// In de, this message translates to:
  /// **'Verlauf leeren'**
  String get meldungenVerlaufLeeren;

  /// No description provided for @meldungWiederholt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl}×'**
  String meldungWiederholt(int anzahl);

  /// No description provided for @meldungArtHinweis.
  ///
  /// In de, this message translates to:
  /// **'Hinweis'**
  String get meldungArtHinweis;

  /// No description provided for @meldungArtErfolg.
  ///
  /// In de, this message translates to:
  /// **'Erledigt'**
  String get meldungArtErfolg;

  /// No description provided for @meldungArtWarnung.
  ///
  /// In de, this message translates to:
  /// **'Warnung'**
  String get meldungArtWarnung;

  /// No description provided for @meldungArtFehler.
  ///
  /// In de, this message translates to:
  /// **'Fehler'**
  String get meldungArtFehler;

  /// No description provided for @aktivitaetenTitel.
  ///
  /// In de, this message translates to:
  /// **'Aktivitäten'**
  String get aktivitaetenTitel;

  /// No description provided for @aktivitaetenOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Aktivitäten ansehen'**
  String get aktivitaetenOeffnen;

  /// No description provided for @aktivitaetenVorschlaege.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge'**
  String get aktivitaetenVorschlaege;

  /// No description provided for @aktivitaetenBestaetigte.
  ///
  /// In de, this message translates to:
  /// **'Auf Reisen'**
  String get aktivitaetenBestaetigte;

  /// No description provided for @aktivitaetenOhneReise.
  ///
  /// In de, this message translates to:
  /// **'Für sich'**
  String get aktivitaetenOhneReise;

  /// No description provided for @aktivitaetenLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Aktivität. Wanderungen, Radtouren und Ausflüge werden aus den Aufnahmen eines Tages erkannt – gebraucht werden eine Handvoll verortete Bilder über mindestens eine Dreiviertelstunde.'**
  String get aktivitaetenLeer;

  /// No description provided for @aktivitaetenSuchtNoch.
  ///
  /// In de, this message translates to:
  /// **'Sucht nach Unternehmungen …'**
  String get aktivitaetenSuchtNoch;

  /// No description provided for @aktivitaetenBenennen.
  ///
  /// In de, this message translates to:
  /// **'Aktivität benennen'**
  String get aktivitaetenBenennen;

  /// No description provided for @aktivitaetenUmbenennen.
  ///
  /// In de, this message translates to:
  /// **'Umbenennen'**
  String get aktivitaetenUmbenennen;

  /// No description provided for @aktivitaetenName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get aktivitaetenName;

  /// No description provided for @aktivitaetenLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Aktivität löschen'**
  String get aktivitaetenLoeschen;

  /// No description provided for @aktivitaetenLoeschenFrage.
  ///
  /// In de, this message translates to:
  /// **'„{name}\" aus der Liste nehmen? Die Fotos bleiben, wo sie sind.'**
  String aktivitaetenLoeschenFrage(String name);

  /// No description provided for @aktivitaetenNotiz.
  ///
  /// In de, this message translates to:
  /// **'Notiz'**
  String get aktivitaetenNotiz;

  /// No description provided for @aktivitaetenArtAendern.
  ///
  /// In de, this message translates to:
  /// **'Art ändern'**
  String get aktivitaetenArtAendern;

  /// No description provided for @aktivitaetenStrecke.
  ///
  /// In de, this message translates to:
  /// **'{km} km'**
  String aktivitaetenStrecke(String km);

  /// No description provided for @aktivitaetenDauer.
  ///
  /// In de, this message translates to:
  /// **'{stunden} h {minuten} min'**
  String aktivitaetenDauer(int stunden, int minuten);

  /// No description provided for @aktivitaetenDauerKurz.
  ///
  /// In de, this message translates to:
  /// **'{minuten} min'**
  String aktivitaetenDauerKurz(int minuten);

  /// No description provided for @aktivitaetenAufnahmen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Foto} other{{anzahl} Fotos}}'**
  String aktivitaetenAufnahmen(int anzahl);

  /// No description provided for @aktivitaetenOhneOrt.
  ///
  /// In de, this message translates to:
  /// **'Unterwegs'**
  String get aktivitaetenOhneOrt;

  /// No description provided for @aktivitaetenZuReise.
  ///
  /// In de, this message translates to:
  /// **'Gehört zu: {reise}'**
  String aktivitaetenZuReise(String reise);

  /// No description provided for @aktivitaetenKeineRoute.
  ///
  /// In de, this message translates to:
  /// **'Zu wenige verortete Aufnahmen für eine Strecke.'**
  String get aktivitaetenKeineRoute;

  /// No description provided for @aktivitaetenInDieserReise.
  ///
  /// In de, this message translates to:
  /// **'Unternehmungen'**
  String get aktivitaetenInDieserReise;

  /// No description provided for @reiseartReise.
  ///
  /// In de, this message translates to:
  /// **'Reise'**
  String get reiseartReise;

  /// No description provided for @reisenZusammenfuehren.
  ///
  /// In de, this message translates to:
  /// **'Zusammenführen'**
  String get reisenZusammenfuehren;

  /// No description provided for @reisenZusammenfuehrenAllein.
  ///
  /// In de, this message translates to:
  /// **'Es gibt keine zweite Reise, mit der sich diese zusammenführen liesse.'**
  String get reisenZusammenfuehrenAllein;

  /// No description provided for @reisenZusammenfuehrenTitel.
  ///
  /// In de, this message translates to:
  /// **'Zu „{name}\" hinzufügen'**
  String reisenZusammenfuehrenTitel(String name);

  /// No description provided for @reisenZusammenfuehrenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die gewählten Reisen gehen in „{name}\" auf: Aufnahmen, Unternehmungen, Spuren und Tagesnotizen kommen mit, die Namen der gewählten verschwinden.'**
  String reisenZusammenfuehrenHinweis(String name);

  /// No description provided for @reisenZusammengefuehrt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, one{Eine Reise ging} other{{anzahl} Reisen gingen}} in „{name}\" auf.'**
  String reisenZusammengefuehrt(String name, int anzahl);

  /// No description provided for @reiseartUnternehmung.
  ///
  /// In de, this message translates to:
  /// **'Unternehmung'**
  String get reiseartUnternehmung;

  /// No description provided for @reiseartGeschaeftlich.
  ///
  /// In de, this message translates to:
  /// **'Dienstlich'**
  String get reiseartGeschaeftlich;

  /// No description provided for @reiseartBesuch.
  ///
  /// In de, this message translates to:
  /// **'Besuch'**
  String get reiseartBesuch;

  /// No description provided for @reiseartSonstiges.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get reiseartSonstiges;

  /// No description provided for @reisenArtAendern.
  ///
  /// In de, this message translates to:
  /// **'Art der Reise'**
  String get reisenArtAendern;

  /// No description provided for @reisenAktivitaetAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Unternehmung anlegen'**
  String get reisenAktivitaetAnlegen;

  /// No description provided for @reisenOhneAktivitaeten.
  ///
  /// In de, this message translates to:
  /// **'Noch keine – „Unternehmung anlegen\" macht aus der ganzen Reise oder einem Abschnitt daraus eine.'**
  String get reisenOhneAktivitaeten;

  /// No description provided for @reisenAktivitaetLeer.
  ///
  /// In de, this message translates to:
  /// **'In diesem Zeitraum liegt keine Aufnahme dieser Reise.'**
  String get reisenAktivitaetLeer;

  /// No description provided for @reisenAktivitaetAngelegt.
  ///
  /// In de, this message translates to:
  /// **'Unternehmung „{name}\" angelegt, {anzahl} Aufnahmen.'**
  String reisenAktivitaetAngelegt(String name, int anzahl);

  /// No description provided for @aktivitaetenAngelegt.
  ///
  /// In de, this message translates to:
  /// **'„{name}\" eingetragen.'**
  String aktivitaetenAngelegt(String name);

  /// No description provided for @aktivitaetenEntfernt.
  ///
  /// In de, this message translates to:
  /// **'„{name}\" entfernt.'**
  String aktivitaetenEntfernt(String name);

  /// No description provided for @aufnahmenWahlTitelAktivitaet.
  ///
  /// In de, this message translates to:
  /// **'Fotos der Aktivität'**
  String get aufnahmenWahlTitelAktivitaet;

  /// No description provided for @aufnahmenWahlTitelReise.
  ///
  /// In de, this message translates to:
  /// **'Fotos der Reise'**
  String get aufnahmenWahlTitelReise;

  /// No description provided for @aufnahmenWahlZeitraum.
  ///
  /// In de, this message translates to:
  /// **'Zeitraum ({von} – {bis})'**
  String aufnahmenWahlZeitraum(String von, String bis);

  /// No description provided for @aufnahmenWahlAlle.
  ///
  /// In de, this message translates to:
  /// **'Alle Fotos'**
  String get aufnahmenWahlAlle;

  /// No description provided for @aufnahmenWahlGewaehlt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{nichts gewählt} =1{1 Foto gewählt} other{{anzahl} Fotos gewählt}}'**
  String aufnahmenWahlGewaehlt(num anzahl);

  /// No description provided for @aufnahmenWahlAusserhalb.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 davon ausserhalb der Ansicht} other{{anzahl} davon ausserhalb der Ansicht}}'**
  String aufnahmenWahlAusserhalb(num anzahl);

  /// No description provided for @aufnahmenWahlLeer.
  ///
  /// In de, this message translates to:
  /// **'In diesem Zeitraum liegt kein Foto. Über „Alle Fotos“ lässt sich eines von ausserhalb dazunehmen.'**
  String get aufnahmenWahlLeer;

  /// No description provided for @aufnahmenWahlGeaendert.
  ///
  /// In de, this message translates to:
  /// **'{dazu, plural, =0{} =1{1 Foto dazu} other{{dazu} Fotos dazu}}{weg, plural, =0{} =1{, 1 entfernt} other{, {weg} entfernt}}'**
  String aufnahmenWahlGeaendert(num dazu, num weg);

  /// No description provided for @aufnahmenWahlUnveraendert.
  ///
  /// In de, this message translates to:
  /// **'Nichts geändert.'**
  String get aufnahmenWahlUnveraendert;

  /// No description provided for @aktivitaetenArtNeu.
  ///
  /// In de, this message translates to:
  /// **'Neue Art …'**
  String get aktivitaetenArtNeu;

  /// No description provided for @aktivitaetenArtNeuFrage.
  ///
  /// In de, this message translates to:
  /// **'Wie soll die Art heissen?'**
  String get aktivitaetenArtNeuFrage;

  /// No description provided for @aktArtSpaziergang.
  ///
  /// In de, this message translates to:
  /// **'Spaziergang'**
  String get aktArtSpaziergang;

  /// No description provided for @aktArtWanderung.
  ///
  /// In de, this message translates to:
  /// **'Wanderung'**
  String get aktArtWanderung;

  /// No description provided for @aktArtRadtour.
  ///
  /// In de, this message translates to:
  /// **'Radtour'**
  String get aktArtRadtour;

  /// No description provided for @aktArtAusflug.
  ///
  /// In de, this message translates to:
  /// **'Ausflug'**
  String get aktArtAusflug;

  /// No description provided for @aktArtBesichtigung.
  ///
  /// In de, this message translates to:
  /// **'Besichtigung'**
  String get aktArtBesichtigung;

  /// No description provided for @aktArtBootsfahrt.
  ///
  /// In de, this message translates to:
  /// **'Bootsfahrt'**
  String get aktArtBootsfahrt;

  /// No description provided for @aktArtSonstiges.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get aktArtSonstiges;

  /// No description provided for @aktivitaetenIstEine.
  ///
  /// In de, this message translates to:
  /// **'War eine Unternehmung'**
  String get aktivitaetenIstEine;

  /// No description provided for @aktivitaetenKeine.
  ///
  /// In de, this message translates to:
  /// **'War keine'**
  String get aktivitaetenKeine;

  /// No description provided for @spurHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'GPX-Spur hinzufügen'**
  String get spurHinzufuegen;

  /// No description provided for @spurEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Spur entfernen'**
  String get spurEntfernen;

  /// No description provided for @spurEntferntMeldung.
  ///
  /// In de, this message translates to:
  /// **'Spur entfernt.'**
  String get spurEntferntMeldung;

  /// No description provided for @spurHinzugefuegtMeldung.
  ///
  /// In de, this message translates to:
  /// **'Spur „{name}“ hinzugefügt: {km} km.'**
  String spurHinzugefuegtMeldung(String name, String km);

  /// No description provided for @spurTitel.
  ///
  /// In de, this message translates to:
  /// **'Aufgezeichnete Spur'**
  String get spurTitel;

  /// No description provided for @spurKm.
  ///
  /// In de, this message translates to:
  /// **'{km} km'**
  String spurKm(String km);

  /// No description provided for @spurKennzahlen.
  ///
  /// In de, this message translates to:
  /// **'{km} km · ▲ {auf} m · ▼ {ab} m'**
  String spurKennzahlen(String km, int auf, int ab);

  /// No description provided for @spurKennzahlenOhneHoehe.
  ///
  /// In de, this message translates to:
  /// **'{km} km · keine Höhenangaben'**
  String spurKennzahlenOhneHoehe(String km);

  /// No description provided for @spurPunkte.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Punkte'**
  String spurPunkte(int anzahl);

  /// No description provided for @spurHoehenprofil.
  ///
  /// In de, this message translates to:
  /// **'Höhenprofil'**
  String get spurHoehenprofil;

  /// No description provided for @spurOhneHoehen.
  ///
  /// In de, this message translates to:
  /// **'Diese Datei führt keine Höhen – ohne sie gibt es kein Profil.'**
  String get spurOhneHoehen;

  /// No description provided for @spurProfilBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Höhenprofil über {km} km, von {tief} bis {hoch} Meter, {auf} Meter Aufstieg.'**
  String spurProfilBeschreibung(String km, int tief, int hoch, int auf);

  /// No description provided for @spurSchonDa.
  ///
  /// In de, this message translates to:
  /// **'Diese Aktivität hat schon eine Spur.'**
  String get spurSchonDa;

  /// No description provided for @flugVideo.
  ///
  /// In de, this message translates to:
  /// **'Als Video ausgeben'**
  String get flugVideo;

  /// No description provided for @flugVideoFertig.
  ///
  /// In de, this message translates to:
  /// **'Video gespeichert: {datei}'**
  String flugVideoFertig(String datei);

  /// No description provided for @flugVideoAbgebrochen.
  ///
  /// In de, this message translates to:
  /// **'Ausgabe abgebrochen'**
  String get flugVideoAbgebrochen;

  /// No description provided for @flugVideoKeinWerkzeug.
  ///
  /// In de, this message translates to:
  /// **'Für die Videoausgabe fehlt der Videoschreiber. Unter macOS gehört er zum System, unter Linux und Windows liegt er im Paket – erscheint diese Meldung, ist die Installation unvollständig.'**
  String get flugVideoKeinWerkzeug;

  /// No description provided for @flugVideoFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Videoausgabe ist fehlgeschlagen: {grund}'**
  String flugVideoFehler(String grund);

  /// No description provided for @gelaendeOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Gelände ansehen'**
  String get gelaendeOeffnen;

  /// No description provided for @karteLuftbild.
  ///
  /// In de, this message translates to:
  /// **'Luftbild'**
  String get karteLuftbild;

  /// No description provided for @einstKiTagsZurueck.
  ///
  /// In de, this message translates to:
  /// **'KI-Schlagwörter zurücknehmen'**
  String get einstKiTagsZurueck;

  /// No description provided for @einstKiTagsZurueckText.
  ///
  /// In de, this message translates to:
  /// **'Wird gezählt …'**
  String get einstKiTagsZurueckText;

  /// No description provided for @einstKiTagsZurueckAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} von der Bilderkennung vergeben – von Hand vergebene bleiben'**
  String einstKiTagsZurueckAnzahl(int anzahl);

  /// No description provided for @einstKiTagsZurueckFrage.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Schlagwörter der Bilderkennung werden entfernt. Von Hand vergebene bleiben unangetastet. Danach vergibt die Bilderkennung sie nach der neuen Regel neu.'**
  String einstKiTagsZurueckFrage(int anzahl);

  /// No description provided for @einstKiTagsZurueckJetzt.
  ///
  /// In de, this message translates to:
  /// **'Zurücknehmen'**
  String get einstKiTagsZurueckJetzt;

  /// No description provided for @einstKiTagsZurueckFertig.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Schlagwörter zurückgenommen.'**
  String einstKiTagsZurueckFertig(int anzahl);

  /// No description provided for @papierkorbAusgewaehlt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} ausgewählt'**
  String papierkorbAusgewaehlt(int anzahl);

  /// No description provided for @papierkorbHinweis.
  ///
  /// In de, this message translates to:
  /// **'Zum Wiederherstellen den Pfeil auf dem Bild antippen. Lange drücken wählt mehrere aus.'**
  String get papierkorbHinweis;

  /// No description provided for @aktivitaetenWeitere.
  ///
  /// In de, this message translates to:
  /// **'+{anzahl} weitere'**
  String aktivitaetenWeitere(int anzahl);

  /// No description provided for @einstVorladenTitel.
  ///
  /// In de, this message translates to:
  /// **'Kartengebiete vorladen'**
  String get einstVorladenTitel;

  /// No description provided for @einstVorladenText.
  ///
  /// In de, this message translates to:
  /// **'Holt die Kacheln der eigenen Fotogebiete auf die Platte – danach braucht die Karte dort kein Netz mehr'**
  String get einstVorladenText;

  /// No description provided for @einstVorladenKeineOrte.
  ///
  /// In de, this message translates to:
  /// **'Es gibt noch keine verorteten Aufnahmen.'**
  String get einstVorladenKeineOrte;

  /// No description provided for @einstVorladenBegrenzt.
  ///
  /// In de, this message translates to:
  /// **'Die feinsten Stufen bleiben außen vor – es wären zu viele Kacheln für die gespendeten Kartenserver. Sie kommen beim Ansehen aus dem Netz.'**
  String get einstVorladenBegrenzt;

  /// No description provided for @einstVorladenFrage.
  ///
  /// In de, this message translates to:
  /// **'{gebiete} Gebiete, {kacheln} Kacheln, rund {mb} MB. Das dauert eine Weile und läuft im Hintergrund weiter, solange die Einstellungen offen sind.'**
  String einstVorladenFrage(int gebiete, int kacheln, int mb);

  /// No description provided for @einstVorladenStarten.
  ///
  /// In de, this message translates to:
  /// **'Vorladen'**
  String get einstVorladenStarten;

  /// No description provided for @einstVorladenStand.
  ///
  /// In de, this message translates to:
  /// **'{fertig} von {gesamt}'**
  String einstVorladenStand(int fertig, int gesamt);

  /// No description provided for @einstVorladenFertig.
  ///
  /// In de, this message translates to:
  /// **'{geladen} Kacheln geladen, {fehler} nicht erreichbar.'**
  String einstVorladenFertig(int geladen, int fehler);

  /// No description provided for @mitschnittTitel.
  ///
  /// In de, this message translates to:
  /// **'Kachel-Mitschnitt'**
  String get mitschnittTitel;

  /// No description provided for @mitschnittErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Schreibt für jede Kartenkachel mit, was das Netz wirklich zurückgibt: Statuscode, Ausnahme, Dauer und ob der Server die Verbindung offen lässt. Kacheln aus dem Kartenspeicher tauchen nicht auf – sie kommen nie am Netz an.'**
  String get mitschnittErklaerung;

  /// No description provided for @mitschnittStarten.
  ///
  /// In de, this message translates to:
  /// **'Mitschnitt starten'**
  String get mitschnittStarten;

  /// No description provided for @mitschnittAnhalten.
  ///
  /// In de, this message translates to:
  /// **'Anhalten'**
  String get mitschnittAnhalten;

  /// No description provided for @mitschnittLeeren.
  ///
  /// In de, this message translates to:
  /// **'Leeren'**
  String get mitschnittLeeren;

  /// No description provided for @mitschnittLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Läuft. Jetzt die Karte öffnen und so lange zoomen, bis die grauen Kacheln auftreten.'**
  String get mitschnittLaeuft;

  /// No description provided for @mitschnittAus.
  ///
  /// In de, this message translates to:
  /// **'Angehalten.'**
  String get mitschnittAus;

  /// No description provided for @mitschnittNochNichts.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts mitgeschrieben.'**
  String get mitschnittNochNichts;

  /// No description provided for @mitschnittVerbJeAbruf.
  ///
  /// In de, this message translates to:
  /// **'Verbindungen je Abruf'**
  String get mitschnittVerbJeAbruf;

  /// No description provided for @mitschnittAbrufeJeKachel.
  ///
  /// In de, this message translates to:
  /// **'Abrufe je Kachel'**
  String get mitschnittAbrufeJeKachel;

  /// No description provided for @mitschnittAbrufe.
  ///
  /// In de, this message translates to:
  /// **'Abrufe'**
  String get mitschnittAbrufe;

  /// No description provided for @mitschnittVerbindungen.
  ///
  /// In de, this message translates to:
  /// **'Verbindungen'**
  String get mitschnittVerbindungen;

  /// No description provided for @mitschnittKacheln.
  ///
  /// In de, this message translates to:
  /// **'verschiedene Kacheln'**
  String get mitschnittKacheln;

  /// No description provided for @mitschnittGeglueckt.
  ///
  /// In de, this message translates to:
  /// **'geglückt'**
  String get mitschnittGeglueckt;

  /// No description provided for @mitschnittFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'fehlgeschlagen'**
  String get mitschnittFehlgeschlagen;

  /// No description provided for @mitschnittAbgebrochen.
  ///
  /// In de, this message translates to:
  /// **'abgebrochen'**
  String get mitschnittAbgebrochen;

  /// No description provided for @mitschnittWiederholte.
  ///
  /// In de, this message translates to:
  /// **'mehrfach geholt'**
  String get mitschnittWiederholte;

  /// No description provided for @mitschnittOhneDauer.
  ///
  /// In de, this message translates to:
  /// **'Server schloss die Verbindung'**
  String get mitschnittOhneDauer;

  /// No description provided for @mitschnittStatusTitel.
  ///
  /// In de, this message translates to:
  /// **'Statuscodes'**
  String get mitschnittStatusTitel;

  /// No description provided for @mitschnittFehlerTitel.
  ///
  /// In de, this message translates to:
  /// **'Fehler'**
  String get mitschnittFehlerTitel;

  /// No description provided for @mitschnittLetzteTitel.
  ///
  /// In de, this message translates to:
  /// **'Die letzten Abrufe'**
  String get mitschnittLetzteTitel;

  /// No description provided for @mitschnittKopieren.
  ///
  /// In de, this message translates to:
  /// **'Bericht kopieren'**
  String get mitschnittKopieren;

  /// No description provided for @mitschnittKopiert.
  ///
  /// In de, this message translates to:
  /// **'Der Bericht liegt in der Zwischenablage.'**
  String get mitschnittKopiert;

  /// No description provided for @einstMitschnittTitel.
  ///
  /// In de, this message translates to:
  /// **'Kachel-Mitschnitt'**
  String get einstMitschnittTitel;

  /// No description provided for @einstMitschnittText.
  ///
  /// In de, this message translates to:
  /// **'Aufzeichnen, was beim Laden der Karte wirklich passiert.'**
  String get einstMitschnittText;

  /// No description provided for @mitschnittDauer.
  ///
  /// In de, this message translates to:
  /// **'Im Mittel {ms} ms, längste {max} ms'**
  String mitschnittDauer(int ms, int max);

  /// No description provided for @mitschnittDaten.
  ///
  /// In de, this message translates to:
  /// **'{mb} MB geladen'**
  String mitschnittDaten(String mb);

  /// No description provided for @mitschnittVerworfen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} ältere Einträge sind der Grenze zum Opfer gefallen.'**
  String mitschnittVerworfen(int anzahl);

  /// No description provided for @mitschnittMalGeholt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl}x'**
  String mitschnittMalGeholt(int anzahl);

  /// No description provided for @aufgTitel.
  ///
  /// In de, this message translates to:
  /// **'Aufgaben'**
  String get aufgTitel;

  /// No description provided for @aufgModusAlle.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get aufgModusAlle;

  /// No description provided for @aufgErstellen.
  ///
  /// In de, this message translates to:
  /// **'Aufgabe erstellen'**
  String get aufgErstellen;

  /// No description provided for @aufgErstellenText.
  ///
  /// In de, this message translates to:
  /// **'Mehrere Aufgaben auf einmal einreihen. Sie laufen der Reihe nach ab – wie viele nebeneinander, steht unter „Gleichzeitige Ausführungen verwalten\".'**
  String get aufgErstellenText;

  /// No description provided for @aufgEinreihen.
  ///
  /// In de, this message translates to:
  /// **'Einreihen'**
  String get aufgEinreihen;

  /// No description provided for @aufgGleichzeitigTitel.
  ///
  /// In de, this message translates to:
  /// **'Gleichzeitige Ausführungen verwalten'**
  String get aufgGleichzeitigTitel;

  /// No description provided for @aufgGleichzeitigText.
  ///
  /// In de, this message translates to:
  /// **'Wie viele rechenintensive Aufgaben nebeneinander laufen dürfen. Jede hält ein KI-Modell im Speicher und liest dieselben Fotos noch einmal von der Platte – mehr ist nicht immer schneller. Aufgaben ohne Modell laufen ohnehin sofort.'**
  String get aufgGleichzeitigText;

  /// No description provided for @aufgDatumText.
  ///
  /// In de, this message translates to:
  /// **'Liest bei RAW-Aufnahmen und Videos das Aufnahmedatum aus der Datei nach und rückt sie im Zeitstrahl an die richtige Stelle. Schreibt Daten um und verschiebt Dateien – deshalb mit Rückfrage.'**
  String get aufgDatumText;

  /// No description provided for @aufgAblageTitel.
  ///
  /// In de, this message translates to:
  /// **'Ablage nach Datum ordnen'**
  String get aufgAblageTitel;

  /// No description provided for @aufgAblageText.
  ///
  /// In de, this message translates to:
  /// **'Legt Aufnahmen in den Ordner ihres Aufnahmemonats, wenn sie dort nicht liegen, und legt liegengebliebene .xmp-Beipackzettel wieder neben ihr Foto. Ändert kein Datum – nur den Ort auf der Platte. Verschiebt Dateien, deshalb mit Rückfrage.'**
  String get aufgAblageText;

  /// No description provided for @werkzOrdneAblage.
  ///
  /// In de, this message translates to:
  /// **'Ordne die Ablage …'**
  String get werkzOrdneAblage;

  /// No description provided for @werkzAblageStimmt.
  ///
  /// In de, this message translates to:
  /// **'Jede Aufnahme liegt im Ordner ihres Datums.'**
  String get werkzAblageStimmt;

  /// No description provided for @werkzAblageBilanz.
  ///
  /// In de, this message translates to:
  /// **'{verschoben} von {gesamt} umgelegt'**
  String werkzAblageBilanz(int verschoben, int gesamt);

  /// No description provided for @werkzAblageFrageTitel.
  ///
  /// In de, this message translates to:
  /// **'Ablage neu ordnen?'**
  String get werkzAblageFrageTitel;

  /// No description provided for @werkzAblageFrage.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmen, deren Ordner nicht zu ihrem Aufnahmedatum passt, werden in den richtigen Monatsordner verschoben. Die Aufnahmedaten selbst bleiben unverändert. In der App ändert sich dadurch nichts Sichtbares – wohl aber die Ordnerstruktur der Bibliothek auf der Platte.'**
  String get werkzAblageFrage;

  /// No description provided for @werkzAblageStarten.
  ///
  /// In de, this message translates to:
  /// **'Ablage ordnen'**
  String get werkzAblageStarten;

  /// No description provided for @aufgOffeneFotos.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Fotos offen'**
  String aufgOffeneFotos(int anzahl);

  /// No description provided for @aufgEingereiht.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Aufgaben eingereiht.'**
  String aufgEingereiht(int anzahl);

  /// No description provided for @werkzZuAufgabenText.
  ///
  /// In de, this message translates to:
  /// **'Gesichter, Vorschaubilder, Texterkennung, Orte, Schlagwörter und alles Weitere, was einen Durchgang über die Bibliothek startet. Sie stehen dort und nur dort.'**
  String get werkzZuAufgabenText;

  /// No description provided for @aufgVorschauTitel.
  ///
  /// In de, this message translates to:
  /// **'Vorschaubilder erzeugen'**
  String get aufgVorschauTitel;

  /// No description provided for @sperreTitel.
  ///
  /// In de, this message translates to:
  /// **'Diese Bibliothek ist bereits geöffnet'**
  String get sperreTitel;

  /// No description provided for @sperreText.
  ///
  /// In de, this message translates to:
  /// **'Ein anderes Fenster von Photo Vault arbeitet gerade mit denselben Daten. Zwei Fenster auf einer Bibliothek zeigen verschiedene Stände und lassen Hintergrundaufgaben doppelt laufen.\n\nEs ist nichts kaputtgegangen – diese Bibliothek wird nur nicht ein zweites Mal geöffnet.'**
  String get sperreText;

  /// No description provided for @sperreOrt.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get sperreOrt;

  /// No description provided for @sperreErneut.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get sperreErneut;

  /// No description provided for @sperreNochBelegt.
  ///
  /// In de, this message translates to:
  /// **'Sie ist weiterhin geöffnet.'**
  String get sperreNochBelegt;

  /// No description provided for @sperreAndere.
  ///
  /// In de, this message translates to:
  /// **'Andere Bibliothek öffnen'**
  String get sperreAndere;

  /// No description provided for @sperreBeenden.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault beenden'**
  String get sperreBeenden;

  /// No description provided for @sperreAuswahlTitel.
  ///
  /// In de, this message translates to:
  /// **'Andere Bibliothek öffnen'**
  String get sperreAuswahlTitel;

  /// No description provided for @sperreAuswahlLeer.
  ///
  /// In de, this message translates to:
  /// **'Es ist keine weitere Bibliothek eingetragen.'**
  String get sperreAuswahlLeer;

  /// No description provided for @personVorschlag.
  ///
  /// In de, this message translates to:
  /// **'Vorschlag der Wiedererkennung'**
  String get personVorschlag;

  /// No description provided for @personSuchenOderAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Person suchen oder neu anlegen'**
  String get personSuchenOderAnlegen;

  /// No description provided for @allgLeeren.
  ///
  /// In de, this message translates to:
  /// **'Leeren'**
  String get allgLeeren;

  /// No description provided for @personNochKeine.
  ///
  /// In de, this message translates to:
  /// **'Es gibt noch keine Person. Tippe einen Namen ein, um die erste anzulegen.'**
  String get personNochKeine;

  /// No description provided for @personKeinTreffer.
  ///
  /// In de, this message translates to:
  /// **'Keine Person heisst „{suche}“. Der Knopf legt sie neu an.'**
  String personKeinTreffer(String suche);

  /// No description provided for @personAnlegenAktion.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ anlegen'**
  String personAnlegenAktion(String name);

  /// No description provided for @viewerGesichtAufziehen.
  ///
  /// In de, this message translates to:
  /// **'Gesicht nachtragen – Rahmen aufziehen'**
  String get viewerGesichtAufziehen;

  /// No description provided for @viewerGesichtAufziehenEnde.
  ///
  /// In de, this message translates to:
  /// **'Nachtragen beenden'**
  String get viewerGesichtAufziehenEnde;

  /// No description provided for @viewerBeiseitegelegteZeigen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ignoriertes Gesicht zeigen} other{{anzahl} ignorierte Gesichter zeigen}}'**
  String viewerBeiseitegelegteZeigen(int anzahl);

  /// No description provided for @viewerBeiseitegelegteVerbergen.
  ///
  /// In de, this message translates to:
  /// **'Ignorierte Gesichter verbergen'**
  String get viewerBeiseitegelegteVerbergen;

  /// No description provided for @viewerGesichtNachtragen.
  ///
  /// In de, this message translates to:
  /// **'Nachgetragenes Gesicht benennen'**
  String get viewerGesichtNachtragen;

  /// No description provided for @viewerRahmenZuKlein.
  ///
  /// In de, this message translates to:
  /// **'Der Rahmen ist zu klein. Ziehe einen Kasten um das Gesicht.'**
  String get viewerRahmenZuKlein;

  /// No description provided for @viewerRahmenNichtLesbar.
  ///
  /// In de, this message translates to:
  /// **'Das Foto liess sich nicht lesen – kein Gesicht angelegt.'**
  String get viewerRahmenNichtLesbar;

  /// No description provided for @viewerAufziehenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ziehe einen Rahmen um das fehlende Gesicht.'**
  String get viewerAufziehenHinweis;

  /// No description provided for @karteEigene.
  ///
  /// In de, this message translates to:
  /// **'Eigene Karte'**
  String get karteEigene;

  /// No description provided for @eigeneOrte.
  ///
  /// In de, this message translates to:
  /// **'Eigene Orte'**
  String get eigeneOrte;

  /// No description provided for @eigeneOrteLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine eigenen Orte. Ein Rechtsklick oder langes Drücken auf die Karte legt einen an.'**
  String get eigeneOrteLeer;

  /// No description provided for @eigenerOrtNeu.
  ///
  /// In de, this message translates to:
  /// **'Eigenen Ort hier anlegen'**
  String get eigenerOrtNeu;

  /// No description provided for @eigenerOrtBearbeiten.
  ///
  /// In de, this message translates to:
  /// **'Eigenen Ort bearbeiten'**
  String get eigenerOrtBearbeiten;

  /// No description provided for @eigenerOrtName.
  ///
  /// In de, this message translates to:
  /// **'Name, etwa „Zuhause“ oder „Kita“'**
  String get eigenerOrtName;

  /// No description provided for @eigenerOrtRadius.
  ///
  /// In de, this message translates to:
  /// **'Radius: {radius}'**
  String eigenerOrtRadius(String radius);

  /// No description provided for @eigenerOrtPrivatzone.
  ///
  /// In de, this message translates to:
  /// **'Privatzone'**
  String get eigenerOrtPrivatzone;

  /// No description provided for @eigenerOrtPrivatzoneHinweis.
  ///
  /// In de, this message translates to:
  /// **'Wer Fotos aus diesem Kreis bekommt – Export, Teilen, Freigabe-Link, geteiltes Album, Partner –, bekommt sie ohne Ort, auch wenn „Ort mitgeben“ an ist.'**
  String get eigenerOrtPrivatzoneHinweis;

  /// No description provided for @eigenerOrtZuhause.
  ///
  /// In de, this message translates to:
  /// **'Mein Zuhause'**
  String get eigenerOrtZuhause;

  /// No description provided for @eigenerOrtZuhauseHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die Reiseerkennung rechnet von hier aus, statt das Zuhause aus den Fotos zu schätzen.'**
  String get eigenerOrtZuhauseHinweis;

  /// No description provided for @eigenerOrtLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Ort löschen'**
  String get eigenerOrtLoeschen;

  /// No description provided for @eigenerOrtGeloescht.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ gelöscht'**
  String eigenerOrtGeloescht(String name);

  /// No description provided for @eigenerOrtFotos.
  ///
  /// In de, this message translates to:
  /// **'Fotos darin zeigen'**
  String get eigenerOrtFotos;

  /// No description provided for @eigenerOrtImInfo.
  ///
  /// In de, this message translates to:
  /// **'Eigener Ort'**
  String get eigenerOrtImInfo;

  /// No description provided for @einstEigeneKarteTitel.
  ///
  /// In de, this message translates to:
  /// **'Eigene Kartenquelle'**
  String get einstEigeneKarteTitel;

  /// No description provided for @einstEigeneKarteText.
  ///
  /// In de, this message translates to:
  /// **'Die mitgelieferten Karten hören früh auf: OpenStreetMap liefert echte Kacheln bis Stufe 19, OpenTopoMap bis 17. Wer Hausnummern, Gebäudeumrisse oder ein Luftbild braucht, trägt hier eine eigene Quelle ein. Sie erscheint danach als vierter Eintrag im Kartenmenü.'**
  String get einstEigeneKarteText;

  /// No description provided for @einstEigeneKarteAktiv.
  ///
  /// In de, this message translates to:
  /// **'{name} ist eingerichtet'**
  String einstEigeneKarteAktiv(String name);

  /// No description provided for @einstEigeneKarteOhne.
  ///
  /// In de, this message translates to:
  /// **'Keine eigene Quelle eingerichtet'**
  String get einstEigeneKarteOhne;

  /// No description provided for @einstEigeneKarteVorlage.
  ///
  /// In de, this message translates to:
  /// **'Vorlage übernehmen'**
  String get einstEigeneKarteVorlage;

  /// No description provided for @einstEigeneKarteVorlageGemessen.
  ///
  /// In de, this message translates to:
  /// **'bis Stufe {stufe}, nachgemessen'**
  String einstEigeneKarteVorlageGemessen(String stufe);

  /// No description provided for @einstEigeneKarteVorlageLautAnbieter.
  ///
  /// In de, this message translates to:
  /// **'bis Stufe {stufe}, laut Anbieter'**
  String einstEigeneKarteVorlageLautAnbieter(String stufe);

  /// No description provided for @einstEigeneKarteName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get einstEigeneKarteName;

  /// No description provided for @einstEigeneKarteAdresse.
  ///
  /// In de, this message translates to:
  /// **'Kacheladresse'**
  String get einstEigeneKarteAdresse;

  /// No description provided for @einstEigeneKarteAdresseHinweis.
  ///
  /// In de, this message translates to:
  /// **'https://…/{muster}.png'**
  String einstEigeneKarteAdresseHinweis(String muster);

  /// No description provided for @einstEigeneKarteNennung.
  ///
  /// In de, this message translates to:
  /// **'Namensnennung'**
  String get einstEigeneKarteNennung;

  /// No description provided for @einstEigeneKarteNennungHinweis.
  ///
  /// In de, this message translates to:
  /// **'© Anbieter, © OpenStreetMap contributors'**
  String get einstEigeneKarteNennungHinweis;

  /// No description provided for @einstEigeneKarteStufe.
  ///
  /// In de, this message translates to:
  /// **'Höchste Zoomstufe'**
  String get einstEigeneKarteStufe;

  /// No description provided for @einstEigeneKarteSchluesselHinweis.
  ///
  /// In de, this message translates to:
  /// **'Der Schlüssel gehört mit in die Adresse – ersetze {marke} durch deinen eigenen.'**
  String einstEigeneKarteSchluesselHinweis(String marke);

  /// No description provided for @einstEigeneKarteWoher.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel gibt es bei {quelle}'**
  String einstEigeneKarteWoher(String quelle);

  /// No description provided for @einstEigeneKarteSitzung.
  ///
  /// In de, this message translates to:
  /// **'Google-Sitzung holen'**
  String get einstEigeneKarteSitzung;

  /// No description provided for @einstEigeneKarteSitzungText.
  ///
  /// In de, this message translates to:
  /// **'Google liefert Kacheln erst nach einer Sitzungskennung. Trage deinen Schlüssel in die Adresse ein und hole sie hier; sie hält rund zwei Wochen.'**
  String get einstEigeneKarteSitzungText;

  /// No description provided for @einstEigeneKarteSitzungOk.
  ///
  /// In de, this message translates to:
  /// **'Sitzung geholt und in die Adresse eingesetzt'**
  String get einstEigeneKarteSitzungOk;

  /// No description provided for @einstEigeneKarteSitzungFehler.
  ///
  /// In de, this message translates to:
  /// **'Google gab keine Sitzung: {fehler}'**
  String einstEigeneKarteSitzungFehler(String fehler);

  /// No description provided for @einstEigeneKarteSitzungOhneSchluessel.
  ///
  /// In de, this message translates to:
  /// **'In der Adresse steht noch kein Schlüssel'**
  String get einstEigeneKarteSitzungOhneSchluessel;

  /// No description provided for @einstEigeneKarteEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Quelle entfernen'**
  String get einstEigeneKarteEntfernen;

  /// No description provided for @einstEigeneKarteGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Eigene Kartenquelle gespeichert'**
  String get einstEigeneKarteGespeichert;

  /// No description provided for @einstEigeneKarteEntfernt.
  ///
  /// In de, this message translates to:
  /// **'Eigene Kartenquelle entfernt'**
  String get einstEigeneKarteEntfernt;

  /// No description provided for @einstEigeneKarteFehlerLeer.
  ///
  /// In de, this message translates to:
  /// **'Ohne Adresse geht es nicht'**
  String get einstEigeneKarteFehlerLeer;

  /// No description provided for @einstEigeneKarteFehlerHttp.
  ///
  /// In de, this message translates to:
  /// **'Die Adresse muss mit http:// oder https:// anfangen'**
  String get einstEigeneKarteFehlerHttp;

  /// No description provided for @einstEigeneKarteFehlerPlatzhalter.
  ///
  /// In de, this message translates to:
  /// **'In der Adresse fehlen {teile}'**
  String einstEigeneKarteFehlerPlatzhalter(String teile);

  /// No description provided for @einstEigeneKarteFehlerUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'Die Adresse enthält einen Platzhalter in geschweiften Klammern, den die Karte nicht kennt – erlaubt sind nur {teile}'**
  String einstEigeneKarteFehlerUnbekannt(String teile);

  /// No description provided for @einstEigeneKarteFehlerNennung.
  ///
  /// In de, this message translates to:
  /// **'Die Namensnennung ist eine Lizenzauflage und darf nicht leer bleiben'**
  String get einstEigeneKarteFehlerNennung;

  /// No description provided for @einstEigeneKarteWarnungTitel.
  ///
  /// In de, this message translates to:
  /// **'Bevor du eine fremde Kartenquelle einschaltest'**
  String get einstEigeneKarteWarnungTitel;

  /// No description provided for @einstEigeneKarteWarnungUebermittlung.
  ///
  /// In de, this message translates to:
  /// **'Jede Kachel ist ein Abruf bei diesem Anbieter. Er sieht daran, welchen Ausschnitt der Welt du dir gerade ansiehst, wie tief du hineinzoomst und wie lange du bleibst. Bei den mitgelieferten Karten steht am anderen Ende ein gespendeter Server ohne Konto – hier steht ein Schlüssel, der auf dich ausgestellt ist.'**
  String get einstEigeneKarteWarnungUebermittlung;

  /// No description provided for @einstEigeneKarteWarnungOffline.
  ///
  /// In de, this message translates to:
  /// **'Angesehene Kacheln bleiben auf der Platte und stehen auch ohne Netz wieder zur Verfügung; das Vorladen ganzer Gebiete gilt ebenso für diese Quelle. Ohne Vorladen bleibt ohne Netz grau, was du noch nie angesehen hast.'**
  String get einstEigeneKarteWarnungOffline;

  /// No description provided for @einstEigeneKarteWarnungBedingungen.
  ///
  /// In de, this message translates to:
  /// **'Wie weit ein Anbieter das Zwischenspeichern erlaubt, steht in seinen Nutzungsregeln – manche gestatten es befristet, manche gar nicht, und Google untersagt die Offline-Nutzung ausdrücklich. Genau das tut diese App: Kacheln behalten und ohne Netz wieder zeigen. Ob das für deinen Anbieter zulässig ist, kann dir die App nicht abnehmen.'**
  String get einstEigeneKarteWarnungBedingungen;

  /// No description provided for @einstEigeneKarteWarnungAnnehmen.
  ///
  /// In de, this message translates to:
  /// **'Verstanden, einschalten'**
  String get einstEigeneKarteWarnungAnnehmen;

  /// No description provided for @einstEigeneKarteFehlerSchluessel.
  ///
  /// In de, this message translates to:
  /// **'In der Adresse steht noch die Marke aus der Vorlage – setze dort deinen eigenen Schlüssel ein'**
  String get einstEigeneKarteFehlerSchluessel;

  /// No description provided for @aufnahmenHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Fotos hinzufügen'**
  String get aufnahmenHinzufuegen;

  /// No description provided for @aufnahmenAusAktivitaetEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Aus der Aktivität entfernen'**
  String get aufnahmenAusAktivitaetEntfernen;

  /// No description provided for @aufnahmenAusReiseEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Aus der Reise entfernen'**
  String get aufnahmenAusReiseEntfernen;

  /// No description provided for @aufnahmenEntferntAktivitaet.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Foto(s) aus der Aktivität entfernt'**
  String aufnahmenEntferntAktivitaet(int anzahl);

  /// No description provided for @aufnahmenEntferntReise.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Foto(s) aus der Reise entfernt'**
  String aufnahmenEntferntReise(int anzahl);

  /// No description provided for @auswAuswaehlen.
  ///
  /// In de, this message translates to:
  /// **'Auswählen'**
  String get auswAuswaehlen;

  /// No description provided for @einstKartenquellenTitel.
  ///
  /// In de, this message translates to:
  /// **'Verfügbare Kartenquellen'**
  String get einstKartenquellenTitel;

  /// No description provided for @einstKartenquellenText.
  ///
  /// In de, this message translates to:
  /// **'Wie tief eine Karte trägt, entscheidet der Anbieter – darüber vergrössert die App nur noch. Die Angabe in Metern ist die Breite von hundert Bildpunkten auf mittlerer Breite; bei 300 m erkennt man Strassenzüge, bei 20 m einzelne Häuser.'**
  String get einstKartenquellenText;

  /// No description provided for @einstKartenquellenMitgeliefert.
  ///
  /// In de, this message translates to:
  /// **'mitgeliefert'**
  String get einstKartenquellenMitgeliefert;

  /// No description provided for @einstKartenquellenVorlage.
  ///
  /// In de, this message translates to:
  /// **'Vorlage'**
  String get einstKartenquellenVorlage;

  /// No description provided for @einstKartenquellenTiefe.
  ///
  /// In de, this message translates to:
  /// **'bis Stufe {stufe} · rund {meter}'**
  String einstKartenquellenTiefe(String stufe, String meter);

  /// No description provided for @einstKartenquellenGemessen.
  ///
  /// In de, this message translates to:
  /// **'nachgemessen'**
  String get einstKartenquellenGemessen;

  /// No description provided for @einstKartenquellenLautAnbieter.
  ///
  /// In de, this message translates to:
  /// **'laut Anbieter'**
  String get einstKartenquellenLautAnbieter;

  /// No description provided for @einstKartenquellenSchluessel.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel nötig'**
  String get einstKartenquellenSchluessel;

  /// No description provided for @einstKartenquellenHochaufloesend.
  ///
  /// In de, this message translates to:
  /// **'liefert doppelte Auflösung'**
  String get einstKartenquellenHochaufloesend;

  /// No description provided for @einstKartenquellenSimuliert.
  ///
  /// In de, this message translates to:
  /// **'doppelte Auflösung wird nachgebildet'**
  String get einstKartenquellenSimuliert;

  /// No description provided for @einstKartenquellenKnoepfe.
  ///
  /// In de, this message translates to:
  /// **'Der Knopf rechts macht eine Karte zur Standardansicht – bei einer Vorlage ohne Schlüssel schaltet er sie zugleich ein. Das Vorladen weiter unten füllt den Vorrat danach für genau diese Karte.'**
  String get einstKartenquellenKnoepfe;

  /// No description provided for @einstKartenquellenSeite.
  ///
  /// In de, this message translates to:
  /// **'Seite des Anbieters öffnen'**
  String get einstKartenquellenSeite;

  /// No description provided for @einstKartenquellenSeiteFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Seite liess sich nicht öffnen: {adresse}'**
  String einstKartenquellenSeiteFehler(String adresse);

  /// No description provided for @einstKartenquellenStandard.
  ///
  /// In de, this message translates to:
  /// **'Standard'**
  String get einstKartenquellenStandard;

  /// No description provided for @einstKartenquellenAlsStandard.
  ///
  /// In de, this message translates to:
  /// **'Als Standard'**
  String get einstKartenquellenAlsStandard;

  /// No description provided for @einstKartenquellenAlsStandardHinweis.
  ///
  /// In de, this message translates to:
  /// **'Diese Karte zeigen, sobald die Kartenansicht das nächste Mal geöffnet wird'**
  String get einstKartenquellenAlsStandardHinweis;

  /// No description provided for @einstKartenquellenStandardGesetzt.
  ///
  /// In de, this message translates to:
  /// **'{name} ist ab dem nächsten Öffnen der Karte die Standardansicht.'**
  String einstKartenquellenStandardGesetzt(String name);

  /// No description provided for @einstKartenquellenUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get einstKartenquellenUebernehmen;

  /// No description provided for @einstKartenquellenUebernehmenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Diese Quelle als eigene Karte einschalten und als Standard merken'**
  String get einstKartenquellenUebernehmenHinweis;

  /// No description provided for @einstKartenquellenUebernommen.
  ///
  /// In de, this message translates to:
  /// **'{name} ist eingeschaltet und ab dem nächsten Öffnen der Karte die Standardansicht.'**
  String einstKartenquellenUebernommen(String name);

  /// No description provided for @einstKartenquellenEintragen.
  ///
  /// In de, this message translates to:
  /// **'Eintragen'**
  String get einstKartenquellenEintragen;

  /// No description provided for @einstKartenquellenEintragenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Diese Vorlage unten ins Formular schreiben – der Schlüssel fehlt dann noch'**
  String get einstKartenquellenEintragenHinweis;

  /// No description provided for @einstKartenquellenEingetragen.
  ///
  /// In de, this message translates to:
  /// **'{name} steht unten im Formular. Trage deinen Schlüssel ein und speichere.'**
  String einstKartenquellenEingetragen(String name);

  /// No description provided for @aufgDatumsherkunftTitel.
  ///
  /// In de, this message translates to:
  /// **'Herkunft der Aufnahmedaten'**
  String get aufgDatumsherkunftTitel;

  /// No description provided for @aufgDatumsherkunftText.
  ///
  /// In de, this message translates to:
  /// **'Sieht in jeder Datei nach, ob wirklich ein Aufnahmedatum darin steht. Wo keines steht, stammt das Datum aus dem Dateisystem – also vom letzten Kopieren, nicht vom Auslösen. Diese Aufnahmen werden gekennzeichnet und aus Erinnerungen und Serien herausgehalten. Im selben Zug wird der Zeitzonenversatz gelesen, den jede vierte Datei trägt.'**
  String get aufgDatumsherkunftText;

  /// No description provided for @werkzPruefeDatumsherkunft.
  ///
  /// In de, this message translates to:
  /// **'Prüfe, woher die Aufnahmedaten stammen …'**
  String get werkzPruefeDatumsherkunft;

  /// No description provided for @werkzAlleDatumGeprueft.
  ///
  /// In de, this message translates to:
  /// **'Bei allen Aufnahmen wurde schon nachgesehen.'**
  String get werkzAlleDatumGeprueft;

  /// No description provided for @infoDatumGeschaetzt.
  ///
  /// In de, this message translates to:
  /// **'Datum geschätzt – die Datei trägt keines'**
  String get infoDatumGeschaetzt;

  /// No description provided for @infoDatumGeschaetztKurz.
  ///
  /// In de, this message translates to:
  /// **'geschätzt'**
  String get infoDatumGeschaetztKurz;

  /// No description provided for @sucheDatumGeschaetzt.
  ///
  /// In de, this message translates to:
  /// **'Nur mit geschätztem Datum'**
  String get sucheDatumGeschaetzt;

  /// No description provided for @ortVorschlagTitel.
  ///
  /// In de, this message translates to:
  /// **'Orte von Nachbarn'**
  String get ortVorschlagTitel;

  /// No description provided for @ortVorschlagErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Diese Aufnahmen tragen keinen Ort – aber die Aufnahmen kurz davor und danach tun es, und sie sind sich einig. Übernommene Orte werden als geerbt gekennzeichnet: Sie sind eine begründete Vermutung, keine Messung.'**
  String get ortVorschlagErklaerung;

  /// No description provided for @ortVorschlagKeine.
  ///
  /// In de, this message translates to:
  /// **'Keine Aufnahme lässt sich über ihre Nachbarn verorten.'**
  String get ortVorschlagKeine;

  /// No description provided for @ortVorschlagAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme} other{{n} Aufnahmen}}'**
  String ortVorschlagAnzahl(int n);

  /// No description provided for @ortVorschlagBegruendung.
  ///
  /// In de, this message translates to:
  /// **'{nachbarn, plural, =1{1 verorteter Nachbar} other{{nachbarn} verortete Nachbarn}}, höchstens {minuten} Minuten entfernt'**
  String ortVorschlagBegruendung(int nachbarn, int minuten);

  /// No description provided for @ortVorschlagAlleUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Alle {n} übernehmen'**
  String ortVorschlagAlleUebernehmen(int n);

  /// No description provided for @ortVorschlagAlleFrageTitel.
  ///
  /// In de, this message translates to:
  /// **'Alle Vorschläge übernehmen?'**
  String get ortVorschlagAlleFrageTitel;

  /// No description provided for @ortVorschlagAlleFrage.
  ///
  /// In de, this message translates to:
  /// **'{gruppen} Gruppen mit zusammen {aufnahmen} Aufnahmen bekommen den Ort ihrer Nachbarn. Der Ort bleibt als geerbt gekennzeichnet und lässt sich einzeln wieder entfernen.'**
  String ortVorschlagAlleFrage(int gruppen, int aufnahmen);

  /// No description provided for @ortVorschlagWerkzTitel.
  ///
  /// In de, this message translates to:
  /// **'Orte von Nachbarn erben'**
  String get ortVorschlagWerkzTitel;

  /// No description provided for @ortVorschlagWerkzText.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmen ohne Ort, deren zeitliche Nachbarn alle am selben Ort waren.'**
  String get ortVorschlagWerkzText;

  /// No description provided for @infoOrtGeerbt.
  ///
  /// In de, this message translates to:
  /// **'Von den Nachbaraufnahmen geerbt'**
  String get infoOrtGeerbt;

  /// No description provided for @aufgVideobilderTitel.
  ///
  /// In de, this message translates to:
  /// **'Videos: mehr als ein Standbild'**
  String get aufgVideobilderTitel;

  /// No description provided for @aufgVideobilderText.
  ///
  /// In de, this message translates to:
  /// **'Ein Video wurde bisher aus einem einzigen Standbild ausgewertet. Ab zehn Sekunden Laufzeit werden bis zu fünf über die Länge verteilte Bilder ausgewertet – für die Suche, die Schlagwörter und die Gesichter. Die Bilder werden nicht aufgehoben.'**
  String get aufgVideobilderText;

  /// No description provided for @werkzVideobilder.
  ///
  /// In de, this message translates to:
  /// **'Werte weitere Standbilder aus …'**
  String get werkzVideobilder;

  /// No description provided for @werkzAlleVideobilder.
  ///
  /// In de, this message translates to:
  /// **'Bei allen Videos wurde schon nachgesehen.'**
  String get werkzAlleVideobilder;

  /// No description provided for @suchoptIso.
  ///
  /// In de, this message translates to:
  /// **'ISO'**
  String get suchoptIso;

  /// No description provided for @startFehlerTitel.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek konnte nicht geöffnet werden'**
  String get startFehlerTitel;

  /// No description provided for @startFehlerText.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault ist beim Start auf einen Fehler gestoßen. Die technischen Einzelheiten helfen bei der Fehlersuche.'**
  String get startFehlerText;

  /// No description provided for @startFehlerErneut.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get startFehlerErneut;

  /// No description provided for @befehlspaletteTitel.
  ///
  /// In de, this message translates to:
  /// **'Suchen und springen'**
  String get befehlspaletteTitel;

  /// No description provided for @befehlspaletteHinweis.
  ///
  /// In de, this message translates to:
  /// **'Bereich, Person, Album, Ort, Reise oder Schlagwort'**
  String get befehlspaletteHinweis;

  /// No description provided for @befehlspaletteLeer.
  ///
  /// In de, this message translates to:
  /// **'Nichts Passendes gefunden'**
  String get befehlspaletteLeer;

  /// No description provided for @befehlspalettePraefixe.
  ///
  /// In de, this message translates to:
  /// **'@ Personen · # Schlagwörter · / Alben · > Befehle'**
  String get befehlspalettePraefixe;

  /// No description provided for @befehlspaletteBefehle.
  ///
  /// In de, this message translates to:
  /// **'Befehle'**
  String get befehlspaletteBefehle;

  /// No description provided for @befehlspaletteSchlagwoerter.
  ///
  /// In de, this message translates to:
  /// **'Schlagwörter'**
  String get befehlspaletteSchlagwoerter;

  /// No description provided for @befehlspaletteLand.
  ///
  /// In de, this message translates to:
  /// **'Land'**
  String get befehlspaletteLand;

  /// No description provided for @befehlspaletteIntelligent.
  ///
  /// In de, this message translates to:
  /// **'Intelligentes Album'**
  String get befehlspaletteIntelligent;

  /// No description provided for @befehlspaletteGeteilt.
  ///
  /// In de, this message translates to:
  /// **'Geteilt von {name}'**
  String befehlspaletteGeteilt(String name);

  /// No description provided for @befehlspaletteSatz.
  ///
  /// In de, this message translates to:
  /// **'„{text}“ als Satz suchen'**
  String befehlspaletteSatz(String text);

  /// No description provided for @kuerzelBefehlspalette.
  ///
  /// In de, this message translates to:
  /// **'Suchen und springen: Bereiche, Personen, Alben, Orte'**
  String get kuerzelBefehlspalette;

  /// No description provided for @gesundheitTitel.
  ///
  /// In de, this message translates to:
  /// **'Bibliothekszustand'**
  String get gesundheitTitel;

  /// No description provided for @gesundheitWerkzeugText.
  ///
  /// In de, this message translates to:
  /// **'Sicherung, Datenbank, Speicher und lokale Modelle gemeinsam prüfen.'**
  String get gesundheitWerkzeugText;

  /// No description provided for @gesundheitEinleitung.
  ///
  /// In de, this message translates to:
  /// **'Hier stehen die Punkte, die darüber entscheiden, ob die Bibliothek vollständig, gesichert und arbeitsbereit ist.'**
  String get gesundheitEinleitung;

  /// No description provided for @gesundheitAktualisieren.
  ///
  /// In de, this message translates to:
  /// **'Zustand aktualisieren'**
  String get gesundheitAktualisieren;

  /// No description provided for @gesundheitDatenbank.
  ///
  /// In de, this message translates to:
  /// **'Datenbank'**
  String get gesundheitDatenbank;

  /// No description provided for @gesundheitDatenbankOk.
  ///
  /// In de, this message translates to:
  /// **'SQLite meldet keine strukturellen Fehler.'**
  String get gesundheitDatenbankOk;

  /// No description provided for @gesundheitDatenbankFehler.
  ///
  /// In de, this message translates to:
  /// **'SQLite hat einen strukturellen Fehler gemeldet.'**
  String get gesundheitDatenbankFehler;

  /// No description provided for @gesundheitIntegritaetOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Dateien vollständig prüfen'**
  String get gesundheitIntegritaetOeffnen;

  /// No description provided for @gesundheitSicherung.
  ///
  /// In de, this message translates to:
  /// **'Automatische Sicherung'**
  String get gesundheitSicherung;

  /// No description provided for @gesundheitSicherungAus.
  ///
  /// In de, this message translates to:
  /// **'Die automatische Sicherung ist ausgeschaltet.'**
  String get gesundheitSicherungAus;

  /// No description provided for @gesundheitSicherungNie.
  ///
  /// In de, this message translates to:
  /// **'Die automatische Sicherung ist eingerichtet, aber noch nie erfolgreich gelaufen.'**
  String get gesundheitSicherungNie;

  /// No description provided for @gesundheitLetzteSicherung.
  ///
  /// In de, this message translates to:
  /// **'Letzter erfolgreicher Lauf: {datum}'**
  String gesundheitLetzteSicherung(String datum);

  /// No description provided for @gesundheitSicherungOffen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Alle aktuellen Aufnahmen sind gesichert.} =1{1 Aufnahme wartet auf die Sicherung.} other{{anzahl} Aufnahmen warten auf die Sicherung.}}'**
  String gesundheitSicherungOffen(int anzahl);

  /// No description provided for @gesundheitSpeicher.
  ///
  /// In de, this message translates to:
  /// **'Speicherbelegung'**
  String get gesundheitSpeicher;

  /// No description provided for @gesundheitSpeicherWirdGezaehlt.
  ///
  /// In de, this message translates to:
  /// **'wird gezählt …'**
  String get gesundheitSpeicherWirdGezaehlt;

  /// No description provided for @gesundheitMedien.
  ///
  /// In de, this message translates to:
  /// **'{fotos} Fotos, {videos} Videos'**
  String gesundheitMedien(int fotos, int videos);

  /// No description provided for @gesundheitModelle.
  ///
  /// In de, this message translates to:
  /// **'Lokale Funktionen'**
  String get gesundheitModelle;

  /// No description provided for @gesundheitModelleStand.
  ///
  /// In de, this message translates to:
  /// **'{bereit} von {gesamt} lokalen Daten- und KI-Funktionen sind bereit.'**
  String gesundheitModelleStand(int bereit, int gesamt);

  /// No description provided for @gesundheitOrteTitel.
  ///
  /// In de, this message translates to:
  /// **'Orte zum Erben'**
  String get gesundheitOrteTitel;

  /// No description provided for @gesundheitOrteOffen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Aufnahme(n) ohne Ort haben einen verorteten Nachbarn in zeitlicher Nähe.'**
  String gesundheitOrteOffen(int anzahl);

  /// No description provided for @gesundheitOrteAnsehen.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge ansehen'**
  String get gesundheitOrteAnsehen;

  /// No description provided for @gesundheitGesichterTitel.
  ///
  /// In de, this message translates to:
  /// **'Gesichter ohne Person'**
  String get gesundheitGesichterTitel;

  /// No description provided for @gesundheitGesichterOffen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} erkannte(s) Gesicht(er) gehören noch zu niemandem. Unter Personen lassen sie sich in Gruppen zuordnen.'**
  String gesundheitGesichterOffen(int anzahl);

  /// No description provided for @gesundheitGesichterZuordnen.
  ///
  /// In de, this message translates to:
  /// **'Zu den Personen'**
  String get gesundheitGesichterZuordnen;

  /// No description provided for @gesundheitDatumTitel.
  ///
  /// In de, this message translates to:
  /// **'Fragwürdige Aufnahmedaten'**
  String get gesundheitDatumTitel;

  /// No description provided for @gesundheitDatumOffen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Aufnahme(n) tragen einen Zeitstempel auf voller Stunde – bei einem echten Auslösezeitpunkt wären das rund zwei. Der Lauf sieht in der Datei nach, was wirklich dort steht.'**
  String gesundheitDatumOffen(int anzahl);

  /// No description provided for @gesundheitDatumPruefen.
  ///
  /// In de, this message translates to:
  /// **'Datumsherkunft prüfen'**
  String get gesundheitDatumPruefen;

  /// No description provided for @gesundheitVideobilderTitel.
  ///
  /// In de, this message translates to:
  /// **'Videos aus einem Standbild'**
  String get gesundheitVideobilderTitel;

  /// No description provided for @gesundheitVideobilderOffen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Video(s) sind länger als zehn Sekunden und werden trotzdem nur nach ihrem ersten Standbild durchsucht.'**
  String gesundheitVideobilderOffen(int anzahl);

  /// No description provided for @gesundheitVideobilderHolen.
  ///
  /// In de, this message translates to:
  /// **'Weitere Standbilder holen'**
  String get gesundheitVideobilderHolen;

  /// No description provided for @stufeWiedererkennung.
  ///
  /// In de, this message translates to:
  /// **'Wiedererkennung'**
  String get stufeWiedererkennung;

  /// No description provided for @aufgWiedererkennungTitel.
  ///
  /// In de, this message translates to:
  /// **'Wer könnte das sein?'**
  String get aufgWiedererkennungTitel;

  /// No description provided for @aufgWiedererkennungText.
  ///
  /// In de, this message translates to:
  /// **'Vergleicht namenlose Gesichter mit den benannten Personen und schlägt vor, wer zu sehen sein könnte. Zugeordnet wird nichts – das bleibt Ihre Entscheidung.'**
  String get aufgWiedererkennungText;

  /// No description provided for @werkzWiedererkennung.
  ///
  /// In de, this message translates to:
  /// **'Gesichter vergleichen'**
  String get werkzWiedererkennung;

  /// No description provided for @werkzAlleVerglichen.
  ///
  /// In de, this message translates to:
  /// **'Alle Gesichter sind bereits verglichen.'**
  String get werkzAlleVerglichen;

  /// No description provided for @gesundheitVorschlaegeTitel.
  ///
  /// In de, this message translates to:
  /// **'Erkannte Gesichter warten'**
  String get gesundheitVorschlaegeTitel;

  /// No description provided for @gesundheitVorschlaegeOffen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} namenlose(s) Gesicht(er) ähneln einer benannten Person genug für einen Vorschlag.'**
  String gesundheitVorschlaegeOffen(int anzahl);

  /// No description provided for @gesundheitVorschlaegeAnsehen.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge ansehen'**
  String get gesundheitVorschlaegeAnsehen;

  /// No description provided for @vorschlaegeTitel.
  ///
  /// In de, this message translates to:
  /// **'Wer könnte das sein?'**
  String get vorschlaegeTitel;

  /// No description provided for @vorschlaegeEinleitung.
  ///
  /// In de, this message translates to:
  /// **'Vorgeschlagen, nicht zugeordnet. Sie sehen je Person, was die Erkennung gefunden hat, und entscheiden.'**
  String get vorschlaegeEinleitung;

  /// No description provided for @vorschlaegeAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Vorschlag/Vorschläge'**
  String vorschlaegeAnzahl(int anzahl);

  /// No description provided for @vorschlaegeKeine.
  ///
  /// In de, this message translates to:
  /// **'Zurzeit gibt es keine Vorschläge.'**
  String get vorschlaegeKeine;

  /// No description provided for @vorschlaegeBeiseite.
  ///
  /// In de, this message translates to:
  /// **'Beiseitegelegte einbeziehen'**
  String get vorschlaegeBeiseite;

  /// No description provided for @vorschlaegeBeiseiteHinweis.
  ///
  /// In de, this message translates to:
  /// **'Sie haben diese Gesichter einmal weggelegt – damals gab es die heutigen Personen zum Teil noch nicht. Hier steht, was die Erkennung darin jetzt findet.'**
  String get vorschlaegeBeiseiteHinweis;

  /// No description provided for @vorschlaegeBeiseiteLeer.
  ///
  /// In de, this message translates to:
  /// **'Unter den beiseitegelegten Gesichtern findet die Erkennung nichts.'**
  String get vorschlaegeBeiseiteLeer;

  /// No description provided for @vorschlaegeLaufHinweis.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts verglichen. Der Lauf „Wer könnte das sein?“ füllt diese Liste.'**
  String get vorschlaegeLaufHinweis;

  /// No description provided for @gesundheitBeiseiteTitel.
  ///
  /// In de, this message translates to:
  /// **'Beiseitegelegte Gesichter, nie verglichen'**
  String get gesundheitBeiseiteTitel;

  /// No description provided for @gesundheitBeiseiteOffen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} beiseitegelegte(s) Gesicht(er) wurden nie mit Ihren benannten Personen verglichen – weggelegt wurde, bevor es diese Personen gab.'**
  String gesundheitBeiseiteOffen(int anzahl);

  /// No description provided for @gesundheitBeiseiteAnsehen.
  ///
  /// In de, this message translates to:
  /// **'Nachsehen'**
  String get gesundheitBeiseiteAnsehen;

  /// No description provided for @vorschlaegeJetztVergleichen.
  ///
  /// In de, this message translates to:
  /// **'Jetzt vergleichen'**
  String get vorschlaegeJetztVergleichen;

  /// No description provided for @vorschlaegeBeiseiteNieVerglichen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} beiseitegelegte(s) Gesicht(er) wurden noch nie verglichen. Der Durchgang ändert nichts – er sagt nur, wer darunter zu einer benannten Person passen könnte.'**
  String vorschlaegeBeiseiteNieVerglichen(int anzahl);

  /// No description provided for @vorschlaegeLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Der Durchgang läuft …'**
  String get vorschlaegeLaeuft;

  /// No description provided for @vorschlaegeTermineTitel.
  ///
  /// In de, this message translates to:
  /// **'Termine als Album'**
  String get vorschlaegeTermineTitel;

  /// No description provided for @vorschlaegeTermineText.
  ///
  /// In de, this message translates to:
  /// **'Aus dem Familienkalender: Termine mit mehreren Fotos, zu denen es noch kein Album gibt.'**
  String get vorschlaegeTermineText;

  /// No description provided for @vorschlaegeTerminFotos.
  ///
  /// In de, this message translates to:
  /// **'{zeitraum} · {anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}}'**
  String vorschlaegeTerminFotos(String zeitraum, int anzahl);

  /// No description provided for @vorschlaegeTerminAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Als Album anlegen'**
  String get vorschlaegeTerminAnlegen;

  /// No description provided for @vorschlaegeTerminAngelegt.
  ///
  /// In de, this message translates to:
  /// **'Album „{name}“ angelegt'**
  String vorschlaegeTerminAngelegt(String name);

  /// No description provided for @datenschutzExportTitel.
  ///
  /// In de, this message translates to:
  /// **'Datenschutzexport'**
  String get datenschutzExportTitel;

  /// No description provided for @datenschutzExportText.
  ///
  /// In de, this message translates to:
  /// **'JPEG bis 2048 Pixel, ohne EXIF, GPS oder XMP; bekannte Gesichter und erkannte Kennzeichen werden lokal unkenntlich gemacht.'**
  String get datenschutzExportText;

  /// No description provided for @datenschutzAusgelassen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Aufnahme(n) ausgelassen: Videos und nicht renderbare Bilder lassen sich nicht von ihren Metadaten befreien.'**
  String datenschutzAusgelassen(int anzahl);

  /// No description provided for @wasserzeichenAusgelassen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Aufnahme ausgelassen} other{{anzahl} Aufnahmen ausgelassen}}: Videos und Bilder, die sich nicht rendern lassen, bekommen kein Wasserzeichen.'**
  String wasserzeichenAusgelassen(int anzahl);

  /// No description provided for @privatzoneAusgelassen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Aufnahme aus einer Privatzone ausgelassen} other{{anzahl} Aufnahmen aus einer Privatzone ausgelassen}}: Aus Videos und Bildern, die sich nicht rendern lassen, lässt sich der Ort nicht entfernen.'**
  String privatzoneAusgelassen(int anzahl);

  /// No description provided for @exportNurGespeicherteFassung.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 entwickeltes Foto kam in seiner gespeicherten Fassung} other{{anzahl} entwickelte Fotos kamen in ihrer gespeicherten Fassung}} (höchstens {kante} px): Die Entwicklung liess sich nicht aus dem Original rechnen, etwa weil das Original, eine Maske oder die Farbtabelle fehlt.'**
  String exportNurGespeicherteFassung(int anzahl, int kante);

  /// No description provided for @heikelTitel.
  ///
  /// In de, this message translates to:
  /// **'Vor dem Teilen ansehen'**
  String get heikelTitel;

  /// No description provided for @heikelText.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Foto könnte heikel sein – etwa ohne Kleidung oder ein Kind in Badekleidung. Wer es bekommt, kann es weitergeben.} other{{n} Fotos könnten heikel sein – etwa ohne Kleidung oder Kinder in Badekleidung. Wer sie bekommt, kann sie weitergeben.}}'**
  String heikelText(int n);

  /// No description provided for @heikelHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die Prüfung ist nur ein Hinweis und kann sich irren. Gemerkt wird nur „Trotzdem teilen“ – bei diesen Fotos wird danach nicht mehr gefragt, auch nicht im Browser und auf dem Telefon.'**
  String get heikelHinweis;

  /// No description provided for @heikelTrotzdem.
  ///
  /// In de, this message translates to:
  /// **'Trotzdem teilen'**
  String get heikelTrotzdem;

  /// No description provided for @heikelWeglassen.
  ///
  /// In de, this message translates to:
  /// **'Weglassen'**
  String get heikelWeglassen;

  /// No description provided for @heikelNichtsUebrig.
  ///
  /// In de, this message translates to:
  /// **'Ohne die heiklen Fotos bleibt nichts zum Teilen.'**
  String get heikelNichtsUebrig;

  /// No description provided for @sicherTeilenTitel.
  ///
  /// In de, this message translates to:
  /// **'Verschlüsseltes Austauschpaket'**
  String get sicherTeilenTitel;

  /// No description provided for @sicherTeilenText.
  ///
  /// In de, this message translates to:
  /// **'Originale und Dateinamen in einer passwortgeschützten .pvshare-Datei weitergeben.'**
  String get sicherTeilenText;

  /// No description provided for @sicherTeilenZiel.
  ///
  /// In de, this message translates to:
  /// **'Austauschpaket speichern'**
  String get sicherTeilenZiel;

  /// No description provided for @sicherTeilenPassphraseTitel.
  ///
  /// In de, this message translates to:
  /// **'Passphrase für das Austauschpaket'**
  String get sicherTeilenPassphraseTitel;

  /// No description provided for @sicherTeilenPassphraseWarnung.
  ///
  /// In de, this message translates to:
  /// **'Wer das Paket öffnen soll, braucht diese Passphrase – ohne sie lässt es sich nicht entschlüsseln. Gib sie auf einem anderen Weg weiter als das Paket selbst.'**
  String get sicherTeilenPassphraseWarnung;

  /// No description provided for @sicherTeilenDateiname.
  ///
  /// In de, this message translates to:
  /// **'PhotoVault-Austausch.pvshare'**
  String get sicherTeilenDateiname;

  /// No description provided for @sicherTeilenFertig.
  ///
  /// In de, this message translates to:
  /// **'Verschlüsseltes Austauschpaket gespeichert: {pfad}'**
  String sicherTeilenFertig(String pfad);

  /// No description provided for @sicherTeilenFehler.
  ///
  /// In de, this message translates to:
  /// **'Austauschpaket konnte nicht erstellt werden: {fehler}'**
  String sicherTeilenFehler(String fehler);

  /// No description provided for @einstPrivateMetadatenTitel.
  ///
  /// In de, this message translates to:
  /// **'Private Metadaten schützen'**
  String get einstPrivateMetadatenTitel;

  /// No description provided for @einstPrivateMetadatenText.
  ///
  /// In de, this message translates to:
  /// **'Entfernt bei neu gesperrten Aufnahmen Dateiname, Datum, Standort, Beschreibung, Schlagwörter und Albumzuordnungen aus der lesbaren Datenbank. Die Angaben werden mit dem Tresorschlüssel verschlüsselt und beim dauerhaften Entsperren wiederhergestellt.'**
  String get einstPrivateMetadatenText;

  /// No description provided for @gesundheitBereinigen.
  ///
  /// In de, this message translates to:
  /// **'Temporäre Dateien bereinigen'**
  String get gesundheitBereinigen;

  /// No description provided for @gesundheitBereinigt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Keine temporären Reste gefunden.} =1{1 temporäre Datei entfernt ({groesse}).} other{{anzahl} temporäre Dateien entfernt ({groesse}).}}'**
  String gesundheitBereinigt(int anzahl, String groesse);

  /// No description provided for @sicherTeilenImportTitel.
  ///
  /// In de, this message translates to:
  /// **'Austauschpaket öffnen'**
  String get sicherTeilenImportTitel;

  /// No description provided for @sicherTeilenImportText.
  ///
  /// In de, this message translates to:
  /// **'Eine passwortgeschützte .pvshare-Datei prüfen, entschlüsseln und in diese Bibliothek importieren.'**
  String get sicherTeilenImportText;

  /// No description provided for @sicherTeilenImportPassphrase.
  ///
  /// In de, this message translates to:
  /// **'Passphrase des Austauschpakets'**
  String get sicherTeilenImportPassphrase;

  /// No description provided for @sicherTeilenImportFertig.
  ///
  /// In de, this message translates to:
  /// **'{importiert} Aufnahmen importiert, {duplikate} Duplikate übersprungen.'**
  String sicherTeilenImportFertig(int importiert, int duplikate);

  /// No description provided for @sicherTeilenImportFehler.
  ///
  /// In de, this message translates to:
  /// **'Austauschpaket konnte nicht geöffnet werden: {fehler}'**
  String sicherTeilenImportFehler(String fehler);

  /// No description provided for @gesundheitModellwechselTitel.
  ///
  /// In de, this message translates to:
  /// **'KI-Ergebnisse aktualisieren'**
  String get gesundheitModellwechselTitel;

  /// No description provided for @gesundheitModellwechselText.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Verarbeitung stammt von einer älteren Fassung des Modells oder der Auswertung.} other{{anzahl} Verarbeitungen stammen von älteren Fassungen der Modelle oder der Auswertung.}} Die bisherigen Ergebnisse bleiben sichtbar, bis Sie die jeweilige Aufgabe vollständig neu ausführen.'**
  String gesundheitModellwechselText(int anzahl);

  /// No description provided for @gesundheitModellwechselAufgaben.
  ///
  /// In de, this message translates to:
  /// **'Aufgaben öffnen'**
  String get gesundheitModellwechselAufgaben;

  /// No description provided for @einstBackupGenerationenTitel.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellungspunkte'**
  String get einstBackupGenerationenTitel;

  /// No description provided for @einstBackupGenerationenText.
  ///
  /// In de, this message translates to:
  /// **'Das automatische Backup bewahrt die sieben jüngsten verschlüsselten Datenbankstände auf. Originale liegen weiterhin nur einmal im gemeinsamen verschlüsselten Datenbestand.'**
  String get einstBackupGenerationenText;

  /// No description provided for @einstBackupWiederherstellungspunktTitel.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellungspunkt wählen'**
  String get einstBackupWiederherstellungspunktTitel;

  /// No description provided for @einstBackupAktuellerStand.
  ///
  /// In de, this message translates to:
  /// **'Aktueller Stand'**
  String get einstBackupAktuellerStand;

  /// No description provided for @einstBackupAktuellerStandText.
  ///
  /// In de, this message translates to:
  /// **'Den neuesten Datenbankstand des Backups wiederherstellen.'**
  String get einstBackupAktuellerStandText;

  /// No description provided for @einstBackupGenerationZeit.
  ///
  /// In de, this message translates to:
  /// **'Gesichert am {datum}'**
  String einstBackupGenerationZeit(String datum);

  /// No description provided for @einstBackupGenerationText.
  ///
  /// In de, this message translates to:
  /// **'Datenbankstand; die verschlüsselten Originale werden gemeinsam verwendet.'**
  String get einstBackupGenerationText;

  /// No description provided for @sicherTeilenAblaufTitel.
  ///
  /// In de, this message translates to:
  /// **'Freigabe begrenzen?'**
  String get sicherTeilenAblaufTitel;

  /// No description provided for @sicherTeilenAblaufText.
  ///
  /// In de, this message translates to:
  /// **'Optional lehnt Photo Vault dieses Austauschpaket nach einem Datum ab. Die Frist steht verschlüsselt im Paket; sie hält einen ehrlichen Empfänger davon ab, es später noch einzuspielen – gegen jemanden, der das Paket samt Passphrase behält und seine Uhr stellt, schützt sie nicht.'**
  String get sicherTeilenAblaufText;

  /// No description provided for @sicherTeilenAblaufSetzen.
  ///
  /// In de, this message translates to:
  /// **'Datum festlegen'**
  String get sicherTeilenAblaufSetzen;

  /// No description provided for @sicherTeilenOhneAblauf.
  ///
  /// In de, this message translates to:
  /// **'Ohne Ablauf'**
  String get sicherTeilenOhneAblauf;

  /// No description provided for @sicherTeilenAblaufDatum.
  ///
  /// In de, this message translates to:
  /// **'Ablaufdatum auswählen'**
  String get sicherTeilenAblaufDatum;

  /// No description provided for @sicherTeilenImportAbgelaufen.
  ///
  /// In de, this message translates to:
  /// **'Dieses Austauschpaket ist abgelaufen und wurde nicht importiert.'**
  String get sicherTeilenImportAbgelaufen;

  /// No description provided for @kontaktblattTitel.
  ///
  /// In de, this message translates to:
  /// **'Kontaktblatt als PDF'**
  String get kontaktblattTitel;

  /// No description provided for @kontaktblattText.
  ///
  /// In de, this message translates to:
  /// **'Druckbare Übersicht mit Vorschaubildern und Aufnahmedatum erstellen.'**
  String get kontaktblattText;

  /// No description provided for @kontaktblattZiel.
  ///
  /// In de, this message translates to:
  /// **'Kontaktblatt speichern'**
  String get kontaktblattZiel;

  /// No description provided for @kontaktblattDateiname.
  ///
  /// In de, this message translates to:
  /// **'PhotoVault-Kontaktblatt.pdf'**
  String get kontaktblattDateiname;

  /// No description provided for @kontaktblattLeer.
  ///
  /// In de, this message translates to:
  /// **'Keine ausgewählte Aufnahme lässt sich für ein Kontaktblatt darstellen.'**
  String get kontaktblattLeer;

  /// No description provided for @kontaktblattFertig.
  ///
  /// In de, this message translates to:
  /// **'Kontaktblatt gespeichert: {enthalten} Aufnahmen, {ausgelassen} ausgelassen.'**
  String kontaktblattFertig(int enthalten, int ausgelassen);

  /// No description provided for @kontaktblattFehler.
  ///
  /// In de, this message translates to:
  /// **'Kontaktblatt konnte nicht erstellt werden: {fehler}'**
  String kontaktblattFehler(String fehler);

  /// No description provided for @unerreichbarTitel.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek nicht erreichbar'**
  String get unerreichbarTitel;

  /// No description provided for @unerreichbarText.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault kann die Bibliothek „{name}“ gerade nicht öffnen. Ist das Laufwerk angeschlossen?\n\nUnter macOS muss der Ordner nach dem Wechsel auf die neue Programmkennung außerdem einmal neu freigegeben werden. Dabei bleibt alles, wie es ist – es wird nur der Zugriff erneuert.'**
  String unerreichbarText(String name);

  /// No description provided for @unerreichbarFreigeben.
  ///
  /// In de, this message translates to:
  /// **'Ordner freigeben …'**
  String get unerreichbarFreigeben;

  /// No description provided for @unerreichbarDialog.
  ///
  /// In de, this message translates to:
  /// **'Ordner der Bibliothek „{name}“ wählen'**
  String unerreichbarDialog(String name);

  /// No description provided for @unerreichbarStandard.
  ///
  /// In de, this message translates to:
  /// **'Standardbibliothek öffnen'**
  String get unerreichbarStandard;

  /// No description provided for @unerreichbarNochImmer.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek ist weiterhin nicht erreichbar.'**
  String get unerreichbarNochImmer;

  /// No description provided for @unerreichbarKeineBibliothek.
  ///
  /// In de, this message translates to:
  /// **'In diesem Ordner liegt keine Bibliothek (keine library.sqlite). Bitte den Ordner wählen, in dem die Bibliothek liegt – nicht den darüber oder darunter.'**
  String get unerreichbarKeineBibliothek;

  /// No description provided for @fruehereTitel.
  ///
  /// In de, this message translates to:
  /// **'Bisherige Daten freigeben'**
  String get fruehereTitel;

  /// No description provided for @fruehereText.
  ///
  /// In de, this message translates to:
  /// **'Diese Fassung von Photo Vault hat eine neue Programmkennung. Deine Bibliothek, die Einstellungen und die Modelle liegen noch im Ordner der bisherigen Fassung, und das System gibt ihn erst frei, wenn du ihn einmal auswählst.\n\nDer folgende Dialog zeigt den Ordner schon. Klicke darin nichts an und bestätige direkt mit „Öffnen“. Photo Vault benennt den Ordner dann nur um: Es wird nichts kopiert und nichts gelöscht.'**
  String get fruehereText;

  /// No description provided for @fruehereTextAndere.
  ///
  /// In de, this message translates to:
  /// **'Die Daten der bisherigen Fassung liegen noch im unten genannten Ordner, aber Photo Vault darf ihn nicht lesen. Prüfe die Zugriffsrechte des Ordners und versuche es dann erneut.'**
  String get fruehereTextAndere;

  /// No description provided for @fruehereFehler.
  ///
  /// In de, this message translates to:
  /// **'Das hat nicht geklappt: {fehler}'**
  String fruehereFehler(String fehler);

  /// No description provided for @fruehereFreigeben.
  ///
  /// In de, this message translates to:
  /// **'Ordner freigeben …'**
  String get fruehereFreigeben;

  /// No description provided for @fruehereDialog.
  ///
  /// In de, this message translates to:
  /// **'Den angezeigten Ordner direkt mit „Öffnen“ bestätigen'**
  String get fruehereDialog;

  /// No description provided for @fruehereAndererOrdner.
  ///
  /// In de, this message translates to:
  /// **'Das war ein anderer Ordner. Bitte im Dialog nichts anklicken und den angezeigten Ordner direkt mit „Öffnen“ bestätigen.'**
  String get fruehereAndererOrdner;

  /// No description provided for @fruehereGescheitert.
  ///
  /// In de, this message translates to:
  /// **'Der Ordner ist freigegeben, ließ sich aber nicht übernehmen. Die Daten liegen unverändert am bisherigen Ort.'**
  String get fruehereGescheitert;

  /// No description provided for @fruehereNeuBeginnen.
  ///
  /// In de, this message translates to:
  /// **'Ohne die bisherigen Daten beginnen'**
  String get fruehereNeuBeginnen;

  /// No description provided for @fruehereNeuFrage.
  ///
  /// In de, this message translates to:
  /// **'Ohne die bisherigen Daten beginnen?'**
  String get fruehereNeuFrage;

  /// No description provided for @fruehereNeuText.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault beginnt dann mit einer leeren Bibliothek und fragt nicht wieder. Die bisherigen Daten bleiben unverändert am alten Ort. Eine Bibliothek darin kannst du später in den Einstellungen unter „Bibliotheken“ mit „Bibliothek hinzufügen…“ öffnen.'**
  String get fruehereNeuText;

  /// No description provided for @fruehereNeuBestaetigen.
  ///
  /// In de, this message translates to:
  /// **'Neu beginnen'**
  String get fruehereNeuBestaetigen;

  /// No description provided for @stammbaumAnsichtLebensbaum.
  ///
  /// In de, this message translates to:
  /// **'Lebensbaum'**
  String get stammbaumAnsichtLebensbaum;

  /// No description provided for @lebensbaumVorfahren.
  ///
  /// In de, this message translates to:
  /// **'Vorfahren'**
  String get lebensbaumVorfahren;

  /// No description provided for @lebensbaumNachkommen.
  ///
  /// In de, this message translates to:
  /// **'Nachkommen'**
  String get lebensbaumNachkommen;

  /// No description provided for @lebensbaumPaar.
  ///
  /// In de, this message translates to:
  /// **'Paar'**
  String get lebensbaumPaar;

  /// No description provided for @lebensbaumFamilie.
  ///
  /// In de, this message translates to:
  /// **'Familie'**
  String get lebensbaumFamilie;

  /// No description provided for @lebensbaumKeineFamilie.
  ///
  /// In de, this message translates to:
  /// **'Für diese Person sind noch keine Verwandten eingetragen. Füge oben rechts Eltern, Geschwister, einen Partner oder Kinder hinzu.'**
  String get lebensbaumKeineFamilie;

  /// No description provided for @lebensbaumUntertitelFamilie.
  ///
  /// In de, this message translates to:
  /// **'Die Familie von {name}'**
  String lebensbaumUntertitelFamilie(String name);

  /// No description provided for @lebensbaumStilPergament.
  ///
  /// In de, this message translates to:
  /// **'Pergament'**
  String get lebensbaumStilPergament;

  /// No description provided for @lebensbaumStilLandschaft.
  ///
  /// In de, this message translates to:
  /// **'Landschaft'**
  String get lebensbaumStilLandschaft;

  /// No description provided for @lebensbaumStilWappen.
  ///
  /// In de, this message translates to:
  /// **'Wappen'**
  String get lebensbaumStilWappen;

  /// No description provided for @lebensbaumStilGold.
  ///
  /// In de, this message translates to:
  /// **'Gold'**
  String get lebensbaumStilGold;

  /// No description provided for @lebensbaumGenerationen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Generationen'**
  String lebensbaumGenerationen(int anzahl);

  /// No description provided for @lebensbaumFamilieOben.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Keine Generation darüber} =1{1 Generation darüber} other{{anzahl} Generationen darüber}}'**
  String lebensbaumFamilieOben(int anzahl);

  /// No description provided for @lebensbaumFamilieUnten.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Keine Generation darunter} =1{1 Generation darunter} other{{anzahl} Generationen darunter}}'**
  String lebensbaumFamilieUnten(int anzahl);

  /// No description provided for @lebensbaumKreisLinie.
  ///
  /// In de, this message translates to:
  /// **'Nur die direkte Linie'**
  String get lebensbaumKreisLinie;

  /// No description provided for @lebensbaumKreisGeschwister.
  ///
  /// In de, this message translates to:
  /// **'Mit Geschwistern'**
  String get lebensbaumKreisGeschwister;

  /// No description provided for @lebensbaumKreisAlle.
  ///
  /// In de, this message translates to:
  /// **'Mit angeheirateten Familien'**
  String get lebensbaumKreisAlle;

  /// No description provided for @stammbaumKreisCousins.
  ///
  /// In de, this message translates to:
  /// **'Mit Cousins und Cousinen'**
  String get stammbaumKreisCousins;

  /// No description provided for @stammbaumKreisCousinsZweitenGrades.
  ///
  /// In de, this message translates to:
  /// **'Mit Cousins 2. Grades'**
  String get stammbaumKreisCousinsZweitenGrades;

  /// No description provided for @stammbaumNachOben.
  ///
  /// In de, this message translates to:
  /// **'Nach oben'**
  String get stammbaumNachOben;

  /// No description provided for @stammbaumNachUnten.
  ///
  /// In de, this message translates to:
  /// **'Nach unten'**
  String get stammbaumNachUnten;

  /// No description provided for @stammbaumKreis.
  ///
  /// In de, this message translates to:
  /// **'Kreis'**
  String get stammbaumKreis;

  /// No description provided for @lebensbaumFamilieNichtsImAusschnitt.
  ///
  /// In de, this message translates to:
  /// **'In dieser Auswahl steht niemand außer der Person in der Mitte. Wähle mehr Generationen oder einen weiteren Kreis.'**
  String get lebensbaumFamilieNichtsImAusschnitt;

  /// No description provided for @fotobuchTitel.
  ///
  /// In de, this message translates to:
  /// **'Fotobuch (PDF)'**
  String get fotobuchTitel;

  /// No description provided for @fotobuchText.
  ///
  /// In de, this message translates to:
  /// **'Druckfertig in 300 dpi, mit 1, 2 oder 4 Fotos je Seite und Bildunterschriften'**
  String get fotobuchText;

  /// No description provided for @fotobuchAlsPdf.
  ///
  /// In de, this message translates to:
  /// **'Als Fotobuch (PDF)'**
  String get fotobuchAlsPdf;

  /// No description provided for @fotobuchDateiname.
  ///
  /// In de, this message translates to:
  /// **'Fotobuch.pdf'**
  String get fotobuchDateiname;

  /// No description provided for @fotobuchGestalten.
  ///
  /// In de, this message translates to:
  /// **'Fotobuch gestalten'**
  String get fotobuchGestalten;

  /// No description provided for @fotobuchTitelseite.
  ///
  /// In de, this message translates to:
  /// **'Titel'**
  String get fotobuchTitelseite;

  /// No description provided for @fotobuchTitelseiteHinweis.
  ///
  /// In de, this message translates to:
  /// **'Leer lassen für ein Buch ohne Titelseite'**
  String get fotobuchTitelseiteHinweis;

  /// No description provided for @fotobuchFormat.
  ///
  /// In de, this message translates to:
  /// **'Format'**
  String get fotobuchFormat;

  /// No description provided for @fotobuchA4Hoch.
  ///
  /// In de, this message translates to:
  /// **'A4 hoch'**
  String get fotobuchA4Hoch;

  /// No description provided for @fotobuchA4Quer.
  ///
  /// In de, this message translates to:
  /// **'A4 quer'**
  String get fotobuchA4Quer;

  /// No description provided for @fotobuchQuadrat.
  ///
  /// In de, this message translates to:
  /// **'21 × 21 cm'**
  String get fotobuchQuadrat;

  /// No description provided for @fotobuchJeSeite.
  ///
  /// In de, this message translates to:
  /// **'Fotos je Seite'**
  String get fotobuchJeSeite;

  /// No description provided for @fotobuchUnterschrift.
  ///
  /// In de, this message translates to:
  /// **'Bildunterschrift'**
  String get fotobuchUnterschrift;

  /// No description provided for @fotobuchMitDatum.
  ///
  /// In de, this message translates to:
  /// **'Datum'**
  String get fotobuchMitDatum;

  /// No description provided for @fotobuchMitOrt.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get fotobuchMitOrt;

  /// No description provided for @fotobuchMitPersonen.
  ///
  /// In de, this message translates to:
  /// **'Personen'**
  String get fotobuchMitPersonen;

  /// No description provided for @fotobuchMitBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung'**
  String get fotobuchMitBeschreibung;

  /// No description provided for @fotobuchErstellen.
  ///
  /// In de, this message translates to:
  /// **'PDF erstellen'**
  String get fotobuchErstellen;

  /// No description provided for @fotobuchSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Fotobuch speichern'**
  String get fotobuchSpeichern;

  /// No description provided for @fotobuchWirdErstellt.
  ///
  /// In de, this message translates to:
  /// **'Fotobuch wird erstellt …'**
  String get fotobuchWirdErstellt;

  /// No description provided for @fotobuchUmfang.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}}'**
  String fotobuchUmfang(int anzahl);

  /// No description provided for @fotobuchUmJahr.
  ///
  /// In de, this message translates to:
  /// **'um {jahr}'**
  String fotobuchUmJahr(int jahr);

  /// No description provided for @fotobuchFertig.
  ///
  /// In de, this message translates to:
  /// **'Fotobuch gespeichert: {datei}, {seiten, plural, =1{1 Seite} other{{seiten} Seiten}}.'**
  String fotobuchFertig(String datei, int seiten);

  /// No description provided for @fotobuchGekuerzt.
  ///
  /// In de, this message translates to:
  /// **'Ein Fotobuch fasst höchstens {anzahl} Fotos; die ersten {anzahl} sind darin.'**
  String fotobuchGekuerzt(int anzahl);

  /// No description provided for @fotobuchUebersprungen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Aufnahme blieb draußen} other{{anzahl} Aufnahmen blieben draußen}} (Videos, gesperrte oder nicht lesbare Dateien).'**
  String fotobuchUebersprungen(int anzahl);

  /// No description provided for @fotobuchKeineFotos.
  ///
  /// In de, this message translates to:
  /// **'Keine Fotos für ein Fotobuch – Videos und gesperrte Aufnahmen bleiben draußen.'**
  String get fotobuchKeineFotos;

  /// No description provided for @fotobuchAbgebrochen.
  ///
  /// In de, this message translates to:
  /// **'Fotobuch abgebrochen.'**
  String get fotobuchAbgebrochen;

  /// No description provided for @fotobuchFehler.
  ///
  /// In de, this message translates to:
  /// **'Das Fotobuch ließ sich nicht erstellen: {fehler}'**
  String fotobuchFehler(String fehler);

  /// No description provided for @fotobuchWasserzeichenOhne.
  ///
  /// In de, this message translates to:
  /// **'Ohne'**
  String get fotobuchWasserzeichenOhne;

  /// No description provided for @fotobuchWasserzeichenAusVorgabe.
  ///
  /// In de, this message translates to:
  /// **'Aus der Vorgabe „{name}“'**
  String fotobuchWasserzeichenAusVorgabe(String name);

  /// No description provided for @fotobuchWasserzeichenEigenes.
  ///
  /// In de, this message translates to:
  /// **'Eigenes'**
  String get fotobuchWasserzeichenEigenes;

  /// No description provided for @fotobuchWasserzeichenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Wird in jedes Foto des Buches eingerechnet.'**
  String get fotobuchWasserzeichenHinweis;

  /// No description provided for @suchePlatzhalterTranskript.
  ///
  /// In de, this message translates to:
  /// **'z.B. „Geburtstag“, „Hamburg“ …'**
  String get suchePlatzhalterTranskript;

  /// No description provided for @suchoptTypTranskript.
  ///
  /// In de, this message translates to:
  /// **'Gesprochenes (Videos)'**
  String get suchoptTypTranskript;

  /// No description provided for @suchoptNachTranskript.
  ///
  /// In de, this message translates to:
  /// **'Suche nach Gesprochenem in Videos'**
  String get suchoptNachTranskript;

  /// No description provided for @suchoptHintTranskript.
  ///
  /// In de, this message translates to:
  /// **'z.B. \"Geburtstag\", \"Kuchen\" …'**
  String get suchoptHintTranskript;

  /// No description provided for @suchePlatzhalterUeberall.
  ///
  /// In de, this message translates to:
  /// **'Name, Ort, Person, Schlagwort …'**
  String get suchePlatzhalterUeberall;

  /// No description provided for @suchoptTypUeberall.
  ///
  /// In de, this message translates to:
  /// **'Überall'**
  String get suchoptTypUeberall;

  /// No description provided for @suchoptNachUeberall.
  ///
  /// In de, this message translates to:
  /// **'Suche überall – Namen, Beschreibungen, Text im Foto, Schlagwörter, Orte und Personen'**
  String get suchoptNachUeberall;

  /// No description provided for @suchoptHintUeberall.
  ///
  /// In de, this message translates to:
  /// **'z.B. „Anna Rom“ …'**
  String get suchoptHintUeberall;

  /// No description provided for @suchoptTranskriptFehlt.
  ///
  /// In de, this message translates to:
  /// **'Spracherkennung nicht verfügbar – Modell fehlt (siehe Einstellungen → KI-Modelle).'**
  String get suchoptTranskriptFehlt;

  /// No description provided for @stufeSpracherkennung.
  ///
  /// In de, this message translates to:
  /// **'Spracherkennung'**
  String get stufeSpracherkennung;

  /// No description provided for @aufgTranskripteTitel.
  ///
  /// In de, this message translates to:
  /// **'Gesprochenes in Videos'**
  String get aufgTranskripteTitel;

  /// No description provided for @aufgTranskripteText.
  ///
  /// In de, this message translates to:
  /// **'Hört, was in Videos gesagt wird, und macht es durchsuchbar. Bei langen Videos die erste halbe Stunde.'**
  String get aufgTranskripteText;

  /// No description provided for @aufgSprachmodell.
  ///
  /// In de, this message translates to:
  /// **'das Spracherkennungs-Modell'**
  String get aufgSprachmodell;

  /// No description provided for @werkzHoereVideos.
  ///
  /// In de, this message translates to:
  /// **'Höre Videos ab …'**
  String get werkzHoereVideos;

  /// No description provided for @werkzKeineVideos.
  ///
  /// In de, this message translates to:
  /// **'Keine Videos gefunden.'**
  String get werkzKeineVideos;

  /// No description provided for @werkzAlleVideosGehoert.
  ///
  /// In de, this message translates to:
  /// **'Alle Videos sind schon abgehört.'**
  String get werkzAlleVideosGehoert;

  /// No description provided for @modellWhisperTitel.
  ///
  /// In de, this message translates to:
  /// **'Spracherkennung – Whisper small'**
  String get modellWhisperTitel;

  /// No description provided for @modellWhisperText.
  ///
  /// In de, this message translates to:
  /// **'Hört, was in Videos gesprochen wird, und macht es über die Suche auffindbar – auf Deutsch, Englisch und rund 100 weiteren Sprachen. Läuft vollständig auf diesem Rechner.'**
  String get modellWhisperText;

  /// No description provided for @modellWhisperLizenz.
  ///
  /// In de, this message translates to:
  /// **'Apache-2.0 (Basis: openai/whisper-small, ONNX-Port: onnx-community)'**
  String get modellWhisperLizenz;

  /// No description provided for @infoGesprochen.
  ///
  /// In de, this message translates to:
  /// **'Gesprochen'**
  String get infoGesprochen;

  /// No description provided for @lebensbaumDrucken.
  ///
  /// In de, this message translates to:
  /// **'Lebensbaum als PDF'**
  String get lebensbaumDrucken;

  /// No description provided for @lebensbaumPortraitsAn.
  ///
  /// In de, this message translates to:
  /// **'Porträts zeigen'**
  String get lebensbaumPortraitsAn;

  /// No description provided for @lebensbaumPortraitsAus.
  ///
  /// In de, this message translates to:
  /// **'Porträts ausblenden'**
  String get lebensbaumPortraitsAus;

  /// No description provided for @lebensbaumTitel.
  ///
  /// In de, this message translates to:
  /// **'Stammbaum der Familie {name}'**
  String lebensbaumTitel(String name);

  /// No description provided for @lebensbaumTitelOhneName.
  ///
  /// In de, this message translates to:
  /// **'Stammbaum'**
  String get lebensbaumTitelOhneName;

  /// No description provided for @lebensbaumTitelKurz.
  ///
  /// In de, this message translates to:
  /// **'Familie {name}'**
  String lebensbaumTitelKurz(String name);

  /// No description provided for @lebensbaumUntertitelVorfahren.
  ///
  /// In de, this message translates to:
  /// **'Die Vorfahren von {name}'**
  String lebensbaumUntertitelVorfahren(String name);

  /// No description provided for @lebensbaumUntertitelNachkommen.
  ///
  /// In de, this message translates to:
  /// **'Die Nachkommen von {name}'**
  String lebensbaumUntertitelNachkommen(String name);

  /// No description provided for @lebensbaumKeineVorfahren.
  ///
  /// In de, this message translates to:
  /// **'Für diese Person sind noch keine Vorfahren eingetragen. Der Lebensbaum wächst aus ihr nach oben – füge oben rechts einen Elternteil hinzu.'**
  String get lebensbaumKeineVorfahren;

  /// No description provided for @lebensbaumKeineNachkommen.
  ///
  /// In de, this message translates to:
  /// **'Für diese Person sind noch keine Kinder eingetragen. Der Lebensbaum wächst aus ihr nach oben – füge oben rechts ein Kind hinzu.'**
  String get lebensbaumKeineNachkommen;

  /// No description provided for @lebensbaumAusgelassen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} weitere Personen haben im Bild keinen Platz mehr. Weniger Generationen zeigen, oder eine Person darüber antippen, damit sie an den Stamm rückt.'**
  String lebensbaumAusgelassen(int anzahl);

  /// No description provided for @familientageTitel.
  ///
  /// In de, this message translates to:
  /// **'Familientage'**
  String get familientageTitel;

  /// No description provided for @familientagHeute.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get familientagHeute;

  /// No description provided for @familientagMorgen.
  ///
  /// In de, this message translates to:
  /// **'Morgen'**
  String get familientagMorgen;

  /// No description provided for @familientagInTagen.
  ///
  /// In de, this message translates to:
  /// **'In {tage} Tagen'**
  String familientagInTagen(int tage);

  /// No description provided for @familientagGeburtstag.
  ///
  /// In de, this message translates to:
  /// **'{name} wird {jahre}'**
  String familientagGeburtstag(String name, int jahre);

  /// No description provided for @familientagGeburtstagVerstorben.
  ///
  /// In de, this message translates to:
  /// **'{name} wäre {jahre} geworden'**
  String familientagGeburtstagVerstorben(String name, int jahre);

  /// No description provided for @familientagTodestag.
  ///
  /// In de, this message translates to:
  /// **'{jahre, plural, =1{{name} starb vor einem Jahr} other{{name} starb vor {jahre} Jahren}}'**
  String familientagTodestag(String name, int jahre);

  /// No description provided for @familientagHochzeitstag.
  ///
  /// In de, this message translates to:
  /// **'{jahre}. Hochzeitstag von {namen}'**
  String familientagHochzeitstag(String namen, int jahre);

  /// No description provided for @entwLupe.
  ///
  /// In de, this message translates to:
  /// **'Lupe (dreifach)'**
  String get entwLupe;

  /// No description provided for @entwAnsicht.
  ///
  /// In de, this message translates to:
  /// **'Ansicht: einpassen, 100 % oder 200 % des gespeicherten Bildes'**
  String get entwAnsicht;

  /// No description provided for @entwAnsichtEinpassen.
  ///
  /// In de, this message translates to:
  /// **'Einpassen'**
  String get entwAnsichtEinpassen;

  /// No description provided for @entwAnsicht100.
  ///
  /// In de, this message translates to:
  /// **'100 %'**
  String get entwAnsicht100;

  /// No description provided for @entwAnsicht200.
  ///
  /// In de, this message translates to:
  /// **'200 %'**
  String get entwAnsicht200;

  /// No description provided for @entwAnsichtHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ziehen verschiebt den Ausschnitt · Doppelklick passt ein'**
  String get entwAnsichtHinweis;

  /// No description provided for @entwAnsichtOhneMasse.
  ///
  /// In de, this message translates to:
  /// **'Pixelansicht nicht möglich: Die Bildgrösse ist nicht bekannt'**
  String get entwAnsichtOhneMasse;

  /// No description provided for @diashowAlsVideo.
  ///
  /// In de, this message translates to:
  /// **'Als Video speichern'**
  String get diashowAlsVideo;

  /// No description provided for @diashowSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Diashow als Video speichern'**
  String get diashowSpeichern;

  /// No description provided for @diashowWirdErstellt.
  ///
  /// In de, this message translates to:
  /// **'Video wird erstellt …'**
  String get diashowWirdErstellt;

  /// No description provided for @diashowUmfang.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}}'**
  String diashowUmfang(int anzahl);

  /// No description provided for @diashowKeineFotos.
  ///
  /// In de, this message translates to:
  /// **'Hier sind keine Fotos, aus denen sich eine Diashow machen ließe – Videos und gesperrte Aufnahmen bleiben draußen.'**
  String get diashowKeineFotos;

  /// No description provided for @diashowGekuerzt.
  ///
  /// In de, this message translates to:
  /// **'Eine Diashow zeigt höchstens {anzahl} Fotos; die ersten {anzahl} sind darin.'**
  String diashowGekuerzt(int anzahl);

  /// No description provided for @jahresrueckblickTitel.
  ///
  /// In de, this message translates to:
  /// **'Dein Jahr {jahr}'**
  String jahresrueckblickTitel(int jahr);

  /// No description provided for @jahresrueckblickUntertitel.
  ///
  /// In de, this message translates to:
  /// **'In Zahlen und Bildern – mit Personen, Reisen und den besten Fotos'**
  String get jahresrueckblickUntertitel;

  /// No description provided for @jahresrueckblickVorjahr.
  ///
  /// In de, this message translates to:
  /// **'Vorjahr'**
  String get jahresrueckblickVorjahr;

  /// No description provided for @jahresrueckblickFolgejahr.
  ///
  /// In de, this message translates to:
  /// **'Folgejahr'**
  String get jahresrueckblickFolgejahr;

  /// No description provided for @jahresrueckblickLeer.
  ///
  /// In de, this message translates to:
  /// **'Aus {jahr} gibt es keine Aufnahmen.'**
  String jahresrueckblickLeer(int jahr);

  /// No description provided for @jahresrueckblickFotos.
  ///
  /// In de, this message translates to:
  /// **'Fotos'**
  String get jahresrueckblickFotos;

  /// No description provided for @jahresrueckblickVideos.
  ///
  /// In de, this message translates to:
  /// **'Videos'**
  String get jahresrueckblickVideos;

  /// No description provided for @jahresrueckblickTage.
  ///
  /// In de, this message translates to:
  /// **'Tage mit Fotos'**
  String get jahresrueckblickTage;

  /// No description provided for @jahresrueckblickLaender.
  ///
  /// In de, this message translates to:
  /// **'Länder'**
  String get jahresrueckblickLaender;

  /// No description provided for @jahresrueckblickOrte.
  ///
  /// In de, this message translates to:
  /// **'Orte'**
  String get jahresrueckblickOrte;

  /// No description provided for @jahresrueckblickStaerksterMonat.
  ///
  /// In de, this message translates to:
  /// **'stärkster Monat'**
  String get jahresrueckblickStaerksterMonat;

  /// No description provided for @jahresrueckblickAuswahl.
  ///
  /// In de, this message translates to:
  /// **'Die besten Fotos'**
  String get jahresrueckblickAuswahl;

  /// No description provided for @jahresrueckblickPersonen.
  ///
  /// In de, this message translates to:
  /// **'Am häufigsten dabei'**
  String get jahresrueckblickPersonen;

  /// No description provided for @jahresrueckblickReisen.
  ///
  /// In de, this message translates to:
  /// **'Reisen'**
  String get jahresrueckblickReisen;

  /// No description provided for @jahresrueckblickAufnahmen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Aufnahme} other{{anzahl} Aufnahmen}}'**
  String jahresrueckblickAufnahmen(int anzahl);

  /// No description provided for @jahresrueckblickUmfang.
  ///
  /// In de, this message translates to:
  /// **'{fotos} Fotos an {tage} Tagen'**
  String jahresrueckblickUmfang(int fotos, int tage);

  /// No description provided for @jahresendeFotos.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}}'**
  String jahresendeFotos(int anzahl);

  /// No description provided for @jahresendeVideos.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Video} other{{anzahl} Videos}}'**
  String jahresendeVideos(int anzahl);

  /// No description provided for @jahresendeTage.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Tag} other{{anzahl} Tage}}'**
  String jahresendeTage(int anzahl);

  /// No description provided for @jahresendeLaender.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Land} other{{anzahl} Länder}}'**
  String jahresendeLaender(int anzahl);

  /// No description provided for @jahresendeText.
  ///
  /// In de, this message translates to:
  /// **'Mit Höhepunkten, Jahresfilm und Collage „12 Monate“'**
  String get jahresendeText;

  /// No description provided for @jahresendeAnsehen.
  ///
  /// In de, this message translates to:
  /// **'Ansehen'**
  String get jahresendeAnsehen;

  /// No description provided for @jahresendeOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Jahresrückblick {jahr} öffnen'**
  String jahresendeOeffnen(int jahr);

  /// No description provided for @jahresendeAusblenden.
  ///
  /// In de, this message translates to:
  /// **'Für {jahr} ausblenden'**
  String jahresendeAusblenden(int jahr);

  /// No description provided for @jahresrueckblickJetzt.
  ///
  /// In de, this message translates to:
  /// **'Rechtzeitig zum Jahreswechsel – mit Höhepunkten, Jahresfilm und Collage „12 Monate“'**
  String get jahresrueckblickJetzt;

  /// No description provided for @jahresrueckblickHoehepunkte.
  ///
  /// In de, this message translates to:
  /// **'Höhepunkte'**
  String get jahresrueckblickHoehepunkte;

  /// No description provided for @hoehepunktStaerksterTag.
  ///
  /// In de, this message translates to:
  /// **'Tag mit den meisten Aufnahmen'**
  String get hoehepunktStaerksterTag;

  /// No description provided for @hoehepunktTagZeigen.
  ///
  /// In de, this message translates to:
  /// **'Die Aufnahmen dieses Tages zeigen'**
  String get hoehepunktTagZeigen;

  /// No description provided for @hoehepunktZumErstenMal.
  ///
  /// In de, this message translates to:
  /// **'Zum ersten Mal in …'**
  String get hoehepunktZumErstenMal;

  /// No description provided for @hoehepunktErstmalsOrte.
  ///
  /// In de, this message translates to:
  /// **'Neue Orte: {orte}'**
  String hoehepunktErstmalsOrte(String orte);

  /// No description provided for @hoehepunktWeitere.
  ///
  /// In de, this message translates to:
  /// **'{namen} und {anzahl} weitere'**
  String hoehepunktWeitere(String namen, int anzahl);

  /// No description provided for @hoehepunktVorjahr.
  ///
  /// In de, this message translates to:
  /// **'Im Vergleich zu {jahr}'**
  String hoehepunktVorjahr(int jahr);

  /// No description provided for @hoehepunktVorjahrZahlen.
  ///
  /// In de, this message translates to:
  /// **'{jahr}: {zahlen}'**
  String hoehepunktVorjahrZahlen(int jahr, String zahlen);

  /// No description provided for @hoehepunktPerson.
  ///
  /// In de, this message translates to:
  /// **'Am häufigsten im Bild'**
  String get hoehepunktPerson;

  /// No description provided for @hoehepunktReise.
  ///
  /// In de, this message translates to:
  /// **'Längste Reise'**
  String get hoehepunktReise;

  /// No description provided for @jahresfilm.
  ///
  /// In de, this message translates to:
  /// **'Jahresfilm'**
  String get jahresfilm;

  /// No description provided for @jahresfilmTooltip.
  ///
  /// In de, this message translates to:
  /// **'Jahresfilm mit einem Kapitel je Monat als Video speichern'**
  String get jahresfilmTooltip;

  /// No description provided for @jahresfilmUntertitel.
  ///
  /// In de, this message translates to:
  /// **'Ein Jahr in Bildern'**
  String get jahresfilmUntertitel;

  /// No description provided for @jahresfilmWirdErstellt.
  ///
  /// In de, this message translates to:
  /// **'Jahresfilm wird erstellt …'**
  String get jahresfilmWirdErstellt;

  /// No description provided for @jahrescollage.
  ///
  /// In de, this message translates to:
  /// **'12 Monate'**
  String get jahrescollage;

  /// No description provided for @jahrescollageTooltip.
  ///
  /// In de, this message translates to:
  /// **'Collage mit dem besten Foto jedes Monats'**
  String get jahrescollageTooltip;

  /// No description provided for @modellDdcolorTitel.
  ///
  /// In de, this message translates to:
  /// **'Kolorieren (DDColor)'**
  String get modellDdcolorTitel;

  /// No description provided for @modellDdcolorText.
  ///
  /// In de, this message translates to:
  /// **'Färbt alte Schwarzweiss-Fotos ein. Die Farbe rät das Modell aus dem, was im Bild zu sehen ist; die Schärfe bleibt die des Originals. Rund 130 MB, ein Foto dauert etwa eine Sekunde.'**
  String get modellDdcolorText;

  /// No description provided for @modellDdcolorLizenz.
  ///
  /// In de, this message translates to:
  /// **'Apache 2.0 (DDColor, Kang u. a.), ONNX-Export von edgetools'**
  String get modellDdcolorLizenz;

  /// No description provided for @aufgDdcolorModell.
  ///
  /// In de, this message translates to:
  /// **'das DDColor-Modell'**
  String get aufgDdcolorModell;

  /// No description provided for @bearbKolorieren.
  ///
  /// In de, this message translates to:
  /// **'Einfärben'**
  String get bearbKolorieren;

  /// No description provided for @bearbKolorierenFehler.
  ///
  /// In de, this message translates to:
  /// **'Einfärben fehlgeschlagen: {grund}'**
  String bearbKolorierenFehler(String grund);

  /// No description provided for @bearbNegativ.
  ///
  /// In de, this message translates to:
  /// **'Negativ umkehren'**
  String get bearbNegativ;

  /// No description provided for @bearbNegativFarbe.
  ///
  /// In de, this message translates to:
  /// **'Farbe'**
  String get bearbNegativFarbe;

  /// No description provided for @bearbNegativSchwarzweiss.
  ///
  /// In de, this message translates to:
  /// **'Schwarzweiß'**
  String get bearbNegativSchwarzweiss;

  /// No description provided for @bearbNegativMaskeAuto.
  ///
  /// In de, this message translates to:
  /// **'Filmmaske automatisch bestimmen'**
  String get bearbNegativMaskeAuto;

  /// No description provided for @bearbNegativPipette.
  ///
  /// In de, this message translates to:
  /// **'Filmmaske mit der Pipette vom Filmrand nehmen'**
  String get bearbNegativPipette;

  /// No description provided for @bearbNegativPipetteHinweis.
  ///
  /// In de, this message translates to:
  /// **'Auf den unbelichteten Filmrand tippen'**
  String get bearbNegativPipetteHinweis;

  /// No description provided for @bearbNegativSchwarz.
  ///
  /// In de, this message translates to:
  /// **'Schwarz'**
  String get bearbNegativSchwarz;

  /// No description provided for @bearbNegativWeiss.
  ///
  /// In de, this message translates to:
  /// **'Weiß'**
  String get bearbNegativWeiss;

  /// No description provided for @bearbNegativAnwenden.
  ///
  /// In de, this message translates to:
  /// **'Umkehren'**
  String get bearbNegativAnwenden;

  /// No description provided for @bearbNegativFehler.
  ///
  /// In de, this message translates to:
  /// **'Negativ umkehren fehlgeschlagen: {grund}'**
  String bearbNegativFehler(String grund);

  /// No description provided for @bearbRoteAugen.
  ///
  /// In de, this message translates to:
  /// **'Rote Augen entfernen'**
  String get bearbRoteAugen;

  /// No description provided for @bearbRoteAugenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Auf ein rotes Auge tippen, um es zu korrigieren; auf einen Kreis tippen, um ihn zu entfernen.'**
  String get bearbRoteAugenHinweis;

  /// No description provided for @bearbRoteAugenOhneModell.
  ///
  /// In de, this message translates to:
  /// **'Ohne Gesichtserkennung: auf die roten Augen tippen.'**
  String get bearbRoteAugenOhneModell;

  /// No description provided for @bearbRoteAugenKeinGesicht.
  ///
  /// In de, this message translates to:
  /// **'Kein Gesicht erkannt: auf die roten Augen tippen.'**
  String get bearbRoteAugenKeinGesicht;

  /// No description provided for @bearbRoteAugenGefunden.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{In den erkannten Gesichtern keine roten Augen gefunden.} =1{1 rotes Auge korrigiert.} other{{anzahl} rote Augen korrigiert.}}'**
  String bearbRoteAugenGefunden(int anzahl);

  /// No description provided for @bearbRoteAugenNichtsRot.
  ///
  /// In de, this message translates to:
  /// **'An dieser Stelle ist kein rotes Auge zu finden.'**
  String get bearbRoteAugenNichtsRot;

  /// No description provided for @bearbRoteAugenZurueck.
  ///
  /// In de, this message translates to:
  /// **'Letzte Stelle zurücknehmen'**
  String get bearbRoteAugenZurueck;

  /// No description provided for @bearbRoteAugenGroesse.
  ///
  /// In de, this message translates to:
  /// **'Kreisgröße'**
  String get bearbRoteAugenGroesse;

  /// No description provided for @bearbRoteAugenAnwenden.
  ///
  /// In de, this message translates to:
  /// **'Korrigieren'**
  String get bearbRoteAugenAnwenden;

  /// No description provided for @bearbRoteAugenFehler.
  ///
  /// In de, this message translates to:
  /// **'Rote Augen entfernen fehlgeschlagen: {grund}'**
  String bearbRoteAugenFehler(String grund);

  /// No description provided for @auswRueckFavorit.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}} als Favorit markiert'**
  String auswRueckFavorit(int anzahl);

  /// No description provided for @auswRueckBewertung.
  ///
  /// In de, this message translates to:
  /// **'Bewertung für {anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}} gesetzt'**
  String auswRueckBewertung(int anzahl);

  /// No description provided for @auswRueckFarbe.
  ///
  /// In de, this message translates to:
  /// **'Farbmarkierung für {anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}} gesetzt'**
  String auswRueckFarbe(int anzahl);

  /// No description provided for @auswRueckSchlagwort.
  ///
  /// In de, this message translates to:
  /// **'„{tag}“ an {anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}} vergeben'**
  String auswRueckSchlagwort(String tag, int anzahl);

  /// No description provided for @auswRueckAlbum.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}} ins Album gelegt'**
  String auswRueckAlbum(int anzahl);

  /// No description provided for @suchOhnePerson.
  ///
  /// In de, this message translates to:
  /// **'ohne Person'**
  String get suchOhnePerson;

  /// No description provided for @suchOhneSchlagwort.
  ///
  /// In de, this message translates to:
  /// **'ohne Schlagwort'**
  String get suchOhneSchlagwort;

  /// No description provided for @suchoptPersonenAusschliessen.
  ///
  /// In de, this message translates to:
  /// **'Ein Tipp wählt eine Person, ein zweiter schließt sie aus („ohne“), ein dritter hebt beides auf.'**
  String get suchoptPersonenAusschliessen;

  /// No description provided for @suchoptOhneTagsHint.
  ///
  /// In de, this message translates to:
  /// **'Ohne diese Schlagwörter …'**
  String get suchoptOhneTagsHint;

  /// No description provided for @soziogrammTitel.
  ///
  /// In de, this message translates to:
  /// **'Wer mit wem'**
  String get soziogrammTitel;

  /// No description provided for @soziogrammLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Verbindungen: Dafür müssen zwei benannte Personen auf mindestens zwei Fotos gemeinsam zu sehen sein.'**
  String get soziogrammLeer;

  /// No description provided for @soziogrammStaerkste.
  ///
  /// In de, this message translates to:
  /// **'Die engsten Verbindungen'**
  String get soziogrammStaerkste;

  /// No description provided for @soziogrammVerbindungenVon.
  ///
  /// In de, this message translates to:
  /// **'Mit {name} auf Fotos'**
  String soziogrammVerbindungenVon(String name);

  /// No description provided for @soziogrammGemeinsam.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}}'**
  String soziogrammGemeinsam(int anzahl);

  /// No description provided for @soziogrammHinweis.
  ///
  /// In de, this message translates to:
  /// **'Je dicker die Linie, desto mehr gemeinsame Fotos. Ein Tipp auf eine Person zeigt ihre Verbindungen, ein Tipp auf eine Verbindung die gemeinsamen Fotos. Gezeigt werden die dreißig Personen mit den meisten Fotos.'**
  String get soziogrammHinweis;

  /// No description provided for @dokumenteTitel.
  ///
  /// In de, this message translates to:
  /// **'Ausweise und Karten'**
  String get dokumenteTitel;

  /// No description provided for @dokumenteEinleitung.
  ///
  /// In de, this message translates to:
  /// **'Diese Fotos zeigen dem erkannten Text nach einen Ausweis, einen Pass, einen Führerschein oder eine Bankkarte. Im gesperrten Ordner sind sie verschlüsselt und nur mit PIN zu sehen. Ein Tipp wählt ab, ein Doppeltipp öffnet das Foto.'**
  String get dokumenteEinleitung;

  /// No description provided for @dokumenteKeine.
  ///
  /// In de, this message translates to:
  /// **'Unter den Fotos mit erkanntem Text ist kein Ausweis und keine Karte, die offen liegt.'**
  String get dokumenteKeine;

  /// No description provided for @dokumenteSperren.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto sperren} other{{anzahl} Fotos sperren}}'**
  String dokumenteSperren(int anzahl);

  /// No description provided for @dokumenteVerwerfen.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr vorschlagen'**
  String get dokumenteVerwerfen;

  /// No description provided for @dokumenteGesperrt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto liegt jetzt im gesperrten Ordner} other{{anzahl} Fotos liegen jetzt im gesperrten Ordner}}'**
  String dokumenteGesperrt(int anzahl);

  /// No description provided for @dokumentArtReisepass.
  ///
  /// In de, this message translates to:
  /// **'Reisepass'**
  String get dokumentArtReisepass;

  /// No description provided for @dokumentArtAusweis.
  ///
  /// In de, this message translates to:
  /// **'Ausweis'**
  String get dokumentArtAusweis;

  /// No description provided for @dokumentArtFuehrerschein.
  ///
  /// In de, this message translates to:
  /// **'Führerschein'**
  String get dokumentArtFuehrerschein;

  /// No description provided for @dokumentArtAufenthaltstitel.
  ///
  /// In de, this message translates to:
  /// **'Aufenthaltstitel'**
  String get dokumentArtAufenthaltstitel;

  /// No description provided for @dokumentArtKarte.
  ///
  /// In de, this message translates to:
  /// **'Bankkarte'**
  String get dokumentArtKarte;

  /// No description provided for @dokumentGrundPruefzeile.
  ///
  /// In de, this message translates to:
  /// **'Prüfzeile'**
  String get dokumentGrundPruefzeile;

  /// No description provided for @dokumentGrundKartennummer.
  ///
  /// In de, this message translates to:
  /// **'Kartennummer'**
  String get dokumentGrundKartennummer;

  /// No description provided for @dokumentGrundSchluesselwort.
  ///
  /// In de, this message translates to:
  /// **'Aufdruck'**
  String get dokumentGrundSchluesselwort;

  /// No description provided for @gesundheitDokumenteTitel.
  ///
  /// In de, this message translates to:
  /// **'Ausweise liegen offen'**
  String get gesundheitDokumenteTitel;

  /// No description provided for @gesundheitDokumenteOffen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto zeigt dem Text nach einen Ausweis oder eine Karte und liegt nicht im gesperrten Ordner.} other{{anzahl} Fotos zeigen dem Text nach einen Ausweis oder eine Karte und liegen nicht im gesperrten Ordner.}}'**
  String gesundheitDokumenteOffen(int anzahl);

  /// No description provided for @gesundheitDokumenteAnsehen.
  ///
  /// In de, this message translates to:
  /// **'Ansehen'**
  String get gesundheitDokumenteAnsehen;

  /// No description provided for @viewerVideobildSichern.
  ///
  /// In de, this message translates to:
  /// **'Dieses Bild als Foto sichern'**
  String get viewerVideobildSichern;

  /// No description provided for @viewerVideobildGesichert.
  ///
  /// In de, this message translates to:
  /// **'Bild bei {stelle} als Foto gesichert – mit Datum und Ort des Videos'**
  String viewerVideobildGesichert(String stelle);

  /// No description provided for @viewerVideobildSchonDa.
  ///
  /// In de, this message translates to:
  /// **'Genau dieses Bild ist schon als Foto gesichert.'**
  String get viewerVideobildSchonDa;

  /// No description provided for @viewerVideobildFehler.
  ///
  /// In de, this message translates to:
  /// **'Aus dem Video ließ sich an dieser Stelle kein Bild greifen.'**
  String get viewerVideobildFehler;

  /// No description provided for @datierungTitel.
  ///
  /// In de, this message translates to:
  /// **'Datierung festlegen'**
  String get datierungTitel;

  /// No description provided for @datierungOhneMonat.
  ///
  /// In de, this message translates to:
  /// **'Monat unbekannt'**
  String get datierungOhneMonat;

  /// No description provided for @datierungEinleitung.
  ///
  /// In de, this message translates to:
  /// **'Diese Fotos tragen kein echtes Aufnahmedatum – geraten beim Import oder vom Scanner gesetzt – und sehen alt aus. Die Bildsuche schätzt daraus das Jahrzehnt. Angegeben ist eine Spanne; ist sie zu breit, weiß das Modell es nicht, und es gibt nichts zu übernehmen. Übernommen wird die Mitte des Jahres, und das Datum bleibt als geschätzt markiert.'**
  String get datierungEinleitung;

  /// No description provided for @datierungOhneModell.
  ///
  /// In de, this message translates to:
  /// **'Für die Schätzung braucht es das Modell der Bildsuche (CLIP). Es lässt sich unter Einstellungen → KI-Modelle laden.'**
  String get datierungOhneModell;

  /// No description provided for @datierungKeine.
  ///
  /// In de, this message translates to:
  /// **'Unter den Fotos ohne echtes Aufnahmedatum sieht keines alt aus.'**
  String get datierungKeine;

  /// No description provided for @datierungUm.
  ///
  /// In de, this message translates to:
  /// **'um {jahr}'**
  String datierungUm(String jahr);

  /// No description provided for @datierungSpanne.
  ///
  /// In de, this message translates to:
  /// **'{von} bis {bis}'**
  String datierungSpanne(String von, String bis);

  /// No description provided for @datierungUnsicher.
  ///
  /// In de, this message translates to:
  /// **'zu unsicher ({von} bis {bis})'**
  String datierungUnsicher(String von, String bis);

  /// No description provided for @datierungEingegrenzt.
  ///
  /// In de, this message translates to:
  /// **'nach den Lebensdaten von {namen}'**
  String datierungEingegrenzt(String namen);

  /// No description provided for @datierungUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get datierungUebernehmen;

  /// No description provided for @datierungIstUebernommen.
  ///
  /// In de, this message translates to:
  /// **'Übernommen'**
  String get datierungIstUebernommen;

  /// No description provided for @datierungAlleUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Schätzung übernehmen} other{{anzahl} Schätzungen übernehmen}}'**
  String datierungAlleUebernehmen(int anzahl);

  /// No description provided for @datierungUebernommen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto zeitlich eingeordnet} other{{anzahl} Fotos zeitlich eingeordnet}}'**
  String datierungUebernommen(int anzahl);

  /// No description provided for @werkzDatierungText.
  ///
  /// In de, this message translates to:
  /// **'Schätzt für eingescannte und undatierte Fotos das Jahrzehnt – aus der Bildsuche, ohne neues Modell.'**
  String get werkzDatierungText;

  /// No description provided for @diashowMusikTitel.
  ///
  /// In de, this message translates to:
  /// **'Musik unterlegen?'**
  String get diashowMusikTitel;

  /// No description provided for @diashowMusikText.
  ///
  /// In de, this message translates to:
  /// **'Ein Musikstück von der Platte läuft unter der Diashow – wiederholt, wenn es kürzer ist, sonst mit dem Video beendet, am Ende ausgeblendet. Das Stück wird nur in das Video geschrieben, nicht in die Bibliothek übernommen.'**
  String get diashowMusikText;

  /// No description provided for @diashowOhneMusik.
  ///
  /// In de, this message translates to:
  /// **'Ohne Musik'**
  String get diashowOhneMusik;

  /// No description provided for @diashowMusikWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Musik wählen …'**
  String get diashowMusikWaehlen;

  /// No description provided for @erinnerungenTitel.
  ///
  /// In de, this message translates to:
  /// **'Erinnerungen'**
  String get erinnerungenTitel;

  /// No description provided for @erinnerungenUntertitel.
  ///
  /// In de, this message translates to:
  /// **'Die letzten zwei Wochen, was du dir gemerkt hast, und die schönsten Reisen'**
  String get erinnerungenUntertitel;

  /// No description provided for @erinnerungenGemerkt.
  ///
  /// In de, this message translates to:
  /// **'Gemerkt'**
  String get erinnerungenGemerkt;

  /// No description provided for @erinnerungenLetzteTage.
  ///
  /// In de, this message translates to:
  /// **'Die letzten zwei Wochen'**
  String get erinnerungenLetzteTage;

  /// No description provided for @erinnerungenKeine.
  ///
  /// In de, this message translates to:
  /// **'An keinem der letzten vierzehn Tage gibt es Fotos aus früheren Jahren.'**
  String get erinnerungenKeine;

  /// No description provided for @erinnerungenTagVorJahren.
  ///
  /// In de, this message translates to:
  /// **'{datum} · {jahre, plural, =1{vor einem Jahr} other{vor {jahre} Jahren}}'**
  String erinnerungenTagVorJahren(String datum, int jahre);

  /// No description provided for @erinnerungenMerken.
  ///
  /// In de, this message translates to:
  /// **'Merken'**
  String get erinnerungenMerken;

  /// No description provided for @erinnerungenVergessen.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr merken'**
  String get erinnerungenVergessen;

  /// No description provided for @erinnerungenSchoensteReisen.
  ///
  /// In de, this message translates to:
  /// **'Die schönsten Reisen'**
  String get erinnerungenSchoensteReisen;

  /// No description provided for @erinnerungenReise.
  ///
  /// In de, this message translates to:
  /// **'{name} {jahr} · {anzahl, plural, =1{1 Lieblingsfoto} other{{anzahl} Lieblingsfotos}}'**
  String erinnerungenReise(String name, String jahr, int anzahl);

  /// No description provided for @karteAusschnittListe.
  ///
  /// In de, this message translates to:
  /// **'Fotos im Ausschnitt'**
  String get karteAusschnittListe;

  /// No description provided for @karteImAusschnitt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Keine Fotos im Ausschnitt} =1{1 Foto im Ausschnitt} other{{anzahl} Fotos im Ausschnitt}}'**
  String karteImAusschnitt(int anzahl);

  /// No description provided for @karteAusschnittLeer.
  ///
  /// In de, this message translates to:
  /// **'Hier liegt kein Foto. Die Liste folgt der Karte, sobald sie stillsteht.'**
  String get karteAusschnittLeer;

  /// No description provided for @karteAufKarteZeigen.
  ///
  /// In de, this message translates to:
  /// **'Auf der Karte zeigen'**
  String get karteAufKarteZeigen;

  /// No description provided for @karteFilterSuche.
  ///
  /// In de, this message translates to:
  /// **'Suche „{text}“'**
  String karteFilterSuche(String text);

  /// No description provided for @karteFilterSuchergebnis.
  ///
  /// In de, this message translates to:
  /// **'Suchergebnis'**
  String get karteFilterSuchergebnis;

  /// No description provided for @karteFilterAlbum.
  ///
  /// In de, this message translates to:
  /// **'Album „{name}“'**
  String karteFilterAlbum(String name);

  /// No description provided for @karteFilterPerson.
  ///
  /// In de, this message translates to:
  /// **'Fotos von {name}'**
  String karteFilterPerson(String name);

  /// No description provided for @karteZeitraum.
  ///
  /// In de, this message translates to:
  /// **'Zeitraum wählen'**
  String get karteZeitraum;

  /// No description provided for @karteZeitraumVonBis.
  ///
  /// In de, this message translates to:
  /// **'{von} – {bis}'**
  String karteZeitraumVonBis(String von, String bis);

  /// No description provided for @karteGefiltert.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Gefiltert: kein Foto} =1{Gefiltert: 1 Foto} other{Gefiltert: {anzahl} Fotos}}'**
  String karteGefiltert(int anzahl);

  /// No description provided for @karteFilterAufheben.
  ///
  /// In de, this message translates to:
  /// **'Alle Fotos zeigen'**
  String get karteFilterAufheben;

  /// No description provided for @karteFilterLeer.
  ///
  /// In de, this message translates to:
  /// **'In dieser Auswahl hat kein Foto einen Ort.'**
  String get karteFilterLeer;

  /// No description provided for @bearbKratzerSuchen.
  ///
  /// In de, this message translates to:
  /// **'Kratzer und Staub suchen'**
  String get bearbKratzerSuchen;

  /// No description provided for @bearbRadieren.
  ///
  /// In de, this message translates to:
  /// **'Radierer: aus dem Vorschlag herausnehmen'**
  String get bearbRadieren;

  /// No description provided for @bearbKratzerKeine.
  ///
  /// In de, this message translates to:
  /// **'Keine Kratzer und kein Staub gefunden.'**
  String get bearbKratzerKeine;

  /// No description provided for @bearbKratzerGefunden.
  ///
  /// In de, this message translates to:
  /// **'Vorschlag: {kratzer, plural, =0{keine Kratzer} =1{1 Kratzer} other{{kratzer} Kratzer}}, {staub, plural, =0{kein Staub} =1{1 Staubkorn} other{{staub} Staubkörner}}. Prüfen, Falsches radieren, dann anwenden.'**
  String bearbKratzerGefunden(int kratzer, int staub);

  /// No description provided for @sucheHerkunft.
  ///
  /// In de, this message translates to:
  /// **'Herkunft'**
  String get sucheHerkunft;

  /// No description provided for @sucheHerkunftAlle.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get sucheHerkunftAlle;

  /// No description provided for @sucheHerkunftKamera.
  ///
  /// In de, this message translates to:
  /// **'Aus einer Kamera'**
  String get sucheHerkunftKamera;

  /// No description provided for @sucheHerkunftEmpfangen.
  ///
  /// In de, this message translates to:
  /// **'Empfangen'**
  String get sucheHerkunftEmpfangen;

  /// No description provided for @viewerDrittelRaster.
  ///
  /// In de, this message translates to:
  /// **'Drittel-Raster (R)'**
  String get viewerDrittelRaster;

  /// No description provided for @modellKratzerTitel.
  ///
  /// In de, this message translates to:
  /// **'Kratzer finden (Old Photos)'**
  String get modellKratzerTitel;

  /// No description provided for @modellKratzerText.
  ///
  /// In de, this message translates to:
  /// **'Findet Kratzer, Knicke und Risse in eingescannten Fotos – im Bildeditor unter „Objekt entfernen“, gefüllt wird mit LaMa. Ohne dieses Modell sucht die App nur nach langen geraden Linien und Staub. 75 MB.'**
  String get modellKratzerText;

  /// No description provided for @modellKratzerLizenz.
  ///
  /// In de, this message translates to:
  /// **'MIT (Bringing Old Photos Back to Life, Microsoft), nach ONNX umgewandelt'**
  String get modellKratzerLizenz;

  /// No description provided for @bearbKratzerModellGefunden.
  ///
  /// In de, this message translates to:
  /// **'Vorschlag des Kratzer-Modells: {stellen, plural, =1{1 Stelle} other{{stellen} Stellen}}. Prüfen, Falsches radieren, dann anwenden.'**
  String bearbKratzerModellGefunden(int stellen);

  /// No description provided for @aufgNeuSeitLauf.
  ///
  /// In de, this message translates to:
  /// **'Neu seit dem letzten Lauf: {anzahl}'**
  String aufgNeuSeitLauf(int anzahl);

  /// No description provided for @aufgAmServer.
  ///
  /// In de, this message translates to:
  /// **'Diese Bibliothek ist mit einem Server verbunden – dort läuft diese Arbeit.'**
  String get aufgAmServer;

  /// No description provided for @nurOhneServer.
  ///
  /// In de, this message translates to:
  /// **'Geht in einer mit dem Server verbundenen Bibliothek noch nicht: Es ändert Dateien, und die liegen beim Server.'**
  String get nurOhneServer;

  /// No description provided for @serverTitel.
  ///
  /// In de, this message translates to:
  /// **'Server'**
  String get serverTitel;

  /// No description provided for @einstBeschrServer.
  ///
  /// In de, this message translates to:
  /// **'Mit einem eigenen Photo-Vault-Server verbinden, die Bibliothek dorthin umziehen'**
  String get einstBeschrServer;

  /// No description provided for @serverErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Mit einem eigenen Photo-Vault-Server liegt die Bibliothek dort, und dieser Rechner arbeitet mit einer Kopie: Änderungen gehen zum Server, auch nach einer Zeit ohne Verbindung. Auswerten erledigt der Server, Originale kommen, wenn sie gebraucht werden.'**
  String get serverErklaerung;

  /// No description provided for @serverVerbinden.
  ///
  /// In de, this message translates to:
  /// **'Mit einem Server verbinden …'**
  String get serverVerbinden;

  /// No description provided for @serverVerbundenMit.
  ///
  /// In de, this message translates to:
  /// **'Verbunden mit {ort}'**
  String serverVerbundenMit(String ort);

  /// No description provided for @serverKontoGeraet.
  ///
  /// In de, this message translates to:
  /// **'Konto {konto} · Gerät {geraet}'**
  String serverKontoGeraet(String konto, String geraet);

  /// No description provided for @serverImHeimnetz.
  ///
  /// In de, this message translates to:
  /// **'Über das Heimnetz verbunden'**
  String get serverImHeimnetz;

  /// No description provided for @serverVonAussen.
  ///
  /// In de, this message translates to:
  /// **'Von außen verbunden'**
  String get serverVonAussen;

  /// No description provided for @serverAbgeglichen.
  ///
  /// In de, this message translates to:
  /// **'Abgeglichen'**
  String get serverAbgeglichen;

  /// No description provided for @serverVerbindet.
  ///
  /// In de, this message translates to:
  /// **'Verbindet …'**
  String get serverVerbindet;

  /// No description provided for @serverOffline.
  ///
  /// In de, this message translates to:
  /// **'Server nicht erreichbar – {n} Änderungen warten'**
  String serverOffline(int n);

  /// No description provided for @serverSendet.
  ///
  /// In de, this message translates to:
  /// **'{n} Änderungen gehen zum Server'**
  String serverSendet(int n);

  /// No description provided for @serverAbgelehnt.
  ///
  /// In de, this message translates to:
  /// **'{n} Änderungen hat der Server abgelehnt; sie sind zurückgenommen.'**
  String serverAbgelehnt(int n);

  /// No description provided for @serverAbgemeldet.
  ///
  /// In de, this message translates to:
  /// **'Dieses Gerät ist beim Server abgemeldet. Neu verbinden, um weiterzuarbeiten.'**
  String get serverAbgemeldet;

  /// No description provided for @serverTrennen.
  ///
  /// In de, this message translates to:
  /// **'Vom Server trennen …'**
  String get serverTrennen;

  /// No description provided for @serverTrennenTitel.
  ///
  /// In de, this message translates to:
  /// **'Vom Server trennen?'**
  String get serverTrennenTitel;

  /// No description provided for @serverTrennenText.
  ///
  /// In de, this message translates to:
  /// **'Dieses Gerät meldet sich beim Server ab. Die Kopie auf diesem Rechner bleibt als eigene Bibliothek – mit allem, was schon heruntergeladen ist; Originale, die nie geöffnet wurden, fehlen darin. Änderungen, die noch warten, gehen verloren.'**
  String get serverTrennenText;

  /// No description provided for @serverTrennenAktion.
  ///
  /// In de, this message translates to:
  /// **'Trennen'**
  String get serverTrennenAktion;

  /// No description provided for @serverGetrennt.
  ///
  /// In de, this message translates to:
  /// **'Getrennt. Photo Vault muss neu starten.'**
  String get serverGetrennt;

  /// No description provided for @serverTrennt.
  ///
  /// In de, this message translates to:
  /// **'Trenne …'**
  String get serverTrennt;

  /// No description provided for @serverVerbindenTitel.
  ///
  /// In de, this message translates to:
  /// **'Mit Server verbinden'**
  String get serverVerbindenTitel;

  /// No description provided for @serverAdresse.
  ///
  /// In de, this message translates to:
  /// **'Adresse des Servers'**
  String get serverAdresse;

  /// No description provided for @serverAdresseHinweis.
  ///
  /// In de, this message translates to:
  /// **'z. B. https://fotos.example.de'**
  String get serverAdresseHinweis;

  /// No description provided for @serverName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get serverName;

  /// No description provided for @serverPasswort.
  ///
  /// In de, this message translates to:
  /// **'Passwort'**
  String get serverPasswort;

  /// No description provided for @serverGeraet.
  ///
  /// In de, this message translates to:
  /// **'Name dieses Geräts'**
  String get serverGeraet;

  /// No description provided for @serverAnmelden.
  ///
  /// In de, this message translates to:
  /// **'Anmelden'**
  String get serverAnmelden;

  /// No description provided for @serverPasskey.
  ///
  /// In de, this message translates to:
  /// **'Mit Passkey anmelden'**
  String get serverPasskey;

  /// No description provided for @serverPasskeyUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'Dieser Server kennt noch keine Passkeys.'**
  String get serverPasskeyUnbekannt;

  /// No description provided for @serverPasskeySeite.
  ///
  /// In de, this message translates to:
  /// **'Angemeldet. Zurück zu Photo Vault – dieses Fenster lässt sich schliessen.'**
  String get serverPasskeySeite;

  /// No description provided for @serverPasskeyAbgebrochen.
  ///
  /// In de, this message translates to:
  /// **'Die Anmeldung mit Passkey wurde nicht abgeschlossen.'**
  String get serverPasskeyAbgebrochen;

  /// No description provided for @serverNichtErreichbar.
  ///
  /// In de, this message translates to:
  /// **'Unter dieser Adresse antwortet kein Server.'**
  String get serverNichtErreichbar;

  /// No description provided for @serverGeradeNichtErreichbar.
  ///
  /// In de, this message translates to:
  /// **'Der Server ist gerade nicht erreichbar.'**
  String get serverGeradeNichtErreichbar;

  /// No description provided for @serverAbzugOhnePlatz.
  ///
  /// In de, this message translates to:
  /// **'Auf dem Server ist zu wenig Platz frei, um die Bibliothek für dieses Gerät zu kopieren. Bitte dort Platz schaffen und es erneut versuchen.'**
  String get serverAbzugOhnePlatz;

  /// No description provided for @serverKeinPhotoVault.
  ///
  /// In de, this message translates to:
  /// **'Dort antwortet ein Server, aber kein Photo-Vault-Server in passender Fassung.'**
  String get serverKeinPhotoVault;

  /// No description provided for @serverNurHttps.
  ///
  /// In de, this message translates to:
  /// **'Ohne Verschlüsselung (http://) nur im eigenen Netz – für eine Adresse im Internet bitte https:// verwenden.'**
  String get serverNurHttps;

  /// No description provided for @serverAppZuAlt.
  ///
  /// In de, this message translates to:
  /// **'Der Server ist neuer als diese App – bitte Photo Vault aktualisieren. Bis dahin gleicht nichts ab.'**
  String get serverAppZuAlt;

  /// No description provided for @serverZuAlt.
  ///
  /// In de, this message translates to:
  /// **'Der Server ist älter als diese App – bitte den Server aktualisieren. Bis dahin gleicht nichts ab.'**
  String get serverZuAlt;

  /// No description provided for @serverSicherungTitel.
  ///
  /// In de, this message translates to:
  /// **'Sicherung des Servers'**
  String get serverSicherungTitel;

  /// No description provided for @serverSicherungAus.
  ///
  /// In de, this message translates to:
  /// **'Auf dem Server ist kein Sicherungsziel eingestellt (PV_SICHERUNG).'**
  String get serverSicherungAus;

  /// No description provided for @serverSicherungNichtEingerichtet.
  ///
  /// In de, this message translates to:
  /// **'Das Sicherungsziel {ziel} ist eingestellt, die Sicherung aber noch nicht eingerichtet.'**
  String serverSicherungNichtEingerichtet(String ziel);

  /// No description provided for @serverSicherungEinrichten.
  ///
  /// In de, this message translates to:
  /// **'Sicherung einrichten …'**
  String get serverSicherungEinrichten;

  /// No description provided for @serverSicherungEinrichtenText.
  ///
  /// In de, this message translates to:
  /// **'Die Sicherung wird mit dieser Passphrase verschlüsselt. Ohne sie lässt sie sich nicht wiederherstellen – bitte sicher aufbewahren, nicht auf dem Server. Sie lässt sich später nicht ändern.'**
  String get serverSicherungEinrichtenText;

  /// No description provided for @serverSicherungPassphrase.
  ///
  /// In de, this message translates to:
  /// **'Passphrase'**
  String get serverSicherungPassphrase;

  /// No description provided for @serverSicherungOk.
  ///
  /// In de, this message translates to:
  /// **'Letzte Sicherung: {wann}, {neu, plural, =0{nichts Neues} =1{1 neue Datei} other{{neu} neue Dateien}}. Nächste: {naechste}.'**
  String serverSicherungOk(String wann, int neu, String naechste);

  /// No description provided for @serverSicherungNochNie.
  ///
  /// In de, this message translates to:
  /// **'Noch nicht gelaufen. Nächste: {naechste}.'**
  String serverSicherungNochNie(String naechste);

  /// No description provided for @serverSicherungLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Die Sicherung läuft gerade …'**
  String get serverSicherungLaeuft;

  /// No description provided for @serverSicherungFehler.
  ///
  /// In de, this message translates to:
  /// **'Die letzte Sicherung ist gescheitert: {grund}'**
  String serverSicherungFehler(String grund);

  /// No description provided for @serverSicherungProbeGescheitert.
  ///
  /// In de, this message translates to:
  /// **'Die Wiederherstellungsprobe war nicht erfolgreich – ein Teil der Sicherung ließ sich nicht probeweise zurückholen.'**
  String get serverSicherungProbeGescheitert;

  /// No description provided for @serverSicherungVeraltet.
  ///
  /// In de, this message translates to:
  /// **'Seit {wann} keine gelungene Sicherung.'**
  String serverSicherungVeraltet(String wann);

  /// No description provided for @serverSicherungVeraltetNie.
  ///
  /// In de, this message translates to:
  /// **'Seit dem Einrichten keine gelungene Sicherung.'**
  String get serverSicherungVeraltetNie;

  /// No description provided for @serverSicherungZielFehlt.
  ///
  /// In de, this message translates to:
  /// **'Am Sicherungsziel fehlt die Kennmarke – ist das NAS eingehängt?'**
  String get serverSicherungZielFehlt;

  /// No description provided for @serverSicherungZielNeu.
  ///
  /// In de, this message translates to:
  /// **'Ziel neu einrichten …'**
  String get serverSicherungZielNeu;

  /// No description provided for @serverSicherungZielNeuText.
  ///
  /// In de, this message translates to:
  /// **'Nur, wenn das Sicherungsziel neu oder leer ist. Ist das NAS bloß nicht eingehängt, bitte zuerst das prüfen. Was am Ziel fehlt, kommt beim nächsten Lauf von selbst hinzu.'**
  String get serverSicherungZielNeuText;

  /// No description provided for @serverSicherungJetzt.
  ///
  /// In de, this message translates to:
  /// **'Jetzt sichern'**
  String get serverSicherungJetzt;

  /// No description provided for @serverSicherungGestartet.
  ///
  /// In de, this message translates to:
  /// **'Die Sicherung läuft.'**
  String get serverSicherungGestartet;

  /// No description provided for @serverSicherungWarnung.
  ///
  /// In de, this message translates to:
  /// **'Die Sicherung des Servers braucht Aufmerksamkeit (Einstellungen → Server).'**
  String get serverSicherungWarnung;

  /// No description provided for @serverSpeicherStand.
  ///
  /// In de, this message translates to:
  /// **'Speicher auf dem Server: {frei} frei von {gesamt}'**
  String serverSpeicherStand(String frei, String gesamt);

  /// No description provided for @serverSpeicherKnapp.
  ///
  /// In de, this message translates to:
  /// **'Der Speicher des Servers wird knapp: noch {frei} frei.'**
  String serverSpeicherKnapp(String frei);

  /// No description provided for @serverSpeicherVoll.
  ///
  /// In de, this message translates to:
  /// **'Der Speicher des Servers ist voll. Neue Fotos nimmt er erst wieder an, wenn Platz frei ist.'**
  String get serverSpeicherVoll;

  /// No description provided for @serverKontingentStand.
  ///
  /// In de, this message translates to:
  /// **'Dein Konto: {belegt} von {grenze} belegt'**
  String serverKontingentStand(String belegt, String grenze);

  /// No description provided for @serverKontingentVoll.
  ///
  /// In de, this message translates to:
  /// **'Dein Konto hat seine Speichergrenze erreicht ({grenze}). Neue Fotos nimmt der Server erst wieder an, wenn Platz frei ist.'**
  String serverKontingentVoll(String grenze);

  /// No description provided for @serverErstesTitel.
  ///
  /// In de, this message translates to:
  /// **'Erstes Konto anlegen'**
  String get serverErstesTitel;

  /// No description provided for @serverErstesText.
  ///
  /// In de, this message translates to:
  /// **'Dieser Server hat noch kein Konto. Mit dem Namen „{name}“ und dem Passwort von eben wird das erste angelegt. Es wird Verwalter und kann später weitere Konten anlegen.'**
  String serverErstesText(String name);

  /// No description provided for @serverErstesTextOffen.
  ///
  /// In de, this message translates to:
  /// **'Hat der Server noch kein Konto, wird mit dem Namen „{name}“ und dem Passwort von eben das erste angelegt. Es wird Verwalter und kann später weitere Konten anlegen. Das erste Konto lässt sich nur aus dem Heimnetz anlegen.'**
  String serverErstesTextOffen(String name);

  /// No description provided for @serverNeuerServer.
  ///
  /// In de, this message translates to:
  /// **'Neuer Server? Erstes Konto anlegen'**
  String get serverNeuerServer;

  /// No description provided for @serverPasswortWiederholen.
  ///
  /// In de, this message translates to:
  /// **'Passwort wiederholen'**
  String get serverPasswortWiederholen;

  /// No description provided for @serverErstesAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Konto anlegen und anmelden'**
  String get serverErstesAnlegen;

  /// No description provided for @serverPasswortUngleich.
  ///
  /// In de, this message translates to:
  /// **'Die beiden Passwörter stimmen nicht überein.'**
  String get serverPasswortUngleich;

  /// No description provided for @serverPasswortZuKurz.
  ///
  /// In de, this message translates to:
  /// **'Das Passwort braucht mindestens {n} Zeichen.'**
  String serverPasswortZuKurz(int n);

  /// No description provided for @serverNameUngueltig.
  ///
  /// In de, this message translates to:
  /// **'Der Name braucht 2 bis 40 Buchstaben, Ziffern, Punkt, Strich oder Unterstrich.'**
  String get serverNameUngueltig;

  /// No description provided for @serverErstesNurHeimnetz.
  ///
  /// In de, this message translates to:
  /// **'Das erste Konto lässt sich nur aus dem Heimnetz anlegen, nicht über den Zugang von außen.'**
  String get serverErstesNurHeimnetz;

  /// No description provided for @serverSchonEingerichtet.
  ///
  /// In de, this message translates to:
  /// **'Der Server hat inzwischen ein Konto. Bitte damit anmelden.'**
  String get serverSchonEingerichtet;

  /// No description provided for @serverKontenVerwalten.
  ///
  /// In de, this message translates to:
  /// **'Konten verwalten …'**
  String get serverKontenVerwalten;

  /// No description provided for @serverKontenTitel.
  ///
  /// In de, this message translates to:
  /// **'Konten auf dem Server'**
  String get serverKontenTitel;

  /// No description provided for @serverKontoAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Konto anlegen …'**
  String get serverKontoAnlegen;

  /// No description provided for @serverKontoVerwalter.
  ///
  /// In de, this message translates to:
  /// **'Verwalter'**
  String get serverKontoVerwalter;

  /// No description provided for @serverKontoAlsVerwalter.
  ///
  /// In de, this message translates to:
  /// **'Darf ebenfalls Konten verwalten'**
  String get serverKontoAlsVerwalter;

  /// No description provided for @serverKontoGeraete.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =0{kein Gerät} =1{1 Gerät} other{{n} Geräte}}'**
  String serverKontoGeraete(int n);

  /// No description provided for @serverKontoBelegt.
  ///
  /// In de, this message translates to:
  /// **'{groesse} belegt'**
  String serverKontoBelegt(String groesse);

  /// No description provided for @serverKontoBelegtVon.
  ///
  /// In de, this message translates to:
  /// **'{belegt} von {grenze} belegt'**
  String serverKontoBelegtVon(String belegt, String grenze);

  /// No description provided for @serverKontoMitTotp.
  ///
  /// In de, this message translates to:
  /// **'mit TOTP'**
  String get serverKontoMitTotp;

  /// No description provided for @serverKontoOhneTotp.
  ///
  /// In de, this message translates to:
  /// **'ohne TOTP'**
  String get serverKontoOhneTotp;

  /// No description provided for @serverKontoGesperrt.
  ///
  /// In de, this message translates to:
  /// **'gesperrt nach Fehlversuchen'**
  String get serverKontoGesperrt;

  /// No description provided for @serverKontoDu.
  ///
  /// In de, this message translates to:
  /// **'dein Konto'**
  String get serverKontoDu;

  /// No description provided for @serverKontoPasswortSetzen.
  ///
  /// In de, this message translates to:
  /// **'Passwort neu setzen …'**
  String get serverKontoPasswortSetzen;

  /// No description provided for @serverKontoPasswortSetzenText.
  ///
  /// In de, this message translates to:
  /// **'Alle Geräte von „{name}“ werden dabei abgemeldet.'**
  String serverKontoPasswortSetzenText(String name);

  /// No description provided for @serverKontoTotpZuruecksetzen.
  ///
  /// In de, this message translates to:
  /// **'TOTP zurücksetzen'**
  String get serverKontoTotpZuruecksetzen;

  /// No description provided for @serverKontoTotpZurueckgesetzt.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ richtet TOTP bei der nächsten Anmeldung neu ein.'**
  String serverKontoTotpZurueckgesetzt(String name);

  /// No description provided for @serverKontoEntsperren.
  ///
  /// In de, this message translates to:
  /// **'Entsperren'**
  String get serverKontoEntsperren;

  /// No description provided for @serverKontoEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Entfernen …'**
  String get serverKontoEntfernen;

  /// No description provided for @serverKontoEntfernenTitel.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ entfernen?'**
  String serverKontoEntfernenTitel(String name);

  /// No description provided for @serverKontoEntfernenText.
  ///
  /// In de, this message translates to:
  /// **'Das Konto und seine Geräte werden entfernt. Die Bibliothek mit allen Fotos bleibt auf dem Server liegen: Sie wird beiseitegelegt, nicht gelöscht, und lässt sich nur dort von Hand löschen.'**
  String get serverKontoEntfernenText;

  /// No description provided for @serverKontoErledigt.
  ///
  /// In de, this message translates to:
  /// **'Erledigt.'**
  String get serverKontoErledigt;

  /// No description provided for @serverRechenhilfe.
  ///
  /// In de, this message translates to:
  /// **'Für den Server mitrechnen'**
  String get serverRechenhilfe;

  /// No description provided for @serverRechenhilfeText.
  ///
  /// In de, this message translates to:
  /// **'Solange Photo Vault hier offen ist, übernimmt dieser Rechner Bildanalyse, Texterkennung und Bildbeschreibung für den Server – mit den Modellen, die hier installiert sind. Eingetragen wird auf dem Server.'**
  String get serverRechenhilfeText;

  /// No description provided for @serverRechenhilfeRechnet.
  ///
  /// In de, this message translates to:
  /// **'Rechnet – {n, plural, =1{1 Ergebnis} other{{n} Ergebnisse}} geliefert'**
  String serverRechenhilfeRechnet(int n);

  /// No description provided for @serverRechenhilfeWartet.
  ///
  /// In de, this message translates to:
  /// **'Wartet auf Arbeit – {n, plural, =1{1 Ergebnis} other{{n} Ergebnisse}} geliefert'**
  String serverRechenhilfeWartet(int n);

  /// No description provided for @serverRechenhilfeKeinModell.
  ///
  /// In de, this message translates to:
  /// **'Hier ist kein Modell installiert, mit dem dieser Rechner dem Server helfen könnte.'**
  String get serverRechenhilfeKeinModell;

  /// No description provided for @serverRechenhilfeOffline.
  ///
  /// In de, this message translates to:
  /// **'Der Server ist nicht erreichbar.'**
  String get serverRechenhilfeOffline;

  /// No description provided for @serverRechenhilfeServerZuAlt.
  ///
  /// In de, this message translates to:
  /// **'Der Server kann das noch nicht – bitte den Server aktualisieren.'**
  String get serverRechenhilfeServerZuAlt;

  /// No description provided for @serverRechenhilfeAusgelassen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Eine Aufnahme ließ} other{{n} Aufnahmen ließen}} sich hier nicht rechnen; die übernimmt der Server.'**
  String serverRechenhilfeAusgelassen(int n);

  /// No description provided for @serverFalsch.
  ///
  /// In de, this message translates to:
  /// **'Name, Passwort oder Code stimmt nicht.'**
  String get serverFalsch;

  /// No description provided for @serverGebremst.
  ///
  /// In de, this message translates to:
  /// **'Zu viele Fehlversuche – bitte in {sekunden} Sekunden erneut versuchen.'**
  String serverGebremst(int sekunden);

  /// No description provided for @serverCodeTitel.
  ///
  /// In de, this message translates to:
  /// **'Code aus der Authenticator-App'**
  String get serverCodeTitel;

  /// No description provided for @serverCodeHinweis.
  ///
  /// In de, this message translates to:
  /// **'Sechs Ziffern – oder einer der Wiederherstellungscodes.'**
  String get serverCodeHinweis;

  /// No description provided for @serverBestaetigen.
  ///
  /// In de, this message translates to:
  /// **'Bestätigen'**
  String get serverBestaetigen;

  /// No description provided for @serverTotpTitel.
  ///
  /// In de, this message translates to:
  /// **'Zwei-Faktor-Anmeldung einrichten'**
  String get serverTotpTitel;

  /// No description provided for @serverTotpText.
  ///
  /// In de, this message translates to:
  /// **'Diesen Code mit einer Authenticator-App einlesen – oder das Geheimnis abtippen – und dann den ersten Code eingeben.'**
  String get serverTotpText;

  /// No description provided for @serverCodesTitel.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellungscodes'**
  String get serverCodesTitel;

  /// No description provided for @serverCodesText.
  ///
  /// In de, this message translates to:
  /// **'Jeder Code gilt einmal, wenn das Telefon fehlt. Jetzt sicher aufbewahren – sie werden nicht noch einmal gezeigt.'**
  String get serverCodesText;

  /// No description provided for @serverKopieren.
  ///
  /// In de, this message translates to:
  /// **'Kopieren'**
  String get serverKopieren;

  /// No description provided for @serverKopiert.
  ///
  /// In de, this message translates to:
  /// **'In die Zwischenablage kopiert.'**
  String get serverKopiert;

  /// No description provided for @serverWeiter.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get serverWeiter;

  /// No description provided for @serverWahlTitel.
  ///
  /// In de, this message translates to:
  /// **'Welche Bibliothek soll es sein?'**
  String get serverWahlTitel;

  /// No description provided for @serverServerBib.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek des Servers hier öffnen'**
  String get serverServerBib;

  /// No description provided for @serverServerBibText.
  ///
  /// In de, this message translates to:
  /// **'{n} Aufnahmen. Auf diesem Rechner entsteht eine Kopie; Originale kommen, wenn sie gebraucht werden.'**
  String serverServerBibText(int n);

  /// No description provided for @serverUmziehen.
  ///
  /// In de, this message translates to:
  /// **'Diese Bibliothek auf den Server umziehen'**
  String get serverUmziehen;

  /// No description provided for @serverUmziehenText.
  ///
  /// In de, this message translates to:
  /// **'{n} Aufnahmen samt allen Dateien. Danach ist diese Bibliothek die Kopie der Bibliothek auf dem Server. Währenddessen bitte nichts ändern.'**
  String serverUmziehenText(int n);

  /// No description provided for @serverUmziehenNichtLeer.
  ///
  /// In de, this message translates to:
  /// **'Geht nur, solange die Bibliothek auf dem Server leer ist.'**
  String get serverUmziehenNichtLeer;

  /// No description provided for @serverUmziehenSchonVerbunden.
  ///
  /// In de, this message translates to:
  /// **'Diese Bibliothek ist schon mit einem Server verbunden.'**
  String get serverUmziehenSchonVerbunden;

  /// No description provided for @serverLaedt.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek kommt vom Server …'**
  String get serverLaedt;

  /// No description provided for @serverZiehtUm.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek zieht auf den Server …'**
  String get serverZiehtUm;

  /// No description provided for @serverFertigNeustart.
  ///
  /// In de, this message translates to:
  /// **'Fertig. Photo Vault muss neu starten und öffnet dann die verbundene Bibliothek.'**
  String get serverFertigNeustart;

  /// No description provided for @serverFehler.
  ///
  /// In de, this message translates to:
  /// **'Hat nicht geklappt'**
  String get serverFehler;

  /// No description provided for @stufeVideobilder.
  ///
  /// In de, this message translates to:
  /// **'Videobilder'**
  String get stufeVideobilder;

  /// No description provided for @werkzAutoVorschlaege.
  ///
  /// In de, this message translates to:
  /// **'Sichere Vorschläge automatisch übernehmen'**
  String get werkzAutoVorschlaege;

  /// No description provided for @werkzAutoVorschlaegeText.
  ///
  /// In de, this message translates to:
  /// **'Wiedererkannte Gesichter ab dieser Sicherheit werden ohne Rückfrage zugeordnet und dabei gekennzeichnet, ebenso ganze Gruppen, in denen jedes Gesicht auf dieselbe Person zeigt; unsichere bleiben Vorschläge.'**
  String get werkzAutoVorschlaegeText;

  /// No description provided for @werkzAutoVorschlaegeAb.
  ///
  /// In de, this message translates to:
  /// **'ab {wert}'**
  String werkzAutoVorschlaegeAb(String wert);

  /// No description provided for @serverEigenesKonto.
  ///
  /// In de, this message translates to:
  /// **'Mein Konto …'**
  String get serverEigenesKonto;

  /// No description provided for @serverEigenesKontoTitel.
  ///
  /// In de, this message translates to:
  /// **'Mein Konto auf dem Server'**
  String get serverEigenesKontoTitel;

  /// No description provided for @serverGeraeteTitel.
  ///
  /// In de, this message translates to:
  /// **'Geräte'**
  String get serverGeraeteTitel;

  /// No description provided for @serverDiesesGeraet.
  ///
  /// In de, this message translates to:
  /// **'dieser Rechner'**
  String get serverDiesesGeraet;

  /// No description provided for @serverGeraetZuletzt.
  ///
  /// In de, this message translates to:
  /// **'zuletzt {zeit}'**
  String serverGeraetZuletzt(String zeit);

  /// No description provided for @serverGeraetAbmelden.
  ///
  /// In de, this message translates to:
  /// **'Abmelden'**
  String get serverGeraetAbmelden;

  /// No description provided for @serverGeraetAbmeldenFrage.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ abmelden? Das Gerät muss sich danach neu anmelden.'**
  String serverGeraetAbmeldenFrage(String name);

  /// No description provided for @serverPasswortAendern.
  ///
  /// In de, this message translates to:
  /// **'Passwort ändern'**
  String get serverPasswortAendern;

  /// No description provided for @serverKontoLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Konto löschen …'**
  String get serverKontoLoeschen;

  /// No description provided for @serverKontoLoeschenTitel.
  ///
  /// In de, this message translates to:
  /// **'Konto löschen'**
  String get serverKontoLoeschenTitel;

  /// No description provided for @serverKontoLoeschenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Löscht dein Konto auf dem Server; deine Bibliothek dort folgt nach 30 Tagen.'**
  String get serverKontoLoeschenHinweis;

  /// No description provided for @serverKontoLoeschenText.
  ///
  /// In de, this message translates to:
  /// **'Dein Konto „{name}“ wird sofort gelöscht, und alle seine Geräte werden abgemeldet. Deine Fotos, Videos und Angaben auf dem Server legt Photo Vault noch {tage} Tage beiseite – so lange kann der Verwalter des Servers sie sichern – und löscht sie danach endgültig. Die Kopie auf diesem Rechner bleibt wie beim Trennen als eigene Bibliothek; Originale, die nie geöffnet wurden, fehlen darin.'**
  String serverKontoLoeschenText(String name, int tage);

  /// No description provided for @serverKontoLoeschenName.
  ///
  /// In de, this message translates to:
  /// **'Zur Bestätigung den Kontonamen eingeben'**
  String get serverKontoLoeschenName;

  /// No description provided for @serverKontoLoeschenKnopf.
  ///
  /// In de, this message translates to:
  /// **'Konto endgültig löschen'**
  String get serverKontoLoeschenKnopf;

  /// No description provided for @serverKontoLoeschenFalsch.
  ///
  /// In de, this message translates to:
  /// **'Passwort oder Code stimmt nicht.'**
  String get serverKontoLoeschenFalsch;

  /// No description provided for @serverKontoLoeschenLetzterVerwalter.
  ///
  /// In de, this message translates to:
  /// **'Das ist der letzte Verwalter dieses Servers. Lege zuerst ein anderes Verwalterkonto an.'**
  String get serverKontoLoeschenLetzterVerwalter;

  /// No description provided for @serverKontoGeloescht.
  ///
  /// In de, this message translates to:
  /// **'Konto gelöscht. Photo Vault muss neu starten.'**
  String get serverKontoGeloescht;

  /// No description provided for @serverPasswortAlt.
  ///
  /// In de, this message translates to:
  /// **'Bisheriges Passwort'**
  String get serverPasswortAlt;

  /// No description provided for @serverPasswortNeu.
  ///
  /// In de, this message translates to:
  /// **'Neues Passwort'**
  String get serverPasswortNeu;

  /// No description provided for @serverTotpCode.
  ///
  /// In de, this message translates to:
  /// **'Code aus der Authenticator-App'**
  String get serverTotpCode;

  /// No description provided for @serverAndereAbmelden.
  ///
  /// In de, this message translates to:
  /// **'Alle anderen Geräte abmelden'**
  String get serverAndereAbmelden;

  /// No description provided for @serverPasswortGeaendert.
  ///
  /// In de, this message translates to:
  /// **'Das Passwort ist geändert.'**
  String get serverPasswortGeaendert;

  /// No description provided for @serverAendern.
  ///
  /// In de, this message translates to:
  /// **'Ändern'**
  String get serverAendern;

  /// No description provided for @serverOidcTitel.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung über den Anbieter'**
  String get serverOidcTitel;

  /// No description provided for @serverOidcVerknuepft.
  ///
  /// In de, this message translates to:
  /// **'Verknüpft mit {anbieter}'**
  String serverOidcVerknuepft(String anbieter);

  /// No description provided for @serverOidcNicht.
  ///
  /// In de, this message translates to:
  /// **'Nicht verknüpft – die Anmeldung geht dann nur mit Passwort.'**
  String get serverOidcNicht;

  /// No description provided for @serverOidcVerknuepfen.
  ///
  /// In de, this message translates to:
  /// **'Verknüpfen …'**
  String get serverOidcVerknuepfen;

  /// No description provided for @serverOidcLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Im Browser beim Anbieter anmelden – Photo Vault wartet …'**
  String get serverOidcLaeuft;

  /// No description provided for @serverOidcFertig.
  ///
  /// In de, this message translates to:
  /// **'Verknüpft. Künftig geht die Anmeldung auch über den Anbieter.'**
  String get serverOidcFertig;

  /// No description provided for @serverOidcAbgelehnt.
  ///
  /// In de, this message translates to:
  /// **'Nicht verknüpft – im Browser abgebrochen oder abgelehnt.'**
  String get serverOidcAbgelehnt;

  /// No description provided for @serverOidcZeitUm.
  ///
  /// In de, this message translates to:
  /// **'Nicht verknüpft – aus dem Browser kam keine Antwort.'**
  String get serverOidcZeitUm;

  /// No description provided for @serverOidcVergeben.
  ///
  /// In de, this message translates to:
  /// **'Dieses Konto beim Anbieter gehört schon zu einem anderen Konto.'**
  String get serverOidcVergeben;

  /// No description provided for @serverOidcSeite.
  ///
  /// In de, this message translates to:
  /// **'Fertig – du kannst dieses Fenster schliessen und zu Photo Vault zurückkehren.'**
  String get serverOidcSeite;

  /// No description provided for @aufnahmedatenTitel.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmedaten aus dem Dateinamen'**
  String get aufnahmedatenTitel;

  /// No description provided for @werkzAufnahmedatenText.
  ///
  /// In de, this message translates to:
  /// **'Findet Fotos, deren Dateiname ein anderes Datum nennt als die Bibliothek – etwa „24-11-13 10-48-28.jpg“ mit dem Datum des Kopierens.'**
  String get werkzAufnahmedatenText;

  /// No description provided for @aufnahmedatenEinleitung.
  ///
  /// In de, this message translates to:
  /// **'Bei diesen Aufnahmen nennt der Dateiname ein anderes Datum. Die Datei geht dem Namen vor: Trägt sie selbst ein Datum, gibt es nur dann einen Vorschlag, wenn sie dasselbe nennt. Übernommen wird nur das Datum in der Bibliothek; die Dateien bleiben unverändert.'**
  String get aufnahmedatenEinleitung;

  /// No description provided for @aufnahmedatenKeine.
  ///
  /// In de, this message translates to:
  /// **'Alle Aufnahmedaten passen zu ihren Dateinamen.'**
  String get aufnahmedatenKeine;

  /// No description provided for @aufnahmedatenUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'{n} übernehmen'**
  String aufnahmedatenUebernehmen(int n);

  /// No description provided for @aufnahmedatenUebernommen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Ein Aufnahmedatum übernommen} other{{n} Aufnahmedaten übernommen}}'**
  String aufnahmedatenUebernommen(int n);

  /// No description provided for @aufnahmedatenLautName.
  ///
  /// In de, this message translates to:
  /// **'laut Dateiname'**
  String get aufnahmedatenLautName;

  /// No description provided for @aufnahmedatenLautDatei.
  ///
  /// In de, this message translates to:
  /// **'laut Datei und Dateiname'**
  String get aufnahmedatenLautDatei;

  /// No description provided for @aufnahmedatenNurTag.
  ///
  /// In de, this message translates to:
  /// **'nur der Tag, bleibt geschätzt'**
  String get aufnahmedatenNurTag;

  /// No description provided for @aufnahmedatenGeschaetzt.
  ///
  /// In de, this message translates to:
  /// **'geschätzt'**
  String get aufnahmedatenGeschaetzt;

  /// No description provided for @infoNameNennt.
  ///
  /// In de, this message translates to:
  /// **'Der Dateiname nennt {datum}'**
  String infoNameNennt(String datum);

  /// No description provided for @infoDateiNennt.
  ///
  /// In de, this message translates to:
  /// **'Datei und Dateiname nennen {datum}'**
  String infoDateiNennt(String datum);

  /// No description provided for @infoDatumUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get infoDatumUebernehmen;

  /// No description provided for @backupWartetPassphrase.
  ///
  /// In de, this message translates to:
  /// **'{tage, plural, =0{Das automatische Backup ist fällig und wartet auf die Passphrase.} =1{Das automatische Backup wartet auf die Passphrase – das letzte ist einen Tag alt.} other{Das automatische Backup wartet auf die Passphrase – das letzte ist {tage} Tage alt.}}'**
  String backupWartetPassphrase(int tage);

  /// No description provided for @backupWartetPassphraseNie.
  ///
  /// In de, this message translates to:
  /// **'Das automatische Backup wartet auf die Passphrase und ist noch nie gelaufen.'**
  String get backupWartetPassphraseNie;

  /// No description provided for @backupPassphraseEingeben.
  ///
  /// In de, this message translates to:
  /// **'Passphrase eingeben'**
  String get backupPassphraseEingeben;

  /// No description provided for @backupFehlgeschlagenMeldung.
  ///
  /// In de, this message translates to:
  /// **'Das automatische Backup ist fehlgeschlagen: {fehler}'**
  String backupFehlgeschlagenMeldung(String fehler);

  /// No description provided for @backupErledigt.
  ///
  /// In de, this message translates to:
  /// **'Automatisches Backup erledigt.'**
  String get backupErledigt;

  /// No description provided for @backupDateienFehlen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Das automatische Backup ist gelaufen, aber 1 Datei ließ sich nicht sichern; sie kommt beim nächsten Lauf wieder dran.} other{Das automatische Backup ist gelaufen, aber {n} Dateien ließen sich nicht sichern; sie kommen beim nächsten Lauf wieder dran.}}'**
  String backupDateienFehlen(int n);

  /// No description provided for @duplBehalten.
  ///
  /// In de, this message translates to:
  /// **'Behalten'**
  String get duplBehalten;

  /// No description provided for @duplBehaltenEine.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ behalten und die andere Aufnahme in den Papierkorb legen?'**
  String duplBehaltenEine(String name);

  /// No description provided for @duplBehaltenMehrere.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ behalten und die {n} anderen in den Papierkorb legen?'**
  String duplBehaltenMehrere(String name, int n);

  /// No description provided for @duplAufnahmen.
  ///
  /// In de, this message translates to:
  /// **'{n} Aufnahmen'**
  String duplAufnahmen(int n);

  /// No description provided for @duplNurVonHand.
  ///
  /// In de, this message translates to:
  /// **'{n} Aufnahmen · mehrere ausgezeichnet, nur von Hand'**
  String duplNurVonHand(int n);

  /// No description provided for @duplRegelHinweis.
  ///
  /// In de, this message translates to:
  /// **'Umrandet ist, was behalten wird. „Behalten“ wählt weitere Fotos dazu oder ab, der Knopf der Gruppe räumt sie auf. Gruppen mit mehreren Favoriten oder Bewertungen lässt „Kopien in den Papierkorb“ aus. Schlagwörter, Alben und Sterne der Kopien gehen auf das beste behaltene über.'**
  String get duplRegelHinweis;

  /// No description provided for @duplAuswahlInPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'{n} in den Papierkorb'**
  String duplAuswahlInPapierkorb(int n);

  /// No description provided for @duplAlleBehalten.
  ///
  /// In de, this message translates to:
  /// **'Alle behalten'**
  String get duplAlleBehalten;

  /// No description provided for @duplAuswahlBehalten.
  ///
  /// In de, this message translates to:
  /// **'{behalten} Fotos behalten und {weg} in den Papierkorb legen? Die behaltenen gelten danach nicht mehr als Duplikate voneinander.'**
  String duplAuswahlBehalten(int behalten, int weg);

  /// No description provided for @duplKopienInPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Kopie in den Papierkorb} other{{n} Kopien in den Papierkorb}}'**
  String duplKopienInPapierkorb(int n);

  /// No description provided for @backupZielGesperrt.
  ///
  /// In de, this message translates to:
  /// **'macOS lässt das automatische Backup nicht in den Zielordner schreiben. Bitte den Zielordner in den Einstellungen einmal neu wählen – danach bleibt der Zugriff auch nach einem Neustart erhalten.'**
  String get backupZielGesperrt;

  /// No description provided for @backupZurEinstellung.
  ///
  /// In de, this message translates to:
  /// **'Zu den Einstellungen'**
  String get backupZurEinstellung;

  /// No description provided for @serverTokenSpeichernFehler.
  ///
  /// In de, this message translates to:
  /// **'Das Server-Token konnte nicht geschützt gespeichert werden. Die Verbindung wurde nicht geändert.'**
  String get serverTokenSpeichernFehler;

  /// No description provided for @scanTitel.
  ///
  /// In de, this message translates to:
  /// **'Scan-Arbeitsbereich'**
  String get scanTitel;

  /// No description provided for @scanWerkzeugText.
  ///
  /// In de, this message translates to:
  /// **'Mehrere Papierfotos in Scans erkennen, prüfen, drehen und als einzelne Aufnahmen importieren – aus PNG und TIFF verlustfrei.'**
  String get scanWerkzeugText;

  /// No description provided for @scanText.
  ///
  /// In de, this message translates to:
  /// **'Wähle Flachbettscans aus. Erkannte Einzelfotos werden erst nach deiner Sichtprüfung importiert; die Quelldateien bleiben unverändert. Aus PNG, TIFF und BMP entsteht je Foto ein verlustfreies PNG, aus JPEG ein JPEG in hoher Qualität.'**
  String get scanText;

  /// No description provided for @scanDateienWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Scans auswählen'**
  String get scanDateienWaehlen;

  /// No description provided for @scanNochKeine.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Scans ausgewählt.'**
  String get scanNochKeine;

  /// No description provided for @scanGanzesBild.
  ///
  /// In de, this message translates to:
  /// **'Ganzen Scan verwenden'**
  String get scanGanzesBild;

  /// No description provided for @scanErkannt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto erkannt} other{{anzahl} Fotos erkannt}}'**
  String scanErkannt(int anzahl);

  /// No description provided for @scanFotoNummer.
  ///
  /// In de, this message translates to:
  /// **'Foto {nummer}'**
  String scanFotoNummer(int nummer);

  /// No description provided for @scanLinksDrehen.
  ///
  /// In de, this message translates to:
  /// **'Nach links drehen'**
  String get scanLinksDrehen;

  /// No description provided for @scanRechtsDrehen.
  ///
  /// In de, this message translates to:
  /// **'Nach rechts drehen'**
  String get scanRechtsDrehen;

  /// No description provided for @scanBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Gemeinsame Beschreibung (optional)'**
  String get scanBeschreibung;

  /// No description provided for @scanDatumKeins.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmedatum festlegen (optional)'**
  String get scanDatumKeins;

  /// No description provided for @scanPaarweise.
  ///
  /// In de, this message translates to:
  /// **'Vorder- und Rückseiten paarweise stapeln'**
  String get scanPaarweise;

  /// No description provided for @scanPaarweiseText.
  ///
  /// In de, this message translates to:
  /// **'Je zwei ausgewählte Ausschnitte werden als Varianten zusammengehalten; die Vorderseite bleibt sichtbar.'**
  String get scanPaarweiseText;

  /// No description provided for @scanRestaurieren.
  ///
  /// In de, this message translates to:
  /// **'Nach dem Import restaurieren'**
  String get scanRestaurieren;

  /// No description provided for @scanRestaurierenText.
  ///
  /// In de, this message translates to:
  /// **'Reiht die neuen Fotos in die vorhandene lokale Restaurierungs-Warteschlange ein.'**
  String get scanRestaurierenText;

  /// No description provided for @scanImportieren.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Ausschnitte importieren'**
  String scanImportieren(int anzahl);

  /// No description provided for @scanKeineAuswahl.
  ///
  /// In de, this message translates to:
  /// **'Wähle mindestens einen erkannten Ausschnitt aus.'**
  String get scanKeineAuswahl;

  /// No description provided for @scanUngerade.
  ///
  /// In de, this message translates to:
  /// **'Für Vorder- und Rückseiten muss eine gerade Anzahl ausgewählt sein.'**
  String get scanUngerade;

  /// No description provided for @scanPaarNichtGestapelt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Bei einem Paar fehlte eine Seite (Duplikat oder Fehler); das andere Foto wurde importiert, aber nicht gestapelt.} other{Bei {anzahl} Paaren fehlte eine Seite (Duplikat oder Fehler); die übrigen Fotos wurden importiert, aber nicht gestapelt.}}'**
  String scanPaarNichtGestapelt(int anzahl);

  /// No description provided for @scanFertig.
  ///
  /// In de, this message translates to:
  /// **'Scan-Import: {neu} neu, {duplikate} Duplikate, {fehler} Fehler.'**
  String scanFertig(int neu, int duplikate, int fehler);

  /// No description provided for @scanFehler.
  ///
  /// In de, this message translates to:
  /// **'Der Scan-Arbeitsbereich konnte den Vorgang nicht abschließen: {fehler}'**
  String scanFehler(String fehler);

  /// No description provided for @videobandTitel.
  ///
  /// In de, this message translates to:
  /// **'Videobänder zerlegen'**
  String get videobandTitel;

  /// No description provided for @videobandWerkzeugText.
  ///
  /// In de, this message translates to:
  /// **'Digitalisierte Bänder (MiniDV, VHS, Hi8) in ihre Aufnahmen zerlegen und jede Szene datieren – DV verlustfrei und mit der Aufnahmezeit aus dem Band.'**
  String get videobandWerkzeugText;

  /// No description provided for @videobandText.
  ///
  /// In de, this message translates to:
  /// **'Wähle ein digitalisiertes Band. MiniDV und Digital8 tragen die Aufnahmezeit in jedem Bild: Wo sie springt, beginnt eine neue Aufnahme, und jede bekommt ihr Datum. Bei VHS, Hi8 und Video8 wird nach Schwarzbildern und harten Schnitten gesucht; das Datum kommt aus der Einblendung der Kamera oder von dir. Die Datei des Bandes bleibt unverändert.'**
  String get videobandText;

  /// No description provided for @videobandWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Band auswählen'**
  String get videobandWaehlen;

  /// No description provided for @videobandNochKeins.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Band ausgewählt.'**
  String get videobandNochKeins;

  /// No description provided for @videobandLesen.
  ///
  /// In de, this message translates to:
  /// **'Band wird untersucht …'**
  String get videobandLesen;

  /// No description provided for @videobandEinblendungLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Datumseinblendungen werden gelesen …'**
  String get videobandEinblendungLaeuft;

  /// No description provided for @videobandSzenen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Szene} other{{anzahl} Szenen}} · {dauer}'**
  String videobandSzenen(int anzahl, String dauer);

  /// No description provided for @videobandQuelleBandzeit.
  ///
  /// In de, this message translates to:
  /// **'Grenzen aus der Aufnahmezeit im Band (DV).'**
  String get videobandQuelleBandzeit;

  /// No description provided for @videobandQuelleBild.
  ///
  /// In de, this message translates to:
  /// **'Grenzen aus Schwarzbildern und Schnitten im Bild – bitte prüfen.'**
  String get videobandQuelleBild;

  /// No description provided for @videobandVerlustfrei.
  ///
  /// In de, this message translates to:
  /// **'Die Szenen werden verlustfrei geschnitten, ohne neu zu kodieren.'**
  String get videobandVerlustfrei;

  /// No description provided for @videobandNeuKodiert.
  ///
  /// In de, this message translates to:
  /// **'Die Szenen werden neu kodiert (H.264): Dieses Format lässt sich nur an Schlüsselbildern verlustfrei schneiden.'**
  String get videobandNeuKodiert;

  /// No description provided for @videobandBildSuchen.
  ///
  /// In de, this message translates to:
  /// **'Stattdessen im Bild suchen'**
  String get videobandBildSuchen;

  /// No description provided for @videobandEmpfindlichkeit.
  ///
  /// In de, this message translates to:
  /// **'Empfindlichkeit'**
  String get videobandEmpfindlichkeit;

  /// No description provided for @videobandEmpfindlichkeitGering.
  ///
  /// In de, this message translates to:
  /// **'Gering'**
  String get videobandEmpfindlichkeitGering;

  /// No description provided for @videobandEmpfindlichkeitMittel.
  ///
  /// In de, this message translates to:
  /// **'Mittel'**
  String get videobandEmpfindlichkeitMittel;

  /// No description provided for @videobandEmpfindlichkeitHoch.
  ///
  /// In de, this message translates to:
  /// **'Hoch'**
  String get videobandEmpfindlichkeitHoch;

  /// No description provided for @videobandNeuSuchen.
  ///
  /// In de, this message translates to:
  /// **'Neu suchen'**
  String get videobandNeuSuchen;

  /// No description provided for @videobandNeuSuchenText.
  ///
  /// In de, this message translates to:
  /// **'Von Hand geteilte und zusammengelegte Szenen gehen dabei verloren.'**
  String get videobandNeuSuchenText;

  /// No description provided for @videobandSzene.
  ///
  /// In de, this message translates to:
  /// **'Szene {nummer}'**
  String videobandSzene(int nummer);

  /// No description provided for @videobandOhneDatum.
  ///
  /// In de, this message translates to:
  /// **'Ohne Datum'**
  String get videobandOhneDatum;

  /// No description provided for @videobandAusBand.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmezeit aus dem Band'**
  String get videobandAusBand;

  /// No description provided for @videobandAusEinblendung.
  ///
  /// In de, this message translates to:
  /// **'Aus der Einblendung gelesen'**
  String get videobandAusEinblendung;

  /// No description provided for @videobandVorgabeGilt.
  ///
  /// In de, this message translates to:
  /// **'Datum des Bandes'**
  String get videobandVorgabeGilt;

  /// No description provided for @videobandDatumSetzen.
  ///
  /// In de, this message translates to:
  /// **'Datum setzen'**
  String get videobandDatumSetzen;

  /// No description provided for @videobandDatumEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Datum entfernen'**
  String get videobandDatumEntfernen;

  /// No description provided for @videobandTeilen.
  ///
  /// In de, this message translates to:
  /// **'Teilen …'**
  String get videobandTeilen;

  /// No description provided for @videobandTeilenTitel.
  ///
  /// In de, this message translates to:
  /// **'Szene teilen'**
  String get videobandTeilenTitel;

  /// No description provided for @videobandTeilenText.
  ///
  /// In de, this message translates to:
  /// **'Wähle das erste Bild der neuen Szene.'**
  String get videobandTeilenText;

  /// No description provided for @videobandTeilenKnopf.
  ///
  /// In de, this message translates to:
  /// **'Teilen'**
  String get videobandTeilenKnopf;

  /// No description provided for @videobandZusammenlegen.
  ///
  /// In de, this message translates to:
  /// **'Mit der nächsten Szene zusammenlegen'**
  String get videobandZusammenlegen;

  /// No description provided for @videobandUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Als Aufnahme anlegen'**
  String get videobandUebernehmen;

  /// No description provided for @videobandEinblendung.
  ///
  /// In de, this message translates to:
  /// **'Datum aus der Einblendung lesen'**
  String get videobandEinblendung;

  /// No description provided for @videobandEinblendungText.
  ///
  /// In de, this message translates to:
  /// **'Liest bei Szenen ohne Aufnahmezeit das Datum, das der Camcorder ins Bild geschrieben hat.'**
  String get videobandEinblendungText;

  /// No description provided for @videobandVorgabe.
  ///
  /// In de, this message translates to:
  /// **'Datum für Szenen ohne eigenes'**
  String get videobandVorgabe;

  /// No description provided for @videobandVorgabeKeine.
  ///
  /// In de, this message translates to:
  /// **'Keins gesetzt – sie bekommen das Datum des Bandes, als geschätzt.'**
  String get videobandVorgabeKeine;

  /// No description provided for @videobandAblage.
  ///
  /// In de, this message translates to:
  /// **'Das Band danach'**
  String get videobandAblage;

  /// No description provided for @videobandAblageArchiv.
  ///
  /// In de, this message translates to:
  /// **'Ins Archiv, mit den Szenen in einem Album'**
  String get videobandAblageArchiv;

  /// No description provided for @videobandAblageArchivText.
  ///
  /// In de, this message translates to:
  /// **'Die Szenen stehen einzeln an ihrem Tag in Zeitleiste und Rückblicken.'**
  String get videobandAblageArchivText;

  /// No description provided for @videobandAblageStapel.
  ///
  /// In de, this message translates to:
  /// **'Mit den Szenen stapeln'**
  String get videobandAblageStapel;

  /// No description provided for @videobandAblageStapelText.
  ///
  /// In de, this message translates to:
  /// **'Das Band ist das Titelbild; die Szenen liegen im Stapel und erscheinen nicht einzeln in der Zeitleiste.'**
  String get videobandAblageStapelText;

  /// No description provided for @videobandAnlegen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Szene anlegen} other{{anzahl} Szenen anlegen}}'**
  String videobandAnlegen(int anzahl);

  /// No description provided for @videobandOffenLassen.
  ///
  /// In de, this message translates to:
  /// **'Bitte diese Seite offen lassen, bis alle Szenen angelegt sind.'**
  String get videobandOffenLassen;

  /// No description provided for @videobandKeineSzene.
  ///
  /// In de, this message translates to:
  /// **'Wähle mindestens eine Szene aus.'**
  String get videobandKeineSzene;

  /// No description provided for @videobandFertig.
  ///
  /// In de, this message translates to:
  /// **'Band abgelegt: {neu} Szenen neu, {duplikate} schon vorhanden, {fehler} Fehler.'**
  String videobandFertig(int neu, int duplikate, int fehler);

  /// No description provided for @videobandFehler.
  ///
  /// In de, this message translates to:
  /// **'Das Band ließ sich nicht zerlegen: {fehler}'**
  String videobandFehler(String fehler);

  /// No description provided for @videobandUnlesbar.
  ///
  /// In de, this message translates to:
  /// **'Das Video ließ sich nicht lesen.'**
  String get videobandUnlesbar;

  /// No description provided for @videobandPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'Das Band liegt im Papierkorb. Hole es zuerst zurück.'**
  String get videobandPapierkorb;

  /// No description provided for @serverRechenzeit.
  ///
  /// In de, this message translates to:
  /// **'Wann rechnen'**
  String get serverRechenzeit;

  /// No description provided for @serverRechenzeitImmer.
  ///
  /// In de, this message translates to:
  /// **'Immer'**
  String get serverRechenzeitImmer;

  /// No description provided for @serverRechenzeitAmNetz.
  ///
  /// In de, this message translates to:
  /// **'Am Netzteil'**
  String get serverRechenzeitAmNetz;

  /// No description provided for @serverRechenzeitUnbenutzt.
  ///
  /// In de, this message translates to:
  /// **'Unbenutzt'**
  String get serverRechenzeitUnbenutzt;

  /// No description provided for @serverRechenzeitImmerText.
  ///
  /// In de, this message translates to:
  /// **'Auch auf Akku.'**
  String get serverRechenzeitImmerText;

  /// No description provided for @serverRechenzeitAmNetzText.
  ///
  /// In de, this message translates to:
  /// **'Nicht auf Akku – ein Rechner ohne Akku rechnet immer.'**
  String get serverRechenzeitAmNetzText;

  /// No description provided for @serverRechenzeitUnbenutztText.
  ///
  /// In de, this message translates to:
  /// **'Am Netzteil und erst, wenn 5 Minuten niemand Maus oder Tastatur benutzt hat.'**
  String get serverRechenzeitUnbenutztText;

  /// No description provided for @serverRechenhilfePausiertAkku.
  ///
  /// In de, this message translates to:
  /// **'Pausiert – der Rechner läuft auf Akku.'**
  String get serverRechenhilfePausiertAkku;

  /// No description provided for @serverRechenhilfePausiertBenutzt.
  ///
  /// In de, this message translates to:
  /// **'Pausiert – der Rechner wird gerade benutzt.'**
  String get serverRechenhilfePausiertBenutzt;

  /// No description provided for @backupProbeTitel.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellungsprobe'**
  String get backupProbeTitel;

  /// No description provided for @backupProbeNochNie.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Wiederherstellungsprobe. Nach vollständigen Sicherungen wird automatisch eine Stichprobe wiederhergestellt.'**
  String get backupProbeNochNie;

  /// No description provided for @backupProbeStarten.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellung erproben'**
  String get backupProbeStarten;

  /// No description provided for @backupProbeMitDatenbank.
  ///
  /// In de, this message translates to:
  /// **'Datenbank geprüft'**
  String get backupProbeMitDatenbank;

  /// No description provided for @backupProbeMitMetadaten.
  ///
  /// In de, this message translates to:
  /// **'Metadaten geprüft'**
  String get backupProbeMitMetadaten;

  /// No description provided for @backupProbeErfolg.
  ///
  /// In de, this message translates to:
  /// **'{wann}: {originale} von {gesamt} Originalen probeweise wiederhergestellt; {datenbank}. Die aktive Bibliothek wurde nicht verändert.'**
  String backupProbeErfolg(
    String wann,
    int originale,
    int gesamt,
    String datenbank,
  );

  /// No description provided for @backupProbeBeschaedigt.
  ///
  /// In de, this message translates to:
  /// **'Beschädigt im Sicherungsziel: {namen}. Die nächste Sicherung schreibt sie aus der Bibliothek neu.'**
  String backupProbeBeschaedigt(String namen);

  /// No description provided for @backupProbeFehler.
  ///
  /// In de, this message translates to:
  /// **'{wann}: Die Wiederherstellungsprobe war nicht erfolgreich. Sicherungsdateien, Passphrase und verfügbaren Platz prüfen. Ein früherer Erfolg gilt nur für den damaligen Stand.'**
  String backupProbeFehler(String wann);

  /// No description provided for @backupProbeZuGross.
  ///
  /// In de, this message translates to:
  /// **'{wann}: Stichprobe übersprungen – kein Original passt in das Prüfbudget von 128 MB. Die vollständige Dateiprüfung kann unabhängig davon gestartet werden.'**
  String backupProbeZuGross(String wann);

  /// No description provided for @importOrdnerTitel.
  ///
  /// In de, this message translates to:
  /// **'Aus den Ordnernamen'**
  String get importOrdnerTitel;

  /// No description provided for @importOrdnerZeile.
  ///
  /// In de, this message translates to:
  /// **'{ordner} · {anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}}'**
  String importOrdnerZeile(String ordner, int anzahl);

  /// No description provided for @importOrdnerAlbum.
  ///
  /// In de, this message translates to:
  /// **'Album „{name}“'**
  String importOrdnerAlbum(String name);

  /// No description provided for @importOrdnerSchlagwort.
  ///
  /// In de, this message translates to:
  /// **'Schlagwort „{name}“'**
  String importOrdnerSchlagwort(String name);

  /// No description provided for @importOrdnerDatum.
  ///
  /// In de, this message translates to:
  /// **'{spanne} für Fotos ohne Datum'**
  String importOrdnerDatum(String spanne);

  /// No description provided for @importPlanTitel.
  ///
  /// In de, this message translates to:
  /// **'Import prüfen'**
  String get importPlanTitel;

  /// No description provided for @importPlanRegeln.
  ///
  /// In de, this message translates to:
  /// **'Regeln bearbeiten'**
  String get importPlanRegeln;

  /// No description provided for @importPlanHinweis.
  ///
  /// In de, this message translates to:
  /// **'Prüfe die Auswahl vor dem Import. Der angezeigte Platzbedarf umfasst die Originale; Vorschauen und Datenbank benötigen zusätzlichen Platz. Regelaktionen sind eine Momentaufnahme.'**
  String get importPlanHinweis;

  /// No description provided for @importPlanBilanz.
  ///
  /// In de, this message translates to:
  /// **'{neu} ausgewählt · {bytes} Originale · {duplikate} Dubletten · {fehler} nicht übernehmbar'**
  String importPlanBilanz(int neu, String bytes, int duplikate, int fehler);

  /// No description provided for @importPlanSpaeter.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Regeln für erkannte Bildinhalte werden erst nach der Bildanalyse ausgewertet.'**
  String importPlanSpaeter(int anzahl);

  /// No description provided for @importPlanServerAlt.
  ///
  /// In de, this message translates to:
  /// **'Der verbundene Server unterstützt die geprüfte Übernahme noch nicht. Bitte zuerst den Server aktualisieren.'**
  String get importPlanServerAlt;

  /// No description provided for @importPlanGeaendert.
  ///
  /// In de, this message translates to:
  /// **'Dateien oder Regeln konnten nicht zuverlässig geprüft werden oder haben sich geändert. Bitte erneut prüfen.'**
  String get importPlanGeaendert;

  /// No description provided for @importPlanErneut.
  ///
  /// In de, this message translates to:
  /// **'Erneut prüfen'**
  String get importPlanErneut;

  /// No description provided for @importPlanFortschritt.
  ///
  /// In de, this message translates to:
  /// **'{fertig} von {gesamt} Dateien geprüft'**
  String importPlanFortschritt(int fertig, int gesamt);

  /// No description provided for @importPlanNeu.
  ///
  /// In de, this message translates to:
  /// **'Neu'**
  String get importPlanNeu;

  /// No description provided for @importPlanVorhanden.
  ///
  /// In de, this message translates to:
  /// **'Bereits in der Bibliothek'**
  String get importPlanVorhanden;

  /// No description provided for @importPlanDoppelt.
  ///
  /// In de, this message translates to:
  /// **'Identischer Inhalt bereits in dieser Auswahl'**
  String get importPlanDoppelt;

  /// No description provided for @importPlanFormat.
  ///
  /// In de, this message translates to:
  /// **'Format wird nicht unterstützt'**
  String get importPlanFormat;

  /// No description provided for @importPlanBeilage.
  ///
  /// In de, this message translates to:
  /// **'Beilage zu {foto} – wird mit dem Foto übernommen'**
  String importPlanBeilage(String foto);

  /// No description provided for @importPlanFehler.
  ///
  /// In de, this message translates to:
  /// **'Datei fehlt, ist nicht lesbar oder wurde während der Prüfung geändert'**
  String get importPlanFehler;

  /// No description provided for @importPlanDatumGeschaetzt.
  ///
  /// In de, this message translates to:
  /// **'Datum geschätzt'**
  String get importPlanDatumGeschaetzt;

  /// No description provided for @importPlanAlben.
  ///
  /// In de, this message translates to:
  /// **'Alben: {namen}'**
  String importPlanAlben(String namen);

  /// No description provided for @importPlanTags.
  ///
  /// In de, this message translates to:
  /// **'Schlagwörter: {namen}'**
  String importPlanTags(String namen);

  /// No description provided for @importPlanTreffer.
  ///
  /// In de, this message translates to:
  /// **'Passende Regeln: {namen}'**
  String importPlanTreffer(String namen);

  /// No description provided for @importPlanFavorit.
  ///
  /// In de, this message translates to:
  /// **'Als Favorit markieren'**
  String get importPlanFavorit;

  /// No description provided for @importPlanArchiv.
  ///
  /// In de, this message translates to:
  /// **'Ins Archiv legen'**
  String get importPlanArchiv;

  /// No description provided for @importPlanZielGeloescht.
  ///
  /// In de, this message translates to:
  /// **'Zielalbum gelöscht ({namen}) – das Foto kommt ohne dieses Album herein.'**
  String importPlanZielGeloescht(String namen);

  /// No description provided for @regelZielalbumGeloescht.
  ///
  /// In de, this message translates to:
  /// **'Zielalbum gelöscht – Regel bearbeiten'**
  String get regelZielalbumGeloescht;

  /// No description provided for @presetZielalbumGeloescht.
  ///
  /// In de, this message translates to:
  /// **'Zielalbum gelöscht – Preset bearbeiten'**
  String get presetZielalbumGeloescht;

  /// No description provided for @importPlanStarten.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Datei importieren} other{{anzahl} Dateien importieren}}'**
  String importPlanStarten(int anzahl);

  /// No description provided for @regelAusloeserDateiname.
  ///
  /// In de, this message translates to:
  /// **'Dateiname enthält'**
  String get regelAusloeserDateiname;

  /// No description provided for @regelAusloeserDateiendung.
  ///
  /// In de, this message translates to:
  /// **'Dateiendung'**
  String get regelAusloeserDateiendung;

  /// No description provided for @regelAusloeserHerkunft.
  ///
  /// In de, this message translates to:
  /// **'Herkunft: Bildschirmfoto/Messenger'**
  String get regelAusloeserHerkunft;

  /// No description provided for @regelDateinameWert.
  ///
  /// In de, this message translates to:
  /// **'Text im Dateinamen'**
  String get regelDateinameWert;

  /// No description provided for @regelDateiendungWert.
  ///
  /// In de, this message translates to:
  /// **'Endungen, z. B. jpg, heic'**
  String get regelDateiendungWert;

  /// No description provided for @regelDateiUngueltig.
  ///
  /// In de, this message translates to:
  /// **'Suchtext angeben oder gültige Dateiendungen durch Kommas trennen.'**
  String get regelDateiUngueltig;

  /// No description provided for @regelHerkunftWert.
  ///
  /// In de, this message translates to:
  /// **'Bildschirmfotos, Bilder aus Messengern und Fotos ohne Kameradaten'**
  String get regelHerkunftWert;

  /// No description provided for @regelHerkunftHinweis.
  ///
  /// In de, this message translates to:
  /// **'Dieselbe Erkennung wie der Suchfilter „Empfangen“: ein Foto ohne Kamerahersteller in den Angaben oder ein Name, wie ihn WhatsApp, Signal, Telegram oder ein Bildschirmfoto vergibt. Videos zählen nur nach dem Namen, denn bei vielen Kameravideos fehlt der Hersteller. Auch Scans ohne Kameradaten zählen dazu – vor dem Speichern zeigt die Vorschau, welche vorhandenen Fotos passen.'**
  String get regelHerkunftHinweis;

  /// No description provided for @regelArchivieren.
  ///
  /// In de, this message translates to:
  /// **'Ins Archiv legen'**
  String get regelArchivieren;

  /// No description provided for @regelArchivierenText.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr in Zeitleiste und Rückblicken, weiter in Alben und Suche'**
  String get regelArchivierenText;

  /// No description provided for @regelArchivTeil.
  ///
  /// In de, this message translates to:
  /// **'Archiv'**
  String get regelArchivTeil;

  /// No description provided for @regelVorschauTitel.
  ///
  /// In de, this message translates to:
  /// **'Vorhandene Fotos'**
  String get regelVorschauTitel;

  /// No description provided for @regelVorschauText.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 vorhandenes Foto passt} other{{anzahl} vorhandene Fotos passen}} zu „{name}“. Neue Fotos bekommen die Regel beim Import; auf diese hier wirkt sie nur, wenn du es willst.'**
  String regelVorschauText(int anzahl, String name);

  /// No description provided for @regelVorschauMehr.
  ///
  /// In de, this message translates to:
  /// **'… und {anzahl} weitere'**
  String regelVorschauMehr(int anzahl);

  /// No description provided for @regelNurNeue.
  ///
  /// In de, this message translates to:
  /// **'Nur für neue Fotos'**
  String get regelNurNeue;

  /// No description provided for @regelAuchVorhandene.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Auch auf 1 vorhandenes anwenden} other{Auch auf {anzahl} vorhandene anwenden}}'**
  String regelAuchVorhandene(int anzahl);

  /// No description provided for @regelAngewendet.
  ///
  /// In de, this message translates to:
  /// **'Regel auf {anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}} angewendet'**
  String regelAngewendet(int anzahl);

  /// No description provided for @syncUebersicht.
  ///
  /// In de, this message translates to:
  /// **'Änderungen und Konflikte'**
  String get syncUebersicht;

  /// No description provided for @darktableAmServerLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Der Server rendert die darktable-Bearbeitung.'**
  String get darktableAmServerLaeuft;

  /// No description provided for @darktableAmServerFertig.
  ///
  /// In de, this message translates to:
  /// **'Die darktable-Bearbeitung ist gerendert.'**
  String get darktableAmServerFertig;

  /// No description provided for @darktableAmServerFehler.
  ///
  /// In de, this message translates to:
  /// **'Der Server konnte die Bearbeitung nicht rendern. Exportiere sie in darktable als JPEG.'**
  String get darktableAmServerFehler;

  /// No description provided for @kammerVergleichen.
  ///
  /// In de, this message translates to:
  /// **'Vergleichen (2 bis 4 auswählen)'**
  String get kammerVergleichen;

  /// No description provided for @kammerAusduennen.
  ///
  /// In de, this message translates to:
  /// **'Serien ausdünnen'**
  String get kammerAusduennen;

  /// No description provided for @kammerAusduennenNichts.
  ///
  /// In de, this message translates to:
  /// **'In den Serien gibt es nichts mehr abzulehnen.'**
  String get kammerAusduennenNichts;

  /// No description provided for @kammerSchaerfstes.
  ///
  /// In de, this message translates to:
  /// **'Schärfstes der Serie'**
  String get kammerSchaerfstes;

  /// No description provided for @kammerAusduennenText.
  ///
  /// In de, this message translates to:
  /// **'{fotos, plural, =1{1 Foto wird} other{{fotos} Fotos werden}} in {serien, plural, =1{1 Serie} other{{serien} Serien}} als abgelehnt markiert. Das schärfste jeder Serie bleibt, Fotos mit Sternen auch. Weg ist noch nichts.'**
  String kammerAusduennenText(int fotos, int serien);

  /// No description provided for @kammerSerie.
  ///
  /// In de, this message translates to:
  /// **'Serie mit {anzahl} Fotos'**
  String kammerSerie(int anzahl);

  /// No description provided for @kammerVergleichTitel.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Fotos im Vergleich'**
  String kammerVergleichTitel(int anzahl);

  /// No description provided for @kammerWartet.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto wartet} other{{anzahl} Fotos warten}} seit {tage, plural, =1{einem Tag} other{{tage} Tagen}} in der Fotokammer.'**
  String kammerWartet(int anzahl, int tage);

  /// No description provided for @syncAnsehen.
  ///
  /// In de, this message translates to:
  /// **'Ansehen'**
  String get syncAnsehen;

  /// No description provided for @syncNichtUebernommen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Änderung wurde nicht übernommen, weil sich das Foto am Server inzwischen geändert hat.} other{{anzahl} Änderungen wurden nicht übernommen, weil sich die Fotos am Server inzwischen geändert haben.}}'**
  String syncNichtUebernommen(int anzahl);

  /// No description provided for @backupProbeLetzterErfolg.
  ///
  /// In de, this message translates to:
  /// **'Letzte erfolgreiche Probe: {wann} (damaliger Stand).'**
  String backupProbeLetzterErfolg(String wann);

  /// No description provided for @backupProbePassphraseOffen.
  ///
  /// In de, this message translates to:
  /// **'Diese Probe nutzt den bereits verfügbaren Schlüssel. Die Passphrase wird bei der manuellen Wiederherstellungsprobe geprüft.'**
  String get backupProbePassphraseOffen;

  /// No description provided for @syncAuswahlZuGross.
  ///
  /// In de, this message translates to:
  /// **'Die Änderung ist zu groß für einen einzelnen Abgleich. Bitte verkleinere die Auswahl oder den Inhalt und versuche es erneut.'**
  String get syncAuswahlZuGross;

  /// No description provided for @startFehlerNeuerTitel.
  ///
  /// In de, this message translates to:
  /// **'Diese Bibliothek ist neuer als diese Fassung'**
  String get startFehlerNeuerTitel;

  /// No description provided for @startFehlerNeuerText.
  ///
  /// In de, this message translates to:
  /// **'Eine neuere Fassung von Photo Vault hat die Bibliothek zuletzt aufgestuft. Diese Fassung öffnet sie nicht, damit nichts zurückgestuft wird und keine Daten verloren gehen. Bitte die aktuelle Fassung von Photo Vault installieren.'**
  String get startFehlerNeuerText;

  /// No description provided for @startKopieVorUmstufung.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault stellt die Bibliothek auf ein neues Format um und legt vorher eine Kopie der Datenbank an. Bei einer großen Bibliothek dauert das etwas.'**
  String get startKopieVorUmstufung;

  /// No description provided for @startFehlerOhneKopieTitel.
  ///
  /// In de, this message translates to:
  /// **'Vor dem Umstellen ließ sich keine Kopie anlegen'**
  String get startFehlerOhneKopieTitel;

  /// No description provided for @startFehlerOhneKopieText.
  ///
  /// In de, this message translates to:
  /// **'Diese Fassung stellt die Bibliothek auf ein neues Format um und legt vorher eine geprüfte Kopie der Datenbank neben sie. Die Kopie ließ sich nicht anlegen oder nicht prüfen, meist weil auf dem Laufwerk der Bibliothek Platz fehlt: Gebraucht wird etwa so viel, wie die Datei library.sqlite groß ist. Die Bibliothek ist unverändert. Nach dem Freigeben von Platz „Erneut versuchen“ wählen. „Ohne Kopie umstellen“ stellt sie trotzdem um; geht dabei etwas schief, hilft dann nur eine Sicherung.'**
  String get startFehlerOhneKopieText;

  /// No description provided for @startFehlerOhneKopieFortfahren.
  ///
  /// In de, this message translates to:
  /// **'Ohne Kopie umstellen'**
  String get startFehlerOhneKopieFortfahren;

  /// No description provided for @startFehlerAbgebrochenText.
  ///
  /// In de, this message translates to:
  /// **'Die Umstellung auf das neue Format kam beim letzten Versuch nicht zu Ende. Vorher entstand eine geprüfte Kopie der Bibliothek ({datum}). Photo Vault kann sie zurückholen und die Umstellung neu beginnen. Da sich die Bibliothek seitdem nicht öffnen ließ, fehlt danach nichts. Der jetzige Stand bleibt als library.vor-wiederherstellung.sqlite daneben liegen.'**
  String startFehlerAbgebrochenText(String datum);

  /// No description provided for @startFehlerAbgebrochenAktion.
  ///
  /// In de, this message translates to:
  /// **'Kopie zurückholen und neu umstellen'**
  String get startFehlerAbgebrochenAktion;

  /// No description provided for @backupRestoreZusammenfassung.
  ///
  /// In de, this message translates to:
  /// **'Wiederhergestellt: {importiert} importiert, {vorhanden} bereits vorhanden.'**
  String backupRestoreZusammenfassung(int importiert, int vorhanden);

  /// No description provided for @backupRestoreUnvollstaendig.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellung unvollständig: {importiert} importiert, {vorhanden} bereits vorhanden, {fehlend} Dateien fehlen, {fehler} weitere Fehler.'**
  String backupRestoreUnvollstaendig(
    int importiert,
    int vorhanden,
    int fehlend,
    int fehler,
  );

  /// No description provided for @backupLaeuftBereits.
  ///
  /// In de, this message translates to:
  /// **'Eine automatische Sicherung läuft bereits.'**
  String get backupLaeuftBereits;

  /// No description provided for @entwMaskeNichtAbgelegt.
  ///
  /// In de, this message translates to:
  /// **'Der Server hat die Maske nicht angenommen – sie ist nicht gespeichert.'**
  String get entwMaskeNichtAbgelegt;

  /// No description provided for @backupStandTitel.
  ///
  /// In de, this message translates to:
  /// **'Stand im Zielordner'**
  String get backupStandTitel;

  /// No description provided for @backupStandGesichert.
  ///
  /// In de, this message translates to:
  /// **'Gesichert: {anzahl} von {gesamt} Dateien ({menge} von {mengeGesamt})'**
  String backupStandGesichert(
    int anzahl,
    int gesamt,
    String menge,
    String mengeGesamt,
  );

  /// No description provided for @backupStandOffen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ausstehend: 1 Datei ({menge})} other{Ausstehend: {anzahl} Dateien ({menge})}}'**
  String backupStandOffen(int anzahl, String menge);

  /// No description provided for @backupStandAlles.
  ///
  /// In de, this message translates to:
  /// **'Alles gesichert: {anzahl} Dateien ({menge})'**
  String backupStandAlles(int anzahl, String menge);

  /// No description provided for @backupStandLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts zu sichern.'**
  String get backupStandLeer;

  /// No description provided for @backupStandZaehlt.
  ///
  /// In de, this message translates to:
  /// **'Wird gezählt …'**
  String get backupStandZaehlt;

  /// No description provided for @backupStandNichtErreichbar.
  ///
  /// In de, this message translates to:
  /// **'Der Zielordner ist gerade nicht erreichbar.'**
  String get backupStandNichtErreichbar;

  /// No description provided for @backupStandVom.
  ///
  /// In de, this message translates to:
  /// **'Stand vom {datum}. Für den aktuellen Stand die Passphrase entsperren.'**
  String backupStandVom(String datum);

  /// No description provided for @backupStandGesperrt.
  ///
  /// In de, this message translates to:
  /// **'Zum Zählen die Passphrase entsperren – die Dateien im Zielordner tragen verschlüsselte Namen.'**
  String get backupStandGesperrt;

  /// No description provided for @backupStandHinweis.
  ///
  /// In de, this message translates to:
  /// **'Originale im Zielordner, ohne Gesperrtes und Papierkorb.'**
  String get backupStandHinweis;

  /// No description provided for @backupStandNeuZaehlen.
  ///
  /// In de, this message translates to:
  /// **'Neu zählen'**
  String get backupStandNeuZaehlen;

  /// No description provided for @backupLaufMenge.
  ///
  /// In de, this message translates to:
  /// **'{gesichert} von {gesamt} gesichert, {offen} ausstehend'**
  String backupLaufMenge(String gesichert, String gesamt, String offen);

  /// No description provided for @backupLaufTitel.
  ///
  /// In de, this message translates to:
  /// **'Läuft gerade'**
  String get backupLaufTitel;

  /// No description provided for @backupSchrittDatenbank.
  ///
  /// In de, this message translates to:
  /// **'Sichert die Datenbank und die Variantendateien …'**
  String get backupSchrittDatenbank;

  /// No description provided for @backupSchrittAbgleichen.
  ///
  /// In de, this message translates to:
  /// **'Prüft, was schon im Zielordner liegt …'**
  String get backupSchrittAbgleichen;

  /// No description provided for @backupSchrittHolen.
  ///
  /// In de, this message translates to:
  /// **'Holt {datei} vom Server ({groesse}) …'**
  String backupSchrittHolen(String datei, String groesse);

  /// No description provided for @backupSchrittSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Verschlüsselt und speichert {datei} ({groesse}) …'**
  String backupSchrittSpeichern(String datei, String groesse);

  /// No description provided for @backupSchrittDateiliste.
  ///
  /// In de, this message translates to:
  /// **'Schreibt den Stand und die verschlüsselte Dateiliste …'**
  String get backupSchrittDateiliste;

  /// No description provided for @backupSchrittProbe.
  ///
  /// In de, this message translates to:
  /// **'Prüft an einer Stichprobe, ob sich die Sicherung wiederherstellen lässt …'**
  String get backupSchrittProbe;

  /// No description provided for @einstSpeicherortInBibliothek.
  ///
  /// In de, this message translates to:
  /// **'Dieser Ordner liegt in der Bibliothek selbst. Wähle einen Ordner ausserhalb.'**
  String get einstSpeicherortInBibliothek;

  /// No description provided for @einstSpeicherortBelegt.
  ///
  /// In de, this message translates to:
  /// **'In diesem Ordner liegt schon eine Bibliothek. Wähle einen leeren Ordner.'**
  String get einstSpeicherortBelegt;

  /// No description provided for @viewerImPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'In den Papierkorb gelegt.'**
  String get viewerImPapierkorb;

  /// No description provided for @entwOriginalNichtDa.
  ///
  /// In de, this message translates to:
  /// **'Das Original liegt nicht hier, und der Server ist nicht erreichbar.'**
  String get entwOriginalNichtDa;

  /// No description provided for @entwZuruecksetzenTitel.
  ///
  /// In de, this message translates to:
  /// **'Entwicklung entfernen?'**
  String get entwZuruecksetzenTitel;

  /// No description provided for @entwZuruecksetzenText.
  ///
  /// In de, this message translates to:
  /// **'Die gespeicherte Entwicklung wird entfernt, und das Original erscheint wieder.'**
  String get entwZuruecksetzenText;

  /// No description provided for @videoVorschauAbspielen.
  ///
  /// In de, this message translates to:
  /// **'Ausschnitt abspielen'**
  String get videoVorschauAbspielen;

  /// No description provided for @videoVorschauAnhalten.
  ///
  /// In de, this message translates to:
  /// **'Anhalten'**
  String get videoVorschauAnhalten;

  /// No description provided for @videoSchnittLaenge.
  ///
  /// In de, this message translates to:
  /// **'Länge {dauer}'**
  String videoSchnittLaenge(String dauer);

  /// No description provided for @videoDrehenLinks.
  ///
  /// In de, this message translates to:
  /// **'Nach links drehen'**
  String get videoDrehenLinks;

  /// No description provided for @videoDrehenRechts.
  ///
  /// In de, this message translates to:
  /// **'Nach rechts drehen'**
  String get videoDrehenRechts;

  /// No description provided for @videoAusschnitt.
  ///
  /// In de, this message translates to:
  /// **'Ausschnitt'**
  String get videoAusschnitt;

  /// No description provided for @videoAusschnittGanz.
  ///
  /// In de, this message translates to:
  /// **'Ganzes Bild'**
  String get videoAusschnittGanz;

  /// No description provided for @videoAusschnittFrei.
  ///
  /// In de, this message translates to:
  /// **'Frei'**
  String get videoAusschnittFrei;

  /// No description provided for @videoTonAus.
  ///
  /// In de, this message translates to:
  /// **'Ton aus'**
  String get videoTonAus;

  /// No description provided for @videoTonAn.
  ///
  /// In de, this message translates to:
  /// **'Ton an'**
  String get videoTonAn;

  /// No description provided for @videoTempo.
  ///
  /// In de, this message translates to:
  /// **'Tempo'**
  String get videoTempo;

  /// No description provided for @videoBeruhigen.
  ///
  /// In de, this message translates to:
  /// **'Beruhigen'**
  String get videoBeruhigen;

  /// No description provided for @videoBeruhigenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Gleicht Verwackeln aus. Am Rand geht dabei etwas Bild verloren; zu sehen ist es erst nach dem Speichern.'**
  String get videoBeruhigenHinweis;

  /// No description provided for @videoTempoOhneTon.
  ///
  /// In de, this message translates to:
  /// **'Mit geändertem Tempo entfällt hier der Ton: Das ffmpeg dieses Rechners kann ihn nicht mitziehen.'**
  String get videoTempoOhneTon;

  /// No description provided for @videoAlsNeuesSichern.
  ///
  /// In de, this message translates to:
  /// **'Als neues Video sichern'**
  String get videoAlsNeuesSichern;

  /// No description provided for @videoNeuGesichert.
  ///
  /// In de, this message translates to:
  /// **'Das bearbeitete Video liegt als neue Aufnahme im Stapel des Originals.'**
  String get videoNeuGesichert;

  /// No description provided for @videoNeuZusatz.
  ///
  /// In de, this message translates to:
  /// **'bearbeitet'**
  String get videoNeuZusatz;

  /// No description provided for @videoZeitlupe.
  ///
  /// In de, this message translates to:
  /// **'Zeitlupe'**
  String get videoZeitlupe;

  /// No description provided for @videoZeitlupeEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Zeitlupe entfernen'**
  String get videoZeitlupeEntfernen;

  /// No description provided for @videoZeitlupeFaktor.
  ///
  /// In de, this message translates to:
  /// **'Wie langsam'**
  String get videoZeitlupeFaktor;

  /// No description provided for @videoZeitlupeAbschnitt.
  ///
  /// In de, this message translates to:
  /// **'Zeitlupe {von} – {bis}'**
  String videoZeitlupeAbschnitt(String von, String bis);

  /// No description provided for @videoZeitlupeRuckelt.
  ///
  /// In de, this message translates to:
  /// **'Das Video hat nur {bilder} Bilder je Sekunde: So verlangsamt wiederholen sich Bilder, und es ruckelt.'**
  String videoZeitlupeRuckelt(int bilder);

  /// No description provided for @videoZeitlupeOhneTon.
  ///
  /// In de, this message translates to:
  /// **'Mit Zeitlupe entfällt hier der Ton: Das ffmpeg dieses Rechners kann ihn nicht abschnittsweise verlangsamen.'**
  String get videoZeitlupeOhneTon;

  /// No description provided for @videoZeitlupeNichtHier.
  ///
  /// In de, this message translates to:
  /// **'Die Zeitlupe lässt sich auf diesem Rechner nicht rechnen und entfällt beim Speichern.'**
  String get videoZeitlupeNichtHier;

  /// No description provided for @videoZeitlupeAusClip.
  ///
  /// In de, this message translates to:
  /// **'Bearbeitet wird der Originalclip mit hoher Bildrate. Ohne eigene Bearbeitung gilt die Zeitlupe vom Telefon.'**
  String get videoZeitlupeAusClip;

  /// No description provided for @navFotokammer.
  ///
  /// In de, this message translates to:
  /// **'Fotokammer'**
  String get navFotokammer;

  /// No description provided for @importKammerSchalter.
  ///
  /// In de, this message translates to:
  /// **'Erst in die Fotokammer'**
  String get importKammerSchalter;

  /// No description provided for @importKammerHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die Fotos liegen dann schon auf dem Server, erscheinen aber nirgends, bis du sie unter „Fotokammer“ freigibst. Regeln und Alben greifen beim Freigeben. Die nächtliche Sicherung nimmt sie schon vorher mit.'**
  String get importKammerHinweis;

  /// No description provided for @importPlanStartenKammer.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto in die Fotokammer} other{{anzahl} Fotos in die Fotokammer}}'**
  String importPlanStartenKammer(int anzahl);

  /// No description provided for @importBilanzKammer.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 liegt in der Fotokammer} other{{anzahl} liegen in der Fotokammer}}'**
  String importBilanzKammer(int anzahl);

  /// No description provided for @importZurKammer.
  ///
  /// In de, this message translates to:
  /// **'Zur Fotokammer'**
  String get importZurKammer;

  /// No description provided for @kammerTitel.
  ///
  /// In de, this message translates to:
  /// **'Fotokammer'**
  String get kammerTitel;

  /// No description provided for @kammerAusgewaehlt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} ausgewählt'**
  String kammerAusgewaehlt(int anzahl);

  /// No description provided for @kammerUmfang.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}} · {groesse}'**
  String kammerUmfang(int anzahl, String groesse);

  /// No description provided for @kammerAlle.
  ///
  /// In de, this message translates to:
  /// **'Alle auswählen'**
  String get kammerAlle;

  /// No description provided for @kammerKeine.
  ///
  /// In de, this message translates to:
  /// **'Keine auswählen'**
  String get kammerKeine;

  /// No description provided for @kammerUmkehren.
  ///
  /// In de, this message translates to:
  /// **'Auswahl umkehren'**
  String get kammerUmkehren;

  /// No description provided for @kammerFreigeben.
  ///
  /// In de, this message translates to:
  /// **'Freigeben'**
  String get kammerFreigeben;

  /// No description provided for @kammerVerwerfen.
  ///
  /// In de, this message translates to:
  /// **'Verwerfen'**
  String get kammerVerwerfen;

  /// No description provided for @kammerNeuLaden.
  ///
  /// In de, this message translates to:
  /// **'Neu laden'**
  String get kammerNeuLaden;

  /// No description provided for @kammerFreigegeben.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto in die Bibliothek übernommen} other{{anzahl} Fotos in die Bibliothek übernommen}}'**
  String kammerFreigegeben(int anzahl);

  /// No description provided for @kammerNichtFreigegeben.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} nicht übernommen: {grund}'**
  String kammerNichtFreigegeben(int anzahl, String grund);

  /// No description provided for @kammerFehler.
  ///
  /// In de, this message translates to:
  /// **'Fotokammer: {fehler}'**
  String kammerFehler(String fehler);

  /// No description provided for @kammerVerwerfenTitel.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto endgültig verwerfen?} other{{anzahl} Fotos endgültig verwerfen?}}'**
  String kammerVerwerfenTitel(int anzahl);

  /// No description provided for @kammerVerwerfenText.
  ///
  /// In de, this message translates to:
  /// **'Die Fotokammer hat keinen Papierkorb. Verworfene Fotos liegen danach nur noch dort, woher sie kamen – etwa auf der Speicherkarte. Fotos aus der Zeitleiste bleiben bis zum Ablauf im Papierkorb.'**
  String get kammerVerwerfenText;

  /// No description provided for @kammerOhneServer.
  ///
  /// In de, this message translates to:
  /// **'Die Fotokammer gibt es mit einem Photo Vault Server: Dort warten neue Fotos, bis du sie in die Bibliothek übernimmst.'**
  String get kammerOhneServer;

  /// No description provided for @kammerServerAlt.
  ///
  /// In de, this message translates to:
  /// **'Der Server kennt die Fotokammer noch nicht. Aktualisiere ihn auf die neue Fassung.'**
  String get kammerServerAlt;

  /// No description provided for @kammerLeer.
  ///
  /// In de, this message translates to:
  /// **'Die Fotokammer ist leer. Beim Import kannst du „Erst in die Fotokammer“ wählen – dann landen neue Fotos zuerst hier.'**
  String get kammerLeer;

  /// No description provided for @kammerKeineVorschau.
  ///
  /// In de, this message translates to:
  /// **'Keine Vorschau'**
  String get kammerKeineVorschau;

  /// No description provided for @kammerAuswaehlenTaste.
  ///
  /// In de, this message translates to:
  /// **'Auswählen (Leertaste)'**
  String get kammerAuswaehlenTaste;

  /// No description provided for @kammerZiel.
  ///
  /// In de, this message translates to:
  /// **'Ziel beim Freigeben'**
  String get kammerZiel;

  /// No description provided for @kammerZielAlbum.
  ///
  /// In de, this message translates to:
  /// **'Album (vorhanden oder neu)'**
  String get kammerZielAlbum;

  /// No description provided for @kammerZielSchlagwoerter.
  ///
  /// In de, this message translates to:
  /// **'Schlagwörter, durch Komma getrennt'**
  String get kammerZielSchlagwoerter;

  /// No description provided for @kammerZielOrt.
  ///
  /// In de, this message translates to:
  /// **'Ort für Fotos ohne eigenen'**
  String get kammerZielOrt;

  /// No description provided for @kammerZielOrtKurz.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get kammerZielOrtKurz;

  /// No description provided for @kammerZielLeeren.
  ///
  /// In de, this message translates to:
  /// **'Leeren'**
  String get kammerZielLeeren;

  /// No description provided for @kammerZielAnzeige.
  ///
  /// In de, this message translates to:
  /// **'Ziel: {text}'**
  String kammerZielAnzeige(String text);

  /// No description provided for @kammerAbschliessen.
  ///
  /// In de, this message translates to:
  /// **'Sichtung abschliessen'**
  String get kammerAbschliessen;

  /// No description provided for @kammerAblehnen.
  ///
  /// In de, this message translates to:
  /// **'Ablehnen (X)'**
  String get kammerAblehnen;

  /// No description provided for @kammerSichtenTasten.
  ///
  /// In de, this message translates to:
  /// **'1 bis 5: Sterne · 0: keine Sterne · X: ablehnen und weiter · Umschalt + Ziffer oder X: bewerten und weiter · U: Ablehnung zurücknehmen · V: Serie vergleichen'**
  String get kammerSichtenTasten;

  /// No description provided for @kammerAbschliessenText.
  ///
  /// In de, this message translates to:
  /// **'{weg, plural, =1{1 abgelehntes Foto wird} other{{weg} abgelehnte Fotos werden}} endgültig verworfen. {rest, plural, =1{1 Foto kommt} other{{rest} Fotos kommen}} in die Bibliothek.'**
  String kammerAbschliessenText(int weg, int rest);

  /// No description provided for @auswInDieKammer.
  ///
  /// In de, this message translates to:
  /// **'In die Fotokammer'**
  String get auswInDieKammer;

  /// No description provided for @kammerAufnehmenTitel.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto in die Fotokammer legen?} other{{anzahl} Fotos in die Fotokammer legen?}}'**
  String kammerAufnehmenTitel(int anzahl);

  /// No description provided for @kammerAufnehmenText.
  ///
  /// In de, this message translates to:
  /// **'Die Fotos verschwinden aus der Zeitleiste und warten in der Fotokammer, bis du sie freigibst oder verwirfst. Bis dahin liegen sie im Papierkorb. Freigeben holt sie mit Alben, Bewertungen und Bearbeitungen zurück; leert sich der Papierkorb vorher, bleibt nur die Datei in der Kammer.'**
  String get kammerAufnehmenText;

  /// No description provided for @kammerAufgenommen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Nichts in die Fotokammer gelegt} =1{1 Foto liegt jetzt in der Fotokammer} other{{anzahl} Fotos liegen jetzt in der Fotokammer}}'**
  String kammerAufgenommen(int anzahl);

  /// No description provided for @kammerNichtAufgenommen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} nicht: {grund}'**
  String kammerNichtAufgenommen(int anzahl, String grund);

  /// No description provided for @kammerUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'nicht in deiner Bibliothek oder schon im Papierkorb'**
  String get kammerUnbekannt;

  /// No description provided for @kammerGesperrt.
  ///
  /// In de, this message translates to:
  /// **'im gesperrten Ordner'**
  String get kammerGesperrt;

  /// No description provided for @backupAuswahlTitel.
  ///
  /// In de, this message translates to:
  /// **'Sicherung durchsuchen'**
  String get backupAuswahlTitel;

  /// No description provided for @backupAuswahlSuche.
  ///
  /// In de, this message translates to:
  /// **'Dateiname, Datum oder Album suchen'**
  String get backupAuswahlSuche;

  /// No description provided for @backupAuswahlDatum.
  ///
  /// In de, this message translates to:
  /// **'Datum als Jahr, JJJJ-MM oder JJJJ-MM-TT eingeben.'**
  String get backupAuswahlDatum;

  /// No description provided for @backupAuswahlLeer.
  ///
  /// In de, this message translates to:
  /// **'Keine passenden Aufnahmen mit Sicherungsangaben.'**
  String get backupAuswahlLeer;

  /// No description provided for @backupAuswahlDateiFehlt.
  ///
  /// In de, this message translates to:
  /// **'Datei fehlt im Sicherungsstand'**
  String get backupAuswahlDateiFehlt;

  /// No description provided for @backupAuswahlTreffer.
  ///
  /// In de, this message translates to:
  /// **'Treffer auswählen'**
  String get backupAuswahlTreffer;

  /// No description provided for @backupAuswahlLeeren.
  ///
  /// In de, this message translates to:
  /// **'Auswahl leeren'**
  String get backupAuswahlLeeren;

  /// No description provided for @backupAuswahlExportieren.
  ///
  /// In de, this message translates to:
  /// **'Auswahl exportieren ({anzahl})'**
  String backupAuswahlExportieren(int anzahl);

  /// No description provided for @backupAuswahlExportFertig.
  ///
  /// In de, this message translates to:
  /// **'{neu} Dateien exportiert, {fehler} fehlgeschlagen.\n{ordner}'**
  String backupAuswahlExportFertig(int neu, int fehler, String ordner);

  /// No description provided for @backupAuswahlExportNull.
  ///
  /// In de, this message translates to:
  /// **'Keine Datei konnte geprüft und exportiert werden.'**
  String get backupAuswahlExportNull;

  /// No description provided for @backupAuswahlExportFehler.
  ///
  /// In de, this message translates to:
  /// **'Der Export konnte nicht ausgeführt werden. Wähle einen erreichbaren Ordner außerhalb der Bibliothek und der Sicherung.'**
  String get backupAuswahlExportFehler;

  /// No description provided for @backupAuswahlLesefehler.
  ///
  /// In de, this message translates to:
  /// **'Die Sicherung konnte nicht gelesen werden. Prüfe den Ordner und bei verschlüsselten Sicherungen die Passphrase.'**
  String get backupAuswahlLesefehler;

  /// No description provided for @importQuittungenTitel.
  ///
  /// In de, this message translates to:
  /// **'Importquittungen'**
  String get importQuittungenTitel;

  /// No description provided for @quittungTitel.
  ///
  /// In de, this message translates to:
  /// **'Importquittung'**
  String get quittungTitel;

  /// No description provided for @quittungSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Importquittung speichern'**
  String get quittungSpeichern;

  /// No description provided for @quittungLesefehler.
  ///
  /// In de, this message translates to:
  /// **'Die Importquittung konnte nicht gelesen werden.'**
  String get quittungLesefehler;

  /// No description provided for @quittungSchreibfehler.
  ///
  /// In de, this message translates to:
  /// **'Die Importquittung konnte nicht vollständig gespeichert werden.'**
  String get quittungSchreibfehler;

  /// No description provided for @quittungLeer.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Rechner gibt es noch keine Importquittungen.'**
  String get quittungLeer;

  /// No description provided for @quittungDateien.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Dateien'**
  String quittungDateien(int anzahl);

  /// No description provided for @quittungUnvollstaendig.
  ///
  /// In de, this message translates to:
  /// **'Der Lauf blieb offen. Für offene Dateien gibt es kein bestätigtes Ergebnis.'**
  String get quittungUnvollstaendig;

  /// No description provided for @quittungPruefdatum.
  ///
  /// In de, this message translates to:
  /// **'Sicherungskopien geprüft am {datum} · {ziel}'**
  String quittungPruefdatum(String datum, String ziel);

  /// No description provided for @quittungPrueffehler.
  ///
  /// In de, this message translates to:
  /// **'Die Kopien konnten nicht geprüft werden. Prüfe den Sicherungsordner und bei Bedarf die Passphrase.'**
  String get quittungPrueffehler;

  /// No description provided for @quittungImportiert.
  ///
  /// In de, this message translates to:
  /// **'Importiert'**
  String get quittungImportiert;

  /// No description provided for @quittungKammer.
  ///
  /// In de, this message translates to:
  /// **'In die Fotokammer geladen'**
  String get quittungKammer;

  /// No description provided for @quittungDuplikat.
  ///
  /// In de, this message translates to:
  /// **'Als Dublette übersprungen'**
  String get quittungDuplikat;

  /// No description provided for @quittungAusgelassen.
  ///
  /// In de, this message translates to:
  /// **'Ausgelassen'**
  String get quittungAusgelassen;

  /// No description provided for @quittungDateifehler.
  ///
  /// In de, this message translates to:
  /// **'Fehlgeschlagen'**
  String get quittungDateifehler;

  /// No description provided for @quittungOffen.
  ///
  /// In de, this message translates to:
  /// **'Ergebnis offen'**
  String get quittungOffen;

  /// No description provided for @quittungKopieGeprueft.
  ///
  /// In de, this message translates to:
  /// **'Sicherungskopie geprüft'**
  String get quittungKopieGeprueft;

  /// No description provided for @quittungKopieFehlt.
  ///
  /// In de, this message translates to:
  /// **'Sicherungskopie fehlt'**
  String get quittungKopieFehlt;

  /// No description provided for @quittungKopieDefekt.
  ///
  /// In de, this message translates to:
  /// **'Sicherungskopie nicht lesbar oder beschädigt'**
  String get quittungKopieDefekt;

  /// No description provided for @quittungKopieUngeprueft.
  ///
  /// In de, this message translates to:
  /// **'Sicherungskopie ungeprüft'**
  String get quittungKopieUngeprueft;

  /// No description provided for @quittungZielWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Anderen Sicherungsordner prüfen'**
  String get quittungZielWaehlen;

  /// No description provided for @quittungKopienPruefen.
  ///
  /// In de, this message translates to:
  /// **'Sicherungskopien prüfen'**
  String get quittungKopienPruefen;

  /// No description provided for @umzugTitel.
  ///
  /// In de, this message translates to:
  /// **'Fotosammlung übernehmen'**
  String get umzugTitel;

  /// No description provided for @umzugQuellenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Takeout-ZIP-Archive, einen exportierten Ordner mit Fotos und JSON-/XMP-Beilagen oder einen Katalog von Lightroom Classic wählen. Aus dem Katalog kommen auch Sammlungen und Ablehnungen; beende Lightroom vorher.'**
  String get umzugQuellenHinweis;

  /// No description provided for @umzugOrdner.
  ///
  /// In de, this message translates to:
  /// **'Exportordner wählen'**
  String get umzugOrdner;

  /// No description provided for @umzugArchive.
  ///
  /// In de, this message translates to:
  /// **'ZIP-Archive wählen'**
  String get umzugArchive;

  /// No description provided for @umzugQuellenFehler.
  ///
  /// In de, this message translates to:
  /// **'Der Export konnte nicht sicher gelesen werden. Prüfe die Archive oder wähle einen entpackten Exportordner.'**
  String get umzugQuellenFehler;

  /// No description provided for @umzugPlanHinweis.
  ///
  /// In de, this message translates to:
  /// **'Prüfe Dateidatum und vorgeschlagene Beilagenangaben. Je Aufnahme kannst du die Beilagen ausschalten. Bereits vorhandene Aufnahmen werden als Dubletten quittiert.'**
  String get umzugPlanHinweis;

  /// No description provided for @umzugDatum.
  ///
  /// In de, this message translates to:
  /// **'Datum aus Beilage {wert}'**
  String umzugDatum(String wert);

  /// No description provided for @umzugSterne.
  ///
  /// In de, this message translates to:
  /// **'Sterne aus Beilage {anzahl}'**
  String umzugSterne(int anzahl);

  /// No description provided for @umzugOrt.
  ///
  /// In de, this message translates to:
  /// **'Ort aus Beilage {wert}'**
  String umzugOrt(String wert);

  /// No description provided for @umzugBeilageFehler.
  ///
  /// In de, this message translates to:
  /// **'Beilage beschädigt, zu groß oder mehrdeutig. Prüfe den Export vor dem Import.'**
  String get umzugBeilageFehler;

  /// No description provided for @umzugAngabenUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Diese Beilagenangaben übernehmen'**
  String get umzugAngabenUebernehmen;

  /// No description provided for @umzugQuelleDateien.
  ///
  /// In de, this message translates to:
  /// **'{n} Dateien gefunden …'**
  String umzugQuelleDateien(int n);

  /// No description provided for @umzugLightroom.
  ///
  /// In de, this message translates to:
  /// **'Lightroom-Katalog wählen'**
  String get umzugLightroom;

  /// No description provided for @umzugLightroomLesen.
  ///
  /// In de, this message translates to:
  /// **'Lightroom-Katalog wird kopiert und gelesen …'**
  String get umzugLightroomLesen;

  /// No description provided for @umzugLightroomFotosGelesen.
  ///
  /// In de, this message translates to:
  /// **'{n} Fotos gelesen …'**
  String umzugLightroomFotosGelesen(int n);

  /// No description provided for @umzugLightroomGeoeffnet.
  ///
  /// In de, this message translates to:
  /// **'Lightroom hat den Katalog gerade geöffnet. Beende Lightroom Classic und versuche es erneut.'**
  String get umzugLightroomGeoeffnet;

  /// No description provided for @umzugLightroomKeinZugriff.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault darf die Dateien neben dem Katalog nicht lesen. Ohne sie wäre der Katalog womöglich unvollständig. Prüfe die Zugriffsrechte im Ordner des Katalogs und versuche es erneut.'**
  String get umzugLightroomKeinZugriff;

  /// No description provided for @umzugLightroomFreigabeTitel.
  ///
  /// In de, this message translates to:
  /// **'Ordner des Katalogs freigeben'**
  String get umzugLightroomFreigabeTitel;

  /// No description provided for @umzugLightroomFreigabeText.
  ///
  /// In de, this message translates to:
  /// **'Lightroom legt neben dem Katalog Dateien ab, die dazugehören, etwa Änderungen, die noch nicht im Katalog stehen. Damit Photo Vault sie mitlesen kann, gib den Ordner {ordner} frei.\n\nDer folgende Dialog zeigt den Ordner schon. Bestätige ihn direkt mit „Öffnen“.'**
  String umzugLightroomFreigabeText(String ordner);

  /// No description provided for @umzugLightroomFreigeben.
  ///
  /// In de, this message translates to:
  /// **'Ordner freigeben …'**
  String get umzugLightroomFreigeben;

  /// No description provided for @umzugLightroomKeinKatalog.
  ///
  /// In de, this message translates to:
  /// **'Die Datei ist kein lesbarer Katalog von Lightroom Classic.'**
  String get umzugLightroomKeinKatalog;

  /// No description provided for @umzugLightroomLeer.
  ///
  /// In de, this message translates to:
  /// **'Zu keinem Foto des Katalogs wurde eine Datei gefunden.'**
  String get umzugLightroomLeer;

  /// No description provided for @umzugLightroomOrdnerFehlt.
  ///
  /// In de, this message translates to:
  /// **'Ordner „{name}“ nicht gefunden'**
  String umzugLightroomOrdnerFehlt(String name);

  /// No description provided for @umzugLightroomOrdnerFrage.
  ///
  /// In de, this message translates to:
  /// **'Im Katalog liegen {anzahl} Fotos unter {pfad}. Dort ist der Ordner nicht zu lesen. Wähle, wo er jetzt liegt, oder überspringe seine Fotos.'**
  String umzugLightroomOrdnerFrage(int anzahl, String pfad);

  /// No description provided for @umzugLightroomOrdnerWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Ordner wählen'**
  String get umzugLightroomOrdnerWaehlen;

  /// No description provided for @umzugLightroomUeberspringen.
  ///
  /// In de, this message translates to:
  /// **'Überspringen'**
  String get umzugLightroomUeberspringen;

  /// No description provided for @umzugLightroomPlanHinweis.
  ///
  /// In de, this message translates to:
  /// **'Aus dem Katalog kommen Sterne, Farbmarken, Schlagwörter, Beschreibung, Ort und die Sammlungen als Alben, Sammlungssätze als Albenordner; Stapel bleiben Stapel. In Lightroom abgelehnte Fotos sind nicht vorgewählt. Bereits vorhandene Aufnahmen werden als Dubletten quittiert.'**
  String get umzugLightroomPlanHinweis;

  /// No description provided for @umzugLightroomBilanz.
  ///
  /// In de, this message translates to:
  /// **'Katalog: {fotos} Fotos, {gefunden} Dateien gefunden, {fehlen} fehlen.'**
  String umzugLightroomBilanz(int fotos, int gefunden, int fehlen);

  /// No description provided for @umzugLightroomNichtUnterstuetzt.
  ///
  /// In de, this message translates to:
  /// **'{n} Dateien in einem Format, das die Bibliothek nicht aufnimmt.'**
  String umzugLightroomNichtUnterstuetzt(int n);

  /// No description provided for @umzugLightroomOhneDatei.
  ///
  /// In de, this message translates to:
  /// **'{n} Katalogeinträge ohne Datei übersprungen.'**
  String umzugLightroomOhneDatei(int n);

  /// No description provided for @umzugLightroomBegleiter.
  ///
  /// In de, this message translates to:
  /// **'{n} JPEG-Dateien führt Lightroom mit ihrer Rohdatei als ein Foto. Sie kommen als eigene Dateien mit denselben Angaben mit und werden wie sonst mit ihrer Rohdatei gestapelt, wenn das eingestellt ist.'**
  String umzugLightroomBegleiter(int n);

  /// No description provided for @umzugLightroomKopien.
  ///
  /// In de, this message translates to:
  /// **'{n} virtuelle Kopien: Ihre Sammlungen kommen ans Foto, ihre eigene Bewertung und Entwicklung nicht.'**
  String umzugLightroomKopien(int n);

  /// No description provided for @umzugLightroomStapel.
  ///
  /// In de, this message translates to:
  /// **'{n} Stapel werden wieder gestapelt, oben liegt das oberste Foto aus Lightroom.'**
  String umzugLightroomStapel(int n);

  /// No description provided for @umzugLightroomNichtUebernommen.
  ///
  /// In de, this message translates to:
  /// **'Nicht übernommen: {intelligente} intelligente Sammlungen sowie {sonstige} Bücher, Diashows, Drucke und Webgalerien.'**
  String umzugLightroomNichtUebernommen(int intelligente, int sonstige);

  /// No description provided for @umzugLightroomFarben.
  ///
  /// In de, this message translates to:
  /// **'Farbmarken ohne Gegenstück, nicht übernommen: {liste}'**
  String umzugLightroomFarben(String liste);

  /// No description provided for @umzugLightroomUebersprungen.
  ///
  /// In de, this message translates to:
  /// **'Übersprungene Ordner: {liste}'**
  String umzugLightroomUebersprungen(String liste);

  /// No description provided for @umzugLightroomSammlungen.
  ///
  /// In de, this message translates to:
  /// **'{n} Sammlungen und Einzelheiten'**
  String umzugLightroomSammlungen(int n);

  /// No description provided for @umzugLightroomSammlung.
  ///
  /// In de, this message translates to:
  /// **'{name}: {gefunden} von {imKatalog} Fotos'**
  String umzugLightroomSammlung(String name, int gefunden, int imKatalog);

  /// No description provided for @umzugLightroomMarkiertSchalter.
  ///
  /// In de, this message translates to:
  /// **'Markierte Fotos als Favoriten übernehmen'**
  String get umzugLightroomMarkiertSchalter;

  /// No description provided for @umzugLightroomMarkiertHinweis.
  ///
  /// In de, this message translates to:
  /// **'{n} Fotos tragen in Lightroom die Flagge „Markiert“.'**
  String umzugLightroomMarkiertHinweis(int n);

  /// No description provided for @umzugLightroomAbgelehnt.
  ///
  /// In de, this message translates to:
  /// **'In Lightroom abgelehnt – nicht vorgewählt'**
  String get umzugLightroomAbgelehnt;

  /// No description provided for @umzugLightroomMarkiert.
  ///
  /// In de, this message translates to:
  /// **'In Lightroom markiert'**
  String get umzugLightroomMarkiert;

  /// No description provided for @katalogTitel.
  ///
  /// In de, this message translates to:
  /// **'Vorhandene Fotoordner'**
  String get katalogTitel;

  /// No description provided for @katalogText.
  ///
  /// In de, this message translates to:
  /// **'Originale bleiben an ihrem bisherigen Ort. Photo Vault verwaltet den Katalog und Vorschauen.'**
  String get katalogText;

  /// No description provided for @katalogOrdnerHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Ordner katalogisieren'**
  String get katalogOrdnerHinzufuegen;

  /// No description provided for @katalogAusschluesse.
  ///
  /// In de, this message translates to:
  /// **'Ausschlüsse, ein Muster je Zeile (z. B. privat/**)'**
  String get katalogAusschluesse;

  /// No description provided for @katalogNeuZuordnen.
  ///
  /// In de, this message translates to:
  /// **'Ordner wiederfinden'**
  String get katalogNeuZuordnen;

  /// No description provided for @katalogOriginalZuordnen.
  ///
  /// In de, this message translates to:
  /// **'Original wiederfinden'**
  String get katalogOriginalZuordnen;

  /// No description provided for @katalogVerwaltet.
  ///
  /// In de, this message translates to:
  /// **'Original in Bibliothek übernehmen'**
  String get katalogVerwaltet;

  /// No description provided for @katalogOrdnerWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Ordner mit den Originalen auswählen'**
  String get katalogOrdnerWaehlen;

  /// No description provided for @katalogNurLokal.
  ///
  /// In de, this message translates to:
  /// **'Direkte Ordnerverwaltung ist in einer lokalen Bibliothek möglich. Vor einem Umzug zum Server müssen die Originale in die Bibliothek übernommen werden.'**
  String get katalogNurLokal;

  /// No description provided for @katalogNichtLesbar.
  ///
  /// In de, this message translates to:
  /// **'Die lokale Zuordnung ist nicht lesbar. Die Originale bleiben unverändert.'**
  String get katalogNichtLesbar;

  /// No description provided for @katalogFehler.
  ///
  /// In de, this message translates to:
  /// **'Der Vorgang konnte nicht abgeschlossen werden. Prüfe den Zugriff und ob die Originale unverändert sind.'**
  String get katalogFehler;

  /// No description provided for @katalogDateien.
  ///
  /// In de, this message translates to:
  /// **'Zugeordnete Originale'**
  String get katalogDateien;

  /// No description provided for @katalogGelesen.
  ///
  /// In de, this message translates to:
  /// **'Gelesen'**
  String get katalogGelesen;

  /// No description provided for @katalogNeu.
  ///
  /// In de, this message translates to:
  /// **'Neu'**
  String get katalogNeu;

  /// No description provided for @katalogDoppelt.
  ///
  /// In de, this message translates to:
  /// **'Bereits vorhanden'**
  String get katalogDoppelt;

  /// No description provided for @katalogFehlerzahl.
  ///
  /// In de, this message translates to:
  /// **'Fehler'**
  String get katalogFehlerzahl;

  /// No description provided for @katalogAbgebrochen.
  ///
  /// In de, this message translates to:
  /// **'Scan abgebrochen; abgeschlossene Einträge bleiben erhalten.'**
  String get katalogAbgebrochen;

  /// No description provided for @katalogGeprueft.
  ///
  /// In de, this message translates to:
  /// **'Zuordnung nach Inhaltsprüfung übernommen.'**
  String get katalogGeprueft;

  /// No description provided for @katalogLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine externen Originalordner katalogisiert.'**
  String get katalogLeer;

  /// No description provided for @ausbauAbbrechen.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get ausbauAbbrechen;

  /// No description provided for @ausbauSchliessen.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get ausbauSchliessen;

  /// No description provided for @ausbauSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get ausbauSpeichern;

  /// No description provided for @ausbauZurueck.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get ausbauZurueck;

  /// No description provided for @ausbauName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get ausbauName;

  /// No description provided for @ausbauUmbenennen.
  ///
  /// In de, this message translates to:
  /// **'Umbenennen'**
  String get ausbauUmbenennen;

  /// No description provided for @ausbauLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get ausbauLoeschen;

  /// No description provided for @ausbauNeuLaden.
  ///
  /// In de, this message translates to:
  /// **'Neu prüfen'**
  String get ausbauNeuLaden;

  /// No description provided for @variantenTitel.
  ///
  /// In de, this message translates to:
  /// **'Bearbeitungsvarianten'**
  String get variantenTitel;

  /// No description provided for @variantenText.
  ///
  /// In de, this message translates to:
  /// **'Mehrere Entwicklungen desselben Originals mit eigenen Masken und Zuschnitten.'**
  String get variantenText;

  /// No description provided for @variantenSichern.
  ///
  /// In de, this message translates to:
  /// **'Als Variante speichern'**
  String get variantenSichern;

  /// No description provided for @variantenAktivieren.
  ///
  /// In de, this message translates to:
  /// **'Variante aktivieren'**
  String get variantenAktivieren;

  /// No description provided for @variantenVergleichen.
  ///
  /// In de, this message translates to:
  /// **'Varianten vergleichen'**
  String get variantenVergleichen;

  /// No description provided for @variantenLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Bearbeitungsvariante gespeichert.'**
  String get variantenLeer;

  /// No description provided for @variantenFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Variante konnte nicht übernommen werden. Der bisherige Stand bleibt erhalten.'**
  String get variantenFehler;

  /// No description provided for @variantenLoeschenFrage.
  ///
  /// In de, this message translates to:
  /// **'Nur diese Bearbeitungsvariante löschen? Das Original bleibt erhalten.'**
  String get variantenLoeschenFrage;

  /// No description provided for @zuschnittTitel.
  ///
  /// In de, this message translates to:
  /// **'Zuschnitt'**
  String get zuschnittTitel;

  /// No description provided for @zuschnittFrei.
  ///
  /// In de, this message translates to:
  /// **'Frei'**
  String get zuschnittFrei;

  /// No description provided for @zuschnittOriginal.
  ///
  /// In de, this message translates to:
  /// **'Original'**
  String get zuschnittOriginal;

  /// No description provided for @zuschnittTauschen.
  ///
  /// In de, this message translates to:
  /// **'Hoch- und Querformat tauschen'**
  String get zuschnittTauschen;

  /// No description provided for @zuschnittLinks.
  ///
  /// In de, this message translates to:
  /// **'Links (%)'**
  String get zuschnittLinks;

  /// No description provided for @zuschnittOben.
  ///
  /// In de, this message translates to:
  /// **'Oben (%)'**
  String get zuschnittOben;

  /// No description provided for @zuschnittBreite.
  ///
  /// In de, this message translates to:
  /// **'Breite (%)'**
  String get zuschnittBreite;

  /// No description provided for @zuschnittHoehe.
  ///
  /// In de, this message translates to:
  /// **'Höhe (%)'**
  String get zuschnittHoehe;

  /// No description provided for @zuschnittDrehen.
  ///
  /// In de, this message translates to:
  /// **'Um 90° drehen'**
  String get zuschnittDrehen;

  /// No description provided for @arbeitskopienTitel.
  ///
  /// In de, this message translates to:
  /// **'Offline-Arbeitsvorschauen'**
  String get arbeitskopienTitel;

  /// No description provided for @arbeitskopienVorbereiten.
  ///
  /// In de, this message translates to:
  /// **'Für Offline-Bearbeitung vorbereiten'**
  String get arbeitskopienVorbereiten;

  /// No description provided for @arbeitskopienText.
  ///
  /// In de, this message translates to:
  /// **'Eine kleine neutrale Vorschau speichert Bearbeitungsschritte. Das Original wird später für die endgültige Ausgabe benötigt. Arbeitsvorschauen und noch nicht übernommene Entwürfe liegen nur auf diesem Gerät.'**
  String get arbeitskopienText;

  /// No description provided for @arbeitskopienEntwurf.
  ///
  /// In de, this message translates to:
  /// **'Offline-Entwurf speichern'**
  String get arbeitskopienEntwurf;

  /// No description provided for @arbeitskopienAnwenden.
  ///
  /// In de, this message translates to:
  /// **'Am Original ausführen'**
  String get arbeitskopienAnwenden;

  /// No description provided for @arbeitskopienKonflikt.
  ///
  /// In de, this message translates to:
  /// **'Original oder Bearbeitung wurde seit dem Vorbereiten geändert. Der Entwurf bleibt erhalten.'**
  String get arbeitskopienKonflikt;

  /// No description provided for @arbeitskopienAlsVariante.
  ///
  /// In de, this message translates to:
  /// **'Entwurf als neue Variante übernehmen'**
  String get arbeitskopienAlsVariante;

  /// No description provided for @arbeitskopienLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Arbeitsvorschauen vorbereitet.'**
  String get arbeitskopienLeer;

  /// No description provided for @arbeitskopienFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Arbeitsvorschau ist nicht verfügbar oder kann nicht geprüft werden.'**
  String get arbeitskopienFehler;

  /// No description provided for @arbeitskopienStatus.
  ///
  /// In de, this message translates to:
  /// **'Bearbeitung mit Arbeitsvorschau · endgültige Ausgabe ausstehend'**
  String get arbeitskopienStatus;

  /// No description provided for @farbraumTitel.
  ///
  /// In de, this message translates to:
  /// **'Farbmanagement und Druckvorschau'**
  String get farbraumTitel;

  /// No description provided for @farbraumBildschirm.
  ///
  /// In de, this message translates to:
  /// **'Bildschirmprofil'**
  String get farbraumBildschirm;

  /// No description provided for @farbraumDruck.
  ///
  /// In de, this message translates to:
  /// **'Drucker- und Papierprofil'**
  String get farbraumDruck;

  /// No description provided for @farbraumAusgabe.
  ///
  /// In de, this message translates to:
  /// **'Ausgabeprofil'**
  String get farbraumAusgabe;

  /// No description provided for @farbraumProfilWaehlen.
  ///
  /// In de, this message translates to:
  /// **'ICC-Profil auswählen'**
  String get farbraumProfilWaehlen;

  /// No description provided for @farbraumStandard.
  ///
  /// In de, this message translates to:
  /// **'sRGB'**
  String get farbraumStandard;

  /// No description provided for @farbraumVorschau.
  ///
  /// In de, this message translates to:
  /// **'Druckvorschau'**
  String get farbraumVorschau;

  /// No description provided for @farbraumWarnung.
  ///
  /// In de, this message translates to:
  /// **'Farben außerhalb des Druckfarbraums markieren'**
  String get farbraumWarnung;

  /// No description provided for @farbraumFehler.
  ///
  /// In de, this message translates to:
  /// **'Das Profil oder die Farbtransformation ist nicht verfügbar. Es wird keine bestätigte Druckvorschau angezeigt.'**
  String get farbraumFehler;

  /// No description provided for @farbraumHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die Vorschau verwendet das gewählte Druckprofil. Verlässliche Farben setzen ein passendes, kalibriertes Bildschirmprofil voraus.'**
  String get farbraumHinweis;

  /// No description provided for @speicherkarteTitel.
  ///
  /// In de, this message translates to:
  /// **'Speicherorte und Sicherungen'**
  String get speicherkarteTitel;

  /// No description provided for @speicherkarteText.
  ///
  /// In de, this message translates to:
  /// **'Wo Originale und Kopien liegen und was zuletzt tatsächlich geprüft wurde.'**
  String get speicherkarteText;

  /// No description provided for @speicherkarteLokal.
  ///
  /// In de, this message translates to:
  /// **'In dieser Bibliothek'**
  String get speicherkarteLokal;

  /// No description provided for @speicherkarteExtern.
  ///
  /// In de, this message translates to:
  /// **'In eigenen Fotoordnern'**
  String get speicherkarteExtern;

  /// No description provided for @speicherkarteServer.
  ///
  /// In de, this message translates to:
  /// **'Auf dem verbundenen Server'**
  String get speicherkarteServer;

  /// No description provided for @speicherkarteKopie.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Gerät verfügbar'**
  String get speicherkarteKopie;

  /// No description provided for @speicherkarteSicherung.
  ///
  /// In de, this message translates to:
  /// **'Geprüfte Sicherungskopie'**
  String get speicherkarteSicherung;

  /// No description provided for @speicherkarteUngeprueft.
  ///
  /// In de, this message translates to:
  /// **'Sicherungsstand unbekannt'**
  String get speicherkarteUngeprueft;

  /// No description provided for @speicherkarteFehlt.
  ///
  /// In de, this message translates to:
  /// **'Nicht verfügbar oder verändert'**
  String get speicherkarteFehlt;

  /// No description provided for @speicherkartePruefen.
  ///
  /// In de, this message translates to:
  /// **'Sicherungsziel prüfen'**
  String get speicherkartePruefen;

  /// No description provided for @speicherkarteHistorisch.
  ///
  /// In de, this message translates to:
  /// **'Die Bestätigung gilt für den Zeitpunkt der Inhaltsprüfung. Abgezogene oder später veränderte Ziele sind damit nicht erneut geprüft.'**
  String get speicherkarteHistorisch;

  /// No description provided for @speicherkartePruefungLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Dateiinhalte werden geprüft …'**
  String get speicherkartePruefungLaeuft;

  /// No description provided for @speicherkarteKeinZiel.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Sicherungsziel geprüft.'**
  String get speicherkarteKeinZiel;

  /// No description provided for @speicherkarteDateien.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmen anzeigen'**
  String get speicherkarteDateien;

  /// No description provided for @speicherkarteGesperrt.
  ///
  /// In de, this message translates to:
  /// **'Gesperrte Aufnahmen werden nur als Anzahl angezeigt.'**
  String get speicherkarteGesperrt;

  /// No description provided for @speicherkarteSicherungFehlt.
  ///
  /// In de, this message translates to:
  /// **'Keine bestätigte Kopie gefunden'**
  String get speicherkarteSicherungFehlt;

  /// No description provided for @backupVariantenOffen.
  ///
  /// In de, this message translates to:
  /// **'Noch zu sichernde Variantendateien'**
  String get backupVariantenOffen;

  /// No description provided for @entwWerkzeugeTitel.
  ///
  /// In de, this message translates to:
  /// **'Bearbeitungswerkzeuge'**
  String get entwWerkzeugeTitel;

  /// No description provided for @arbeitskopienBereit.
  ///
  /// In de, this message translates to:
  /// **'Arbeitsvorschau ist vorbereitet.'**
  String get arbeitskopienBereit;

  /// No description provided for @arbeitskopienBearbeiten.
  ///
  /// In de, this message translates to:
  /// **'Offline bearbeiten'**
  String get arbeitskopienBearbeiten;

  /// No description provided for @arbeitskopienLoeschenFrage.
  ///
  /// In de, this message translates to:
  /// **'Arbeitsvorschau und ihren lokalen Entwurf löschen? Das Original und übernommene Varianten bleiben erhalten.'**
  String get arbeitskopienLoeschenFrage;

  /// No description provided for @speicherkartePapierkorb.
  ///
  /// In de, this message translates to:
  /// **'Im Papierkorb'**
  String get speicherkartePapierkorb;

  /// No description provided for @speicherkarteBestand.
  ///
  /// In de, this message translates to:
  /// **'Fotos und Videos'**
  String get speicherkarteBestand;

  /// No description provided for @speicherkarteOrte.
  ///
  /// In de, this message translates to:
  /// **'Aktuelle Originalorte'**
  String get speicherkarteOrte;

  /// No description provided for @speicherkarteNachweise.
  ///
  /// In de, this message translates to:
  /// **'Sicherungsnachweise'**
  String get speicherkarteNachweise;

  /// No description provided for @speicherkarteLetztePruefung.
  ///
  /// In de, this message translates to:
  /// **'Inhalt geprüft am'**
  String get speicherkarteLetztePruefung;

  /// No description provided for @speicherkarteNichtVerbunden.
  ///
  /// In de, this message translates to:
  /// **'Ziel derzeit nicht erreichbar'**
  String get speicherkarteNichtVerbunden;

  /// No description provided for @speicherkarteTeilpruefung.
  ///
  /// In de, this message translates to:
  /// **'Teilprüfung'**
  String get speicherkarteTeilpruefung;

  /// No description provided for @speicherkartePruefziel.
  ///
  /// In de, this message translates to:
  /// **'Sicherungsordner direkt auswählen: PhotoVault-Backup oder PhotoVault-AutoBackup'**
  String get speicherkartePruefziel;

  /// No description provided for @speicherkarteKeineAktuellenOriginale.
  ///
  /// In de, this message translates to:
  /// **'Es gibt keine ungesperrten Originale für diese Prüfung.'**
  String get speicherkarteKeineAktuellenOriginale;

  /// No description provided for @speicherkarteStandNurDateien.
  ///
  /// In de, this message translates to:
  /// **'Lokale Verfügbarkeit wird ohne Inhaltsprüfung angezeigt. Für Sicherungskopien gilt der jeweils angegebene Prüfzeitpunkt. Arbeitsvorschauen ersetzen keine Originale. Mehrere Orte können dieselbe Aufnahme enthalten.'**
  String get speicherkarteStandNurDateien;

  /// No description provided for @speicherkarteNachweisUnlesbar.
  ///
  /// In de, this message translates to:
  /// **'Gespeicherte Sicherungsnachweise sind nicht lesbar. Der Sicherungsstand wird deshalb als unbekannt angezeigt.'**
  String get speicherkarteNachweisUnlesbar;

  /// No description provided for @speicherkarteAbbruchNachDatei.
  ///
  /// In de, this message translates to:
  /// **'Abbruch nach aktueller Datei'**
  String get speicherkarteAbbruchNachDatei;

  /// No description provided for @speicherkarteFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Übersicht oder Prüfung konnte nicht vollständig geladen werden. Prüfe den gewählten Sicherungsordner und den Zugriff auf die Speicherorte.'**
  String get speicherkarteFehler;

  /// No description provided for @farbraumSystem.
  ///
  /// In de, this message translates to:
  /// **'Automatisch über das Betriebssystem'**
  String get farbraumSystem;

  /// No description provided for @farbraumBeibehalten.
  ///
  /// In de, this message translates to:
  /// **'Eingebetteten Farbraum beibehalten'**
  String get farbraumBeibehalten;

  /// No description provided for @farbraumKeinProfil.
  ///
  /// In de, this message translates to:
  /// **'Kein Druckprofil gewählt'**
  String get farbraumKeinProfil;

  /// No description provided for @farbraumEigenesProfil.
  ///
  /// In de, this message translates to:
  /// **'Eigenes ICC-Profil'**
  String get farbraumEigenesProfil;

  /// No description provided for @farbraumVerwendung.
  ///
  /// In de, this message translates to:
  /// **'Profile gelten auf diesem Gerät für diese Bibliothek. Das Ausgabeprofil gilt für gerenderte JPEG-Exporte. Originaldateien bleiben unverändert; Datenschutzexporte erhalten sRGB.'**
  String get farbraumVerwendung;

  /// No description provided for @farbraumPapier.
  ///
  /// In de, this message translates to:
  /// **'Papierfarbe simulieren'**
  String get farbraumPapier;

  /// No description provided for @farbraumIntentWahrnehmung.
  ///
  /// In de, this message translates to:
  /// **'Wahrnehmungsgetreu'**
  String get farbraumIntentWahrnehmung;

  /// No description provided for @farbraumIntentRelativ.
  ///
  /// In de, this message translates to:
  /// **'Relativ farbmetrisch'**
  String get farbraumIntentRelativ;

  /// No description provided for @farbraumIntentSaettigung.
  ///
  /// In de, this message translates to:
  /// **'Sättigungserhaltend'**
  String get farbraumIntentSaettigung;

  /// No description provided for @farbraumIntentAbsolut.
  ///
  /// In de, this message translates to:
  /// **'Absolut farbmetrisch'**
  String get farbraumIntentAbsolut;

  /// No description provided for @zuschnittZiehen.
  ///
  /// In de, this message translates to:
  /// **'Im Bild ziehen, um einen Ausschnitt zu wählen. Ein Tippen setzt ihn zurück.'**
  String get zuschnittZiehen;

  /// No description provided for @katalogGrenzen.
  ///
  /// In de, this message translates to:
  /// **'Externe Originale und ihre Beilagen bleiben unverändert. Für Retusche oder den gesperrten Ordner zuerst eine Kopie in die Bibliothek übernehmen. Die externe Quelldatei bleibt dabei außerhalb des Schutzes.'**
  String get katalogGrenzen;

  /// No description provided for @farbraumP3.
  ///
  /// In de, this message translates to:
  /// **'Display P3'**
  String get farbraumP3;

  /// No description provided for @integVarianteFehlt.
  ///
  /// In de, this message translates to:
  /// **'Variantendatei fehlt oder wurde verändert. Stelle die Variante aus einer Sicherung wieder her oder entferne sie in der Variantenübersicht.'**
  String get integVarianteFehlt;

  /// No description provided for @speicherinventarTitel.
  ///
  /// In de, this message translates to:
  /// **'Bibliotheken und Datenträger'**
  String get speicherinventarTitel;

  /// No description provided for @speicherinventarText.
  ///
  /// In de, this message translates to:
  /// **'Alle hier bekannten Bibliotheken und ihre gespeicherten Sicherungsziele. Weitere Bibliotheken kannst du hinzufügen.'**
  String get speicherinventarText;

  /// No description provided for @speicherinventarGeraet.
  ///
  /// In de, this message translates to:
  /// **'Dieses Gerät'**
  String get speicherinventarGeraet;

  /// No description provided for @speicherinventarLaufwerkUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'Datenträger nicht ermittelbar'**
  String get speicherinventarLaufwerkUnbekannt;

  /// No description provided for @speicherinventarHistorisch.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt diesem Datenträger zugeordnet'**
  String get speicherinventarHistorisch;

  /// No description provided for @speicherinventarAktiv.
  ///
  /// In de, this message translates to:
  /// **'Geöffnete Bibliothek'**
  String get speicherinventarAktiv;

  /// No description provided for @speicherinventarErreichbar.
  ///
  /// In de, this message translates to:
  /// **'Ordner erreichbar'**
  String get speicherinventarErreichbar;

  /// No description provided for @speicherinventarNichtErreichbar.
  ///
  /// In de, this message translates to:
  /// **'Nicht erreichbar oder Zugriff fehlt'**
  String get speicherinventarNichtErreichbar;

  /// No description provided for @speicherinventarKeineNachweise.
  ///
  /// In de, this message translates to:
  /// **'Sicherungsstand nicht ermittelt'**
  String get speicherinventarKeineNachweise;

  /// No description provided for @speicherinventarListeFehler.
  ///
  /// In de, this message translates to:
  /// **'Einige gespeicherte Ortsangaben konnten nicht geladen oder aktualisiert werden. Die geöffnete Bibliothek bleibt sichtbar.'**
  String get speicherinventarListeFehler;

  /// No description provided for @speicherinventarDetailHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die Fotozahlen und Sicherungsdetails weiter unten beziehen sich auf die geöffnete Bibliothek. Die anderen Bibliotheken werden für diese Übersicht nicht geöffnet.'**
  String get speicherinventarDetailHinweis;

  /// No description provided for @speicherinventarLaufwerkHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die Gruppierung nach Datenträgern bestätigt noch keine voneinander unabhängigen Sicherungskopien.'**
  String get speicherinventarLaufwerkHinweis;

  /// No description provided for @speicherinventarAktuelleFotos.
  ///
  /// In de, this message translates to:
  /// **'Fotos der geöffneten Bibliothek'**
  String get speicherinventarAktuelleFotos;

  /// No description provided for @speicherinventarBibliothek.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek: {name}'**
  String speicherinventarBibliothek(String name);

  /// No description provided for @speicherinventarSicherung.
  ///
  /// In de, this message translates to:
  /// **'Sicherungsziel für {name}'**
  String speicherinventarSicherung(String name);

  /// No description provided for @speicherinventarNachweis.
  ///
  /// In de, this message translates to:
  /// **'Prüfung vom {datum}: {anzahl} bestätigte Originale'**
  String speicherinventarNachweis(String datum, int anzahl);

  /// No description provided for @speicherinventarJetztUnter.
  ///
  /// In de, this message translates to:
  /// **'Jetzt unter'**
  String get speicherinventarJetztUnter;

  /// No description provided for @speicherinventarWeiterePfade.
  ///
  /// In de, this message translates to:
  /// **'Weitere bekannte Pfade'**
  String get speicherinventarWeiterePfade;

  /// No description provided for @speicherinventarKeinKatalog.
  ///
  /// In de, this message translates to:
  /// **'Katalogdatei nicht gefunden'**
  String get speicherinventarKeinKatalog;

  /// No description provided for @speicherinventarHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Vorhandene Bibliothek hinzufügen'**
  String get speicherinventarHinzufuegen;

  /// No description provided for @speicherinventarOrdnerWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Vorhandenen Bibliotheksordner wählen. Er enthält die Datei library.sqlite und den Unterordner library. Fotos werden nicht verschoben.'**
  String get speicherinventarOrdnerWaehlen;

  /// No description provided for @speicherinventarFalscherOrdner.
  ///
  /// In de, this message translates to:
  /// **'Hier wurde keine Bibliothek gefunden. Wähle den übergeordneten Ordner mit library.sqlite, nicht den Unterordner mit den Originalen.'**
  String get speicherinventarFalscherOrdner;

  /// No description provided for @speicherinventarHinzufuegenFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek konnte nicht zur Übersicht hinzugefügt werden. Prüfe den Ordner und die Zugriffsrechte.'**
  String get speicherinventarHinzufuegenFehler;

  /// No description provided for @speicherinventarDetails.
  ///
  /// In de, this message translates to:
  /// **'Ortsangaben anzeigen'**
  String get speicherinventarDetails;

  /// No description provided for @speicherinventarDateien.
  ///
  /// In de, this message translates to:
  /// **'Bibliotheksdateien von {name}'**
  String speicherinventarDateien(String name);

  /// No description provided for @restaurGrundSpeicherbudget.
  ///
  /// In de, this message translates to:
  /// **'Das vergrößerte Bild benötigt mehr Arbeitsspeicher als für diesen Auftrag vorgesehen. Wähle eine kleinere Ausgabe.'**
  String get restaurGrundSpeicherbudget;

  /// No description provided for @katalogAbgleichText.
  ///
  /// In de, this message translates to:
  /// **'Geplante Prüfungen erstellen eine Vorschau, solange die App geöffnet ist. Neue Dateien werden erst nach Bestätigung katalogisiert. Externe Originale werden nicht verändert.'**
  String get katalogAbgleichText;

  /// No description provided for @katalogAbgleichPruefen.
  ///
  /// In de, this message translates to:
  /// **'Änderungen prüfen'**
  String get katalogAbgleichPruefen;

  /// No description provided for @katalogAbgleichPlanen.
  ///
  /// In de, this message translates to:
  /// **'Prüfung planen'**
  String get katalogAbgleichPlanen;

  /// No description provided for @katalogAbgleichAus.
  ///
  /// In de, this message translates to:
  /// **'Keine geplante Prüfung'**
  String get katalogAbgleichAus;

  /// No description provided for @katalogAbgleichIntervall.
  ///
  /// In de, this message translates to:
  /// **'Prüfung alle {stunden} Stunden'**
  String katalogAbgleichIntervall(int stunden);

  /// No description provided for @katalogAbgleichStand.
  ///
  /// In de, this message translates to:
  /// **'Vorschau vom {datum}'**
  String katalogAbgleichStand(String datum);

  /// No description provided for @katalogAbgleichUnvollstaendig.
  ///
  /// In de, this message translates to:
  /// **'Prüfung unvollständig. Fehlende Dateien wurden nicht bewertet.'**
  String get katalogAbgleichUnvollstaendig;

  /// No description provided for @katalogAbgleichZahlen.
  ///
  /// In de, this message translates to:
  /// **'{neu} neu · {geaendert} verändert · {fehlt} nicht gefunden'**
  String katalogAbgleichZahlen(int neu, int geaendert, int fehlt);

  /// No description provided for @katalogAbgleichKonflikte.
  ///
  /// In de, this message translates to:
  /// **'Veränderte und nicht gefundene Originale bleiben als Konflikte erhalten. Metadaten und vorhandene Aufnahmen werden nicht überschrieben oder gelöscht.'**
  String get katalogAbgleichKonflikte;

  /// No description provided for @katalogAbgleichVorschau.
  ///
  /// In de, this message translates to:
  /// **'Änderungsvorschau'**
  String get katalogAbgleichVorschau;

  /// No description provided for @katalogAbgleichMehr.
  ///
  /// In de, this message translates to:
  /// **'Die Vorschau zeigt die ersten 100 Einträge.'**
  String get katalogAbgleichMehr;

  /// No description provided for @katalogAbgleichGeaendert.
  ///
  /// In de, this message translates to:
  /// **'Inhalt verändert – Zuordnung prüfen'**
  String get katalogAbgleichGeaendert;

  /// No description provided for @katalogAbgleichUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Neue Dateien katalogisieren'**
  String get katalogAbgleichUebernehmen;

  /// No description provided for @katalogAbgleichFrage.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} neue Dateien werden ohne Kopie in den Katalog aufgenommen. Veränderte und fehlende Aufnahmen bleiben unverändert.'**
  String katalogAbgleichFrage(int anzahl);

  /// No description provided for @schutzTitel.
  ///
  /// In de, this message translates to:
  /// **'Sicherung und Speicherfreigabe planen'**
  String get schutzTitel;

  /// No description provided for @schutzText.
  ///
  /// In de, this message translates to:
  /// **'Lege zuerst einen weiteren Originalort und eine zusätzliche Sicherung auf getrennten physischen Datenträgern an. Nach aktueller Prüfung kannst du lokale Originaldateien freigeben. Fotos und Metadaten bleiben im Katalog.'**
  String get schutzText;

  /// No description provided for @schutzNurLokal.
  ///
  /// In de, this message translates to:
  /// **'Dieser Assistent arbeitet mit einer lokalen Bibliothek und ihren externen Originalverweisen.'**
  String get schutzNurLokal;

  /// No description provided for @schutzOriginalort.
  ///
  /// In de, this message translates to:
  /// **'Externen Originalordner wählen'**
  String get schutzOriginalort;

  /// No description provided for @schutzSicherungsort.
  ///
  /// In de, this message translates to:
  /// **'Vorhandene Sicherung wählen'**
  String get schutzSicherungsort;

  /// No description provided for @schutzSchrittOriginal.
  ///
  /// In de, this message translates to:
  /// **'1. Weiteren Originalort anlegen'**
  String get schutzSchrittOriginal;

  /// No description provided for @schutzSchrittSicherung.
  ///
  /// In de, this message translates to:
  /// **'2. Zusätzliche Sicherung anlegen'**
  String get schutzSchrittSicherung;

  /// No description provided for @schutzSchrittPruefen.
  ///
  /// In de, this message translates to:
  /// **'3. Kopien prüfen und Freigabe planen'**
  String get schutzSchrittPruefen;

  /// No description provided for @schutzKopienAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Originalkopien anlegen'**
  String get schutzKopienAnlegen;

  /// No description provided for @schutzSicherungErstellen.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek sichern'**
  String get schutzSicherungErstellen;

  /// No description provided for @schutzVerschluesselt.
  ///
  /// In de, this message translates to:
  /// **'Neue Sicherung mit Passphrase verschlüsseln'**
  String get schutzVerschluesselt;

  /// No description provided for @schutzUnabhaengig.
  ///
  /// In de, this message translates to:
  /// **'Ich bestätige: Der externe Originalort und die zusätzliche Sicherung liegen auf getrennten physischen Datenträgern, unabhängig von der bisherigen Bibliothek.'**
  String get schutzUnabhaengig;

  /// No description provided for @schutzPruefen.
  ///
  /// In de, this message translates to:
  /// **'Inhalte prüfen und Plan erstellen'**
  String get schutzPruefen;

  /// No description provided for @schutzPlan.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} von {gesamt} geprüften lokalen Originalen können freigegeben werden: {bytes}.'**
  String schutzPlan(int anzahl, int gesamt, String bytes);

  /// No description provided for @schutzNachFreigabe.
  ///
  /// In de, this message translates to:
  /// **'Nach der Freigabe bleibt der externe Originalort mit dem Katalog verknüpft. Er muss zum Öffnen der Originale verbunden sein. Die zusätzliche Sicherung bleibt als Rückfallkopie erhalten. Gesperrte Fotos und Papierkorb sind ausgenommen.'**
  String get schutzNachFreigabe;

  /// No description provided for @schutzFreigeben.
  ///
  /// In de, this message translates to:
  /// **'Lokalen Speicher freigeben'**
  String get schutzFreigeben;

  /// No description provided for @schutzFreigebenFrage.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} lokale Originaldateien mit {bytes} entfernen? Der Katalog verweist danach auf den externen Originalort. Beide verbleibenden Kopien werden vor jedem Entfernen erneut geprüft.'**
  String schutzFreigebenFrage(int anzahl, String bytes);

  /// No description provided for @schutzFreigegeben.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} lokale Dateien entfernt, {bytes} freigegeben.'**
  String schutzFreigegeben(int anzahl, String bytes);

  /// No description provided for @schutzKopiert.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Originalkopien angelegt oder inhaltlich bestätigt.'**
  String schutzKopiert(int anzahl);

  /// No description provided for @schutzSicherungAngelegt.
  ///
  /// In de, this message translates to:
  /// **'Sicherungslauf beendet. Die Inhaltsprüfung zeigt, welche Originale vollständig geschützt sind.'**
  String get schutzSicherungAngelegt;

  /// No description provided for @schutzAbgebrochen.
  ///
  /// In de, this message translates to:
  /// **'Vorgang abgebrochen. Bereits fertiggestellte Kopien bleiben erhalten.'**
  String get schutzAbgebrochen;

  /// No description provided for @schutzDatentraeger.
  ///
  /// In de, this message translates to:
  /// **'Die Datenträger konnten nicht eindeutig unterschieden werden. Wähle getrennte Laufwerke; zwei Ordner auf demselben Laufwerk genügen nicht.'**
  String get schutzDatentraeger;

  /// No description provided for @schutzBestaetigungFehlt.
  ///
  /// In de, this message translates to:
  /// **'Bestätige zuerst die physische Unabhängigkeit der Datenträger.'**
  String get schutzBestaetigungFehlt;

  /// No description provided for @schutzKonflikt.
  ///
  /// In de, this message translates to:
  /// **'Datei oder Zuordnung hat sich geändert. Prüfe die Kopien erneut, bevor du Speicher freigibst.'**
  String get schutzKonflikt;

  /// No description provided for @schutzKopieFehlt.
  ///
  /// In de, this message translates to:
  /// **'Eine benötigte Rückfallkopie fehlt oder stimmt inhaltlich nicht mehr. Die lokale Datei bleibt erhalten.'**
  String get schutzKopieFehlt;

  /// No description provided for @schutzZielFehler.
  ///
  /// In de, this message translates to:
  /// **'Der Zielordner ist nicht erreichbar oder nicht geeignet. Wähle einen Ordner außerhalb der Bibliothek.'**
  String get schutzZielFehler;

  /// No description provided for @schutzFehler.
  ///
  /// In de, this message translates to:
  /// **'Der Vorgang konnte nicht abgeschlossen werden. Prüfe Zielordner, Passphrase und freien Speicher.'**
  String get schutzFehler;

  /// No description provided for @datierungErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Ein bekannter Kalenderbereich erhält keine erfundene Uhrzeit. Originaldatei und ursprünglicher Zeitstempel bleiben erhalten. Zeiträume stehen in der Zeitleiste beim Beginn; die Suche berücksichtigt den gesamten Bereich.'**
  String get datierungErklaerung;

  /// No description provided for @datierungTag.
  ///
  /// In de, this message translates to:
  /// **'Tag'**
  String get datierungTag;

  /// No description provided for @datierungMonat.
  ///
  /// In de, this message translates to:
  /// **'Monat'**
  String get datierungMonat;

  /// No description provided for @datierungJahr.
  ///
  /// In de, this message translates to:
  /// **'Jahr'**
  String get datierungJahr;

  /// No description provided for @datierungZeitraum.
  ///
  /// In de, this message translates to:
  /// **'Zeitraum'**
  String get datierungZeitraum;

  /// No description provided for @datierungManuell.
  ///
  /// In de, this message translates to:
  /// **'Eigene Angabe'**
  String get datierungManuell;

  /// No description provided for @datierungBeschriftung.
  ///
  /// In de, this message translates to:
  /// **'Beschriftung des Fotos'**
  String get datierungBeschriftung;

  /// No description provided for @datierungUeberlieferung.
  ///
  /// In de, this message translates to:
  /// **'Überlieferung'**
  String get datierungUeberlieferung;

  /// No description provided for @datierungDatei.
  ///
  /// In de, this message translates to:
  /// **'Dateiangaben'**
  String get datierungDatei;

  /// No description provided for @datierungDateiname.
  ///
  /// In de, this message translates to:
  /// **'Dateiname'**
  String get datierungDateiname;

  /// No description provided for @datierungUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'Unbekannt'**
  String get datierungUnbekannt;

  /// No description provided for @datierungQuelle.
  ///
  /// In de, this message translates to:
  /// **'Quelle'**
  String get datierungQuelle;

  /// No description provided for @datierungHinweis.
  ///
  /// In de, this message translates to:
  /// **'Hinweis zur Herkunft'**
  String get datierungHinweis;

  /// No description provided for @datierungVon.
  ///
  /// In de, this message translates to:
  /// **'Jahr, Monat oder Beginn'**
  String get datierungVon;

  /// No description provided for @datierungBis.
  ///
  /// In de, this message translates to:
  /// **'Ende einschließlich'**
  String get datierungBis;

  /// No description provided for @datierungUngueltig.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen gültigen Kalenderbereich eingeben.'**
  String get datierungUngueltig;

  /// No description provided for @exportRaw16.
  ///
  /// In de, this message translates to:
  /// **'16-Bit-TIFF aus RAW-Original (neutral, linear)'**
  String get exportRaw16;

  /// No description provided for @exportRaw16Text.
  ///
  /// In de, this message translates to:
  /// **'Neue Datei nur aus RAW: Sensordaten neutral und linear, ohne Entwicklung'**
  String get exportRaw16Text;

  /// No description provided for @exportTiff16.
  ///
  /// In de, this message translates to:
  /// **'16-Bit-TIFF mit Entwicklung'**
  String get exportTiff16;

  /// No description provided for @exportTiff16Text.
  ///
  /// In de, this message translates to:
  /// **'Volle Auflösung mit Entwicklung, Zuschnitt und Masken, 16 Bit je Kanal – für Druck und Weiterbearbeitung'**
  String get exportTiff16Text;

  /// No description provided for @exportTiff16NurMac.
  ///
  /// In de, this message translates to:
  /// **'Gibt es bisher nur unter macOS: Unter Linux und Windows rechnet die Entwicklung mit 8 Bit.'**
  String get exportTiff16NurMac;

  /// No description provided for @exportVorgabeFormatJpeg.
  ///
  /// In de, this message translates to:
  /// **'JPEG'**
  String get exportVorgabeFormatJpeg;

  /// No description provided for @exportVorgabeFormatTiff16.
  ///
  /// In de, this message translates to:
  /// **'16-Bit-TIFF'**
  String get exportVorgabeFormatTiff16;

  /// No description provided for @exportVorgabeFormatTiff16Hinweis.
  ///
  /// In de, this message translates to:
  /// **'Unkomprimiert mit 16 Bit je Kanal, mit Entwicklung, Zuschnitt und Masken, im Ausgabeprofil der Farbverwaltung. Wasserzeichen, Ort und Aufnahmeangaben wie beim JPEG. Etwa 6 Byte je Bildpunkt, bei 45 Megapixeln rund 270 MB.'**
  String get exportVorgabeFormatTiff16Hinweis;

  /// No description provided for @exportVorgabeTiff16Voll.
  ///
  /// In de, this message translates to:
  /// **'16-Bit-TIFF, volle Auflösung'**
  String get exportVorgabeTiff16Voll;

  /// No description provided for @exportVorgabeTiff16Kante.
  ///
  /// In de, this message translates to:
  /// **'16-Bit-TIFF, lange Kante {kante} px'**
  String exportVorgabeTiff16Kante(int kante);

  /// No description provided for @exportMehrfach.
  ///
  /// In de, this message translates to:
  /// **'In mehreren Voreinstellungen …'**
  String get exportMehrfach;

  /// No description provided for @exportMehrfachText.
  ///
  /// In de, this message translates to:
  /// **'Dieselben Fotos auf einmal in mehreren Grössen oder Formaten, jede Voreinstellung in einem eigenen Unterordner'**
  String get exportMehrfachText;

  /// No description provided for @exportMehrfachTitel.
  ///
  /// In de, this message translates to:
  /// **'In mehreren Voreinstellungen exportieren'**
  String get exportMehrfachTitel;

  /// No description provided for @exportMehrfachHinweis.
  ///
  /// In de, this message translates to:
  /// **'Jede gewählte Voreinstellung bekommt im Zielordner einen Unterordner mit ihrem Namen.'**
  String get exportMehrfachHinweis;

  /// No description provided for @exportMehrfachFertig.
  ///
  /// In de, this message translates to:
  /// **'{erledigt} von {gesamt} Dateien in {teile, plural, =1{einen Unterordner} other{{teile} Unterordner}} von {ziel} exportiert'**
  String exportMehrfachFertig(int erledigt, int gesamt, int teile, String ziel);

  /// No description provided for @exportMehrfachAbgebrochen.
  ///
  /// In de, this message translates to:
  /// **'Export abgebrochen: {erledigt} von {gesamt} Dateien liegen vollständig in den Unterordnern von {ziel}'**
  String exportMehrfachAbgebrochen(int erledigt, int gesamt, String ziel);

  /// No description provided for @sucheExakterIndex.
  ///
  /// In de, this message translates to:
  /// **'Optionaler exakter Suchindex: Aufbau benötigt Zeit und Speicher; je nach Bildbestand schneller oder langsamer.'**
  String get sucheExakterIndex;

  /// No description provided for @datierungBeispielJahr.
  ///
  /// In de, this message translates to:
  /// **'1985'**
  String get datierungBeispielJahr;

  /// No description provided for @datierungBeispielMonat.
  ///
  /// In de, this message translates to:
  /// **'1985-06'**
  String get datierungBeispielMonat;

  /// No description provided for @datierungBeispielTag.
  ///
  /// In de, this message translates to:
  /// **'1985-06-15'**
  String get datierungBeispielTag;

  /// No description provided for @zusfMenue.
  ///
  /// In de, this message translates to:
  /// **'Zusammenfügen'**
  String get zusfMenue;

  /// No description provided for @zusfHdr.
  ///
  /// In de, this message translates to:
  /// **'Zu HDR zusammenfügen …'**
  String get zusfHdr;

  /// No description provided for @zusfPanorama.
  ///
  /// In de, this message translates to:
  /// **'Zu Panorama zusammenfügen …'**
  String get zusfPanorama;

  /// No description provided for @zusfHdrTitel.
  ///
  /// In de, this message translates to:
  /// **'Zu HDR zusammenfügen'**
  String get zusfHdrTitel;

  /// No description provided for @zusfPanoramaTitel.
  ///
  /// In de, this message translates to:
  /// **'Zu Panorama zusammenfügen'**
  String get zusfPanoramaTitel;

  /// No description provided for @zusfHdrText.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Aufnahmen einer Belichtungsreihe werden zu einem Bild verschmolzen, das in Lichtern und Schatten mehr Zeichnung hat. Das Ergebnis wird ein neues Foto; die Quellen liegen danach als Varianten dahinter.'**
  String zusfHdrText(int anzahl);

  /// No description provided for @zusfPanoramaText.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Aufnahmen eines Schwenks werden zu einem breiten Bild zusammengesetzt. Die Reihenfolge spielt keine Rolle; benachbarte Aufnahmen sollten sich um etwa ein Drittel überlappen. Das Ergebnis wird ein neues Foto; die Quellen liegen danach als Varianten dahinter.'**
  String zusfPanoramaText(int anzahl);

  /// No description provided for @zusfAusgelassen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine ausgewählte Aufnahme bleibt außen vor (Video, gesperrt oder im Papierkorb).} other{{anzahl} ausgewählte Aufnahmen bleiben außen vor (Videos, gesperrte oder im Papierkorb).}}'**
  String zusfAusgelassen(int anzahl);

  /// No description provided for @zusfAusrichten.
  ///
  /// In de, this message translates to:
  /// **'Aus der Hand aufgenommen – Aufnahmen aneinander ausrichten'**
  String get zusfAusrichten;

  /// No description provided for @zusfDrehung.
  ///
  /// In de, this message translates to:
  /// **'Auch eine leichte Drehung ausgleichen'**
  String get zusfDrehung;

  /// No description provided for @zusfZuschneiden.
  ///
  /// In de, this message translates to:
  /// **'Auf das größte volle Rechteck zuschneiden'**
  String get zusfZuschneiden;

  /// No description provided for @zusfZuschneidenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ohne Zuschnitt bleiben die Ränder schwarz.'**
  String get zusfZuschneidenHinweis;

  /// No description provided for @zusfGeisterHinweis.
  ///
  /// In de, this message translates to:
  /// **'Was sich zwischen den Aufnahmen bewegt, kann doppelt oder halb durchsichtig erscheinen.'**
  String get zusfGeisterHinweis;

  /// No description provided for @zusfStarten.
  ///
  /// In de, this message translates to:
  /// **'Zusammenfügen'**
  String get zusfStarten;

  /// No description provided for @zusfLaufHdr.
  ///
  /// In de, this message translates to:
  /// **'HDR wird zusammengefügt'**
  String get zusfLaufHdr;

  /// No description provided for @zusfLaufPanorama.
  ///
  /// In de, this message translates to:
  /// **'Panorama wird zusammengefügt'**
  String get zusfLaufPanorama;

  /// No description provided for @zusfFertigHdr.
  ///
  /// In de, this message translates to:
  /// **'Das HDR-Bild ist fertig und liegt vorn im Stapel seiner Quellen.'**
  String get zusfFertigHdr;

  /// No description provided for @zusfFertigPanorama.
  ///
  /// In de, this message translates to:
  /// **'Das Panorama ist fertig und liegt vorn im Stapel seiner Quellen.'**
  String get zusfFertigPanorama;

  /// No description provided for @zusfFokus.
  ///
  /// In de, this message translates to:
  /// **'Fokus-Stapeln …'**
  String get zusfFokus;

  /// No description provided for @zusfMittelwert.
  ///
  /// In de, this message translates to:
  /// **'Zum Mittelwert stapeln …'**
  String get zusfMittelwert;

  /// No description provided for @zusfFokusTitel.
  ///
  /// In de, this message translates to:
  /// **'Fokus-Stapeln'**
  String get zusfFokusTitel;

  /// No description provided for @zusfMittelwertTitel.
  ///
  /// In de, this message translates to:
  /// **'Zum Mittelwert stapeln'**
  String get zusfMittelwertTitel;

  /// No description provided for @zusfFokusText.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Aufnahmen mit verschiedenem Fokus werden zu einem Bild verschmolzen, in dem jede Stelle aus der Aufnahme kommt, die dort am schärfsten ist. Das Ergebnis wird ein neues Foto; die Quellen liegen danach als Varianten dahinter.'**
  String zusfFokusText(int anzahl);

  /// No description provided for @zusfMittelwertText.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Aufnahmen desselben Motivs werden gemittelt. Das mindert das Rauschen; was sich bewegt, verwischt wie bei einer langen Belichtung. Das Ergebnis wird ein neues Foto; die Quellen liegen danach als Varianten dahinter.'**
  String zusfMittelwertText(int anzahl);

  /// No description provided for @zusfFokusHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ändert das Objektiv beim Fokussieren den Bildausschnitt merklich, können am Rand Doppelkanten bleiben.'**
  String get zusfFokusHinweis;

  /// No description provided for @zusfMittelwertHinweis.
  ///
  /// In de, this message translates to:
  /// **'Vom Stativ aufgenommen? Dann ohne „Aus der Hand aufgenommen“ – Bewegtes wie Wasser oder Wolken stört sonst das Ausrichten.'**
  String get zusfMittelwertHinweis;

  /// No description provided for @zusfLaufFokus.
  ///
  /// In de, this message translates to:
  /// **'Fokus-Stapel wird berechnet'**
  String get zusfLaufFokus;

  /// No description provided for @zusfLaufMittelwert.
  ///
  /// In de, this message translates to:
  /// **'Mittelwert wird berechnet'**
  String get zusfLaufMittelwert;

  /// No description provided for @zusfFertigFokus.
  ///
  /// In de, this message translates to:
  /// **'Der Fokus-Stapel ist fertig und liegt vorn im Stapel seiner Quellen.'**
  String get zusfFertigFokus;

  /// No description provided for @zusfFertigMittelwert.
  ///
  /// In de, this message translates to:
  /// **'Das gemittelte Bild ist fertig und liegt vorn im Stapel seiner Quellen.'**
  String get zusfFertigMittelwert;

  /// No description provided for @zusfTeilweise.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Aufnahme überlappt mit keiner anderen und wurde nicht eingefügt.} other{{anzahl} Aufnahmen überlappen mit keiner anderen und wurden nicht eingefügt.}}'**
  String zusfTeilweise(int anzahl);

  /// No description provided for @zusfAnzahl.
  ///
  /// In de, this message translates to:
  /// **'Dafür braucht es {mindestens} bis {hoechstens} Fotos (keine Videos, keine gesperrten).'**
  String zusfAnzahl(int mindestens, int hoechstens);

  /// No description provided for @zusfFehlerUeberlappung.
  ///
  /// In de, this message translates to:
  /// **'Die Aufnahmen überlappen zu wenig, um sie zusammenzusetzen. Benachbarte Aufnahmen eines Schwenks sollten sich um etwa ein Drittel überlappen.'**
  String get zusfFehlerUeberlappung;

  /// No description provided for @zusfFehlerGroesse.
  ///
  /// In de, this message translates to:
  /// **'Die Aufnahmen einer Belichtungsreihe brauchen dasselbe Seitenverhältnis – „{name}“ passt nicht dazu.'**
  String zusfFehlerGroesse(String name);

  /// No description provided for @zusfFehlerAusrichtung.
  ///
  /// In de, this message translates to:
  /// **'Die Aufnahmen ließen sich nicht schlüssig aneinander ausrichten.'**
  String get zusfFehlerAusrichtung;

  /// No description provided for @zusfFehlerUnlesbar.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ ließ sich nicht lesen.'**
  String zusfFehlerUnlesbar(String name);

  /// No description provided for @zusfFehlerAllgemein.
  ///
  /// In de, this message translates to:
  /// **'Zusammenfügen gescheitert: {fehler}'**
  String zusfFehlerAllgemein(String fehler);

  /// No description provided for @zusfFehlerAusrichtungQuelle.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ passt auch ausgerichtet nicht auf die übrigen Aufnahmen – sie ist stärker verschoben, als sich ausgleichen lässt, oder zeigt etwas anderes. Vom Stativ aufgenommen? Dann ohne „Aus der Hand aufgenommen“.'**
  String zusfFehlerAusrichtungQuelle(String name);

  /// No description provided for @zusfFehlerZuGross.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ ist zu groß, um es zusammenzufügen, und ließ sich vorher nicht verkleinern.'**
  String zusfFehlerZuGross(String name);

  /// No description provided for @zusfFehlerZuKlein.
  ///
  /// In de, this message translates to:
  /// **'Die Aufnahmen sind zu klein, um sie verlässlich aneinander auszurichten. Ohne „Aus der Hand aufgenommen“ lassen sie sich trotzdem verschmelzen.'**
  String get zusfFehlerZuKlein;

  /// No description provided for @zusfFehlerKeinSchwenk.
  ///
  /// In de, this message translates to:
  /// **'Die Aufnahmen zeigen fast denselben Ausschnitt. Für ein Panorama wird die Kamera zwischen den Aufnahmen geschwenkt; eine Belichtungsreihe wird mit „Zu HDR zusammenfügen“ verschmolzen.'**
  String get zusfFehlerKeinSchwenk;

  /// No description provided for @zusfFehlerQuelleGesperrt.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ wurde während des Zusammenfügens gesperrt. Das Ergebnis wurde deshalb nicht abgelegt.'**
  String zusfFehlerQuelleGesperrt(String name);

  /// No description provided for @zusfFehlerQuelleWeg.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ wurde während des Zusammenfügens gelöscht oder in den Papierkorb gelegt. Das Ergebnis wurde deshalb nicht abgelegt.'**
  String zusfFehlerQuelleWeg(String name);

  /// No description provided for @zusfFehlerErgebnisGesperrt.
  ///
  /// In de, this message translates to:
  /// **'Genau dieses Bild gibt es schon – es liegt im gesperrten Ordner.'**
  String get zusfFehlerErgebnisGesperrt;

  /// No description provided for @zusfFehlerEinlesen.
  ///
  /// In de, this message translates to:
  /// **'Das fertige Bild ließ sich nicht in die Bibliothek bringen: {fehler}'**
  String zusfFehlerEinlesen(String fehler);

  /// No description provided for @zusfFehlerNichtAngekommen.
  ///
  /// In de, this message translates to:
  /// **'Der Server hat das Bild angenommen, hier ist es aber noch nicht angekommen. Ein zweiter Versuch ordnet es ein.'**
  String get zusfFehlerNichtAngekommen;

  /// No description provided for @zusfFehlerNichtVerbunden.
  ///
  /// In de, this message translates to:
  /// **'Keine Verbindung zum Server – das Bild wurde nicht hochgeladen.'**
  String get zusfFehlerNichtVerbunden;

  /// No description provided for @zusfFehlerOhneErgebnis.
  ///
  /// In de, this message translates to:
  /// **'Die Berechnung endete ohne Ergebnis, vermutlich reichte der Arbeitsspeicher nicht. Mit weniger oder kleineren Aufnahmen geht es eher.'**
  String get zusfFehlerOhneErgebnis;

  /// No description provided for @zusfFehlerRechnen.
  ///
  /// In de, this message translates to:
  /// **'Beim Rechnen ging etwas Unerwartetes schief: {fehler}'**
  String zusfFehlerRechnen(String fehler);

  /// No description provided for @zusfZurueckgeholt.
  ///
  /// In de, this message translates to:
  /// **'Genau dieses Bild lag im Papierkorb; es ist zurückgeholt.'**
  String get zusfZurueckgeholt;

  /// No description provided for @zusfLaeuftSchon.
  ///
  /// In de, this message translates to:
  /// **'Es wird schon zusammengefügt. Das nächste lässt sich starten, sobald dieses Bild fertig ist.'**
  String get zusfLaeuftSchon;

  /// No description provided for @angabenMenue.
  ///
  /// In de, this message translates to:
  /// **'Angaben übertragen'**
  String get angabenMenue;

  /// No description provided for @angabenKopieren.
  ///
  /// In de, this message translates to:
  /// **'Angaben dieses Fotos kopieren'**
  String get angabenKopieren;

  /// No description provided for @angabenEinfuegenMenue.
  ///
  /// In de, this message translates to:
  /// **'Kopierte Angaben übertragen …'**
  String get angabenEinfuegenMenue;

  /// No description provided for @angabenKopiert.
  ///
  /// In de, this message translates to:
  /// **'Angaben von „{datei}“ kopiert.'**
  String angabenKopiert(String datei);

  /// No description provided for @angabenTitel.
  ///
  /// In de, this message translates to:
  /// **'Angaben übertragen'**
  String get angabenTitel;

  /// No description provided for @angabenUntertitel.
  ///
  /// In de, this message translates to:
  /// **'Von „{datei}“ auf {anzahl, plural, =1{ein Foto} other{{anzahl} Fotos}}'**
  String angabenUntertitel(String datei, int anzahl);

  /// No description provided for @angabenBewertung.
  ///
  /// In de, this message translates to:
  /// **'Bewertung'**
  String get angabenBewertung;

  /// No description provided for @angabenFarbe.
  ///
  /// In de, this message translates to:
  /// **'Farbmarkierung'**
  String get angabenFarbe;

  /// No description provided for @angabenFavorit.
  ///
  /// In de, this message translates to:
  /// **'Favorit'**
  String get angabenFavorit;

  /// No description provided for @angabenSchlagwoerter.
  ///
  /// In de, this message translates to:
  /// **'Schlagwörter (kommen hinzu)'**
  String get angabenSchlagwoerter;

  /// No description provided for @angabenBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung'**
  String get angabenBeschreibung;

  /// No description provided for @angabenDatum.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmezeit'**
  String get angabenDatum;

  /// No description provided for @angabenDatumHinweis.
  ///
  /// In de, this message translates to:
  /// **'Alle bekommen genau diesen Zeitpunkt.'**
  String get angabenDatumHinweis;

  /// No description provided for @angabenOrt.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get angabenOrt;

  /// No description provided for @angabenKeine.
  ///
  /// In de, this message translates to:
  /// **'keine'**
  String get angabenKeine;

  /// No description provided for @angabenJa.
  ///
  /// In de, this message translates to:
  /// **'ja'**
  String get angabenJa;

  /// No description provided for @angabenNein.
  ///
  /// In de, this message translates to:
  /// **'nein'**
  String get angabenNein;

  /// No description provided for @angabenUebertragen.
  ///
  /// In de, this message translates to:
  /// **'Übertragen'**
  String get angabenUebertragen;

  /// No description provided for @angabenRueck.
  ///
  /// In de, this message translates to:
  /// **'Angaben auf {anzahl, plural, =1{ein Foto} other{{anzahl} Fotos}} übertragen.'**
  String angabenRueck(int anzahl);

  /// No description provided for @auswRueckMetadaten.
  ///
  /// In de, this message translates to:
  /// **'Angaben für {anzahl, plural, =1{1 Foto} other{{anzahl} Fotos}} geändert'**
  String auswRueckMetadaten(int anzahl);

  /// No description provided for @auswKiUebernommen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Keine KI-Beschreibung übernommen – die Fotos haben schon eine Beschreibung oder keine KI-Beschreibung} =1{KI-Beschreibung für 1 Foto übernommen} other{KI-Beschreibung für {anzahl} Fotos übernommen}}'**
  String auswKiUebernommen(int anzahl);

  /// No description provided for @werkzStichwortImportTitel.
  ///
  /// In de, this message translates to:
  /// **'Stichwortliste einlesen'**
  String get werkzStichwortImportTitel;

  /// No description provided for @werkzStichwortImportText.
  ///
  /// In de, this message translates to:
  /// **'Schlagwörter aus einer Stichwortliste von Lightroom, digiKam oder Bridge übernehmen. Die Hierarchie wird aufgelöst: Jeder Begriff wird ein eigenes Schlagwort.'**
  String get werkzStichwortImportText;

  /// No description provided for @werkzStichwortExportTitel.
  ///
  /// In de, this message translates to:
  /// **'Stichwortliste speichern'**
  String get werkzStichwortExportTitel;

  /// No description provided for @werkzStichwortExportText.
  ///
  /// In de, this message translates to:
  /// **'Alle Schlagwörter als Textdatei, die Lightroom, digiKam und Bridge einlesen.'**
  String get werkzStichwortExportText;

  /// No description provided for @stichwortFrage.
  ///
  /// In de, this message translates to:
  /// **'{neu, plural, =1{Ein neues Schlagwort anlegen?} other{{neu} neue Schlagwörter anlegen?}}'**
  String stichwortFrage(int neu);

  /// No description provided for @stichwortFrageText.
  ///
  /// In de, this message translates to:
  /// **'In der Liste stehen {gesamt} Begriffe, {vorhanden} davon gibt es schon.'**
  String stichwortFrageText(int gesamt, int vorhanden);

  /// No description provided for @stichwortOrdnung.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Ordnungsbegriff in eckigen Klammern wird übersprungen; Lightroom schreibt solche nicht in die Fotos.} other{{anzahl} Ordnungsbegriffe in eckigen Klammern werden übersprungen; Lightroom schreibt solche nicht in die Fotos.}}'**
  String stichwortOrdnung(int anzahl);

  /// No description provided for @stichwortSynonyme.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Synonym wird nicht übernommen, weil Photo Vault keine Synonyme kennt.} other{{anzahl} Synonyme werden nicht übernommen, weil Photo Vault keine Synonyme kennt.}}'**
  String stichwortSynonyme(int anzahl);

  /// No description provided for @stichwortAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Anlegen'**
  String get stichwortAnlegen;

  /// No description provided for @stichwortAngelegt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Schlagwort angelegt.} other{{anzahl} Schlagwörter angelegt.}}'**
  String stichwortAngelegt(int anzahl);

  /// No description provided for @stichwortNichtsNeues.
  ///
  /// In de, this message translates to:
  /// **'Alle Begriffe der Liste gibt es schon als Schlagwort.'**
  String get stichwortNichtsNeues;

  /// No description provided for @stichwortLeer.
  ///
  /// In de, this message translates to:
  /// **'In der Datei steht keine Stichwortliste.'**
  String get stichwortLeer;

  /// No description provided for @stichwortGespeichert.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Schlagwort} other{{anzahl} Schlagwörter}} gespeichert.'**
  String stichwortGespeichert(int anzahl);

  /// No description provided for @stichwortKeine.
  ///
  /// In de, this message translates to:
  /// **'Es gibt noch keine Schlagwörter.'**
  String get stichwortKeine;

  /// No description provided for @stichwortFehler.
  ///
  /// In de, this message translates to:
  /// **'Das ging nicht: {fehler}'**
  String stichwortFehler(String fehler);

  /// No description provided for @viewerFokusZeigen.
  ///
  /// In de, this message translates to:
  /// **'Fokuspunkt zeigen'**
  String get viewerFokusZeigen;

  /// No description provided for @viewerFokusVerbergen.
  ///
  /// In de, this message translates to:
  /// **'Fokuspunkt verbergen'**
  String get viewerFokusVerbergen;

  /// No description provided for @viewerFokusQuelle.
  ///
  /// In de, this message translates to:
  /// **'Fokuspunkt laut {quelle}'**
  String viewerFokusQuelle(String quelle);

  /// No description provided for @viewerKeinFokus.
  ///
  /// In de, this message translates to:
  /// **'Die Datei enthält keinen Fokuspunkt'**
  String get viewerKeinFokus;

  /// No description provided for @viewerFokusNurOriginal.
  ///
  /// In de, this message translates to:
  /// **'Den Fokuspunkt gibt es nur für das Original, nicht für eine bearbeitete Fassung'**
  String get viewerFokusNurOriginal;

  /// No description provided for @werkzAusrichtungTitel.
  ///
  /// In de, this message translates to:
  /// **'Gedrehte Fotos finden'**
  String get werkzAusrichtungTitel;

  /// No description provided for @werkzAusrichtungText.
  ///
  /// In de, this message translates to:
  /// **'Findet Fotos, deren Inhalt quer oder auf dem Kopf steht, etwa eingescannte Papierbilder, und dreht die bestätigten.'**
  String get werkzAusrichtungText;

  /// No description provided for @ausrTitel.
  ///
  /// In de, this message translates to:
  /// **'Gedrehte Fotos finden'**
  String get ausrTitel;

  /// No description provided for @ausrText.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault erkennt die Lage an den Gesichtern: In einem aufrechten Foto liegen die Augen über dem Mund. Fotos ohne Gesicht bekommen deshalb keinen Vorschlag. Gedreht wird erst, wenn du bestätigst, und zwar wie in Entwickeln: Das Original bleibt unverändert.'**
  String get ausrText;

  /// No description provided for @ausrNurOhneGesichter.
  ///
  /// In de, this message translates to:
  /// **'Nur Fotos ohne erkannte Gesichter'**
  String get ausrNurOhneGesichter;

  /// No description provided for @ausrNurOhneGesichterText.
  ///
  /// In de, this message translates to:
  /// **'Ein gedrehtes Foto fällt beim Import durch die Gesichtserkennung. Das sind weit weniger Fotos, die Suche geht schneller.'**
  String get ausrNurOhneGesichterText;

  /// No description provided for @ausrSuchen.
  ///
  /// In de, this message translates to:
  /// **'Suchen'**
  String get ausrSuchen;

  /// No description provided for @ausrFortschritt.
  ///
  /// In de, this message translates to:
  /// **'{erledigt} von {gesamt}'**
  String ausrFortschritt(int erledigt, int gesamt);

  /// No description provided for @ausrKeine.
  ///
  /// In de, this message translates to:
  /// **'Keine gedrehten Fotos gefunden.'**
  String get ausrKeine;

  /// No description provided for @ausrGefunden.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Foto steht vermutlich verkehrt} other{{anzahl} Fotos stehen vermutlich verkehrt}}'**
  String ausrGefunden(int anzahl);

  /// No description provided for @ausrUmGrad.
  ///
  /// In de, this message translates to:
  /// **'um {grad}° im Uhrzeigersinn drehen'**
  String ausrUmGrad(int grad);

  /// No description provided for @ausrDrehen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Foto drehen} other{{anzahl} Fotos drehen}}'**
  String ausrDrehen(int anzahl);

  /// No description provided for @ausrDrehenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Fotos, die schon in Entwickeln bearbeitet wurden, sind nicht dabei; sie drehst du dort.'**
  String get ausrDrehenHinweis;

  /// No description provided for @ausrGedreht.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Foto gedreht.} other{{anzahl} Fotos gedreht.}}'**
  String ausrGedreht(int anzahl);

  /// No description provided for @ausrGedrehtMitFehlern.
  ///
  /// In de, this message translates to:
  /// **'{gedreht, plural, =1{Ein Foto gedreht} other{{gedreht} Fotos gedreht}}, {fehler, plural, =1{eins ging nicht} other{{fehler} gingen nicht}}.'**
  String ausrGedrehtMitFehlern(int gedreht, int fehler);

  /// No description provided for @ausrKeinModell.
  ///
  /// In de, this message translates to:
  /// **'Dafür braucht es die Gesichtserkennung. Lade sie unter Einstellungen → Modelle.'**
  String get ausrKeinModell;

  /// No description provided for @entwMaskeSchaerfe.
  ///
  /// In de, this message translates to:
  /// **'Weichzeichnen ← → Schärfe'**
  String get entwMaskeSchaerfe;

  /// No description provided for @zweitLeer.
  ///
  /// In de, this message translates to:
  /// **'Wähle im Hauptfenster ein Foto aus.'**
  String get zweitLeer;

  /// No description provided for @zweitfensterTitel.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault – Sichtung'**
  String get zweitfensterTitel;

  /// No description provided for @viewerZweitfensterOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Auf zweitem Bildschirm zeigen (Z)'**
  String get viewerZweitfensterOeffnen;

  /// No description provided for @viewerZweitfensterSchliessen.
  ///
  /// In de, this message translates to:
  /// **'Zweiten Bildschirm schliessen (Z)'**
  String get viewerZweitfensterSchliessen;

  /// No description provided for @kuerzelZweitfenster.
  ///
  /// In de, this message translates to:
  /// **'Zweites Fenster bzw. zweiten Bildschirm öffnen oder schliessen'**
  String get kuerzelZweitfenster;

  /// No description provided for @wanderartGipfel.
  ///
  /// In de, this message translates to:
  /// **'Gipfel'**
  String get wanderartGipfel;

  /// No description provided for @wanderartSattel.
  ///
  /// In de, this message translates to:
  /// **'Sattel'**
  String get wanderartSattel;

  /// No description provided for @wanderartAussicht.
  ///
  /// In de, this message translates to:
  /// **'Aussichtspunkt'**
  String get wanderartAussicht;

  /// No description provided for @wanderartHuette.
  ///
  /// In de, this message translates to:
  /// **'Hütte'**
  String get wanderartHuette;

  /// No description provided for @wanderartSchutzhuette.
  ///
  /// In de, this message translates to:
  /// **'Schutzhütte'**
  String get wanderartSchutzhuette;

  /// No description provided for @wanderartQuelle.
  ///
  /// In de, this message translates to:
  /// **'Quelle'**
  String get wanderartQuelle;

  /// No description provided for @wanderartWasserfall.
  ///
  /// In de, this message translates to:
  /// **'Wasserfall'**
  String get wanderartWasserfall;

  /// No description provided for @wanderartWegweiser.
  ///
  /// In de, this message translates to:
  /// **'Wegweiser'**
  String get wanderartWegweiser;

  /// No description provided for @wanderartRuine.
  ///
  /// In de, this message translates to:
  /// **'Ruine'**
  String get wanderartRuine;

  /// No description provided for @wanderpunktHier.
  ///
  /// In de, this message translates to:
  /// **'hier aufgenommen'**
  String get wanderpunktHier;

  /// No description provided for @wanderpunktEntfernt.
  ///
  /// In de, this message translates to:
  /// **'{abstand} entfernt'**
  String wanderpunktEntfernt(String abstand);

  /// No description provided for @feiertagSilvester.
  ///
  /// In de, this message translates to:
  /// **'Silvester'**
  String get feiertagSilvester;

  /// No description provided for @feiertagOstern.
  ///
  /// In de, this message translates to:
  /// **'Ostern'**
  String get feiertagOstern;

  /// No description provided for @feiertagPfingsten.
  ///
  /// In de, this message translates to:
  /// **'Pfingsten'**
  String get feiertagPfingsten;

  /// No description provided for @feiertagWeihnachten.
  ///
  /// In de, this message translates to:
  /// **'Weihnachten'**
  String get feiertagWeihnachten;

  /// No description provided for @erinnerungenFeiertag.
  ///
  /// In de, this message translates to:
  /// **'{fest} über die Jahre'**
  String erinnerungenFeiertag(String fest);

  /// No description provided for @erinnerungenFeiertagKopf.
  ///
  /// In de, this message translates to:
  /// **'{fest} {von}–{bis} · {jahre, plural, =1{1 Jahr} other{{jahre} Jahre}}'**
  String erinnerungenFeiertagKopf(
    String fest,
    String von,
    String bis,
    int jahre,
  );

  /// No description provided for @infoTagVorschlaege.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge aus ähnlichen Fotos'**
  String get infoTagVorschlaege;

  /// No description provided for @infoTagVorschlagHinweis.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Steht an einem ähnlichen Foto} other{Steht an {n} ähnlichen Fotos}}'**
  String infoTagVorschlagHinweis(int n);

  /// No description provided for @personVorDerGeburt.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Foto ist} other{{n} Fotos sind}} vor dem Geburtsjahr {jahr} datiert – Datum, Zuordnung oder Geburtsdatum prüfen.'**
  String personVorDerGeburt(int n, String jahr);

  /// No description provided for @personVorDerGeburtZeigen.
  ///
  /// In de, this message translates to:
  /// **'Zeigen'**
  String get personVorDerGeburtZeigen;

  /// No description provided for @fremdesBildSuchen.
  ///
  /// In de, this message translates to:
  /// **'Mit einem Bild suchen: Haben wir das schon?'**
  String get fremdesBildSuchen;

  /// No description provided for @fremdesBildTitel.
  ///
  /// In de, this message translates to:
  /// **'Haben wir das schon?'**
  String get fremdesBildTitel;

  /// No description provided for @fremdesBildUnlesbar.
  ///
  /// In de, this message translates to:
  /// **'Das Bild lässt sich nicht lesen.'**
  String get fremdesBildUnlesbar;

  /// No description provided for @fremdesBildGleich.
  ///
  /// In de, this message translates to:
  /// **'Ja – genau diese Datei liegt schon in der Bibliothek.'**
  String get fremdesBildGleich;

  /// No description provided for @fremdesBildFastGleich.
  ///
  /// In de, this message translates to:
  /// **'Wohl ja – dasselbe Bild liegt in anderer Größe oder Fassung in der Bibliothek.'**
  String get fremdesBildFastGleich;

  /// No description provided for @fremdesBildNicht.
  ///
  /// In de, this message translates to:
  /// **'Nein, dieses Bild ist nicht in der Bibliothek.'**
  String get fremdesBildNicht;

  /// No description provided for @fremdesBildOhneBildsuche.
  ///
  /// In de, this message translates to:
  /// **'Ohne Bildsuche lässt sich nur prüfen, ob genau diese Datei schon da ist.'**
  String get fremdesBildOhneBildsuche;

  /// No description provided for @fremdesBildNurPruefsumme.
  ///
  /// In de, this message translates to:
  /// **'Das Bild ließ sich nicht lesen. Geprüft wurde nur, ob genau diese Datei schon da ist.'**
  String get fremdesBildNurPruefsumme;

  /// No description provided for @fremdesBildGleichKopf.
  ///
  /// In de, this message translates to:
  /// **'Dieselbe Datei'**
  String get fremdesBildGleichKopf;

  /// No description provided for @fremdesBildFastGleichKopf.
  ///
  /// In de, this message translates to:
  /// **'Wohl dasselbe Bild'**
  String get fremdesBildFastGleichKopf;

  /// No description provided for @fremdesBildAehnlichKopf.
  ///
  /// In de, this message translates to:
  /// **'Ähnliche Fotos'**
  String get fremdesBildAehnlichKopf;

  /// No description provided for @albumVorschlaegeOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Passende Fotos vorschlagen'**
  String get albumVorschlaegeOeffnen;

  /// No description provided for @albumVorschlaegeTitel.
  ///
  /// In de, this message translates to:
  /// **'Passt zu „{album}“'**
  String albumVorschlaegeTitel(String album);

  /// No description provided for @albumVorschlaegeKeine.
  ///
  /// In de, this message translates to:
  /// **'Keine passenden Fotos gefunden. Vorschläge brauchen die Bildsuche und Fotos, die denen im Album ähnlich sehen.'**
  String get albumVorschlaegeKeine;

  /// No description provided for @albumVorschlaegeHinweis.
  ///
  /// In de, this message translates to:
  /// **'Fotos, die denen im Album ähnlich sehen – zuerst die aus demselben Zeitraum oder mit denselben Personen. Angehakte kommen ins Album.'**
  String get albumVorschlaegeHinweis;

  /// No description provided for @albumVorschlagZeitraum.
  ///
  /// In de, this message translates to:
  /// **'Aus dem Zeitraum des Albums'**
  String get albumVorschlagZeitraum;

  /// No description provided for @albumVorschlagPersonen.
  ///
  /// In de, this message translates to:
  /// **'Mit Personen aus dem Album'**
  String get albumVorschlagPersonen;

  /// No description provided for @albumVorschlaegeAlleWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Alle wählen'**
  String get albumVorschlaegeAlleWaehlen;

  /// No description provided for @albumVorschlaegeKeinesWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Keines wählen'**
  String get albumVorschlaegeKeinesWaehlen;

  /// No description provided for @albumVorschlaegeHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =0{Hinzufügen} =1{1 Foto hinzufügen} other{{n} Fotos hinzufügen}}'**
  String albumVorschlaegeHinzufuegen(int n);

  /// No description provided for @gesichterwahlTitel.
  ///
  /// In de, this message translates to:
  /// **'Welche Gesichter verdecken?'**
  String get gesichterwahlTitel;

  /// No description provided for @gesichterwahlAlle.
  ///
  /// In de, this message translates to:
  /// **'Alle Gesichter'**
  String get gesichterwahlAlle;

  /// No description provided for @gesichterwahlGezielt.
  ///
  /// In de, this message translates to:
  /// **'Nur bestimmte'**
  String get gesichterwahlGezielt;

  /// No description provided for @gesichterwahlKennzeichen.
  ///
  /// In de, this message translates to:
  /// **'Kennzeichen werden immer verdeckt.'**
  String get gesichterwahlKennzeichen;

  /// No description provided for @gesichterwahlUnbenannte.
  ///
  /// In de, this message translates to:
  /// **'Gesichter ohne Namen (etwa Fremde im Hintergrund)'**
  String get gesichterwahlUnbenannte;

  /// No description provided for @gesichterwahlKinderUnter.
  ///
  /// In de, this message translates to:
  /// **'Kinder unter'**
  String get gesichterwahlKinderUnter;

  /// No description provided for @gesichterwahlJahre.
  ///
  /// In de, this message translates to:
  /// **'{n} Jahren'**
  String gesichterwahlJahre(int n);

  /// No description provided for @gesichterwahlKinderHinweis.
  ///
  /// In de, this message translates to:
  /// **'Nach dem Geburtsdatum der Person und dem Aufnahmedatum; ohne Geburtsdatum bleibt das Gesicht sichtbar.'**
  String get gesichterwahlKinderHinweis;

  /// No description provided for @gesichterwahlPersonen.
  ///
  /// In de, this message translates to:
  /// **'Diese Personen:'**
  String get gesichterwahlPersonen;

  /// No description provided for @gesichterwahlWeiter.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get gesichterwahlWeiter;

  /// No description provided for @kalenderTitel.
  ///
  /// In de, this message translates to:
  /// **'Fotokalender (PDF)'**
  String get kalenderTitel;

  /// No description provided for @kalenderText.
  ///
  /// In de, this message translates to:
  /// **'Zwölf Monate mit je einem Foto, im Kalendarium Geburtstage, Hochzeits- und Gedenktage'**
  String get kalenderText;

  /// No description provided for @kalenderDateiname.
  ///
  /// In de, this message translates to:
  /// **'Fotokalender {jahr}'**
  String kalenderDateiname(int jahr);

  /// No description provided for @kalenderWirdErstellt.
  ///
  /// In de, this message translates to:
  /// **'Fotokalender wird erstellt …'**
  String get kalenderWirdErstellt;

  /// No description provided for @kalenderFertig.
  ///
  /// In de, this message translates to:
  /// **'Fotokalender gespeichert: {datei}'**
  String kalenderFertig(String datei);

  /// No description provided for @kalenderGeburtstag.
  ///
  /// In de, this message translates to:
  /// **'{name} ({jahre})'**
  String kalenderGeburtstag(String name, int jahre);

  /// No description provided for @kalenderGeburtstagVerstorben.
  ///
  /// In de, this message translates to:
  /// **'{name} † ({jahre})'**
  String kalenderGeburtstagVerstorben(String name, int jahre);

  /// No description provided for @kalenderTodestag.
  ///
  /// In de, this message translates to:
  /// **'† {name} – {jahre} J.'**
  String kalenderTodestag(String name, int jahre);

  /// No description provided for @kalenderHochzeitstag.
  ///
  /// In de, this message translates to:
  /// **'∞ {name} ({jahre})'**
  String kalenderHochzeitstag(String name, int jahre);

  /// No description provided for @kalenderErklaerung.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Foto für alle Monate.} other{{anzahl} Fotos; jedes kommt möglichst in den Monat, in dem es aufgenommen ist.}}'**
  String kalenderErklaerung(int anzahl);

  /// No description provided for @kalenderJahr.
  ///
  /// In de, this message translates to:
  /// **'Jahr'**
  String get kalenderJahr;

  /// No description provided for @kalenderDeckblatt.
  ///
  /// In de, this message translates to:
  /// **'Titel des Deckblatts (leer: ohne Deckblatt)'**
  String get kalenderDeckblatt;

  /// No description provided for @kalenderErstellen.
  ///
  /// In de, this message translates to:
  /// **'Erstellen'**
  String get kalenderErstellen;

  /// No description provided for @damalsTitel.
  ///
  /// In de, this message translates to:
  /// **'Damals und heute'**
  String get damalsTitel;

  /// No description provided for @damalsAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Ein Foto von hier aus einem anderen Jahr} other{{n} Fotos von hier aus anderen Jahren}}'**
  String damalsAnzahl(int n);

  /// No description provided for @damalsHinweis.
  ///
  /// In de, this message translates to:
  /// **'Fotos vom selben Ort, mindestens fünf Jahre auseinander – die mit dem ähnlichsten Blick zuerst. Wähle eins, um beide nebeneinander zu sehen.'**
  String get damalsHinweis;

  /// No description provided for @damalsFrueher.
  ///
  /// In de, this message translates to:
  /// **'{jahr} · {jahre} Jahre früher'**
  String damalsFrueher(int jahr, int jahre);

  /// No description provided for @damalsSpaeter.
  ///
  /// In de, this message translates to:
  /// **'{jahr} · {jahre} Jahre später'**
  String damalsSpaeter(int jahr, int jahre);

  /// No description provided for @lebenslaufTaufe.
  ///
  /// In de, this message translates to:
  /// **'Taufe'**
  String get lebenslaufTaufe;

  /// No description provided for @lebenslaufEinschulung.
  ///
  /// In de, this message translates to:
  /// **'Einschulung'**
  String get lebenslaufEinschulung;

  /// No description provided for @lebenslaufVorschlaege.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge aus den Fotos'**
  String get lebenslaufVorschlaege;

  /// No description provided for @lebenslaufVorschlaegeHinweis.
  ///
  /// In de, this message translates to:
  /// **'Erkannt am Bildinhalt, am Alter und daran, wer auf den Fotos ist. Nichts wird ohne dich eingetragen.'**
  String get lebenslaufVorschlaegeHinweis;

  /// No description provided for @lebenslaufVorschlag.
  ///
  /// In de, this message translates to:
  /// **'{ereignis} am {datum}?'**
  String lebenslaufVorschlag(String ereignis, String datum);

  /// No description provided for @lebenslaufVorschlagEintragen.
  ///
  /// In de, this message translates to:
  /// **'Eintragen'**
  String get lebenslaufVorschlagEintragen;

  /// No description provided for @lebenslaufVorschlagVerwerfen.
  ///
  /// In de, this message translates to:
  /// **'Nein'**
  String get lebenslaufVorschlagVerwerfen;

  /// No description provided for @sprachnotizAnhaengen.
  ///
  /// In de, this message translates to:
  /// **'Sprachnotiz anhängen …'**
  String get sprachnotizAnhaengen;

  /// No description provided for @sprachnotizWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Aufnahme wählen (etwa ein Diktat vom Telefon)'**
  String get sprachnotizWaehlen;

  /// No description provided for @sprachnotizLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Wird abgeschrieben …'**
  String get sprachnotizLaeuft;

  /// No description provided for @sprachnotizEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Gesprochenes entfernen'**
  String get sprachnotizEntfernen;

  /// No description provided for @sprachnotizModellFehlt.
  ///
  /// In de, this message translates to:
  /// **'Für Sprachnotizen fehlt das Modell zur Spracherkennung. Es lässt sich unter Einstellungen → KI-Modelle laden.'**
  String get sprachnotizModellFehlt;

  /// No description provided for @sprachnotizNichtsGehoert.
  ///
  /// In de, this message translates to:
  /// **'In der Aufnahme war keine Sprache zu hören.'**
  String get sprachnotizNichtsGehoert;

  /// No description provided for @sprachnotizFertig.
  ///
  /// In de, this message translates to:
  /// **'Sprachnotiz angehängt – sie ist jetzt durchsuchbar.'**
  String get sprachnotizFertig;

  /// No description provided for @sprachnotizGekuerzt.
  ///
  /// In de, this message translates to:
  /// **'Sprachnotiz angehängt. Abgeschrieben sind nur die ersten {minuten} Minuten der Aufnahme.'**
  String sprachnotizGekuerzt(int minuten);

  /// No description provided for @sprachnotizFehler.
  ///
  /// In de, this message translates to:
  /// **'Sprachnotiz fehlgeschlagen: {fehler}'**
  String sprachnotizFehler(String fehler);

  /// No description provided for @gpxAusBibliothek.
  ///
  /// In de, this message translates to:
  /// **'Aufgezeichnete Spur wählen …'**
  String get gpxAusBibliothek;

  /// No description provided for @gpxKeineSpuren.
  ///
  /// In de, this message translates to:
  /// **'In der Bibliothek liegt noch keine Spur mit Zeitstempeln. Zeichne in der Handy-App unter „Strecke aufzeichnen“ eine auf, oder lies eine GPX-Datei ein.'**
  String get gpxKeineSpuren;

  /// No description provided for @unpassendOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Gesichter prüfen – unpassende zuerst'**
  String get unpassendOeffnen;

  /// No description provided for @unpassendTitel.
  ///
  /// In de, this message translates to:
  /// **'Gesichter von {name} prüfen'**
  String unpassendTitel(String name);

  /// No description provided for @unpassendHinweis.
  ///
  /// In de, this message translates to:
  /// **'Vorn stehen die Gesichter, die am wenigsten zu den übrigen von {name} passen; die Zahl ist ihre Ähnlichkeit. Wähle aus, was nicht {name} ist, und löse es. Ein Doppelklick zeigt das Foto, der Stern eine automatische Zuordnung.'**
  String unpassendHinweis(String name);

  /// No description provided for @unpassendLoesen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Nichts ausgewählt} =1{Ein Gesicht von {name} lösen} other{{anzahl} Gesichter von {name} lösen}}'**
  String unpassendLoesen(int anzahl, String name);

  /// No description provided for @unpassendGeloest.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Ein Gesicht ist wieder unbenannt.} other{{anzahl} Gesichter sind wieder unbenannt.}}'**
  String unpassendGeloest(int anzahl);

  /// No description provided for @unpassendKeine.
  ///
  /// In de, this message translates to:
  /// **'{name} hat noch keine Gesichter mit Erkennungsdaten.'**
  String unpassendKeine(String name);
}

class _AppTexteDelegate extends LocalizationsDelegate<AppTexte> {
  const _AppTexteDelegate();

  @override
  Future<AppTexte> load(Locale locale) {
    return SynchronousFuture<AppTexte>(lookupAppTexte(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppTexteDelegate old) => false;
}

AppTexte lookupAppTexte(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppTexteDe();
    case 'en':
      return AppTexteEn();
  }

  throw FlutterError(
    'AppTexte.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
