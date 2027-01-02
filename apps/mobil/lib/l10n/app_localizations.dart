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

  /// No description provided for @appTitel.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault'**
  String get appTitel;

  /// No description provided for @abbrechen.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get abbrechen;

  /// No description provided for @weiter.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get weiter;

  /// No description provided for @kopieren.
  ///
  /// In de, this message translates to:
  /// **'Kopieren'**
  String get kopieren;

  /// No description provided for @navZeitleiste.
  ///
  /// In de, this message translates to:
  /// **'Fotos'**
  String get navZeitleiste;

  /// No description provided for @navSuche.
  ///
  /// In de, this message translates to:
  /// **'Suche'**
  String get navSuche;

  /// No description provided for @navAlben.
  ///
  /// In de, this message translates to:
  /// **'Alben'**
  String get navAlben;

  /// No description provided for @navPersonen.
  ///
  /// In de, this message translates to:
  /// **'Personen'**
  String get navPersonen;

  /// No description provided for @navKarte.
  ///
  /// In de, this message translates to:
  /// **'Karte'**
  String get navKarte;

  /// No description provided for @navBibliothek.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek'**
  String get navBibliothek;

  /// No description provided for @bibFavoriten.
  ///
  /// In de, this message translates to:
  /// **'Favoriten'**
  String get bibFavoriten;

  /// No description provided for @bibPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb'**
  String get bibPapierkorb;

  /// No description provided for @bibAlle.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get bibAlle;

  /// No description provided for @bibArchiv.
  ///
  /// In de, this message translates to:
  /// **'Archiv'**
  String get bibArchiv;

  /// No description provided for @bibArchivLeer.
  ///
  /// In de, this message translates to:
  /// **'Im Archiv liegt nichts.'**
  String get bibArchivLeer;

  /// No description provided for @bibFavoritenLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Favoriten.'**
  String get bibFavoritenLeer;

  /// No description provided for @bibPapierkorbLeer.
  ///
  /// In de, this message translates to:
  /// **'Der Papierkorb ist leer.'**
  String get bibPapierkorbLeer;

  /// No description provided for @bibPapierkorbLeeren.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb leeren'**
  String get bibPapierkorbLeeren;

  /// No description provided for @bibEndgueltig.
  ///
  /// In de, this message translates to:
  /// **'Endgültig löschen'**
  String get bibEndgueltig;

  /// No description provided for @bibEndgueltigTitel.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Die Aufnahme endgültig löschen?} other{{n} Aufnahmen endgültig löschen?}}'**
  String bibEndgueltigTitel(int n);

  /// No description provided for @bibEndgueltigText.
  ///
  /// In de, this message translates to:
  /// **'Das lässt sich nicht rückgängig machen und gilt auf allen Geräten.'**
  String get bibEndgueltigText;

  /// No description provided for @bibEndgueltigServerZuAlt.
  ///
  /// In de, this message translates to:
  /// **'Der Server kann noch nicht endgültig löschen. Bitte erst den Server aktualisieren.'**
  String get bibEndgueltigServerZuAlt;

  /// No description provided for @bibEndgueltigFehler.
  ///
  /// In de, this message translates to:
  /// **'Endgültig löschen hat nicht geklappt.'**
  String get bibEndgueltigFehler;

  /// No description provided for @bibPapierkorbHinweis.
  ///
  /// In de, this message translates to:
  /// **'Lange drücken wählt aus – dann zurückholen oder endgültig löschen.'**
  String get bibPapierkorbHinweis;

  /// No description provided for @zeitleisteLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Aufnahmen. Was auf den Server kommt, erscheint hier.'**
  String get zeitleisteLeer;

  /// No description provided for @albenLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Alben.'**
  String get albenLeer;

  /// No description provided for @personenLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine benannten Personen. Ein Gesicht benennst du unter „Ohne Namen“ oder im Betrachter mit „Gesichter zeigen“.'**
  String get personenLeer;

  /// No description provided for @karteLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Aufnahmen mit Ort.'**
  String get karteLeer;

  /// No description provided for @karteNurUeberServer.
  ///
  /// In de, this message translates to:
  /// **'Die Karte kommt über den Server. Er liefert gerade keine Kacheln.'**
  String get karteNurUeberServer;

  /// No description provided for @karteFotos.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme} other{{n} Aufnahmen}}'**
  String karteFotos(int n);

  /// No description provided for @abgemeldetHinweis.
  ///
  /// In de, this message translates to:
  /// **'Dieses Gerät ist beim Server abgemeldet. Unter „Konto“ abmelden und neu verbinden.'**
  String get abgemeldetHinweis;

  /// No description provided for @offline.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Server nicht erreichbar – 1 Änderung wartet} other{Server nicht erreichbar – {n} Änderungen warten}}'**
  String offline(int n);

  /// No description provided for @sucheInhalt.
  ///
  /// In de, this message translates to:
  /// **'Bildinhalt'**
  String get sucheInhalt;

  /// No description provided for @sucheText.
  ///
  /// In de, this message translates to:
  /// **'Text'**
  String get sucheText;

  /// No description provided for @sucheHinweisInhalt.
  ///
  /// In de, this message translates to:
  /// **'z. B. Strand bei Sonnenuntergang, Sommer 2019, 4 Sterne'**
  String get sucheHinweisInhalt;

  /// No description provided for @sucheHinweisText.
  ///
  /// In de, this message translates to:
  /// **'Schlagwort, Ort, Person, Beschreibung, Dateiname …'**
  String get sucheHinweisText;

  /// No description provided for @angabenSchlagwortUmbenennen.
  ///
  /// In de, this message translates to:
  /// **'Schlagwort umbenennen'**
  String get angabenSchlagwortUmbenennen;

  /// No description provided for @angabenSchlagwortUmbenennenFeld.
  ///
  /// In de, this message translates to:
  /// **'Neuer Name – gilt für alle Fotos mit diesem Schlagwort'**
  String get angabenSchlagwortUmbenennenFeld;

  /// No description provided for @angabenSchlagwortVorhanden.
  ///
  /// In de, this message translates to:
  /// **'Ein Schlagwort „{name}“ gibt es schon.'**
  String angabenSchlagwortVorhanden(String name);

  /// No description provided for @schlagwortHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Schlagwort hinzufügen'**
  String get schlagwortHinzufuegen;

  /// No description provided for @schlagwortFeld.
  ///
  /// In de, this message translates to:
  /// **'Schlagwort'**
  String get schlagwortFeld;

  /// No description provided for @schlagwortAnheften.
  ///
  /// In de, this message translates to:
  /// **'Hinzufügen'**
  String get schlagwortAnheften;

  /// No description provided for @schlagwortEntfernen.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ entfernen'**
  String schlagwortEntfernen(String name);

  /// No description provided for @schlagwoerterTitel.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Schlagwörter von 1 Aufnahme} other{Schlagwörter von {n} Aufnahmen}}'**
  String schlagwoerterTitel(int n);

  /// No description provided for @schlagwoerterKeine.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Schlagwörter.'**
  String get schlagwoerterKeine;

  /// No description provided for @farbeTitel.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Farbmarke für 1 Aufnahme} other{Farbmarke für {n} Aufnahmen}}'**
  String farbeTitel(int n);

  /// No description provided for @farbeKeine.
  ///
  /// In de, this message translates to:
  /// **'Keine Farbe'**
  String get farbeKeine;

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

  /// No description provided for @farbeViolett.
  ///
  /// In de, this message translates to:
  /// **'Violett'**
  String get farbeViolett;

  /// No description provided for @angabenUmbenennen.
  ///
  /// In de, this message translates to:
  /// **'Umbenennen'**
  String get angabenUmbenennen;

  /// No description provided for @sucheKeinModell.
  ///
  /// In de, this message translates to:
  /// **'Der Server kann nicht nach Bildinhalt suchen (kein Modell). Gezeigt wird die Suche im Text.'**
  String get sucheKeinModell;

  /// No description provided for @sucheInhaltOhneServer.
  ///
  /// In de, this message translates to:
  /// **'Die Suche nach Bildinhalt braucht den Server, und der ist gerade nicht zu erreichen. Gezeigt wird die Suche im Text.'**
  String get sucheInhaltOhneServer;

  /// No description provided for @sucheFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Suche hat nicht geklappt.'**
  String get sucheFehler;

  /// No description provided for @sucheNichts.
  ///
  /// In de, this message translates to:
  /// **'Nichts gefunden.'**
  String get sucheNichts;

  /// No description provided for @sucheSatzGelesen.
  ///
  /// In de, this message translates to:
  /// **'Als Filter gelesen:'**
  String get sucheSatzGelesen;

  /// No description provided for @sucheSatzWoertlich.
  ///
  /// In de, this message translates to:
  /// **'Wörtlich suchen'**
  String get sucheSatzWoertlich;

  /// No description provided for @betrachterFavorit.
  ///
  /// In de, this message translates to:
  /// **'Favorit'**
  String get betrachterFavorit;

  /// No description provided for @betrachterTeilen.
  ///
  /// In de, this message translates to:
  /// **'Teilen'**
  String get betrachterTeilen;

  /// No description provided for @betrachterAngaben.
  ///
  /// In de, this message translates to:
  /// **'Angaben'**
  String get betrachterAngaben;

  /// No description provided for @betrachterPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'In den Papierkorb'**
  String get betrachterPapierkorb;

  /// No description provided for @betrachterPapierkorbTitel.
  ///
  /// In de, this message translates to:
  /// **'In den Papierkorb legen?'**
  String get betrachterPapierkorbTitel;

  /// No description provided for @betrachterPapierkorbText.
  ///
  /// In de, this message translates to:
  /// **'Die Aufnahme verschwindet überall – auch am Rechner. Aus dem Papierkorb lässt sie sich am Rechner zurückholen.'**
  String get betrachterPapierkorbText;

  /// No description provided for @betrachterLaedtOriginal.
  ///
  /// In de, this message translates to:
  /// **'Das Original wird geladen …'**
  String get betrachterLaedtOriginal;

  /// No description provided for @betrachterNichtGeladen.
  ///
  /// In de, this message translates to:
  /// **'Konnte nicht geladen werden – ist der Server erreichbar?'**
  String get betrachterNichtGeladen;

  /// No description provided for @betrachterWirdUmgewandelt.
  ///
  /// In de, this message translates to:
  /// **'Das Video wird für dieses Gerät umgewandelt …'**
  String get betrachterWirdUmgewandelt;

  /// No description provided for @betrachterLiveAbspielen.
  ///
  /// In de, this message translates to:
  /// **'Live Photo abspielen'**
  String get betrachterLiveAbspielen;

  /// No description provided for @betrachterBeschreibungKi.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung der Bilderkennung'**
  String get betrachterBeschreibungKi;

  /// No description provided for @kontoTitel.
  ///
  /// In de, this message translates to:
  /// **'Konto'**
  String get kontoTitel;

  /// No description provided for @kontoKontoGeraet.
  ///
  /// In de, this message translates to:
  /// **'Konto {konto} · Gerät {geraet}'**
  String kontoKontoGeraet(String konto, String geraet);

  /// No description provided for @kontoVerbindet.
  ///
  /// In de, this message translates to:
  /// **'Verbindet …'**
  String get kontoVerbindet;

  /// No description provided for @kontoAbgeglichen.
  ///
  /// In de, this message translates to:
  /// **'Abgeglichen'**
  String get kontoAbgeglichen;

  /// No description provided for @kontoImHeimnetz.
  ///
  /// In de, this message translates to:
  /// **'Über das Heimnetz verbunden'**
  String get kontoImHeimnetz;

  /// No description provided for @kontoVonAussen.
  ///
  /// In de, this message translates to:
  /// **'Von außen verbunden'**
  String get kontoVonAussen;

  /// No description provided for @serverSicherungStand.
  ///
  /// In de, this message translates to:
  /// **'Sicherung des Servers: zuletzt {wann}'**
  String serverSicherungStand(String wann);

  /// No description provided for @serverSicherungWarnung.
  ///
  /// In de, this message translates to:
  /// **'Die Sicherung des Servers braucht Aufmerksamkeit – am Rechner unter Einstellungen → Server.'**
  String get serverSicherungWarnung;

  /// No description provided for @serverSicherungOffen.
  ///
  /// In de, this message translates to:
  /// **'Die Sicherung des Servers ist noch nicht eingerichtet – am Rechner unter Einstellungen → Server.'**
  String get serverSicherungOffen;

  /// No description provided for @speicherStand.
  ///
  /// In de, this message translates to:
  /// **'Speicher auf dem Server: {frei} frei von {gesamt}'**
  String speicherStand(String frei, String gesamt);

  /// No description provided for @speicherKnapp.
  ///
  /// In de, this message translates to:
  /// **'Der Speicher des Servers wird knapp: noch {frei} frei.'**
  String speicherKnapp(String frei);

  /// No description provided for @speicherVoll.
  ///
  /// In de, this message translates to:
  /// **'Der Speicher des Servers ist voll. Neue Fotos nimmt er erst wieder an, wenn Platz frei ist.'**
  String get speicherVoll;

  /// No description provided for @kontingentStand.
  ///
  /// In de, this message translates to:
  /// **'Dein Konto: {belegt} von {grenze} belegt'**
  String kontingentStand(String belegt, String grenze);

  /// No description provided for @kontingentKnapp.
  ///
  /// In de, this message translates to:
  /// **'Dein Konto ist fast voll: {belegt} von {grenze} belegt.'**
  String kontingentKnapp(String belegt, String grenze);

  /// No description provided for @kontingentVoll.
  ///
  /// In de, this message translates to:
  /// **'Dein Konto hat seine Speichergrenze erreicht ({grenze}). Neue Fotos nimmt der Server erst wieder an, wenn Platz frei ist.'**
  String kontingentVoll(String grenze);

  /// No description provided for @kontoSendet.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Änderung geht zum Server} other{{n} Änderungen gehen zum Server}}'**
  String kontoSendet(int n);

  /// No description provided for @kontoAbmelden.
  ///
  /// In de, this message translates to:
  /// **'Abmelden'**
  String get kontoAbmelden;

  /// No description provided for @kontoAbmeldenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Löscht die Kopie auf diesem Gerät; auf dem Server bleibt alles.'**
  String get kontoAbmeldenHinweis;

  /// No description provided for @kontoAbmeldenTitel.
  ///
  /// In de, this message translates to:
  /// **'Abmelden?'**
  String get kontoAbmeldenTitel;

  /// No description provided for @kontoAbmeldenText.
  ///
  /// In de, this message translates to:
  /// **'Das Gerät meldet sich beim Server ab und löscht seine Kopie der Bibliothek samt aller geladenen Bilder. Noch wartende Änderungen und gespeicherte Konflikte gehen verloren. Was die Sicherung schon erledigt hat und wie sie eingestellt ist, merkt sich das Gerät für eine neue Anmeldung bei demselben Konto.'**
  String get kontoAbmeldenText;

  /// No description provided for @geraetVorgabe.
  ///
  /// In de, this message translates to:
  /// **'Telefon'**
  String get geraetVorgabe;

  /// No description provided for @geraetVorgabeTablet.
  ///
  /// In de, this message translates to:
  /// **'Tablet'**
  String get geraetVorgabeTablet;

  /// No description provided for @anmeldenTitel.
  ///
  /// In de, this message translates to:
  /// **'Mit Server verbinden'**
  String get anmeldenTitel;

  /// No description provided for @anmeldenErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Die App zeigt die Bibliothek deines Photo-Vault-Servers – mit Zeitleiste, Suche, Alben, Personen und Karte, auch ohne Verbindung.'**
  String get anmeldenErklaerung;

  /// No description provided for @anmeldenAdresse.
  ///
  /// In de, this message translates to:
  /// **'Adresse des Servers'**
  String get anmeldenAdresse;

  /// No description provided for @anmeldenAdresseHinweis.
  ///
  /// In de, this message translates to:
  /// **'z. B. fotos.example.de'**
  String get anmeldenAdresseHinweis;

  /// No description provided for @anmeldenName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get anmeldenName;

  /// No description provided for @anmeldenPasswort.
  ///
  /// In de, this message translates to:
  /// **'Passwort'**
  String get anmeldenPasswort;

  /// No description provided for @anmeldenGeraet.
  ///
  /// In de, this message translates to:
  /// **'Name dieses Geräts'**
  String get anmeldenGeraet;

  /// No description provided for @anmeldenAnmelden.
  ///
  /// In de, this message translates to:
  /// **'Anmelden'**
  String get anmeldenAnmelden;

  /// No description provided for @anmeldenNichtErreichbar.
  ///
  /// In de, this message translates to:
  /// **'Unter dieser Adresse antwortet kein Server.'**
  String get anmeldenNichtErreichbar;

  /// No description provided for @anmeldenKeinServer.
  ///
  /// In de, this message translates to:
  /// **'Dort antwortet kein Photo-Vault-Server in passender Fassung.'**
  String get anmeldenKeinServer;

  /// No description provided for @anmeldenNurHttps.
  ///
  /// In de, this message translates to:
  /// **'Ohne Verschlüsselung (http://) nur im eigenen Netz – für eine Adresse im Internet bitte https:// verwenden.'**
  String get anmeldenNurHttps;

  /// No description provided for @anmeldenFalsch.
  ///
  /// In de, this message translates to:
  /// **'Name, Passwort oder Code stimmt nicht.'**
  String get anmeldenFalsch;

  /// No description provided for @anmeldenGebremst.
  ///
  /// In de, this message translates to:
  /// **'Zu viele Fehlversuche – bitte in {sekunden} Sekunden erneut versuchen.'**
  String anmeldenGebremst(int sekunden);

  /// No description provided for @anmeldenCodeTitel.
  ///
  /// In de, this message translates to:
  /// **'Code aus der Authenticator-App'**
  String get anmeldenCodeTitel;

  /// No description provided for @anmeldenCodeHinweis.
  ///
  /// In de, this message translates to:
  /// **'Sechs Ziffern – oder einer der Wiederherstellungscodes.'**
  String get anmeldenCodeHinweis;

  /// No description provided for @anmeldenBestaetigen.
  ///
  /// In de, this message translates to:
  /// **'Bestätigen'**
  String get anmeldenBestaetigen;

  /// No description provided for @anmeldenTotpTitel.
  ///
  /// In de, this message translates to:
  /// **'Zwei-Faktor-Anmeldung einrichten'**
  String get anmeldenTotpTitel;

  /// No description provided for @anmeldenTotpText.
  ///
  /// In de, this message translates to:
  /// **'Das Geheimnis in die Authenticator-App übernehmen – mit dem Knopf oder abgetippt – und dann den ersten Code eingeben.'**
  String get anmeldenTotpText;

  /// No description provided for @anmeldenTotpOeffnen.
  ///
  /// In de, this message translates to:
  /// **'In der Authenticator-App öffnen'**
  String get anmeldenTotpOeffnen;

  /// No description provided for @anmeldenCodesTitel.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellungscodes'**
  String get anmeldenCodesTitel;

  /// No description provided for @anmeldenCodesText.
  ///
  /// In de, this message translates to:
  /// **'Jeder Code gilt einmal, wenn das Gerät mit der Authenticator-App fehlt. Jetzt sicher aufbewahren – sie werden nicht noch einmal gezeigt.'**
  String get anmeldenCodesText;

  /// No description provided for @anmeldenLaedt.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek kommt vom Server …'**
  String get anmeldenLaedt;

  /// No description provided for @anmeldenLaedtMb.
  ///
  /// In de, this message translates to:
  /// **'{mb} MB empfangen'**
  String anmeldenLaedtMb(int mb);

  /// No description provided for @anmeldenLaedtMbVon.
  ///
  /// In de, this message translates to:
  /// **'{mb} von {gesamt} MB'**
  String anmeldenLaedtMbVon(int mb, int gesamt);

  /// No description provided for @anmeldenNeuerVersuch.
  ///
  /// In de, this message translates to:
  /// **'Verbindung abgerissen – neuer Versuch ({versuch} von {von})'**
  String anmeldenNeuerVersuch(int versuch, int von);

  /// No description provided for @fehlerTechnisch.
  ///
  /// In de, this message translates to:
  /// **'Technischer Grund: {grund}'**
  String fehlerTechnisch(String grund);

  /// No description provided for @anmeldenErstesTitel.
  ///
  /// In de, this message translates to:
  /// **'Erstes Konto anlegen'**
  String get anmeldenErstesTitel;

  /// No description provided for @anmeldenErstesText.
  ///
  /// In de, this message translates to:
  /// **'Dieser Server hat noch kein Konto. Mit dem Namen „{name}“ und dem Passwort von eben wird das erste angelegt. Es wird Verwalter und kann später weitere Konten anlegen.'**
  String anmeldenErstesText(String name);

  /// No description provided for @anmeldenErstesTextOffen.
  ///
  /// In de, this message translates to:
  /// **'Hat der Server noch kein Konto, wird mit dem Namen „{name}“ und dem Passwort von eben das erste angelegt. Es wird Verwalter und kann später weitere Konten anlegen. Das erste Konto lässt sich nur aus dem Heimnetz anlegen.'**
  String anmeldenErstesTextOffen(String name);

  /// No description provided for @anmeldenNeuerServer.
  ///
  /// In de, this message translates to:
  /// **'Neuer Server? Erstes Konto anlegen'**
  String get anmeldenNeuerServer;

  /// No description provided for @anmeldenPasswortWiederholen.
  ///
  /// In de, this message translates to:
  /// **'Passwort wiederholen'**
  String get anmeldenPasswortWiederholen;

  /// No description provided for @anmeldenErstesAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Konto anlegen und anmelden'**
  String get anmeldenErstesAnlegen;

  /// No description provided for @anmeldenPasswortUngleich.
  ///
  /// In de, this message translates to:
  /// **'Die beiden Passwörter stimmen nicht überein.'**
  String get anmeldenPasswortUngleich;

  /// No description provided for @anmeldenPasswortZuKurz.
  ///
  /// In de, this message translates to:
  /// **'Das Passwort braucht mindestens {n} Zeichen.'**
  String anmeldenPasswortZuKurz(int n);

  /// No description provided for @anmeldenNameUngueltig.
  ///
  /// In de, this message translates to:
  /// **'Der Name braucht 2 bis 40 Buchstaben, Ziffern, Punkt, Strich oder Unterstrich.'**
  String get anmeldenNameUngueltig;

  /// No description provided for @anmeldenErstesNurHeimnetz.
  ///
  /// In de, this message translates to:
  /// **'Das erste Konto lässt sich nur aus dem Heimnetz anlegen, nicht über den Zugang von außen.'**
  String get anmeldenErstesNurHeimnetz;

  /// No description provided for @anmeldenSchonEingerichtet.
  ///
  /// In de, this message translates to:
  /// **'Der Server hat inzwischen ein Konto. Bitte damit anmelden.'**
  String get anmeldenSchonEingerichtet;

  /// No description provided for @anmeldenZurueck.
  ///
  /// In de, this message translates to:
  /// **'Zurück zur Anmeldung'**
  String get anmeldenZurueck;

  /// No description provided for @fehlerAllgemein.
  ///
  /// In de, this message translates to:
  /// **'Hat nicht geklappt.'**
  String get fehlerAllgemein;

  /// No description provided for @fehlerOhneServer.
  ///
  /// In de, this message translates to:
  /// **'Der Server ist gerade nicht zu erreichen.'**
  String get fehlerOhneServer;

  /// No description provided for @fehlerServerOhnePlatz.
  ///
  /// In de, this message translates to:
  /// **'Auf dem Server ist zu wenig Platz frei, um die Bibliothek für dieses Gerät zu kopieren. Bitte dort Platz schaffen und es erneut versuchen.'**
  String get fehlerServerOhnePlatz;

  /// No description provided for @speichern.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get speichern;

  /// No description provided for @entfernen.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get entfernen;

  /// No description provided for @kontenVerwalten.
  ///
  /// In de, this message translates to:
  /// **'Konten verwalten'**
  String get kontenVerwalten;

  /// No description provided for @kontenVerwaltenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Konten für die Familie anlegen, Passwörter neu setzen'**
  String get kontenVerwaltenHinweis;

  /// No description provided for @kontenTitel.
  ///
  /// In de, this message translates to:
  /// **'Konten auf dem Server'**
  String get kontenTitel;

  /// No description provided for @kontoAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Konto anlegen'**
  String get kontoAnlegen;

  /// No description provided for @kontoVerwalter.
  ///
  /// In de, this message translates to:
  /// **'Verwalter'**
  String get kontoVerwalter;

  /// No description provided for @kontoAlsVerwalter.
  ///
  /// In de, this message translates to:
  /// **'Darf ebenfalls Konten verwalten'**
  String get kontoAlsVerwalter;

  /// No description provided for @kontoGeraete.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =0{kein Gerät} =1{1 Gerät} other{{n} Geräte}}'**
  String kontoGeraete(int n);

  /// No description provided for @kontoBelegt.
  ///
  /// In de, this message translates to:
  /// **'{groesse} belegt'**
  String kontoBelegt(String groesse);

  /// No description provided for @kontoBelegtVon.
  ///
  /// In de, this message translates to:
  /// **'{belegt} von {grenze} belegt'**
  String kontoBelegtVon(String belegt, String grenze);

  /// No description provided for @kontoMitTotp.
  ///
  /// In de, this message translates to:
  /// **'mit TOTP'**
  String get kontoMitTotp;

  /// No description provided for @kontoOhneTotp.
  ///
  /// In de, this message translates to:
  /// **'ohne TOTP'**
  String get kontoOhneTotp;

  /// No description provided for @kontoGesperrt.
  ///
  /// In de, this message translates to:
  /// **'gesperrt nach Fehlversuchen'**
  String get kontoGesperrt;

  /// No description provided for @kontoDu.
  ///
  /// In de, this message translates to:
  /// **'dein Konto'**
  String get kontoDu;

  /// No description provided for @kontoPasswortSetzen.
  ///
  /// In de, this message translates to:
  /// **'Passwort neu setzen'**
  String get kontoPasswortSetzen;

  /// No description provided for @kontoPasswortSetzenText.
  ///
  /// In de, this message translates to:
  /// **'Alle Geräte von „{name}“ werden dabei abgemeldet.'**
  String kontoPasswortSetzenText(String name);

  /// No description provided for @kontoTotpZuruecksetzen.
  ///
  /// In de, this message translates to:
  /// **'TOTP zurücksetzen'**
  String get kontoTotpZuruecksetzen;

  /// No description provided for @kontoTotpZurueckgesetzt.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ richtet TOTP bei der nächsten Anmeldung neu ein.'**
  String kontoTotpZurueckgesetzt(String name);

  /// No description provided for @kontoEntsperren.
  ///
  /// In de, this message translates to:
  /// **'Entsperren'**
  String get kontoEntsperren;

  /// No description provided for @kontoEntfernenTitel.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ entfernen?'**
  String kontoEntfernenTitel(String name);

  /// No description provided for @kontoEntfernenText.
  ///
  /// In de, this message translates to:
  /// **'Das Konto und seine Geräte werden entfernt. Die Bibliothek mit allen Fotos bleibt auf dem Server liegen: Sie wird beiseitegelegt, nicht gelöscht, und lässt sich nur dort von Hand löschen.'**
  String get kontoEntfernenText;

  /// No description provided for @kontoErledigt.
  ///
  /// In de, this message translates to:
  /// **'Erledigt.'**
  String get kontoErledigt;

  /// No description provided for @sicherungTitel.
  ///
  /// In de, this message translates to:
  /// **'Kamerarolle sichern'**
  String get sicherungTitel;

  /// No description provided for @sicherungAn.
  ///
  /// In de, this message translates to:
  /// **'Fotos vom Gerät sichern'**
  String get sicherungAn;

  /// No description provided for @sicherungAnHinweis.
  ///
  /// In de, this message translates to:
  /// **'Neue Fotos und Videos gehen von selbst zum Server – auch, wenn die App nicht offen ist.'**
  String get sicherungAnHinweis;

  /// No description provided for @sicherungAus.
  ///
  /// In de, this message translates to:
  /// **'Aus'**
  String get sicherungAus;

  /// No description provided for @sicherungLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Sichert gerade …'**
  String get sicherungLaeuft;

  /// No description provided for @sicherungVideos.
  ///
  /// In de, this message translates to:
  /// **'Videos sichern'**
  String get sicherungVideos;

  /// No description provided for @sicherungNurWlan.
  ///
  /// In de, this message translates to:
  /// **'Nur im WLAN'**
  String get sicherungNurWlan;

  /// No description provided for @sicherungNurBeimLaden.
  ///
  /// In de, this message translates to:
  /// **'Im Hintergrund nur beim Laden'**
  String get sicherungNurBeimLaden;

  /// No description provided for @sicherungAusgeblendeteHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ausgeblendete Fotos gibt iOS dieser App nicht heraus. Wer sie sichern will, blendet sie in der Fotos-App vorher ein.'**
  String get sicherungAusgeblendeteHinweis;

  /// No description provided for @sicherungAlben.
  ///
  /// In de, this message translates to:
  /// **'Alben'**
  String get sicherungAlben;

  /// No description provided for @sicherungAlleFotos.
  ///
  /// In de, this message translates to:
  /// **'Alle Fotos'**
  String get sicherungAlleFotos;

  /// No description provided for @sicherungAlbenAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Album} other{{n} Alben}}'**
  String sicherungAlbenAnzahl(int n);

  /// No description provided for @sicherungFavoritenUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Favoriten übernehmen'**
  String get sicherungFavoritenUebernehmen;

  /// No description provided for @sicherungFavoritenUebernehmenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Was auf dem Telefon Favorit ist, wird es nach dem Sichern auch in Photo Vault. Zurückgenommen wird nichts.'**
  String get sicherungFavoritenUebernehmenHinweis;

  /// No description provided for @sicherungAlbenUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Alben übernehmen'**
  String get sicherungAlbenUebernehmen;

  /// No description provided for @sicherungAlbenUebernehmenKeine.
  ///
  /// In de, this message translates to:
  /// **'Keine'**
  String get sicherungAlbenUebernehmenKeine;

  /// No description provided for @sicherungAlbenUebernehmenAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Album} other{{n} Alben}} – neue Fotos kommen dazu, entfernt wird nichts'**
  String sicherungAlbenUebernehmenAnzahl(int n);

  /// No description provided for @sicherungAlbenUebernehmenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Jedes gewählte Album des Telefons wird ein Album in Photo Vault – oder das gleichnamige, das es dort schon gibt. Gesicherte Fotos kommen dazu; aus einem Album in Photo Vault entfernt die Sicherung nie etwas.'**
  String get sicherungAlbenUebernehmenHinweis;

  /// No description provided for @sicherungHinweisIos.
  ///
  /// In de, this message translates to:
  /// **'Ist die App offen, sichert sie sofort. Im Hintergrund lässt iOS sie arbeiten, wann es das für richtig hält – meist nachts am Ladekabel.'**
  String get sicherungHinweisIos;

  /// No description provided for @sicherungHinweisAndroid.
  ///
  /// In de, this message translates to:
  /// **'Ist die App offen, sichert sie sofort; im Hintergrund schaut sie alle 15 Minuten nach. Was beim Verlassen der App noch fehlt, lädt sie mit einer Benachrichtigung weiter.'**
  String get sicherungHinweisAndroid;

  /// No description provided for @sicherungKeinZugriff.
  ///
  /// In de, this message translates to:
  /// **'Kein Zugriff auf die Fotos'**
  String get sicherungKeinZugriff;

  /// No description provided for @sicherungKeinZugriffHinweis.
  ///
  /// In de, this message translates to:
  /// **'In den Einstellungen des Geräts erlauben.'**
  String get sicherungKeinZugriffHinweis;

  /// No description provided for @sicherungOhneBenachrichtigung.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen sind aus'**
  String get sicherungOhneBenachrichtigung;

  /// No description provided for @sicherungOhneBenachrichtigungHinweis.
  ///
  /// In de, this message translates to:
  /// **'Was beim Verlassen der App noch fehlt, lädt sie trotzdem weiter – nur siehst du den Stand nicht. In den Einstellungen des Geräts erlauben.'**
  String get sicherungOhneBenachrichtigungHinweis;

  /// No description provided for @sicherungEinstellungenOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get sicherungEinstellungenOeffnen;

  /// No description provided for @sicherungTeilweise.
  ///
  /// In de, this message translates to:
  /// **'Nur ausgewählte Fotos freigegeben'**
  String get sicherungTeilweise;

  /// No description provided for @sicherungTeilweiseHinweis.
  ///
  /// In de, this message translates to:
  /// **'Gesichert wird nur, was die App sehen darf.'**
  String get sicherungTeilweiseHinweis;

  /// No description provided for @sicherungAuswahlAendern.
  ///
  /// In de, this message translates to:
  /// **'Auswahl ändern'**
  String get sicherungAuswahlAendern;

  /// No description provided for @sicherungWartetWlan.
  ///
  /// In de, this message translates to:
  /// **'Wartet auf WLAN'**
  String get sicherungWartetWlan;

  /// No description provided for @sicherungWartetNetz.
  ///
  /// In de, this message translates to:
  /// **'Wartet auf eine Verbindung'**
  String get sicherungWartetNetz;

  /// No description provided for @sicherungImHintergrund.
  ///
  /// In de, this message translates to:
  /// **'Die Sicherung läuft gerade im Hintergrund.'**
  String get sicherungImHintergrund;

  /// No description provided for @sicherungServerVoll.
  ///
  /// In de, this message translates to:
  /// **'Der Server ist voll – die Sicherung macht weiter, sobald dort wieder Platz ist.'**
  String get sicherungServerVoll;

  /// No description provided for @sicherungKontingentVoll.
  ///
  /// In de, this message translates to:
  /// **'Dein Konto hat seine Speichergrenze auf dem Server erreicht – die Sicherung macht weiter, sobald Platz frei ist. Den Papierkorb leeren oder den Verwalter fragen.'**
  String get sicherungKontingentVoll;

  /// No description provided for @sicherungServerWeg.
  ///
  /// In de, this message translates to:
  /// **'Der Server ist gerade nicht zu erreichen – die Sicherung versucht es später wieder.'**
  String get sicherungServerWeg;

  /// No description provided for @sicherungNochNicht.
  ///
  /// In de, this message translates to:
  /// **'Noch nicht gesichert'**
  String get sicherungNochNicht;

  /// No description provided for @sicherungStand.
  ///
  /// In de, this message translates to:
  /// **'{sicher} von {gesamt} gesichert'**
  String sicherungStand(int sicher, int gesamt);

  /// No description provided for @sicherungLaedt.
  ///
  /// In de, this message translates to:
  /// **'Lädt {datei} hoch'**
  String sicherungLaedt(String datei);

  /// Restzeit der Datei, die gerade hochgeht, z. B. „noch 3 min“ (#710).
  ///
  /// In de, this message translates to:
  /// **'noch {zeit}'**
  String sicherungRest(String zeit);

  /// Für Bildschirmleser: wie weit die Datei ist, die gerade hochgeht (#710).
  ///
  /// In de, this message translates to:
  /// **'{datei}: {prozent} hochgeladen'**
  String sicherungDateiHochgeladen(String datei, String prozent);

  /// Unter dem Stand, während eine Sicherung läuft: Die Seite hält das Display wach (#707).
  ///
  /// In de, this message translates to:
  /// **'Solange diese Seite offen ist, bleibt das Display an.'**
  String get sicherungDisplayAn;

  /// No description provided for @sicherungZuletzt.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt: {zeit}'**
  String sicherungZuletzt(String zeit);

  /// No description provided for @sicherungFehler.
  ///
  /// In de, this message translates to:
  /// **'Der Server hat die Sicherung abgebrochen. Beim nächsten Lauf geht es weiter.'**
  String get sicherungFehler;

  /// No description provided for @sicherungProbleme.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme ließ sich nicht sichern} other{{n} Aufnahmen ließen sich nicht sichern}}'**
  String sicherungProbleme(int n);

  /// No description provided for @sicherungZeitlupenOhneFassung.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Zeitlupe läuft im Archiv ohne Verlangsamung} other{{n} Zeitlupen laufen im Archiv ohne Verlangsamung}}'**
  String sicherungZeitlupenOhneFassung(int n);

  /// No description provided for @sicherungZeitlupenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Das Telefon konnte die verlangsamte Fassung nicht erstellen. Die App versucht es nach einer Woche wieder.'**
  String get sicherungZeitlupenHinweis;

  /// No description provided for @sicherungErneut.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get sicherungErneut;

  /// No description provided for @sicherungJetzt.
  ///
  /// In de, this message translates to:
  /// **'Jetzt sichern'**
  String get sicherungJetzt;

  /// No description provided for @sicherungBenachrichtigungTitel.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault sichert Fotos'**
  String get sicherungBenachrichtigungTitel;

  /// No description provided for @sicherungBenachrichtigungText.
  ///
  /// In de, this message translates to:
  /// **'Fotos und Videos gehen zum Server.'**
  String get sicherungBenachrichtigungText;

  /// No description provided for @sicherungKanal.
  ///
  /// In de, this message translates to:
  /// **'Sicherung'**
  String get sicherungKanal;

  /// No description provided for @appZuAlt.
  ///
  /// In de, this message translates to:
  /// **'Der Server ist neuer als diese App – bitte die App aktualisieren. Bis dahin gleicht nichts ab.'**
  String get appZuAlt;

  /// No description provided for @serverZuAlt.
  ///
  /// In de, this message translates to:
  /// **'Der Server ist älter als diese App – bitte den Server aktualisieren. Bis dahin gleicht nichts ab.'**
  String get serverZuAlt;

  /// No description provided for @auswahlAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 ausgewählt} other{{n} ausgewählt}}'**
  String auswahlAnzahl(int n);

  /// No description provided for @auswahlAufheben.
  ///
  /// In de, this message translates to:
  /// **'Auswahl aufheben'**
  String get auswahlAufheben;

  /// No description provided for @auswahlZurueckholen.
  ///
  /// In de, this message translates to:
  /// **'Zurückholen'**
  String get auswahlZurueckholen;

  /// No description provided for @auswahlTagWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Alle Aufnahmen dieses Tages auswählen'**
  String get auswahlTagWaehlen;

  /// No description provided for @auswahlTagAbwaehlen.
  ///
  /// In de, this message translates to:
  /// **'Auswahl dieses Tages aufheben'**
  String get auswahlTagAbwaehlen;

  /// No description provided for @kachelWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Auswählen'**
  String get kachelWaehlen;

  /// No description provided for @kachelFoto.
  ///
  /// In de, this message translates to:
  /// **'Foto'**
  String get kachelFoto;

  /// No description provided for @kachelVideo.
  ///
  /// In de, this message translates to:
  /// **'Video'**
  String get kachelVideo;

  /// No description provided for @kachelLive.
  ///
  /// In de, this message translates to:
  /// **'Live-Foto'**
  String get kachelLive;

  /// No description provided for @kachelFavorit.
  ///
  /// In de, this message translates to:
  /// **'Favorit'**
  String get kachelFavorit;

  /// No description provided for @kachelSterne.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Stern} other{{n} Sterne}}'**
  String kachelSterne(int n);

  /// No description provided for @kachelFarbe.
  ///
  /// In de, this message translates to:
  /// **'Farbmarke {farbe}'**
  String kachelFarbe(String farbe);

  /// No description provided for @kachelSerie.
  ///
  /// In de, this message translates to:
  /// **'Serie mit {n} Aufnahmen'**
  String kachelSerie(int n);

  /// No description provided for @kachelOrt.
  ///
  /// In de, this message translates to:
  /// **'mit Ort'**
  String get kachelOrt;

  /// No description provided for @kachelNurHier.
  ///
  /// In de, this message translates to:
  /// **'nur auf diesem Gerät'**
  String get kachelNurHier;

  /// No description provided for @kachelVon.
  ///
  /// In de, this message translates to:
  /// **'von {name}'**
  String kachelVon(String name);

  /// No description provided for @bildlaufleiste.
  ///
  /// In de, this message translates to:
  /// **'Bildlaufleiste'**
  String get bildlaufleiste;

  /// No description provided for @auswahlArchiv.
  ///
  /// In de, this message translates to:
  /// **'Archiv'**
  String get auswahlArchiv;

  /// No description provided for @auswahlArchiviert.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Aufnahme archiviert} other{{anzahl} Aufnahmen archiviert}}'**
  String auswahlArchiviert(int anzahl);

  /// No description provided for @auswahlAusArchiv.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Aufnahme aus dem Archiv geholt} other{{anzahl} Aufnahmen aus dem Archiv geholt}}'**
  String auswahlAusArchiv(int anzahl);

  /// No description provided for @auswahlFavorit.
  ///
  /// In de, this message translates to:
  /// **'Favorit'**
  String get auswahlFavorit;

  /// No description provided for @auswahlTeilen.
  ///
  /// In de, this message translates to:
  /// **'Teilen'**
  String get auswahlTeilen;

  /// No description provided for @auswahlHerunterladen.
  ///
  /// In de, this message translates to:
  /// **'Aufs Gerät'**
  String get auswahlHerunterladen;

  /// No description provided for @auswahlGast.
  ///
  /// In de, this message translates to:
  /// **'Gastansicht'**
  String get auswahlGast;

  /// No description provided for @auswahlPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb'**
  String get auswahlPapierkorb;

  /// No description provided for @auswahlPapierkorbTitel.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Die Aufnahme in den Papierkorb legen?} other{{n} Aufnahmen in den Papierkorb legen?}}'**
  String auswahlPapierkorbTitel(int n);

  /// No description provided for @auswahlPapierkorbText.
  ///
  /// In de, this message translates to:
  /// **'Sie verschwinden überall – auch am Rechner. Aus dem Papierkorb lassen sie sich am Rechner zurückholen.'**
  String get auswahlPapierkorbText;

  /// No description provided for @auswahlAlbumTitel.
  ///
  /// In de, this message translates to:
  /// **'Zum Album hinzufügen'**
  String get auswahlAlbumTitel;

  /// No description provided for @auswahlAlbumNeu.
  ///
  /// In de, this message translates to:
  /// **'Neues Album'**
  String get auswahlAlbumNeu;

  /// No description provided for @auswahlAlbumName.
  ///
  /// In de, this message translates to:
  /// **'Name des Albums'**
  String get auswahlAlbumName;

  /// No description provided for @auswahlAlbumAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Anlegen'**
  String get auswahlAlbumAnlegen;

  /// No description provided for @auswahlImAlbum.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme im Album „{album}“} other{{n} Aufnahmen im Album „{album}“}}'**
  String auswahlImAlbum(int n, String album);

  /// No description provided for @auswahlGespeichert.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme auf dem Gerät gespeichert} other{{n} Aufnahmen auf dem Gerät gespeichert}}'**
  String auswahlGespeichert(int n);

  /// No description provided for @auswahlSchonAufDemGeraet.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 lag schon auf dem Gerät.} other{{n} lagen schon auf dem Gerät.}}'**
  String auswahlSchonAufDemGeraet(int n);

  /// No description provided for @originaleLaden.
  ///
  /// In de, this message translates to:
  /// **'Originale laden'**
  String get originaleLaden;

  /// No description provided for @originaleStand.
  ///
  /// In de, this message translates to:
  /// **'{n} von {gesamt}'**
  String originaleStand(int n, int gesamt);

  /// No description provided for @originaleBisherigeTeilen.
  ///
  /// In de, this message translates to:
  /// **'Bisherige teilen'**
  String get originaleBisherigeTeilen;

  /// No description provided for @originaleNurTeils.
  ///
  /// In de, this message translates to:
  /// **'{n} von {gesamt} geladen – nur diese werden geteilt.'**
  String originaleNurTeils(int n, int gesamt);

  /// No description provided for @originaleFehlgeschlagen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 ließ sich nicht laden.} other{{n} ließen sich nicht laden.}}'**
  String originaleFehlgeschlagen(int n);

  /// No description provided for @auswahlNichtAbgelegt.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 ließ sich nicht auf dem Gerät ablegen.} other{{n} ließen sich nicht auf dem Gerät ablegen.}}'**
  String auswahlNichtAbgelegt(int n);

  /// No description provided for @auswahlKeinZugriff.
  ///
  /// In de, this message translates to:
  /// **'Kein Zugriff auf die Fotomediathek – in den Einstellungen des Geräts erlauben.'**
  String get auswahlKeinZugriff;

  /// No description provided for @kontoZwischenspeicher.
  ///
  /// In de, this message translates to:
  /// **'Zwischenspeicher auf dem Gerät'**
  String get kontoZwischenspeicher;

  /// No description provided for @kontoZwischenspeicherStand.
  ///
  /// In de, this message translates to:
  /// **'{belegt} von {grenze} – Fotos und Videos, die du angesehen hast, in jeder Fassung. Antippen für die Grenze.'**
  String kontoZwischenspeicherStand(String belegt, String grenze);

  /// No description provided for @kontoZwischenspeicherOhneGrenzeStand.
  ///
  /// In de, this message translates to:
  /// **'{belegt}, ohne Grenze – Fotos und Videos, die du angesehen hast, in jeder Fassung. Antippen für die Grenze.'**
  String kontoZwischenspeicherOhneGrenzeStand(String belegt);

  /// No description provided for @kontoZwischenspeicherLeeren.
  ///
  /// In de, this message translates to:
  /// **'Leeren'**
  String get kontoZwischenspeicherLeeren;

  /// No description provided for @kontoZwischenspeicherGrenze.
  ///
  /// In de, this message translates to:
  /// **'Höchstens belegen'**
  String get kontoZwischenspeicherGrenze;

  /// No description provided for @kontoZwischenspeicherOhneGrenze.
  ///
  /// In de, this message translates to:
  /// **'Ohne Grenze'**
  String get kontoZwischenspeicherOhneGrenze;

  /// No description provided for @kontoMiniaturen.
  ///
  /// In de, this message translates to:
  /// **'Miniaturen ohne Netz'**
  String get kontoMiniaturen;

  /// No description provided for @kontoMiniaturenAn.
  ///
  /// In de, this message translates to:
  /// **'{belegt} – im WLAN lädt das Telefon alle Miniaturen, damit Zeitleiste, Alben und Personen auch ohne Netz Bilder zeigen.'**
  String kontoMiniaturenAn(String belegt);

  /// No description provided for @kontoMiniaturenStand.
  ///
  /// In de, this message translates to:
  /// **'{belegt}, {vorhanden} von {gesamt} geladen – im WLAN lädt das Telefon alle Miniaturen, damit Zeitleiste, Alben und Personen auch ohne Netz Bilder zeigen.'**
  String kontoMiniaturenStand(String belegt, int vorhanden, int gesamt);

  /// No description provided for @kontoMiniaturenAus.
  ///
  /// In de, this message translates to:
  /// **'{belegt} – Miniaturen kommen erst, wenn sie im Bild erscheinen.'**
  String kontoMiniaturenAus(String belegt);

  /// No description provided for @kontoMiniaturenEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Geladene Miniaturen entfernen'**
  String get kontoMiniaturenEntfernen;

  /// No description provided for @erinnerungenTitel.
  ///
  /// In de, this message translates to:
  /// **'Erinnerungen'**
  String get erinnerungenTitel;

  /// No description provided for @erinnerungenVorJahren.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Vor 1 Jahr} other{Vor {n} Jahren}}'**
  String erinnerungenVorJahren(int n);

  /// No description provided for @erinnerungenMonatVorJahren.
  ///
  /// In de, this message translates to:
  /// **'{monat} {n, plural, =1{vor 1 Jahr} other{vor {n} Jahren}}'**
  String erinnerungenMonatVorJahren(String monat, int n);

  /// No description provided for @erinnerungenAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme} other{{n} Aufnahmen}}'**
  String erinnerungenAnzahl(int n);

  /// No description provided for @sicherungFreigeben.
  ///
  /// In de, this message translates to:
  /// **'Speicher freigeben'**
  String get sicherungFreigeben;

  /// No description provided for @sicherungFreigebenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Gesicherte Aufnahmen vom Gerät löschen – auf dem Server bleiben sie.'**
  String get sicherungFreigebenHinweis;

  /// No description provided for @sicherungFreigebenHinweisIos.
  ///
  /// In de, this message translates to:
  /// **'Gesicherte Aufnahmen vom Gerät löschen – auf dem Server bleiben sie. Mit iCloud-Fotos gehen sie auch dort und auf deinen anderen Geräten.'**
  String get sicherungFreigebenHinweisIos;

  /// No description provided for @sicherungFreigebenGesperrt.
  ///
  /// In de, this message translates to:
  /// **'Geht nur, solange der Abgleich mit dem Server läuft. Sonst lässt sich nicht prüfen, ob die Aufnahmen dort noch liegen.'**
  String get sicherungFreigebenGesperrt;

  /// No description provided for @sicherungFreigebenUngeprueft.
  ///
  /// In de, this message translates to:
  /// **'Nichts gelöscht: Der Server konnte nicht bestätigen, was er noch hat. {grund}'**
  String sicherungFreigebenUngeprueft(String grund);

  /// No description provided for @sicherungFreigebenSucht.
  ///
  /// In de, this message translates to:
  /// **'Sucht gesicherte Aufnahmen …'**
  String get sicherungFreigebenSucht;

  /// No description provided for @sicherungFreigebenNichts.
  ///
  /// In de, this message translates to:
  /// **'Nichts freizugeben: Was auf dem Server liegt, ist schon vom Gerät – oder noch nicht gesichert.'**
  String get sicherungFreigebenNichts;

  /// No description provided for @sicherungFreigebenTitel.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme vom Gerät löschen?} other{{n} Aufnahmen vom Gerät löschen?}}'**
  String sicherungFreigebenTitel(int n);

  /// No description provided for @sicherungFreigebenText.
  ///
  /// In de, this message translates to:
  /// **'Nur Aufnahmen, die unverändert und sicher auf dem Server liegen.'**
  String get sicherungFreigebenText;

  /// No description provided for @sicherungFreigebenLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get sicherungFreigebenLoeschen;

  /// No description provided for @sicherungFreigebenAlter.
  ///
  /// In de, this message translates to:
  /// **'Älter als'**
  String get sicherungFreigebenAlter;

  /// No description provided for @sicherungFreigebenAlter30Tage.
  ///
  /// In de, this message translates to:
  /// **'30 Tage'**
  String get sicherungFreigebenAlter30Tage;

  /// No description provided for @sicherungFreigebenAlter3Monate.
  ///
  /// In de, this message translates to:
  /// **'3 Monate'**
  String get sicherungFreigebenAlter3Monate;

  /// No description provided for @sicherungFreigebenAlter1Jahr.
  ///
  /// In de, this message translates to:
  /// **'1 Jahr'**
  String get sicherungFreigebenAlter1Jahr;

  /// No description provided for @sicherungFreigebenAlterAlle.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get sicherungFreigebenAlterAlle;

  /// No description provided for @sicherungFreigebenArt.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmen'**
  String get sicherungFreigebenArt;

  /// No description provided for @sicherungFreigebenFotos.
  ///
  /// In de, this message translates to:
  /// **'Fotos'**
  String get sicherungFreigebenFotos;

  /// No description provided for @sicherungFreigebenVideos.
  ///
  /// In de, this message translates to:
  /// **'Videos'**
  String get sicherungFreigebenVideos;

  /// No description provided for @sicherungFreigebenBeides.
  ///
  /// In de, this message translates to:
  /// **'Beides'**
  String get sicherungFreigebenBeides;

  /// No description provided for @sicherungFreigebenFavoriten.
  ///
  /// In de, this message translates to:
  /// **'Favoriten behalten'**
  String get sicherungFreigebenFavoriten;

  /// No description provided for @sicherungFreigebenFavoritenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Auf dem Gerät oder in Photo Vault als Favorit markiert'**
  String get sicherungFreigebenFavoritenHinweis;

  /// No description provided for @sicherungFreigebenAlben.
  ///
  /// In de, this message translates to:
  /// **'Diese Alben behalten'**
  String get sicherungFreigebenAlben;

  /// No description provided for @sicherungFreigebenKeineAlben.
  ///
  /// In de, this message translates to:
  /// **'Keine Alben auf dem Gerät'**
  String get sicherungFreigebenKeineAlben;

  /// No description provided for @sicherungFreigebenAlbenFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Alben ließen sich nicht lesen – so wird nichts gelöscht. {grund}'**
  String sicherungFreigebenAlbenFehler(String grund);

  /// No description provided for @sicherungFreigebenVorschau.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =0{Nichts ausgewählt} =1{1 Aufnahme, etwa {groesse}} other{{n} Aufnahmen, etwa {groesse}}}'**
  String sicherungFreigebenVorschau(int n, String groesse);

  /// No description provided for @sicherungFreigebenNurIcloud.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Von 1 Aufnahme liegt nur eine Vorschau auf dem Gerät, das Original in iCloud: Sie gibt kaum Platz frei und zählt oben nicht mit.} other{Von {n} Aufnahmen liegt nur eine Vorschau auf dem Gerät, das Original in iCloud: Sie geben kaum Platz frei und zählen oben nicht mit.}}'**
  String sicherungFreigebenNurIcloud(int n);

  /// No description provided for @sicherungFreigegeben.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =0{Nichts gelöscht} =1{1 Aufnahme vom Gerät gelöscht} other{{n} Aufnahmen vom Gerät gelöscht}}'**
  String sicherungFreigegeben(int n);

  /// No description provided for @lokalNochNichtGesichert.
  ///
  /// In de, this message translates to:
  /// **'Nur auf dem Gerät – noch nicht auf dem Server'**
  String get lokalNochNichtGesichert;

  /// No description provided for @lokalJetztSichern.
  ///
  /// In de, this message translates to:
  /// **'Jetzt sichern'**
  String get lokalJetztSichern;

  /// No description provided for @lokalAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme nur auf dem Gerät} other{{n} Aufnahmen nur auf dem Gerät}}'**
  String lokalAnzahl(int n);

  /// No description provided for @kontoFassung.
  ///
  /// In de, this message translates to:
  /// **'Fassung'**
  String get kontoFassung;

  /// No description provided for @kontoUnterstuetzen.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault unterstützen'**
  String get kontoUnterstuetzen;

  /// No description provided for @kontoUnterstuetzenText.
  ///
  /// In de, this message translates to:
  /// **'Kostenlos und ohne Werbung – wer mag, spendiert auf Ko-fi einen Kaffee.'**
  String get kontoUnterstuetzenText;

  /// No description provided for @kontoFassungText.
  ///
  /// In de, this message translates to:
  /// **'App {app} · Server {server}'**
  String kontoFassungText(String app, String server);

  /// No description provided for @bibReisen.
  ///
  /// In de, this message translates to:
  /// **'Reisen'**
  String get bibReisen;

  /// No description provided for @reisenLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Reisen.'**
  String get reisenLeer;

  /// No description provided for @aktivitaetenTitel.
  ///
  /// In de, this message translates to:
  /// **'Aktivitäten'**
  String get aktivitaetenTitel;

  /// No description provided for @aktivitaetenLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Aktivitäten.'**
  String get aktivitaetenLeer;

  /// No description provided for @anzahlAufnahmen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme} other{{n} Aufnahmen}}'**
  String anzahlAufnahmen(int n);

  /// No description provided for @gehoertZu.
  ///
  /// In de, this message translates to:
  /// **'Gehört zu: {reise}'**
  String gehoertZu(String reise);

  /// No description provided for @ortWeitere.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{ein weiterer Ort} other{{n} weitere Orte}}'**
  String ortWeitere(int n);

  /// No description provided for @dauerMinuten.
  ///
  /// In de, this message translates to:
  /// **'{m} min'**
  String dauerMinuten(int m);

  /// No description provided for @dauerStunden.
  ///
  /// In de, this message translates to:
  /// **'{h} h {m} min'**
  String dauerStunden(int h, int m);

  /// No description provided for @streckeKm.
  ///
  /// In de, this message translates to:
  /// **'{km} km'**
  String streckeKm(String km);

  /// No description provided for @keineRoute.
  ///
  /// In de, this message translates to:
  /// **'Zu wenige verortete Aufnahmen für eine Strecke.'**
  String get keineRoute;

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

  /// No description provided for @angabenTitel.
  ///
  /// In de, this message translates to:
  /// **'Angaben'**
  String get angabenTitel;

  /// No description provided for @angabenHerkunftPartner.
  ///
  /// In de, this message translates to:
  /// **'Aus der Bibliothek von {name}'**
  String angabenHerkunftPartner(String name);

  /// No description provided for @angabenHerkunftAlbum.
  ///
  /// In de, this message translates to:
  /// **'Aus dem Album „{album}“ von {name}'**
  String angabenHerkunftAlbum(String album, String name);

  /// No description provided for @angabenHerkunftAm.
  ///
  /// In de, this message translates to:
  /// **'Übernommen am {tag}'**
  String angabenHerkunftAm(String tag);

  /// No description provided for @angabenDatumGeschaetzt.
  ///
  /// In de, this message translates to:
  /// **'Datum geschätzt'**
  String get angabenDatumGeschaetzt;

  /// No description provided for @angabenBearbeitet.
  ///
  /// In de, this message translates to:
  /// **'bearbeitet'**
  String get angabenBearbeitet;

  /// No description provided for @angabenStandortBekannt.
  ///
  /// In de, this message translates to:
  /// **'Standort bekannt'**
  String get angabenStandortBekannt;

  /// No description provided for @angabenGeerbt.
  ///
  /// In de, this message translates to:
  /// **'vom Nachbarfoto übernommen'**
  String get angabenGeerbt;

  /// No description provided for @angabenOhneKoordinaten.
  ///
  /// In de, this message translates to:
  /// **'ohne Koordinaten'**
  String get angabenOhneKoordinaten;

  /// No description provided for @angabenBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung'**
  String get angabenBeschreibung;

  /// No description provided for @angabenSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get angabenSpeichern;

  /// No description provided for @angabenGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert'**
  String get angabenGespeichert;

  /// No description provided for @angabenAutomatisch.
  ///
  /// In de, this message translates to:
  /// **'Automatisch: {text}'**
  String angabenAutomatisch(String text);

  /// No description provided for @angabenKiUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Als Beschreibung übernehmen'**
  String get angabenKiUebernehmen;

  /// No description provided for @angabenSterne.
  ///
  /// In de, this message translates to:
  /// **'{i} von 5'**
  String angabenSterne(int i);

  /// No description provided for @angabenSerie.
  ///
  /// In de, this message translates to:
  /// **'Serie mit {n} Aufnahmen'**
  String angabenSerie(int n);

  /// No description provided for @angabenFormate.
  ///
  /// In de, this message translates to:
  /// **'Formate – antippen, um eines zu teilen'**
  String get angabenFormate;

  /// No description provided for @angabenFassungTeilen.
  ///
  /// In de, this message translates to:
  /// **'{name} teilen'**
  String angabenFassungTeilen(String name);

  /// No description provided for @appSperreTitel.
  ///
  /// In de, this message translates to:
  /// **'App-Sperre'**
  String get appSperreTitel;

  /// No description provided for @appSperreText.
  ///
  /// In de, this message translates to:
  /// **'Face ID, Touch ID oder der Gerätecode, bevor die App etwas zeigt. Gilt nur für dieses Gerät; die Sicherung im Hintergrund läuft weiter.'**
  String get appSperreText;

  /// No description provided for @appSperreSofort.
  ///
  /// In de, this message translates to:
  /// **'Sofort'**
  String get appSperreSofort;

  /// No description provided for @appSperreMinuten.
  ///
  /// In de, this message translates to:
  /// **'Nach {n} Min.'**
  String appSperreMinuten(int n);

  /// No description provided for @appSperreGrund.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault entsperren'**
  String get appSperreGrund;

  /// No description provided for @appSperreGesperrt.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault ist gesperrt'**
  String get appSperreGesperrt;

  /// No description provided for @gastTitel.
  ///
  /// In de, this message translates to:
  /// **'Gastansicht starten?'**
  String get gastTitel;

  /// No description provided for @gastText.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Zu sehen ist nur diese Aufnahme} other{Zu sehen sind nur diese {n} Aufnahmen}} – ohne Teilen, Löschen und Angaben. Zum Beenden fragt das Gerät nach Face ID, Fingerabdruck oder Code.'**
  String gastText(int n);

  /// No description provided for @gastTippIos.
  ///
  /// In de, this message translates to:
  /// **'Damit niemand die App verlässt: „Geführter Zugriff“ in den Einstellungen unter Bedienungshilfen.'**
  String get gastTippIos;

  /// No description provided for @gastTippAndroid.
  ///
  /// In de, this message translates to:
  /// **'Damit niemand die App verlässt: „App anpinnen“ in den Einstellungen unter Sicherheit.'**
  String get gastTippAndroid;

  /// No description provided for @gastStarten.
  ///
  /// In de, this message translates to:
  /// **'Starten'**
  String get gastStarten;

  /// No description provided for @gastBeenden.
  ///
  /// In de, this message translates to:
  /// **'Gastansicht beenden'**
  String get gastBeenden;

  /// No description provided for @gastBeendenGrund.
  ///
  /// In de, this message translates to:
  /// **'Gastansicht beenden'**
  String get gastBeendenGrund;

  /// No description provided for @gastOhneSperre.
  ///
  /// In de, this message translates to:
  /// **'Die Gastansicht braucht eine Gerätesperre (Code, Face ID oder Fingerabdruck) – sonst könnte jeder sie beenden.'**
  String get gastOhneSperre;

  /// No description provided for @appSperreEntsperren.
  ///
  /// In de, this message translates to:
  /// **'Entsperren'**
  String get appSperreEntsperren;

  /// No description provided for @appSperreNichtVerfuegbar.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Gerät ist weder Face ID oder Touch ID noch ein Gerätecode eingerichtet.'**
  String get appSperreNichtVerfuegbar;

  /// No description provided for @angabenVarianten.
  ///
  /// In de, this message translates to:
  /// **'{n} Varianten dieser Aufnahme'**
  String angabenVarianten(Object n);

  /// No description provided for @angabenText.
  ///
  /// In de, this message translates to:
  /// **'Erkannter Text'**
  String get angabenText;

  /// No description provided for @angabenTranskript.
  ///
  /// In de, this message translates to:
  /// **'Transkript'**
  String get angabenTranskript;

  /// No description provided for @angabenImportiert.
  ///
  /// In de, this message translates to:
  /// **'Importiert {datum}'**
  String angabenImportiert(String datum);

  /// No description provided for @angabenSerieTitel.
  ///
  /// In de, this message translates to:
  /// **'Serie · {n} Aufnahmen'**
  String angabenSerieTitel(int n);

  /// No description provided for @angabenVariantenTitel.
  ///
  /// In de, this message translates to:
  /// **'Varianten · {n} Fassungen'**
  String angabenVariantenTitel(Object n);

  /// No description provided for @bibStatistik.
  ///
  /// In de, this message translates to:
  /// **'Statistik'**
  String get bibStatistik;

  /// No description provided for @statLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Fotos oder Videos in der Bibliothek.'**
  String get statLeer;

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

  /// No description provided for @statFavoriten.
  ///
  /// In de, this message translates to:
  /// **'Favoriten'**
  String get statFavoriten;

  /// No description provided for @statSpeicher.
  ///
  /// In de, this message translates to:
  /// **'Speicherplatz'**
  String get statSpeicher;

  /// No description provided for @statPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'Im Papierkorb'**
  String get statPapierkorb;

  /// No description provided for @statGesperrt.
  ///
  /// In de, this message translates to:
  /// **'Gesperrter Ordner'**
  String get statGesperrt;

  /// No description provided for @statProJahr.
  ///
  /// In de, this message translates to:
  /// **'Fotos & Videos pro Jahr'**
  String get statProJahr;

  /// No description provided for @statProMonat.
  ///
  /// In de, this message translates to:
  /// **'Saisonalität – Aufnahmen pro Monat'**
  String get statProMonat;

  /// No description provided for @statKameras.
  ///
  /// In de, this message translates to:
  /// **'Häufigste Kameras'**
  String get statKameras;

  /// No description provided for @bibDuplikate.
  ///
  /// In de, this message translates to:
  /// **'Duplikate'**
  String get bibDuplikate;

  /// No description provided for @bibAufraeumen.
  ///
  /// In de, this message translates to:
  /// **'Aufräumen'**
  String get bibAufraeumen;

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

  /// No description provided for @aufrListeEmpfangen.
  ///
  /// In de, this message translates to:
  /// **'Empfangenes'**
  String get aufrListeEmpfangen;

  /// No description provided for @aufrListeUnscharf.
  ///
  /// In de, this message translates to:
  /// **'Unscharfes'**
  String get aufrListeUnscharf;

  /// No description provided for @aufrListeGrosseVideos.
  ///
  /// In de, this message translates to:
  /// **'Größte Videos'**
  String get aufrListeGrosseVideos;

  /// No description provided for @aufrListeMonat.
  ///
  /// In de, this message translates to:
  /// **'Monat für Monat'**
  String get aufrListeMonat;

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

  /// No description provided for @aufrRueckgaengig.
  ///
  /// In de, this message translates to:
  /// **'Rückgängig'**
  String get aufrRueckgaengig;

  /// No description provided for @aufrWischen.
  ///
  /// In de, this message translates to:
  /// **'Wischen: nach rechts behalten, nach oben ins Archiv, nach links in den Papierkorb.'**
  String get aufrWischen;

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

  /// No description provided for @duplAehnlichkeit.
  ///
  /// In de, this message translates to:
  /// **'Ähnlichkeit'**
  String get duplAehnlichkeit;

  /// No description provided for @duplSuchen.
  ///
  /// In de, this message translates to:
  /// **'Suchen'**
  String get duplSuchen;

  /// No description provided for @duplSucht.
  ///
  /// In de, this message translates to:
  /// **'Suche …'**
  String get duplSucht;

  /// No description provided for @duplAlle.
  ///
  /// In de, this message translates to:
  /// **'{n} Kopien in den Papierkorb'**
  String duplAlle(int n);

  /// No description provided for @duplKeineEinbettungen.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Bildeinbettungen – die Auswertung auf dem Server muss zuerst gelaufen sein.'**
  String get duplKeineEinbettungen;

  /// No description provided for @duplKeine.
  ///
  /// In de, this message translates to:
  /// **'Keine Duplikate bei {p} Ähnlichkeit.'**
  String duplKeine(String p);

  /// No description provided for @duplAusnahmen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Ein Paar ist ausgenommen.} other{{n} Paare sind ausgenommen.}}'**
  String duplAusnahmen(int n);

  /// No description provided for @duplGruppen.
  ///
  /// In de, this message translates to:
  /// **'{n} Gruppen bei {p} Ähnlichkeit. Das umrandete Foto würde beim Aufräumen behalten; Gruppen mit mehreren Favoriten oder Bewertungen bleiben unangetastet.'**
  String duplGruppen(int n, String p);

  /// No description provided for @duplKeineDuplikate.
  ///
  /// In de, this message translates to:
  /// **'Keine Duplikate'**
  String get duplKeineDuplikate;

  /// No description provided for @duplNurVonHand.
  ///
  /// In de, this message translates to:
  /// **'{n} Aufnahmen · mehrere ausgezeichnet, nur von Hand'**
  String duplNurVonHand(int n);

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

  /// No description provided for @duplAlleFrage.
  ///
  /// In de, this message translates to:
  /// **'{n} Kopien aus {g} Gruppen in den Papierkorb legen? Je Gruppe bleibt das umrandete Foto.'**
  String duplAlleFrage(int n, int g);

  /// No description provided for @bibEinstellungen.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get bibEinstellungen;

  /// No description provided for @einstTitel.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen der Bibliothek'**
  String get einstTitel;

  /// No description provided for @einstHinweis.
  ///
  /// In de, this message translates to:
  /// **'Diese Einstellungen stehen in der Bibliothek und gelten für alle verbundenen Geräte.'**
  String get einstHinweis;

  /// No description provided for @einstSprache.
  ///
  /// In de, this message translates to:
  /// **'Sprache dieser App'**
  String get einstSprache;

  /// No description provided for @einstSpracheHinweis.
  ///
  /// In de, this message translates to:
  /// **'Gilt nur auf diesem Gerät.'**
  String get einstSpracheHinweis;

  /// No description provided for @einstAutomatisch.
  ///
  /// In de, this message translates to:
  /// **'Automatisch'**
  String get einstAutomatisch;

  /// No description provided for @einstHdrAnzeigen.
  ///
  /// In de, this message translates to:
  /// **'HDR anzeigen'**
  String get einstHdrAnzeigen;

  /// No description provided for @einstHdrAnzeigenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Fotos mit Gain Map – die HDR-Aufnahmen neuerer Telefone – zeigt der Betrachter so hell wie die Fotos-App, solange sie nicht vergrößert sind und keine Gesichtsrahmen darüber liegen. Dafür lädt er das Original. Gilt nur auf diesem Gerät.'**
  String get einstHdrAnzeigenHinweis;

  /// No description provided for @einstVideosMobil.
  ///
  /// In de, this message translates to:
  /// **'Videos über Mobilfunk'**
  String get einstVideosMobil;

  /// No description provided for @einstVideosMobilHinweis.
  ///
  /// In de, this message translates to:
  /// **'Unterwegs spielt „Sparsam“ eine kleine Fassung vom Server (etwa 720p), „Normal“ das Original und nur sehr große Videos verkleinert, „Original“ immer die Originaldatei. Im WLAN wie „Normal“. Gilt nur auf diesem Gerät.'**
  String get einstVideosMobilHinweis;

  /// No description provided for @einstVideosSparsam.
  ///
  /// In de, this message translates to:
  /// **'Sparsam'**
  String get einstVideosSparsam;

  /// No description provided for @einstVideosNormal.
  ///
  /// In de, this message translates to:
  /// **'Normal'**
  String get einstVideosNormal;

  /// No description provided for @einstVideosOriginal.
  ///
  /// In de, this message translates to:
  /// **'Original'**
  String get einstVideosOriginal;

  /// No description provided for @einstGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert.'**
  String get einstGespeichert;

  /// No description provided for @einstNach.
  ///
  /// In de, this message translates to:
  /// **'nach'**
  String get einstNach;

  /// No description provided for @einstTagen.
  ///
  /// In de, this message translates to:
  /// **'Tagen'**
  String get einstTagen;

  /// No description provided for @einstAb.
  ///
  /// In de, this message translates to:
  /// **'ab {p}'**
  String einstAb(String p);

  /// No description provided for @einstPapierkorb.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb automatisch leeren'**
  String get einstPapierkorb;

  /// No description provided for @einstPapierkorbText.
  ///
  /// In de, this message translates to:
  /// **'Löscht Aufnahmen im Papierkorb nach Ablauf der Frist endgültig – unwiderruflich.'**
  String get einstPapierkorbText;

  /// No description provided for @einstVorschlaege.
  ///
  /// In de, this message translates to:
  /// **'Sichere Vorschläge automatisch übernehmen'**
  String get einstVorschlaege;

  /// No description provided for @einstVorschlaegeText.
  ///
  /// In de, this message translates to:
  /// **'Wiedererkannte Gesichter ab dieser Sicherheit werden ohne Rückfrage zugeordnet und dabei gekennzeichnet, ebenso ganze Gruppen, in denen jedes Gesicht auf dieselbe Person zeigt; unsichere bleiben Vorschläge.'**
  String get einstVorschlaegeText;

  /// No description provided for @einstFormateStapeln.
  ///
  /// In de, this message translates to:
  /// **'Gleiche Aufnahme in mehreren Formaten stapeln'**
  String get einstFormateStapeln;

  /// No description provided for @einstFormateStapelnText.
  ///
  /// In de, this message translates to:
  /// **'Liegt ein Foto zugleich als HEIC und JPG oder als RAW und JPG vor, zeigt die Zeitleiste nur eine Fassung. Die anderen bleiben dahinter erhalten. Ausschalten zeigt sie wieder einzeln.'**
  String get einstFormateStapelnText;

  /// No description provided for @einstAuswerten.
  ///
  /// In de, this message translates to:
  /// **'KI-Auswertung nach dem Import automatisch nachholen'**
  String get einstAuswerten;

  /// No description provided for @einstAuswertenText.
  ///
  /// In de, this message translates to:
  /// **'Neue Aufnahmen werden gleich ausgewertet: Gesichter, Bildinhalt, Text, Schlagwörter.'**
  String get einstAuswertenText;

  /// No description provided for @einstUebersetzen.
  ///
  /// In de, this message translates to:
  /// **'Suche und Schlagwörter übersetzen'**
  String get einstUebersetzen;

  /// No description provided for @einstUebersetzenText.
  ///
  /// In de, this message translates to:
  /// **'Sucht auf Deutsch und Englisch gleichzeitig und führt Schlagwörter in beiden Sprachen.'**
  String get einstUebersetzenText;

  /// No description provided for @einstBeschreibungenDeutsch.
  ///
  /// In de, this message translates to:
  /// **'Bildbeschreibungen auf Deutsch'**
  String get einstBeschreibungenDeutsch;

  /// No description provided for @einstBeschreibungenDeutschText.
  ///
  /// In de, this message translates to:
  /// **'Die automatische Bildbeschreibung entsteht auf Englisch. Eingeschaltet übersetzt der Server sie zusätzlich ins Deutsche, auch die schon vorhandenen. Die Suche findet beide.'**
  String get einstBeschreibungenDeutschText;

  /// No description provided for @einstSchuetzen.
  ///
  /// In de, this message translates to:
  /// **'Private Metadaten schützen'**
  String get einstSchuetzen;

  /// No description provided for @einstSchuetzenText.
  ///
  /// In de, this message translates to:
  /// **'Neu gesperrte Aufnahmen legen auch Ort, Beschreibung und Text verschlüsselt ab.'**
  String get einstSchuetzenText;

  /// No description provided for @einstSchwelle.
  ///
  /// In de, this message translates to:
  /// **'Schwelle der Gesichtserkennung'**
  String get einstSchwelle;

  /// No description provided for @einstSchwelleText.
  ///
  /// In de, this message translates to:
  /// **'Wie ähnlich ein Gesicht sein muss, um einer Person vorgeschlagen zu werden. Höher heisst vorsichtiger.'**
  String get einstSchwelleText;

  /// No description provided for @verwAuswertungRuht.
  ///
  /// In de, this message translates to:
  /// **'Auswertung: nichts offen'**
  String get verwAuswertungRuht;

  /// No description provided for @verwAuswertungStartet.
  ///
  /// In de, this message translates to:
  /// **'Auswertung läuft …'**
  String get verwAuswertungStartet;

  /// No description provided for @verwAuswertungLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Auswertung läuft: {stufe} ({nr}/{von}), {erledigt} von {gesamt}'**
  String verwAuswertungLaeuft(
    String stufe,
    int nr,
    int von,
    int erledigt,
    int gesamt,
  );

  /// No description provided for @verwAnstossen.
  ///
  /// In de, this message translates to:
  /// **'Auswertung anstossen'**
  String get verwAnstossen;

  /// No description provided for @verwJetztSichern.
  ///
  /// In de, this message translates to:
  /// **'Jetzt sichern'**
  String get verwJetztSichern;

  /// No description provided for @bibStammbaum.
  ///
  /// In de, this message translates to:
  /// **'Stammbaum'**
  String get bibStammbaum;

  /// Gruppe der Bibliothek: Favoriten, Personen, Karte, Reisen, Stammbaum, Statistik
  ///
  /// In de, this message translates to:
  /// **'Entdecken'**
  String get bibEntdecken;

  /// Gruppe der Bibliothek: Duplikate, Papierkorb, Einstellungen
  ///
  /// In de, this message translates to:
  /// **'Verwalten'**
  String get bibVerwalten;

  /// No description provided for @baumPerson.
  ///
  /// In de, this message translates to:
  /// **'Person'**
  String get baumPerson;

  /// No description provided for @baumLebensbaum.
  ///
  /// In de, this message translates to:
  /// **'Lebensbaum'**
  String get baumLebensbaum;

  /// No description provided for @baumOhneVerwandtschaft.
  ///
  /// In de, this message translates to:
  /// **'{name} (ohne Verwandtschaft)'**
  String baumOhneVerwandtschaft(String name);

  /// No description provided for @baumKeinePersonen.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Personen. Lege sie am Rechner unter Personen und Stammbaum an.'**
  String get baumKeinePersonen;

  /// No description provided for @baumKeineVerwandtschaft.
  ///
  /// In de, this message translates to:
  /// **'Zu dieser Person ist noch keine Verwandtschaft eingetragen – das geht am Rechner im Stammbaum.'**
  String get baumKeineVerwandtschaft;

  /// No description provided for @baumVerschwiegen.
  ///
  /// In de, this message translates to:
  /// **'{n} Haushalte passen nicht mehr ins Bild.'**
  String baumVerschwiegen(int n);

  /// No description provided for @lbStil.
  ///
  /// In de, this message translates to:
  /// **'Stil'**
  String get lbStil;

  /// No description provided for @lbPergament.
  ///
  /// In de, this message translates to:
  /// **'Pergament'**
  String get lbPergament;

  /// No description provided for @lbLandschaft.
  ///
  /// In de, this message translates to:
  /// **'Landschaft'**
  String get lbLandschaft;

  /// No description provided for @lbWappen.
  ///
  /// In de, this message translates to:
  /// **'Wappen'**
  String get lbWappen;

  /// No description provided for @lbGold.
  ///
  /// In de, this message translates to:
  /// **'Gold'**
  String get lbGold;

  /// No description provided for @lbZeigt.
  ///
  /// In de, this message translates to:
  /// **'Zeigt'**
  String get lbZeigt;

  /// No description provided for @lbVorfahren.
  ///
  /// In de, this message translates to:
  /// **'Vorfahren'**
  String get lbVorfahren;

  /// No description provided for @lbNachkommen.
  ///
  /// In de, this message translates to:
  /// **'Nachkommen'**
  String get lbNachkommen;

  /// No description provided for @lbPaar.
  ///
  /// In de, this message translates to:
  /// **'Paar'**
  String get lbPaar;

  /// No description provided for @lbFamilie.
  ///
  /// In de, this message translates to:
  /// **'Familie'**
  String get lbFamilie;

  /// No description provided for @lbGenerationen.
  ///
  /// In de, this message translates to:
  /// **'Generationen'**
  String get lbGenerationen;

  /// No description provided for @lbNachOben.
  ///
  /// In de, this message translates to:
  /// **'Nach oben'**
  String get lbNachOben;

  /// No description provided for @lbNachUnten.
  ///
  /// In de, this message translates to:
  /// **'Nach unten'**
  String get lbNachUnten;

  /// No description provided for @lbKreis.
  ///
  /// In de, this message translates to:
  /// **'Kreis'**
  String get lbKreis;

  /// No description provided for @lbDirekteLinie.
  ///
  /// In de, this message translates to:
  /// **'Direkte Linie'**
  String get lbDirekteLinie;

  /// No description provided for @lbMitGeschwistern.
  ///
  /// In de, this message translates to:
  /// **'Mit Geschwistern'**
  String get lbMitGeschwistern;

  /// No description provided for @lbAlle.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get lbAlle;

  /// No description provided for @baumKreisAngeheiratet.
  ///
  /// In de, this message translates to:
  /// **'Mit angeheirateten Familien'**
  String get baumKreisAngeheiratet;

  /// No description provided for @baumKreisCousins.
  ///
  /// In de, this message translates to:
  /// **'Mit Cousins und Cousinen'**
  String get baumKreisCousins;

  /// No description provided for @baumKreisCousinsZweitenGrades.
  ///
  /// In de, this message translates to:
  /// **'Mit Cousins 2. Grades'**
  String get baumKreisCousinsZweitenGrades;

  /// No description provided for @baumVergroessern.
  ///
  /// In de, this message translates to:
  /// **'Vergrössern'**
  String get baumVergroessern;

  /// No description provided for @baumVerkleinern.
  ///
  /// In de, this message translates to:
  /// **'Verkleinern'**
  String get baumVerkleinern;

  /// No description provided for @baumGanzZeigen.
  ///
  /// In de, this message translates to:
  /// **'Ganz zeigen'**
  String get baumGanzZeigen;

  /// No description provided for @lbPortraits.
  ///
  /// In de, this message translates to:
  /// **'Porträts'**
  String get lbPortraits;

  /// No description provided for @lbSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Als Bild speichern'**
  String get lbSpeichern;

  /// No description provided for @lbStammbaum.
  ///
  /// In de, this message translates to:
  /// **'Stammbaum'**
  String get lbStammbaum;

  /// No description provided for @entwTitel.
  ///
  /// In de, this message translates to:
  /// **'Entwickeln'**
  String get entwTitel;

  /// No description provided for @entwBelichtung.
  ///
  /// In de, this message translates to:
  /// **'Belichtung'**
  String get entwBelichtung;

  /// No description provided for @entwKontrast.
  ///
  /// In de, this message translates to:
  /// **'Kontrast'**
  String get entwKontrast;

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

  /// No description provided for @entwTemperatur.
  ///
  /// In de, this message translates to:
  /// **'Farbtemperatur'**
  String get entwTemperatur;

  /// No description provided for @entwToenung.
  ///
  /// In de, this message translates to:
  /// **'Tönung'**
  String get entwToenung;

  /// No description provided for @entwKlarheit.
  ///
  /// In de, this message translates to:
  /// **'Klarheit'**
  String get entwKlarheit;

  /// No description provided for @entwSchaerfe.
  ///
  /// In de, this message translates to:
  /// **'Schärfe'**
  String get entwSchaerfe;

  /// No description provided for @entwRauschen.
  ///
  /// In de, this message translates to:
  /// **'Rauschminderung'**
  String get entwRauschen;

  /// No description provided for @entwVignette.
  ///
  /// In de, this message translates to:
  /// **'Vignettierung'**
  String get entwVignette;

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

  /// No description provided for @entwAutoWeiss.
  ///
  /// In de, this message translates to:
  /// **'Automatischer Weissabgleich'**
  String get entwAutoWeiss;

  /// No description provided for @entwVorher.
  ///
  /// In de, this message translates to:
  /// **'Vorher'**
  String get entwVorher;

  /// No description provided for @entwZuruecksetzen.
  ///
  /// In de, this message translates to:
  /// **'Regler zurücksetzen'**
  String get entwZuruecksetzen;

  /// No description provided for @entwEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Entwicklung entfernen'**
  String get entwEntfernen;

  /// No description provided for @entwVorschauQuelle.
  ///
  /// In de, this message translates to:
  /// **'Rohformat oder HEIC: Das Gerät rechnet aus der Vorschau (höchstens 2048 Pixel). In voller Grösse entwickelt der Rechner.'**
  String get entwVorschauQuelle;

  /// No description provided for @entwVomRechner.
  ///
  /// In de, this message translates to:
  /// **'Tonkurve, Farbmischer, Look und Zuschnitt vom Rechner wirken mit und bleiben erhalten. Den Zuschnitt zeigt erst das gespeicherte Bild.'**
  String get entwVomRechner;

  /// No description provided for @entwRechne.
  ///
  /// In de, this message translates to:
  /// **'Rechne in voller Grösse ({b} × {h}) …'**
  String entwRechne(int b, int h);

  /// No description provided for @entwLaedtHoch.
  ///
  /// In de, this message translates to:
  /// **'Lade hoch …'**
  String get entwLaedtHoch;

  /// No description provided for @entwGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert.'**
  String get entwGespeichert;

  /// No description provided for @entwVerwerfen.
  ///
  /// In de, this message translates to:
  /// **'Änderungen verwerfen?'**
  String get entwVerwerfen;

  /// No description provided for @entwEntfernenFrage.
  ///
  /// In de, this message translates to:
  /// **'Die Entwicklung entfernen und das Original zeigen?'**
  String get entwEntfernenFrage;

  /// No description provided for @entwNichtGeladen.
  ///
  /// In de, this message translates to:
  /// **'Das Bild liess sich nicht laden.'**
  String get entwNichtGeladen;

  /// No description provided for @entwSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get entwSpeichern;

  /// No description provided for @eigenGeraete.
  ///
  /// In de, this message translates to:
  /// **'Geräte'**
  String get eigenGeraete;

  /// No description provided for @eigenDiesesTelefon.
  ///
  /// In de, this message translates to:
  /// **'(dieses Gerät)'**
  String get eigenDiesesTelefon;

  /// No description provided for @eigenZuletzt.
  ///
  /// In de, this message translates to:
  /// **'zuletzt {datum}'**
  String eigenZuletzt(String datum);

  /// No description provided for @eigenGeraetAbmelden.
  ///
  /// In de, this message translates to:
  /// **'Gerät abmelden'**
  String get eigenGeraetAbmelden;

  /// No description provided for @eigenGeraetAbmeldenFrage.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ abmelden?'**
  String eigenGeraetAbmeldenFrage(String name);

  /// No description provided for @eigenPasswortAendern.
  ///
  /// In de, this message translates to:
  /// **'Passwort ändern'**
  String get eigenPasswortAendern;

  /// No description provided for @eigenPasswortAlt.
  ///
  /// In de, this message translates to:
  /// **'Aktuelles Passwort'**
  String get eigenPasswortAlt;

  /// No description provided for @eigenPasswortNeu.
  ///
  /// In de, this message translates to:
  /// **'Neues Passwort'**
  String get eigenPasswortNeu;

  /// No description provided for @eigenPasswortNochmal.
  ///
  /// In de, this message translates to:
  /// **'Noch einmal'**
  String get eigenPasswortNochmal;

  /// No description provided for @eigenTotpCode.
  ///
  /// In de, this message translates to:
  /// **'TOTP-Code'**
  String get eigenTotpCode;

  /// No description provided for @eigenAndereAbmelden.
  ///
  /// In de, this message translates to:
  /// **'Andere Geräte abmelden'**
  String get eigenAndereAbmelden;

  /// No description provided for @eigenAendern.
  ///
  /// In de, this message translates to:
  /// **'Ändern'**
  String get eigenAendern;

  /// No description provided for @eigenPasswortUngleich.
  ///
  /// In de, this message translates to:
  /// **'Die neuen Passwörter stimmen nicht überein.'**
  String get eigenPasswortUngleich;

  /// No description provided for @eigenPasswortGeaendert.
  ///
  /// In de, this message translates to:
  /// **'Passwort geändert.'**
  String get eigenPasswortGeaendert;

  /// No description provided for @eigenZuVieleVersuche.
  ///
  /// In de, this message translates to:
  /// **'{minuten, plural, =0{Zu viele Fehlversuche. Bitte etwas später noch einmal.} =1{Zu viele Fehlversuche. Bitte in einer Minute noch einmal.} other{Zu viele Fehlversuche. Bitte in {minuten} Minuten noch einmal.}}'**
  String eigenZuVieleVersuche(int minuten);

  /// No description provided for @eigenFehlversucheAbgemeldet.
  ///
  /// In de, this message translates to:
  /// **'Zu viele Fehlversuche: Der Server hat dieses Gerät zur Sicherheit abgemeldet. Unter „Konto“ abmelden und neu verbinden.'**
  String get eigenFehlversucheAbgemeldet;

  /// No description provided for @eigenTotpEingerichtet.
  ///
  /// In de, this message translates to:
  /// **'TOTP eingerichtet'**
  String get eigenTotpEingerichtet;

  /// No description provided for @gesichterOhneNamen.
  ///
  /// In de, this message translates to:
  /// **'Ohne Namen'**
  String get gesichterOhneNamen;

  /// No description provided for @gesichterAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n} Gesichter'**
  String gesichterAnzahl(int n);

  /// No description provided for @gesichterVorschlagFrage.
  ///
  /// In de, this message translates to:
  /// **'{name}?'**
  String gesichterVorschlagFrage(String name);

  /// No description provided for @gesichterWerIstDas.
  ///
  /// In de, this message translates to:
  /// **'Wer ist das?'**
  String get gesichterWerIstDas;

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

  /// No description provided for @gesichterAehnliche.
  ///
  /// In de, this message translates to:
  /// **'{n} ähnliche Gesichter'**
  String gesichterAehnliche(int n);

  /// No description provided for @gesichterDasIst.
  ///
  /// In de, this message translates to:
  /// **'Das ist {name}'**
  String gesichterDasIst(String name);

  /// No description provided for @gesichterHinweis.
  ///
  /// In de, this message translates to:
  /// **'Antippen nimmt ein Gesicht heraus, das nicht dazugehört. Das Zeichen in der Ecke zeigt es im ganzen Foto.'**
  String get gesichterHinweis;

  /// No description provided for @gesichtImFoto.
  ///
  /// In de, this message translates to:
  /// **'Im Foto zeigen'**
  String get gesichtImFoto;

  /// No description provided for @gesichtFotoFehlt.
  ///
  /// In de, this message translates to:
  /// **'Das Foto ist gerade nicht zu laden.'**
  String get gesichtFotoFehlt;

  /// No description provided for @gesichterName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get gesichterName;

  /// No description provided for @gesichterNamePlatzhalter.
  ///
  /// In de, this message translates to:
  /// **'Neue oder vorhandene Person'**
  String get gesichterNamePlatzhalter;

  /// No description provided for @gesichterNameFehlt.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Namen eingeben.'**
  String get gesichterNameFehlt;

  /// No description provided for @gesichterBenennen.
  ///
  /// In de, this message translates to:
  /// **'Benennen'**
  String get gesichterBenennen;

  /// No description provided for @gesichterBeiseite.
  ///
  /// In de, this message translates to:
  /// **'Beiseitelegen'**
  String get gesichterBeiseite;

  /// No description provided for @gesichterLoesen.
  ///
  /// In de, this message translates to:
  /// **'Zuordnung lösen'**
  String get gesichterLoesen;

  /// No description provided for @gesichterKeinGesicht.
  ///
  /// In de, this message translates to:
  /// **'Kein Gesicht gewählt.'**
  String get gesichterKeinGesicht;

  /// No description provided for @gesichterAntippen.
  ///
  /// In de, this message translates to:
  /// **'Antippen, um zu benennen oder zu ändern'**
  String get gesichterAntippen;

  /// No description provided for @gesichterWeitereFinden.
  ///
  /// In de, this message translates to:
  /// **'Weitere Fotos finden'**
  String get gesichterWeitereFinden;

  /// No description provided for @gesichterVorschlaegeFuer.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge für {name}'**
  String gesichterVorschlaegeFuer(String name);

  /// No description provided for @gesichterVorschlagHinweis.
  ///
  /// In de, this message translates to:
  /// **'Alles ist ausgewählt. Nimm heraus, was nicht stimmt – auch das lernt die Erkennung: Eine Ablehnung schiebt die Schwelle für diese Person nach oben.'**
  String get gesichterVorschlagHinweis;

  /// No description provided for @gesichterAlleWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Alle wählen'**
  String get gesichterAlleWaehlen;

  /// No description provided for @gesichterKeineWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Keine wählen'**
  String get gesichterKeineWaehlen;

  /// No description provided for @gesichterZuordnenAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =0{Nichts ausgewählt} =1{Ein Gesicht zuordnen} other{{n} Gesichter zuordnen}}'**
  String gesichterZuordnenAnzahl(int n);

  /// No description provided for @gesichterNichtsGefunden.
  ///
  /// In de, this message translates to:
  /// **'Kein unbenanntes Gesicht liegt über der Schwelle {schwelle} dieser Person.'**
  String gesichterNichtsGefunden(String schwelle);

  /// No description provided for @gesichterUebernommen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =0{Nichts übernommen – die Rückmeldung ist trotzdem gespeichert.} =1{Ein Foto hinzugefügt.} other{{n} Fotos hinzugefügt.}}'**
  String gesichterUebernommen(int n);

  /// No description provided for @linkGaesteHochladen.
  ///
  /// In de, this message translates to:
  /// **'Gäste dürfen Fotos und Videos hinzufügen'**
  String get linkGaesteHochladen;

  /// No description provided for @linkGaesteHinweis.
  ///
  /// In de, this message translates to:
  /// **'Jede Datei wird abgeschottet geprüft und neu geschrieben. Ins Album kommt sie erst, wenn du sie annimmst.'**
  String get linkGaesteHinweis;

  /// No description provided for @linkGaesteDuerfen.
  ///
  /// In de, this message translates to:
  /// **'Gäste dürfen hinzufügen'**
  String get linkGaesteDuerfen;

  /// No description provided for @linkBeitraegeOffen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Beitrag offen} other{{n} Beiträge offen}}'**
  String linkBeitraegeOffen(int n);

  /// No description provided for @beitraegeTitel.
  ///
  /// In de, this message translates to:
  /// **'Beiträge von Gästen'**
  String get beitraegeTitel;

  /// No description provided for @beitraegeAlleAnnehmen.
  ///
  /// In de, this message translates to:
  /// **'Alle annehmen'**
  String get beitraegeAlleAnnehmen;

  /// No description provided for @beitraegeAbgeschottet.
  ///
  /// In de, this message translates to:
  /// **'Jede Datei wurde in einem eigenen Prozess ohne Netz geprüft und neu geschrieben – mit Aufnahmezeit, Ort und Kamera, sonst nichts.'**
  String get beitraegeAbgeschottet;

  /// No description provided for @beitraegeMitNetz.
  ///
  /// In de, this message translates to:
  /// **'Jede Datei wurde in einem eigenen Prozess geprüft und neu geschrieben. Eine Netzsperre erlaubt dieses System nicht.'**
  String get beitraegeMitNetz;

  /// No description provided for @beitraegeVon.
  ///
  /// In de, this message translates to:
  /// **'von {name}'**
  String beitraegeVon(String name);

  /// No description provided for @beitraegeInPruefung.
  ///
  /// In de, this message translates to:
  /// **'wird geprüft …'**
  String get beitraegeInPruefung;

  /// No description provided for @beitraegeAnnehmen.
  ///
  /// In de, this message translates to:
  /// **'Annehmen'**
  String get beitraegeAnnehmen;

  /// No description provided for @beitraegeAblehnen.
  ///
  /// In de, this message translates to:
  /// **'Ablehnen'**
  String get beitraegeAblehnen;

  /// No description provided for @beitraegeEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get beitraegeEntfernen;

  /// No description provided for @beitraegeAngenommen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Beitrag angenommen} other{{n} Beiträge angenommen}}'**
  String beitraegeAngenommen(int n);

  /// No description provided for @diashow.
  ///
  /// In de, this message translates to:
  /// **'Diashow'**
  String get diashow;

  /// No description provided for @diashowAbHier.
  ///
  /// In de, this message translates to:
  /// **'Diashow ab hier'**
  String get diashowAbHier;

  /// No description provided for @diashowKeineFotos.
  ///
  /// In de, this message translates to:
  /// **'Hier sind keine Fotos für eine Diashow – Videos bleiben draussen.'**
  String get diashowKeineFotos;

  /// No description provided for @diashowVorige.
  ///
  /// In de, this message translates to:
  /// **'Vorige'**
  String get diashowVorige;

  /// No description provided for @diashowNaechste.
  ///
  /// In de, this message translates to:
  /// **'Nächste'**
  String get diashowNaechste;

  /// No description provided for @diashowAnhalten.
  ///
  /// In de, this message translates to:
  /// **'Anhalten'**
  String get diashowAnhalten;

  /// No description provided for @diashowWeiter.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get diashowWeiter;

  /// No description provided for @diashowBeenden.
  ///
  /// In de, this message translates to:
  /// **'Diashow beenden'**
  String get diashowBeenden;

  /// No description provided for @diashowAlsVideo.
  ///
  /// In de, this message translates to:
  /// **'Als Video speichern'**
  String get diashowAlsVideo;

  /// No description provided for @diashowVideoTitel.
  ///
  /// In de, this message translates to:
  /// **'Diashow als Video speichern'**
  String get diashowVideoTitel;

  /// No description provided for @diashowVideoUmfang.
  ///
  /// In de, this message translates to:
  /// **'{n} Fotos, gut {s} Sekunden.'**
  String diashowVideoUmfang(int n, int s);

  /// No description provided for @diashowVideoErste.
  ///
  /// In de, this message translates to:
  /// **'Die ersten {n} von {m} Fotos, gut {s} Sekunden.'**
  String diashowVideoErste(int n, int m, int s);

  /// No description provided for @diashowVideoTitelfeld.
  ///
  /// In de, this message translates to:
  /// **'Titel'**
  String get diashowVideoTitelfeld;

  /// No description provided for @diashowVideoUntertitel.
  ///
  /// In de, this message translates to:
  /// **'Untertitel'**
  String get diashowVideoUntertitel;

  /// No description provided for @diashowVideoErstellen.
  ///
  /// In de, this message translates to:
  /// **'Erstellen'**
  String get diashowVideoErstellen;

  /// No description provided for @diashowVideoWirdErstellt.
  ///
  /// In de, this message translates to:
  /// **'Video wird erstellt …'**
  String get diashowVideoWirdErstellt;

  /// No description provided for @diashowVideoFehler.
  ///
  /// In de, this message translates to:
  /// **'Das Video ließ sich nicht schreiben. {grund}'**
  String diashowVideoFehler(String grund);

  /// No description provided for @betrachterMehr.
  ///
  /// In de, this message translates to:
  /// **'Mehr'**
  String get betrachterMehr;

  /// No description provided for @bibOrte.
  ///
  /// In de, this message translates to:
  /// **'Orte'**
  String get bibOrte;

  /// No description provided for @orteLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Orte. Sie entstehen, sobald Aufnahmen einen Ort tragen und die Ortsdaten eingerichtet sind.'**
  String get orteLeer;

  /// No description provided for @orteAnzahlOrte.
  ///
  /// In de, this message translates to:
  /// **'{n} Orte'**
  String orteAnzahlOrte(int n);

  /// No description provided for @orteAufnahmen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme} other{{n} Aufnahmen}}'**
  String orteAufnahmen(int n);

  /// No description provided for @personZusammenfuehren.
  ///
  /// In de, this message translates to:
  /// **'Zusammenführen'**
  String get personZusammenfuehren;

  /// No description provided for @personZusammenfuehrenTitel.
  ///
  /// In de, this message translates to:
  /// **'In „{name}“ aufnehmen'**
  String personZusammenfuehrenTitel(String name);

  /// No description provided for @personZusammenfuehrenText.
  ///
  /// In de, this message translates to:
  /// **'Die gewählte Person geht in dieser auf: ihre Gesichter, Fotos und Verwandtschaft kommen hierher, ihr Name verschwindet.'**
  String get personZusammenfuehrenText;

  /// No description provided for @personZusammenfuehrenFrage.
  ///
  /// In de, this message translates to:
  /// **'„{andere}“ in „{name}“ aufnehmen? Das lässt sich nicht rückgängig machen.'**
  String personZusammenfuehrenFrage(String andere, String name);

  /// No description provided for @sucheFilter.
  ///
  /// In de, this message translates to:
  /// **'Filter'**
  String get sucheFilter;

  /// No description provided for @sucheFilterPersonen.
  ///
  /// In de, this message translates to:
  /// **'Personen'**
  String get sucheFilterPersonen;

  /// No description provided for @sucheFilterOrt.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get sucheFilterOrt;

  /// No description provided for @sucheFilterAlleLaender.
  ///
  /// In de, this message translates to:
  /// **'Alle Länder'**
  String get sucheFilterAlleLaender;

  /// No description provided for @sucheFilterAlleStaedte.
  ///
  /// In de, this message translates to:
  /// **'Alle Städte'**
  String get sucheFilterAlleStaedte;

  /// No description provided for @sucheFilterZeitraum.
  ///
  /// In de, this message translates to:
  /// **'Zeitraum'**
  String get sucheFilterZeitraum;

  /// No description provided for @sucheFilterVon.
  ///
  /// In de, this message translates to:
  /// **'Von'**
  String get sucheFilterVon;

  /// No description provided for @sucheFilterBis.
  ///
  /// In de, this message translates to:
  /// **'Bis'**
  String get sucheFilterBis;

  /// No description provided for @sucheFilterArt.
  ///
  /// In de, this message translates to:
  /// **'Art'**
  String get sucheFilterArt;

  /// No description provided for @sucheFilterAlles.
  ///
  /// In de, this message translates to:
  /// **'Alles'**
  String get sucheFilterAlles;

  /// No description provided for @sucheFilterFotos.
  ///
  /// In de, this message translates to:
  /// **'Fotos'**
  String get sucheFilterFotos;

  /// No description provided for @sucheFilterVideos.
  ///
  /// In de, this message translates to:
  /// **'Videos'**
  String get sucheFilterVideos;

  /// No description provided for @sucheFilterKamera.
  ///
  /// In de, this message translates to:
  /// **'Kamera'**
  String get sucheFilterKamera;

  /// No description provided for @sucheFilterAlleKameras.
  ///
  /// In de, this message translates to:
  /// **'Alle Kameras'**
  String get sucheFilterAlleKameras;

  /// No description provided for @sucheFilterFavoriten.
  ///
  /// In de, this message translates to:
  /// **'Nur Favoriten'**
  String get sucheFilterFavoriten;

  /// No description provided for @sucheFilterZuruecksetzen.
  ///
  /// In de, this message translates to:
  /// **'Zurücksetzen'**
  String get sucheFilterZuruecksetzen;

  /// No description provided for @sucheFilterAnwenden.
  ///
  /// In de, this message translates to:
  /// **'Anwenden'**
  String get sucheFilterAnwenden;

  /// No description provided for @sucheFilterZeile.
  ///
  /// In de, this message translates to:
  /// **'Filter: {text}'**
  String sucheFilterZeile(String text);

  /// No description provided for @sucheTextOderFilter.
  ///
  /// In de, this message translates to:
  /// **'Suchtext eingeben oder einen Filter wählen.'**
  String get sucheTextOderFilter;

  /// No description provided for @linkTitel.
  ///
  /// In de, this message translates to:
  /// **'Als Link teilen'**
  String get linkTitel;

  /// No description provided for @linkFeldTitel.
  ///
  /// In de, this message translates to:
  /// **'Titel'**
  String get linkFeldTitel;

  /// No description provided for @linkGueltig.
  ///
  /// In de, this message translates to:
  /// **'Gültig'**
  String get linkGueltig;

  /// No description provided for @linkTag1.
  ///
  /// In de, this message translates to:
  /// **'1 Tag'**
  String get linkTag1;

  /// No description provided for @linkTage.
  ///
  /// In de, this message translates to:
  /// **'{n} Tage'**
  String linkTage(int n);

  /// No description provided for @linkJahr1.
  ///
  /// In de, this message translates to:
  /// **'1 Jahr'**
  String get linkJahr1;

  /// No description provided for @linkUnbegrenzt.
  ///
  /// In de, this message translates to:
  /// **'Unbegrenzt'**
  String get linkUnbegrenzt;

  /// No description provided for @linkPasswort.
  ///
  /// In de, this message translates to:
  /// **'Passwort (frei lassen für keins)'**
  String get linkPasswort;

  /// No description provided for @linkHerunterladen.
  ///
  /// In de, this message translates to:
  /// **'Originale herunterladen erlauben'**
  String get linkHerunterladen;

  /// No description provided for @linkOhneMetadaten.
  ///
  /// In de, this message translates to:
  /// **'Gezeigt werden Bilder ohne Orts- und Kameraangaben. Originale enthalten sie.'**
  String get linkOhneMetadaten;

  /// No description provided for @linkErstellen.
  ///
  /// In de, this message translates to:
  /// **'Link erstellen'**
  String get linkErstellen;

  /// No description provided for @linkWerHatSieht.
  ///
  /// In de, this message translates to:
  /// **'Wer diesen Link hat, sieht die Aufnahmen:'**
  String get linkWerHatSieht;

  /// No description provided for @linkNurHeimnetz.
  ///
  /// In de, this message translates to:
  /// **'Diese Adresse ist nur im Heimnetz erreichbar. Von aussen geht der Link über die öffentliche Adresse des Servers.'**
  String get linkNurHeimnetz;

  /// No description provided for @linkKopieren.
  ///
  /// In de, this message translates to:
  /// **'Kopieren'**
  String get linkKopieren;

  /// No description provided for @linkTeilen.
  ///
  /// In de, this message translates to:
  /// **'Teilen'**
  String get linkTeilen;

  /// No description provided for @linkKopiert.
  ///
  /// In de, this message translates to:
  /// **'Link kopiert'**
  String get linkKopiert;

  /// No description provided for @linkTitelFehlt.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Titel eingeben.'**
  String get linkTitelFehlt;

  /// No description provided for @linkPasswortKurz.
  ///
  /// In de, this message translates to:
  /// **'Das Passwort braucht mindestens 4 Zeichen.'**
  String get linkPasswortKurz;

  /// No description provided for @linkOhneServer.
  ///
  /// In de, this message translates to:
  /// **'Ohne Verbindung zum Server gibt es keinen Link.'**
  String get linkOhneServer;

  /// No description provided for @linkGeteilte.
  ///
  /// In de, this message translates to:
  /// **'Geteilte Links'**
  String get linkGeteilte;

  /// No description provided for @linkNochNichts.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts geteilt.'**
  String get linkNochNichts;

  /// No description provided for @linkNichtLesbar.
  ///
  /// In de, this message translates to:
  /// **'Link nicht mehr lesbar – neu anlegen'**
  String get linkNichtLesbar;

  /// No description provided for @linkHeikel.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Foto möglicherweise heikel} other{{n} Fotos möglicherweise heikel}}'**
  String linkHeikel(int n);

  /// No description provided for @linkHeikelAnsehen.
  ///
  /// In de, this message translates to:
  /// **'Fotos ansehen'**
  String get linkHeikelAnsehen;

  /// No description provided for @heikelTitel.
  ///
  /// In de, this message translates to:
  /// **'Vor dem Teilen ansehen'**
  String get heikelTitel;

  /// No description provided for @heikelText.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Foto könnte heikel sein – etwa ohne Kleidung oder ein Kind in Badekleidung. Wer den Link hat, sieht es.} other{{n} Fotos könnten heikel sein – etwa ohne Kleidung oder Kinder in Badekleidung. Wer den Link hat, sieht sie.}}'**
  String heikelText(int n);

  /// No description provided for @heikelHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die Prüfung ist nur ein Hinweis und kann sich irren. Gemerkt wird nur „Trotzdem teilen“ – bei diesen Fotos wird danach nicht mehr gefragt.'**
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

  /// No description provided for @linksNichtLesbarHinweis.
  ///
  /// In de, this message translates to:
  /// **'Einige Links lassen sich mit dem jetzigen Schlüssel des Servers (server.schluessel) nicht mehr lesen – die Datei ist verloren gegangen oder ersetzt worden. Die alte zurücklegen, sonst diese Freigaben löschen und neu anlegen.'**
  String get linksNichtLesbarHinweis;

  /// No description provided for @linkAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme} other{{n} Aufnahmen}}'**
  String linkAnzahl(int n);

  /// No description provided for @linkAbgelaufen.
  ///
  /// In de, this message translates to:
  /// **'abgelaufen'**
  String get linkAbgelaufen;

  /// No description provided for @linkBis.
  ///
  /// In de, this message translates to:
  /// **'bis {datum}'**
  String linkBis(String datum);

  /// No description provided for @linkMitPasswort.
  ///
  /// In de, this message translates to:
  /// **'mit Passwort'**
  String get linkMitPasswort;

  /// No description provided for @linkAufrufe.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufruf} other{{n} Aufrufe}}'**
  String linkAufrufe(int n);

  /// No description provided for @linkWasserzeichen.
  ///
  /// In de, this message translates to:
  /// **'Wasserzeichen in die Bilder rechnen'**
  String get linkWasserzeichen;

  /// No description provided for @linkWasserzeichenText.
  ///
  /// In de, this message translates to:
  /// **'Text des Wasserzeichens'**
  String get linkWasserzeichenText;

  /// No description provided for @linkWasserzeichenPosition.
  ///
  /// In de, this message translates to:
  /// **'Position'**
  String get linkWasserzeichenPosition;

  /// No description provided for @linkWasserzeichenGroesse.
  ///
  /// In de, this message translates to:
  /// **'Größe: {prozent} % der Bildbreite'**
  String linkWasserzeichenGroesse(int prozent);

  /// No description provided for @linkWasserzeichenDeckkraft.
  ///
  /// In de, this message translates to:
  /// **'Deckkraft: {prozent} %'**
  String linkWasserzeichenDeckkraft(int prozent);

  /// No description provided for @linkWasserzeichenRand.
  ///
  /// In de, this message translates to:
  /// **'Randabstand: {prozent} % der Bildbreite'**
  String linkWasserzeichenRand(int prozent);

  /// No description provided for @linkWasserzeichenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Das Wasserzeichen steckt in den Vorschauen und Ansichten der Gäste. Videos bleiben ohne.'**
  String get linkWasserzeichenHinweis;

  /// No description provided for @linkWasserzeichenOriginal.
  ///
  /// In de, this message translates to:
  /// **'Erlaubte Originale gehen unverändert hinaus – ohne Wasserzeichen.'**
  String get linkWasserzeichenOriginal;

  /// No description provided for @linkWasserzeichenTextFehlt.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Text für das Wasserzeichen eingeben.'**
  String get linkWasserzeichenTextFehlt;

  /// No description provided for @linkWasserzeichenServerZuAlt.
  ///
  /// In de, this message translates to:
  /// **'Der Server kennt noch keine Wasserzeichen. Der Link wurde nicht angelegt – bitte zuerst den Server aktualisieren.'**
  String get linkWasserzeichenServerZuAlt;

  /// No description provided for @linkWasserzeichenNichtWiderrufen.
  ///
  /// In de, this message translates to:
  /// **'Der Server kennt noch keine Wasserzeichen und hat den Link ohne angelegt. Bitte unter „Geteilte Links“ löschen und den Server aktualisieren.'**
  String get linkWasserzeichenNichtWiderrufen;

  /// No description provided for @linkMitWasserzeichen.
  ///
  /// In de, this message translates to:
  /// **'mit Wasserzeichen'**
  String get linkMitWasserzeichen;

  /// No description provided for @linkWasserzeichenUnlesbar.
  ///
  /// In de, this message translates to:
  /// **'Wasserzeichen nicht lesbar – Bilder gesperrt, neu anlegen'**
  String get linkWasserzeichenUnlesbar;

  /// No description provided for @lageObenLinks.
  ///
  /// In de, this message translates to:
  /// **'Oben links'**
  String get lageObenLinks;

  /// No description provided for @lageOben.
  ///
  /// In de, this message translates to:
  /// **'Oben Mitte'**
  String get lageOben;

  /// No description provided for @lageObenRechts.
  ///
  /// In de, this message translates to:
  /// **'Oben rechts'**
  String get lageObenRechts;

  /// No description provided for @lageLinks.
  ///
  /// In de, this message translates to:
  /// **'Mitte links'**
  String get lageLinks;

  /// No description provided for @lageMitte.
  ///
  /// In de, this message translates to:
  /// **'Mitte'**
  String get lageMitte;

  /// No description provided for @lageRechts.
  ///
  /// In de, this message translates to:
  /// **'Mitte rechts'**
  String get lageRechts;

  /// No description provided for @lageUntenLinks.
  ///
  /// In de, this message translates to:
  /// **'Unten links'**
  String get lageUntenLinks;

  /// No description provided for @lageUnten.
  ///
  /// In de, this message translates to:
  /// **'Unten Mitte'**
  String get lageUnten;

  /// No description provided for @lageUntenRechts.
  ///
  /// In de, this message translates to:
  /// **'Unten rechts'**
  String get lageUntenRechts;

  /// No description provided for @linkLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get linkLoeschen;

  /// No description provided for @linkLoeschenFrage.
  ///
  /// In de, this message translates to:
  /// **'Den Link „{titel}“ löschen? Wer ihn hat, sieht danach nichts mehr.'**
  String linkLoeschenFrage(String titel);

  /// No description provided for @auswahlLink.
  ///
  /// In de, this message translates to:
  /// **'Link'**
  String get auswahlLink;

  /// No description provided for @albumAlsLink.
  ///
  /// In de, this message translates to:
  /// **'Als Link teilen'**
  String get albumAlsLink;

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
  /// **'Noch leer – ein Album lange drücken und „In Ordner verschieben“ wählen.'**
  String get albenOrdnerLeer;

  /// No description provided for @albenOrdnerMenue.
  ///
  /// In de, this message translates to:
  /// **'Ordner „{name}“'**
  String albenOrdnerMenue(String name);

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

  /// No description provided for @albumNachVorn.
  ///
  /// In de, this message translates to:
  /// **'Nach vorn'**
  String get albumNachVorn;

  /// No description provided for @albumNachHinten.
  ///
  /// In de, this message translates to:
  /// **'Nach hinten'**
  String get albumNachHinten;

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

  /// No description provided for @albumSortierung.
  ///
  /// In de, this message translates to:
  /// **'Sortierung'**
  String get albumSortierung;

  /// No description provided for @albumEigeneReihenfolge.
  ///
  /// In de, this message translates to:
  /// **'Eigene Reihenfolge'**
  String get albumEigeneReihenfolge;

  /// No description provided for @albumReihenfolgeEigeneHinweis.
  ///
  /// In de, this message translates to:
  /// **'Unter „Anordnen“ lassen sich die Fotos an ihren Platz ziehen.'**
  String get albumReihenfolgeEigeneHinweis;

  /// No description provided for @albumAnordnen.
  ///
  /// In de, this message translates to:
  /// **'Anordnen'**
  String get albumAnordnen;

  /// No description provided for @albumAnordnenFertig.
  ///
  /// In de, this message translates to:
  /// **'Fertig'**
  String get albumAnordnenFertig;

  /// No description provided for @albumAnordnenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ein Foto lange drücken oder am Griff ziehen. Die Reihenfolge gilt für dieses Album auf allen Geräten und im Browser.'**
  String get albumAnordnenHinweis;

  /// No description provided for @albumAnordnenGriff.
  ///
  /// In de, this message translates to:
  /// **'Ziehen zum Verschieben'**
  String get albumAnordnenGriff;

  /// No description provided for @albumReihenfolgeGeaendert.
  ///
  /// In de, this message translates to:
  /// **'Reihenfolge geändert'**
  String get albumReihenfolgeGeaendert;

  /// No description provided for @spurTitel.
  ///
  /// In de, this message translates to:
  /// **'Aufgezeichnete Spur'**
  String get spurTitel;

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

  /// No description provided for @gelaendeOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Gelände ansehen'**
  String get gelaendeOeffnen;

  /// No description provided for @gelaendeVideoErstellen.
  ///
  /// In de, this message translates to:
  /// **'Video erstellen'**
  String get gelaendeVideoErstellen;

  /// No description provided for @erstelltesVideoNichtAbspielbar.
  ///
  /// In de, this message translates to:
  /// **'Das Video lässt sich hier nicht abspielen. Teilen geht trotzdem.'**
  String get erstelltesVideoNichtAbspielbar;

  /// No description provided for @gelaendeNurUeberServer.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Gerät kommen Karten nur über den Server. Höhendaten, Luftbild und manche Kartenarten liefert er nicht – davon ist nur zu sehen, was schon auf dem Gerät liegt.'**
  String get gelaendeNurUeberServer;

  /// No description provided for @bibRueckblick.
  ///
  /// In de, this message translates to:
  /// **'Rückblick'**
  String get bibRueckblick;

  /// No description provided for @bibKalender.
  ///
  /// In de, this message translates to:
  /// **'Kalender'**
  String get bibKalender;

  /// No description provided for @bibZuletzt.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt'**
  String get bibZuletzt;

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
  /// **'Noch nichts angesehen. Ein Foto zählt, sobald es zwei Sekunden im Betrachter stand.'**
  String get zuletztLeerAngesehen;

  /// No description provided for @zuletztLeerBearbeitet.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts bearbeitet.'**
  String get zuletztLeerBearbeitet;

  /// No description provided for @zuletztLeerGeteilt.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts geteilt.'**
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
  /// **'Was du ansiehst und teilst, merkt sich nur dieses Telefon. Gesperrte Fotos und die Gastansicht kommen nicht hinein.'**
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
  /// **'„Angesehen“ und „Geteilt“ werden auf diesem Telefon geleert. Die Fotos, Links und Albumteilungen bleiben.'**
  String get zuletztVerlaufLeerenText;

  /// No description provided for @bibRituale.
  ///
  /// In de, this message translates to:
  /// **'Rituale'**
  String get bibRituale;

  /// No description provided for @ritualeLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Ritual. Ein Ritual erinnert dich zur gewählten Zeit an ein Foto – jeden Sonntag denselben Blick aus dem Fenster, zum Geburtstag die Kinder an derselben Wand – und sammelt die Fotos in einem Album.'**
  String get ritualeLeer;

  /// No description provided for @ritualNeu.
  ///
  /// In de, this message translates to:
  /// **'Neues Ritual'**
  String get ritualNeu;

  /// No description provided for @ritualBearbeiten.
  ///
  /// In de, this message translates to:
  /// **'Ritual bearbeiten'**
  String get ritualBearbeiten;

  /// No description provided for @ritualBeenden.
  ///
  /// In de, this message translates to:
  /// **'Ritual beenden'**
  String get ritualBeenden;

  /// No description provided for @ritualBeendenFrage.
  ///
  /// In de, this message translates to:
  /// **'Das Ritual von „{name}“ beenden? Das Album und seine Fotos bleiben.'**
  String ritualBeendenFrage(String name);

  /// No description provided for @ritualBeendet.
  ///
  /// In de, this message translates to:
  /// **'Ritual beendet'**
  String get ritualBeendet;

  /// No description provided for @ritualGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Ritual gespeichert'**
  String get ritualGespeichert;

  /// No description provided for @ritualAlbumOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Album öffnen'**
  String get ritualAlbumOeffnen;

  /// No description provided for @ritualFotoAufnehmen.
  ///
  /// In de, this message translates to:
  /// **'Foto aufnehmen'**
  String get ritualFotoAufnehmen;

  /// No description provided for @ritualAlbum.
  ///
  /// In de, this message translates to:
  /// **'Album'**
  String get ritualAlbum;

  /// No description provided for @ritualNeuesAlbum.
  ///
  /// In de, this message translates to:
  /// **'Neues Album'**
  String get ritualNeuesAlbum;

  /// No description provided for @ritualName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get ritualName;

  /// No description provided for @ritualNameBeispiel.
  ///
  /// In de, this message translates to:
  /// **'z. B. Blick aus dem Fenster'**
  String get ritualNameBeispiel;

  /// No description provided for @ritualNameFehlt.
  ///
  /// In de, this message translates to:
  /// **'Gib dem Ritual einen Namen.'**
  String get ritualNameFehlt;

  /// No description provided for @ritualRhythmus.
  ///
  /// In de, this message translates to:
  /// **'Wie oft'**
  String get ritualRhythmus;

  /// No description provided for @ritualWoechentlich.
  ///
  /// In de, this message translates to:
  /// **'Wöchentlich'**
  String get ritualWoechentlich;

  /// No description provided for @ritualMonatlich.
  ///
  /// In de, this message translates to:
  /// **'Monatlich'**
  String get ritualMonatlich;

  /// No description provided for @ritualJaehrlich.
  ///
  /// In de, this message translates to:
  /// **'Jährlich'**
  String get ritualJaehrlich;

  /// No description provided for @ritualTageFehlen.
  ///
  /// In de, this message translates to:
  /// **'Wähle mindestens einen Wochentag.'**
  String get ritualTageFehlen;

  /// No description provided for @ritualTag.
  ///
  /// In de, this message translates to:
  /// **'Tag'**
  String get ritualTag;

  /// No description provided for @ritualTagHinweis.
  ///
  /// In de, this message translates to:
  /// **'In Monaten ohne diesen Tag erinnert das Ritual am letzten Tag des Monats.'**
  String get ritualTagHinweis;

  /// No description provided for @ritualMonat.
  ///
  /// In de, this message translates to:
  /// **'Monat'**
  String get ritualMonat;

  /// No description provided for @ritualUhrzeit.
  ///
  /// In de, this message translates to:
  /// **'Uhrzeit'**
  String get ritualUhrzeit;

  /// No description provided for @ritualErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Zur Uhrzeit kommt eine Mitteilung ohne Foto. Liegt vom Tag schon ein Foto im Album, entfällt sie. Fotos der Ritualkamera kommen über die Sicherung ins Album.'**
  String get ritualErklaerung;

  /// No description provided for @ritualTaeglich.
  ///
  /// In de, this message translates to:
  /// **'Jeden Tag um {uhrzeit}'**
  String ritualTaeglich(String uhrzeit);

  /// No description provided for @ritualBeschreibungWoche.
  ///
  /// In de, this message translates to:
  /// **'{tage} um {uhrzeit}'**
  String ritualBeschreibungWoche(String tage, String uhrzeit);

  /// No description provided for @ritualBeschreibungMonat.
  ///
  /// In de, this message translates to:
  /// **'Jeden Monat am {tag}. um {uhrzeit}'**
  String ritualBeschreibungMonat(int tag, String uhrzeit);

  /// No description provided for @ritualBeschreibungJahr.
  ///
  /// In de, this message translates to:
  /// **'Jedes Jahr am {datum} um {uhrzeit}'**
  String ritualBeschreibungJahr(String datum, String uhrzeit);

  /// No description provided for @ritualSerie.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =0{Noch keine Serie} =1{1 Termin in Folge} other{{n} Termine in Folge}}'**
  String ritualSerie(int n);

  /// No description provided for @ritualHeuteErledigt.
  ///
  /// In de, this message translates to:
  /// **'Heute erledigt'**
  String get ritualHeuteErledigt;

  /// No description provided for @ritualNaechstes.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Mal: {datum}, {uhrzeit}'**
  String ritualNaechstes(String datum, String uhrzeit);

  /// No description provided for @ritualMitteilungText.
  ///
  /// In de, this message translates to:
  /// **'Zeit für das Foto von heute.'**
  String get ritualMitteilungText;

  /// No description provided for @ritualMitteilungTitel.
  ///
  /// In de, this message translates to:
  /// **'Fotoritual'**
  String get ritualMitteilungTitel;

  /// No description provided for @ritualMitteilungenAus.
  ///
  /// In de, this message translates to:
  /// **'Mitteilungen sind aus – die Rituale erinnern nicht.'**
  String get ritualMitteilungenAus;

  /// No description provided for @ritualMitteilungenErlauben.
  ///
  /// In de, this message translates to:
  /// **'Erlauben'**
  String get ritualMitteilungenErlauben;

  /// No description provided for @ritualSicherungAus.
  ///
  /// In de, this message translates to:
  /// **'Die Sicherung ist aus. Fotos der Ritualkamera kommen erst ins Album, wenn sie läuft.'**
  String get ritualSicherungAus;

  /// No description provided for @ritualSicherungAlben.
  ///
  /// In de, this message translates to:
  /// **'Die Sicherung ist auf einzelne Alben des Telefons beschränkt. Liegt dort die Kamera nicht dabei, kommen Fotos der Ritualkamera nicht ins Album.'**
  String get ritualSicherungAlben;

  /// No description provided for @ritualKameraAusloesen.
  ///
  /// In de, this message translates to:
  /// **'Auslösen'**
  String get ritualKameraAusloesen;

  /// No description provided for @ritualKameraWechseln.
  ///
  /// In de, this message translates to:
  /// **'Kamera wechseln'**
  String get ritualKameraWechseln;

  /// No description provided for @ritualKameraVorlage.
  ///
  /// In de, this message translates to:
  /// **'Letztes Foto einblenden'**
  String get ritualKameraVorlage;

  /// No description provided for @ritualKeineKamera.
  ///
  /// In de, this message translates to:
  /// **'Dieses Gerät hat keine Kamera.'**
  String get ritualKeineKamera;

  /// No description provided for @ritualKeinKamerazugriff.
  ///
  /// In de, this message translates to:
  /// **'Die App darf die Kamera nicht nutzen. Das lässt sich in den Einstellungen des Telefons ändern.'**
  String get ritualKeinKamerazugriff;

  /// No description provided for @ritualFotoNichtGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Das Foto liess sich nicht in der Mediathek ablegen.'**
  String get ritualFotoNichtGespeichert;

  /// No description provided for @ritualFotoGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert – nach der Sicherung liegt es in „{album}“.'**
  String ritualFotoGespeichert(String album);

  /// No description provided for @ritualFotoOhneSicherung.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert. Ins Album kommt es, sobald die Sicherung läuft.'**
  String get ritualFotoOhneSicherung;

  /// No description provided for @rbFamilientage.
  ///
  /// In de, this message translates to:
  /// **'Familientage'**
  String get rbFamilientage;

  /// No description provided for @rbHeute.
  ///
  /// In de, this message translates to:
  /// **'Heute: {satz}'**
  String rbHeute(String satz);

  /// No description provided for @rbMorgen.
  ///
  /// In de, this message translates to:
  /// **'Morgen: {satz}'**
  String rbMorgen(String satz);

  /// No description provided for @rbInTagen.
  ///
  /// In de, this message translates to:
  /// **'In {n} Tagen: {satz}'**
  String rbInTagen(int n, String satz);

  /// No description provided for @rbGeburtstag.
  ///
  /// In de, this message translates to:
  /// **'{name} wird {jahre}'**
  String rbGeburtstag(String name, int jahre);

  /// No description provided for @rbGeburtstagVerstorben.
  ///
  /// In de, this message translates to:
  /// **'{name} wäre {jahre} geworden'**
  String rbGeburtstagVerstorben(String name, int jahre);

  /// No description provided for @rbTodestag.
  ///
  /// In de, this message translates to:
  /// **'{jahre, plural, =1{{name} starb vor einem Jahr} other{{name} starb vor {jahre} Jahren}}'**
  String rbTodestag(String name, int jahre);

  /// No description provided for @rbHochzeitstag.
  ///
  /// In de, this message translates to:
  /// **'{jahre}. Hochzeitstag von {name}'**
  String rbHochzeitstag(String name, int jahre);

  /// No description provided for @rbJahr.
  ///
  /// In de, this message translates to:
  /// **'Dein Jahr {jahr}'**
  String rbJahr(Object jahr);

  /// No description provided for @rbJahrUntertitel.
  ///
  /// In de, this message translates to:
  /// **'In Zahlen und Bildern – mit Personen, Reisen und den besten Fotos'**
  String get rbJahrUntertitel;

  /// No description provided for @rbGemerkt.
  ///
  /// In de, this message translates to:
  /// **'Gemerkt'**
  String get rbGemerkt;

  /// No description provided for @rbVergessen.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr merken'**
  String get rbVergessen;

  /// No description provided for @rbMerken.
  ///
  /// In de, this message translates to:
  /// **'Merken'**
  String get rbMerken;

  /// No description provided for @rbSilvester.
  ///
  /// In de, this message translates to:
  /// **'Silvester'**
  String get rbSilvester;

  /// No description provided for @rbOstern.
  ///
  /// In de, this message translates to:
  /// **'Ostern'**
  String get rbOstern;

  /// No description provided for @rbPfingsten.
  ///
  /// In de, this message translates to:
  /// **'Pfingsten'**
  String get rbPfingsten;

  /// No description provided for @rbWeihnachten.
  ///
  /// In de, this message translates to:
  /// **'Weihnachten'**
  String get rbWeihnachten;

  /// No description provided for @rbFeiertag.
  ///
  /// In de, this message translates to:
  /// **'{fest} über die Jahre'**
  String rbFeiertag(String fest);

  /// No description provided for @rbFeiertagKopf.
  ///
  /// In de, this message translates to:
  /// **'{fest} {von}–{bis}'**
  String rbFeiertagKopf(String fest, String von, String bis);

  /// No description provided for @rbLetzteTage.
  ///
  /// In de, this message translates to:
  /// **'Die letzten zwei Wochen'**
  String get rbLetzteTage;

  /// No description provided for @rbKeine.
  ///
  /// In de, this message translates to:
  /// **'An keinem der letzten vierzehn Tage gibt es Fotos aus früheren Jahren.'**
  String get rbKeine;

  /// No description provided for @rbTagVorJahren.
  ///
  /// In de, this message translates to:
  /// **'{datum} · {n, plural, =1{vor einem Jahr} other{vor {n} Jahren}}'**
  String rbTagVorJahren(String datum, int n);

  /// No description provided for @rbSchoensteReisen.
  ///
  /// In de, this message translates to:
  /// **'Die schönsten Reisen'**
  String get rbSchoensteReisen;

  /// No description provided for @rbReise.
  ///
  /// In de, this message translates to:
  /// **'{jahr} · {n, plural, =1{1 Lieblingsfoto} other{{n} Lieblingsfotos}}'**
  String rbReise(Object jahr, int n);

  /// No description provided for @jrVorjahr.
  ///
  /// In de, this message translates to:
  /// **'Vorjahr'**
  String get jrVorjahr;

  /// No description provided for @jrFolgejahr.
  ///
  /// In de, this message translates to:
  /// **'Folgejahr'**
  String get jrFolgejahr;

  /// No description provided for @jrLeer.
  ///
  /// In de, this message translates to:
  /// **'Aus {jahr} gibt es keine Aufnahmen.'**
  String jrLeer(Object jahr);

  /// No description provided for @jrFotos.
  ///
  /// In de, this message translates to:
  /// **'Fotos'**
  String get jrFotos;

  /// No description provided for @jrVideos.
  ///
  /// In de, this message translates to:
  /// **'Videos'**
  String get jrVideos;

  /// No description provided for @jrTage.
  ///
  /// In de, this message translates to:
  /// **'Tage mit Fotos'**
  String get jrTage;

  /// No description provided for @jrLaender.
  ///
  /// In de, this message translates to:
  /// **'Länder'**
  String get jrLaender;

  /// No description provided for @jrOrte.
  ///
  /// In de, this message translates to:
  /// **'Orte'**
  String get jrOrte;

  /// No description provided for @jrStaerksterMonat.
  ///
  /// In de, this message translates to:
  /// **'stärkster Monat'**
  String get jrStaerksterMonat;

  /// No description provided for @jrAuswahl.
  ///
  /// In de, this message translates to:
  /// **'Die besten Fotos'**
  String get jrAuswahl;

  /// No description provided for @jrPersonen.
  ///
  /// In de, this message translates to:
  /// **'Am häufigsten dabei'**
  String get jrPersonen;

  /// No description provided for @jrReisen.
  ///
  /// In de, this message translates to:
  /// **'Reisen'**
  String get jrReisen;

  /// No description provided for @jrFotosAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Foto} other{{n} Fotos}}'**
  String jrFotosAnzahl(int n);

  /// No description provided for @jrVideosAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Video} other{{n} Videos}}'**
  String jrVideosAnzahl(int n);

  /// No description provided for @jrTageAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Tag} other{{n} Tage}}'**
  String jrTageAnzahl(int n);

  /// No description provided for @jrLaenderAnzahl.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Land} other{{n} Länder}}'**
  String jrLaenderAnzahl(int n);

  /// Karte „Dein Jahr“ oben in der Zeitleiste zum Jahresende (#684), unter den Zahlen.
  ///
  /// In de, this message translates to:
  /// **'Höhepunkte, die besten Fotos und dein Jahresfilm'**
  String get jahresendeHinweis;

  /// No description provided for @jahresendeOeffnen.
  ///
  /// In de, this message translates to:
  /// **'Jahresrückblick öffnen'**
  String get jahresendeOeffnen;

  /// No description provided for @jahresendeAusblenden.
  ///
  /// In de, this message translates to:
  /// **'Karte ausblenden'**
  String get jahresendeAusblenden;

  /// No description provided for @jahresendeAusgeblendet.
  ///
  /// In de, this message translates to:
  /// **'Den Jahresrückblick findest du weiter unter {bibliothek} › {rueckblick}.'**
  String jahresendeAusgeblendet(String bibliothek, String rueckblick);

  /// Jahresrückblick (#686): Überschrift über den Karten mit den Höhepunkten und Rekorden des Jahres.
  ///
  /// In de, this message translates to:
  /// **'Höhepunkte'**
  String get jrHoehepunkte;

  /// No description provided for @jrStaerksterTag.
  ///
  /// In de, this message translates to:
  /// **'Tag mit den meisten Aufnahmen'**
  String get jrStaerksterTag;

  /// Darunter die Länder (oder Orte), die es in keinem früheren Jahr gab.
  ///
  /// In de, this message translates to:
  /// **'Zum ersten Mal in'**
  String get jrZumErstenMal;

  /// No description provided for @jrNeueOrte.
  ///
  /// In de, this message translates to:
  /// **'Neue Orte: {orte}'**
  String jrNeueOrte(String orte);

  /// No description provided for @jrVergleich.
  ///
  /// In de, this message translates to:
  /// **'Im Vergleich zu {jahr}'**
  String jrVergleich(Object jahr);

  /// No description provided for @jrHaeufigsteImBild.
  ///
  /// In de, this message translates to:
  /// **'Am häufigsten im Bild'**
  String get jrHaeufigsteImBild;

  /// No description provided for @jrLaengsteReise.
  ///
  /// In de, this message translates to:
  /// **'Längste Reise'**
  String get jrLaengsteReise;

  /// Jahresrückblick (#685): Knopf für das Video mit Monatskapiteln und Schlusskarte.
  ///
  /// In de, this message translates to:
  /// **'Jahresfilm erstellen'**
  String get jrFilmErstellen;

  /// Titel des Dialogs, der Seite mit dem fertigen Video und Name der Videodatei.
  ///
  /// In de, this message translates to:
  /// **'Jahresfilm {jahr}'**
  String jrFilmTitel(Object jahr);

  /// Unter der Jahreszahl auf der Titelkarte des Jahresfilms.
  ///
  /// In de, this message translates to:
  /// **'Ein Jahr in Bildern'**
  String get jrFilmUntertitel;

  /// No description provided for @jrFilmUmfang.
  ///
  /// In de, this message translates to:
  /// **'Ein Kapitel je Monat mit den besten Fotos, am Ende die Zahlen des Jahres – {n, plural, =1{1 Foto} other{{n} Fotos}}, Länge {dauer} min.'**
  String jrFilmUmfang(int n, String dauer);

  /// Jahresrückblick (#687): je Monat das beste Foto in einem Raster, gezeichnet vom Server.
  ///
  /// In de, this message translates to:
  /// **'Collage „12 Monate“'**
  String get jrCollage;

  /// No description provided for @jrCollageGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Collage gespeichert – sie steht in der Zeitleiste am {datum}.'**
  String jrCollageGespeichert(String datum);

  /// No description provided for @kalLeer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Fotos oder Videos.'**
  String get kalLeer;

  /// No description provided for @sucheAlsAlbum.
  ///
  /// In de, this message translates to:
  /// **'Als intelligentes Album merken'**
  String get sucheAlsAlbum;

  /// No description provided for @sucheAlsAlbumGemerkt.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ steht jetzt unter Alben.'**
  String sucheAlsAlbumGemerkt(String name);

  /// No description provided for @albenIntelligent.
  ///
  /// In de, this message translates to:
  /// **'Intelligente Alben'**
  String get albenIntelligent;

  /// No description provided for @albenIntelligentHinweis.
  ///
  /// In de, this message translates to:
  /// **'Das Album zeigt immer, was die Suche gerade findet – auch Fotos, die erst später dazukommen.'**
  String get albenIntelligentHinweis;

  /// No description provided for @albenName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get albenName;

  /// No description provided for @albenMerken.
  ///
  /// In de, this message translates to:
  /// **'Merken'**
  String get albenMerken;

  /// No description provided for @albenLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Album löschen'**
  String get albenLoeschen;

  /// No description provided for @albenIntelligentLoeschen.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ löschen? Die Fotos bleiben, nur die gemerkte Suche geht.'**
  String albenIntelligentLoeschen(String name);

  /// No description provided for @betrachterGesichterZeigen.
  ///
  /// In de, this message translates to:
  /// **'Gesichter zeigen'**
  String get betrachterGesichterZeigen;

  /// No description provided for @betrachterGesichterAus.
  ///
  /// In de, this message translates to:
  /// **'Gesichter ausblenden'**
  String get betrachterGesichterAus;

  /// No description provided for @betrachterGesichtAufziehen.
  ///
  /// In de, this message translates to:
  /// **'Gesicht aufziehen'**
  String get betrachterGesichtAufziehen;

  /// No description provided for @betrachterAufziehenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Einen Rahmen um das Gesicht ziehen.'**
  String get betrachterAufziehenHinweis;

  /// No description provided for @betrachterRahmenZuKlein.
  ///
  /// In de, this message translates to:
  /// **'Der Rahmen ist zu klein – bitte um das ganze Gesicht ziehen.'**
  String get betrachterRahmenZuKlein;

  /// No description provided for @betrachterGesichtFehler.
  ///
  /// In de, this message translates to:
  /// **'Das Gesicht liess sich nicht anlegen – ist der Server erreichbar?'**
  String get betrachterGesichtFehler;

  /// No description provided for @betrachterNichtMehrDurchsuchen.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr nach Gesichtern durchsuchen'**
  String get betrachterNichtMehrDurchsuchen;

  /// No description provided for @betrachterWiederDurchsuchen.
  ///
  /// In de, this message translates to:
  /// **'Wieder nach Gesichtern durchsuchen'**
  String get betrachterWiederDurchsuchen;

  /// No description provided for @betrachterNichtMehrDurchsuchtHinweis.
  ///
  /// In de, this message translates to:
  /// **'Dieses Foto wird beim erneuten Durchsuchen übersprungen. Erkannte Gesichter bleiben.'**
  String get betrachterNichtMehrDurchsuchtHinweis;

  /// No description provided for @betrachterWiederDurchsuchtHinweis.
  ///
  /// In de, this message translates to:
  /// **'Dieses Foto wird wieder mitdurchsucht.'**
  String get betrachterWiederDurchsuchtHinweis;

  /// No description provided for @gesichterRahmenLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Rahmen löschen'**
  String get gesichterRahmenLoeschen;

  /// No description provided for @gesichterRahmenLoeschenFrage.
  ///
  /// In de, this message translates to:
  /// **'Diesen Rahmen löschen? Die Erkennung verschwindet überall.'**
  String get gesichterRahmenLoeschenFrage;

  /// No description provided for @gesichterAlleIgnorieren.
  ///
  /// In de, this message translates to:
  /// **'Alle unbenannten Gesichter ignorieren'**
  String get gesichterAlleIgnorieren;

  /// No description provided for @gesichterAlleIgnorierenHinweis.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Nichts mehr offen} =1{Ein Gesicht wandert nach „Ignoriert“} other{{anzahl} Gesichter wandern nach „Ignoriert“}}'**
  String gesichterAlleIgnorierenHinweis(int anzahl);

  /// No description provided for @gesichterAlleIgnoriertMeldung.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Es war nichts zu ignorieren.} =1{Ein Gesicht ignoriert. Unter „Ignoriert“ holst du einzelne zurück.} other{{anzahl} Gesichter ignoriert. Unter „Ignoriert“ holst du einzelne zurück.}}'**
  String gesichterAlleIgnoriertMeldung(int anzahl);

  /// No description provided for @gesichterAlleLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Alle unbenannten Erkennungen löschen'**
  String get gesichterAlleLoeschen;

  /// No description provided for @gesichterAlleLoeschenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Gibt Platz frei, kommt beim nächsten Scan aber wieder'**
  String get gesichterAlleLoeschenHinweis;

  /// No description provided for @gesichterAlleLoeschenTitel.
  ///
  /// In de, this message translates to:
  /// **'Erkennungen wirklich löschen?'**
  String get gesichterAlleLoeschenTitel;

  /// No description provided for @gesichterAlleLoeschenText.
  ///
  /// In de, this message translates to:
  /// **'Alle unbenannten Erkennungen werden samt ihrer Ausschnitte gelöscht – auch die bereits ignorierten. Benannte Personen bleiben unberührt.\n\nDas ist nicht dauerhaft: Der nächste Gesichts-Scan findet dieselben Stellen wieder. Wenn du sie dauerhaft loswerden willst, nimm stattdessen „Alle unbenannten Gesichter ignorieren“ – das überlebt auch einen erneuten Scan.'**
  String get gesichterAlleLoeschenText;

  /// No description provided for @gesichterLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get gesichterLoeschen;

  /// No description provided for @gesichterGeloeschtMeldung.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Es gab keine Erkennungen zum Löschen.} =1{Eine Erkennung gelöscht.} other{{anzahl} Erkennungen gelöscht.}}'**
  String gesichterGeloeschtMeldung(int anzahl);

  /// No description provided for @gesichterIgnoriert.
  ///
  /// In de, this message translates to:
  /// **'Ignoriert'**
  String get gesichterIgnoriert;

  /// No description provided for @gesichterIgnoriertErste.
  ///
  /// In de, this message translates to:
  /// **'Die ersten {n} von {gesamt} ignorierten Gesichtern'**
  String gesichterIgnoriertErste(int n, int gesamt);

  /// No description provided for @gesichterKeineIgnorierten.
  ///
  /// In de, this message translates to:
  /// **'Keine ignorierten Gesichter.'**
  String get gesichterKeineIgnorierten;

  /// No description provided for @gesichterZurueckholen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Zurückholen} other{{anzahl} zurückholen}}'**
  String gesichterZurueckholen(int anzahl);

  /// No description provided for @gesichterZurueckgeholt.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} zurückgeholt'**
  String gesichterZurueckgeholt(int anzahl);

  /// No description provided for @betrachterUnbenannteIgnorieren.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Keine unbenannten Gesichter} =1{Unbenanntes Gesicht ignorieren} other{{anzahl} unbenannte Gesichter ignorieren}}'**
  String betrachterUnbenannteIgnorieren(int anzahl);

  /// No description provided for @betrachterUnbenannteLoeschen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =0{Keine unbenannten Erkennungen} =1{Unbenannte Erkennung löschen} other{{anzahl} unbenannte Erkennungen löschen}}'**
  String betrachterUnbenannteLoeschen(int anzahl);

  /// No description provided for @betrachterUnbenannteLoeschenFrage.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Die unbenannte Erkennung auf diesem Foto löschen? Benannte Gesichter bleiben.} other{Die {anzahl} unbenannten Erkennungen auf diesem Foto löschen? Benannte Gesichter bleiben.}}'**
  String betrachterUnbenannteLoeschenFrage(int anzahl);

  /// No description provided for @ansichtReihenfolge.
  ///
  /// In de, this message translates to:
  /// **'Reihenfolge'**
  String get ansichtReihenfolge;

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

  /// No description provided for @ansichtNurMonate.
  ///
  /// In de, this message translates to:
  /// **'Nur nach Monaten gliedern'**
  String get ansichtNurMonate;

  /// No description provided for @ansichtNachTagen.
  ///
  /// In de, this message translates to:
  /// **'Nach Tagen gliedern'**
  String get ansichtNachTagen;

  /// No description provided for @ansichtReihen.
  ///
  /// In de, this message translates to:
  /// **'Bündige Reihen – jedes Foto in seinem Format'**
  String get ansichtReihen;

  /// No description provided for @ansichtQuadrate.
  ///
  /// In de, this message translates to:
  /// **'Quadratisches Raster'**
  String get ansichtQuadrate;

  /// No description provided for @ansichtKleiner.
  ///
  /// In de, this message translates to:
  /// **'Kleinere Kacheln – mehr Monate auf einmal'**
  String get ansichtKleiner;

  /// No description provided for @ansichtGroesser.
  ///
  /// In de, this message translates to:
  /// **'Grössere Kacheln'**
  String get ansichtGroesser;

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

  /// No description provided for @ansichtGliederung.
  ///
  /// In de, this message translates to:
  /// **'Gliederung'**
  String get ansichtGliederung;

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

  /// No description provided for @listeOhneKamera.
  ///
  /// In de, this message translates to:
  /// **'Ohne Kameraangabe'**
  String get listeOhneKamera;

  /// No description provided for @listeGeschaetzt.
  ///
  /// In de, this message translates to:
  /// **'geschätzt'**
  String get listeGeschaetzt;

  /// No description provided for @listeFoto.
  ///
  /// In de, this message translates to:
  /// **'Foto'**
  String get listeFoto;

  /// No description provided for @listeVideo.
  ///
  /// In de, this message translates to:
  /// **'Video'**
  String get listeVideo;

  /// No description provided for @ansichtJahre.
  ///
  /// In de, this message translates to:
  /// **'Jahre'**
  String get ansichtJahre;

  /// No description provided for @auswahlVergleichen.
  ///
  /// In de, this message translates to:
  /// **'Vergleichen'**
  String get auswahlVergleichen;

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

  /// No description provided for @eigenCodesUebrig.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =0{Keine Codes mehr übrig} =1{Noch ein Code übrig} other{Noch {n} Codes übrig}}'**
  String eigenCodesUebrig(int n);

  /// No description provided for @eigenCodesNeu.
  ///
  /// In de, this message translates to:
  /// **'Neue Codes erzeugen'**
  String get eigenCodesNeu;

  /// No description provided for @eigenCodesHinweis.
  ///
  /// In de, this message translates to:
  /// **'Mit einem Code aus der Authenticator-App bestätigen. Die bisherigen Wiederherstellungscodes gelten danach nicht mehr.'**
  String get eigenCodesHinweis;

  /// No description provided for @eigenCodesHinweisPasswort.
  ///
  /// In de, this message translates to:
  /// **'Mit dem Passwort und einem Code aus der Authenticator-App bestätigen. Die bisherigen Wiederherstellungscodes gelten danach nicht mehr.'**
  String get eigenCodesHinweisPasswort;

  /// No description provided for @eigenCodesFertig.
  ///
  /// In de, this message translates to:
  /// **'Jeder Code gilt einmal, wenn die Authenticator-App fehlt. Bitte sicher aufbewahren, etwa im Passwortmanager – die bisherigen gelten nicht mehr.'**
  String get eigenCodesFertig;

  /// No description provided for @eigenCodesKopiert.
  ///
  /// In de, this message translates to:
  /// **'Kopiert'**
  String get eigenCodesKopiert;

  /// No description provided for @bibAufnahmedaten.
  ///
  /// In de, this message translates to:
  /// **'Aufnahmedaten'**
  String get bibAufnahmedaten;

  /// No description provided for @datenPruefen.
  ///
  /// In de, this message translates to:
  /// **'Neu prüfen'**
  String get datenPruefen;

  /// No description provided for @datenPrueft.
  ///
  /// In de, this message translates to:
  /// **'Prüfe …'**
  String get datenPrueft;

  /// No description provided for @datenKeine.
  ///
  /// In de, this message translates to:
  /// **'Alle Aufnahmedaten passen zu ihren Dateinamen.'**
  String get datenKeine;

  /// No description provided for @datenHinweis.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Bei einer Aufnahme nennt der Dateiname ein anderes Datum. Übernommen wird nur das Datum in der Bibliothek; die Datei bleibt unverändert.} other{Bei {n} Aufnahmen nennt der Dateiname ein anderes Datum. Übernommen wird nur das Datum in der Bibliothek; die Dateien bleiben unverändert.}}'**
  String datenHinweis(int n);

  /// No description provided for @datenUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'{n} übernehmen'**
  String datenUebernehmen(int n);

  /// No description provided for @datenFrage.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Das Datum dieser Aufnahme übernehmen?} other{Das Datum von {n} Aufnahmen übernehmen?}}'**
  String datenFrage(int n);

  /// No description provided for @datenLautName.
  ///
  /// In de, this message translates to:
  /// **'laut Dateiname'**
  String get datenLautName;

  /// No description provided for @datenLautDatei.
  ///
  /// In de, this message translates to:
  /// **'laut Datei und Dateiname'**
  String get datenLautDatei;

  /// No description provided for @datenNurTag.
  ///
  /// In de, this message translates to:
  /// **'nur der Tag, bleibt geschätzt'**
  String get datenNurTag;

  /// No description provided for @datenGeschaetzt.
  ///
  /// In de, this message translates to:
  /// **'geschätzt'**
  String get datenGeschaetzt;

  /// No description provided for @datenOhneServer.
  ///
  /// In de, this message translates to:
  /// **'Die Prüfung läuft auf dem Server – dafür braucht es eine Verbindung.'**
  String get datenOhneServer;

  /// No description provided for @anmeldenPasskey.
  ///
  /// In de, this message translates to:
  /// **'Mit Passkey anmelden'**
  String get anmeldenPasskey;

  /// No description provided for @anmeldenPasskeyUnbekannt.
  ///
  /// In de, this message translates to:
  /// **'Dieser Server kennt noch keine Passkeys.'**
  String get anmeldenPasskeyUnbekannt;

  /// No description provided for @anmeldenPasskeySeite.
  ///
  /// In de, this message translates to:
  /// **'Angemeldet. Zurück zur App – dieses Fenster lässt sich schliessen.'**
  String get anmeldenPasskeySeite;

  /// No description provided for @anmeldenPasskeyAbgebrochen.
  ///
  /// In de, this message translates to:
  /// **'Die Anmeldung mit Passkey wurde nicht abgeschlossen.'**
  String get anmeldenPasskeyAbgebrochen;

  /// No description provided for @eigenPasskeys.
  ///
  /// In de, this message translates to:
  /// **'Passkeys'**
  String get eigenPasskeys;

  /// No description provided for @eigenPasskeysText.
  ///
  /// In de, this message translates to:
  /// **'Ein Passkey meldet ohne Passwort an – mit Gesicht, Fingerabdruck oder Gerätecode. Er gilt nur für die Adresse dieses Servers, und auf ihn folgt kein TOTP-Code.'**
  String get eigenPasskeysText;

  /// No description provided for @eigenPasskeyHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Passkey hinzufügen'**
  String get eigenPasskeyHinzufuegen;

  /// No description provided for @eigenPasskeyImBrowser.
  ///
  /// In de, this message translates to:
  /// **'Der Passkey wird im Browser angelegt.'**
  String get eigenPasskeyImBrowser;

  /// No description provided for @eigenPasskeyAngelegt.
  ///
  /// In de, this message translates to:
  /// **'Der Passkey ist angelegt.'**
  String get eigenPasskeyAngelegt;

  /// No description provided for @eigenPasskeyNieBenutzt.
  ///
  /// In de, this message translates to:
  /// **'noch nie benutzt'**
  String get eigenPasskeyNieBenutzt;

  /// No description provided for @eigenPasskeyEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get eigenPasskeyEntfernen;

  /// No description provided for @eigenPasskeyEntfernenFrage.
  ///
  /// In de, this message translates to:
  /// **'Den Passkey „{name}“ entfernen? Auf dem Gerät bleibt er liegen, anmelden lässt sich damit nicht mehr.'**
  String eigenPasskeyEntfernenFrage(String name);

  /// No description provided for @datierungTitel.
  ///
  /// In de, this message translates to:
  /// **'Alte Fotos zeitlich einordnen'**
  String get datierungTitel;

  /// No description provided for @datierungEinleitung.
  ///
  /// In de, this message translates to:
  /// **'Diese Fotos tragen kein echtes Aufnahmedatum – geraten beim Import oder vom Scanner gesetzt – und sehen alt aus. Die Bildsuche schätzt daraus das Jahrzehnt. Ist die Spanne zu breit, weiß das Modell es nicht, und es gibt nichts zu übernehmen. Übernommen wird die Mitte des Jahres; das Datum bleibt als geschätzt markiert.'**
  String get datierungEinleitung;

  /// No description provided for @datierungOhneModell.
  ///
  /// In de, this message translates to:
  /// **'Für die Schätzung braucht der Server das Modell der Bildsuche (CLIP).'**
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

  /// No description provided for @datierungAlle.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Schätzung übernehmen} other{{anzahl} Schätzungen übernehmen}}'**
  String datierungAlle(int anzahl);

  /// No description provided for @angabenNameNennt.
  ///
  /// In de, this message translates to:
  /// **'Der Dateiname nennt {d}'**
  String angabenNameNennt(String d);

  /// No description provided for @angabenDateiNennt.
  ///
  /// In de, this message translates to:
  /// **'Datei und Dateiname nennen {d}'**
  String angabenDateiNennt(String d);

  /// No description provided for @angabenUebernehmen.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get angabenUebernehmen;

  /// No description provided for @jetztAus.
  ///
  /// In de, this message translates to:
  /// **'Die automatische Sicherung ist ausgeschaltet.'**
  String get jetztAus;

  /// No description provided for @jetztEinrichten.
  ///
  /// In de, this message translates to:
  /// **'Einrichten'**
  String get jetztEinrichten;

  /// No description provided for @jetztWartetWlan.
  ///
  /// In de, this message translates to:
  /// **'Kein WLAN – eingestellt ist „Nur im WLAN“.'**
  String get jetztWartetWlan;

  /// No description provided for @jetztMobil.
  ///
  /// In de, this message translates to:
  /// **'Mobil sichern'**
  String get jetztMobil;

  /// No description provided for @jetztTeils.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme gesichert} other{{n} Aufnahmen gesichert}}, {f} nicht'**
  String jetztTeils(int n, int f);

  /// No description provided for @jetztDetails.
  ///
  /// In de, this message translates to:
  /// **'Details'**
  String get jetztDetails;

  /// No description provided for @jetztGesichert.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme gesichert} other{{n} Aufnahmen gesichert}}'**
  String jetztGesichert(int n);

  /// No description provided for @jetztAllesSicher.
  ///
  /// In de, this message translates to:
  /// **'Alles ist gesichert.'**
  String get jetztAllesSicher;

  /// No description provided for @einstSicherung.
  ///
  /// In de, this message translates to:
  /// **'Automatisch hochladen'**
  String get einstSicherung;

  /// No description provided for @einstSicherungText.
  ///
  /// In de, this message translates to:
  /// **'Neue Fotos und Videos dieses Geräts gehen von selbst zum Server. Gilt nur für dieses Gerät.'**
  String get einstSicherungText;

  /// No description provided for @loeschenAuchTelefon.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Auch aus der Fotomediathek dieses Geräts löschen} other{{n} davon auch aus der Fotomediathek dieses Geräts löschen}}'**
  String loeschenAuchTelefon(int n);

  /// No description provided for @loeschenAuchTelefonHinweis.
  ///
  /// In de, this message translates to:
  /// **'Das Gerät fragt gleich selbst noch einmal nach. In der Galerie liegen sie danach 30 Tage im Papierkorb.'**
  String get loeschenAuchTelefonHinweis;

  /// No description provided for @loeschenAuchTelefonHinweisIos.
  ///
  /// In de, this message translates to:
  /// **'Das Gerät fragt gleich selbst noch einmal nach. Mit iCloud-Fotos verschwinden sie auch aus iCloud und von deinen anderen Geräten, etwa aus Fotos am Mac. In Fotos liegen sie danach 30 Tage unter „Zuletzt gelöscht“.'**
  String get loeschenAuchTelefonHinweisIos;

  /// No description provided for @loeschenAuchTelefonHinweisAndroid10.
  ///
  /// In de, this message translates to:
  /// **'Android 10 fragt bei jeder Aufnahme einzeln nach, darum gehen höchstens {n} auf einmal. Einen Papierkorb gibt es dort nicht.'**
  String loeschenAuchTelefonHinweisAndroid10(int n);

  /// No description provided for @loeschenAuchTelefonHinweisAndroidAlt.
  ///
  /// In de, this message translates to:
  /// **'Diese Android-Version fragt nicht noch einmal nach und hat keinen Papierkorb: Vom Gerät sind sie dann endgültig weg.'**
  String get loeschenAuchTelefonHinweisAndroidAlt;

  /// No description provided for @vomTelefonGeloescht.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =0{Vom Gerät nichts gelöscht} =1{1 Aufnahme auch vom Gerät gelöscht} other{{n} Aufnahmen auch vom Gerät gelöscht}}'**
  String vomTelefonGeloescht(int n);

  /// No description provided for @vomGeraetFehler.
  ///
  /// In de, this message translates to:
  /// **'Vom Gerät ließ sich nichts löschen: Das System hat es abgelehnt. Die Aufnahmen liegen dort weiter.'**
  String get vomGeraetFehler;

  /// No description provided for @vomGeraetRest.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 weitere bleibt vorerst auf dem Gerät – Android 10 fragt bei jeder einzeln.} other{{n} weitere bleiben vorerst auf dem Gerät – Android 10 fragt bei jeder einzeln.}}'**
  String vomGeraetRest(int n);

  /// No description provided for @sicherungVomTelefon.
  ///
  /// In de, this message translates to:
  /// **'Beim Löschen auch vom Gerät löschen'**
  String get sicherungVomTelefon;

  /// No description provided for @sicherungVomTelefonHinweis.
  ///
  /// In de, this message translates to:
  /// **'Für Fotos, die dieses Gerät gesichert hat. Die Rückfrage beim Löschen zeigt das Häkchen so voreingestellt.'**
  String get sicherungVomTelefonHinweis;

  /// No description provided for @sicherungPapierkorbTelefon.
  ///
  /// In de, this message translates to:
  /// **'Gelöschtes auch vom Gerät entfernen'**
  String get sicherungPapierkorbTelefon;

  /// No description provided for @sicherungPapierkorbTelefonHinweis.
  ///
  /// In de, this message translates to:
  /// **'Was in Photo Vault im Papierkorb liegt – auch auf einem anderen Gerät gelöscht – aus der Fotomediathek dieses Geräts löschen.'**
  String get sicherungPapierkorbTelefonHinweis;

  /// No description provided for @sicherungPapierkorbTelefonNichts.
  ///
  /// In de, this message translates to:
  /// **'Nichts zu entfernen: Kein Foto aus dem Papierkorb liegt noch auf dem Gerät.'**
  String get sicherungPapierkorbTelefonNichts;

  /// No description provided for @sicherungPapierkorbTelefonText.
  ///
  /// In de, this message translates to:
  /// **'Diese Aufnahmen liegen in Photo Vault im Papierkorb.'**
  String get sicherungPapierkorbTelefonText;

  /// No description provided for @lokalVomTelefonLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Vom Gerät löschen'**
  String get lokalVomTelefonLoeschen;

  /// No description provided for @lokalLoeschenFrage.
  ///
  /// In de, this message translates to:
  /// **'Diese Aufnahme ist noch nicht gesichert und liegt nur auf dem Gerät. Diese Android-Version fragt nicht noch einmal nach: Sie ist dann endgültig weg.'**
  String get lokalLoeschenFrage;

  /// No description provided for @teilenOriginal.
  ///
  /// In de, this message translates to:
  /// **'Original'**
  String get teilenOriginal;

  /// No description provided for @teilenOriginalHinweis.
  ///
  /// In de, this message translates to:
  /// **'Die Datei, wie sie aufgenommen wurde – auch RAW und Video.'**
  String get teilenOriginalHinweis;

  /// No description provided for @teilenPrivatzone.
  ///
  /// In de, this message translates to:
  /// **'Aus einer Privatzone ohne Ort.'**
  String get teilenPrivatzone;

  /// No description provided for @teilenPrivatzoneVideo.
  ///
  /// In de, this message translates to:
  /// **'Dieses Video liegt in einer Privatzone. Sein Ort lässt sich nicht entfernen, darum wird es nicht geteilt.'**
  String get teilenPrivatzoneVideo;

  /// No description provided for @teilenPrivatzoneAusgelassen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Video aus einer Privatzone bleibt aussen vor – sein Ort lässt sich nicht entfernen.} other{{n} Videos aus einer Privatzone bleiben aussen vor – ihr Ort lässt sich nicht entfernen.}}'**
  String teilenPrivatzoneAusgelassen(int n);

  /// No description provided for @jpegVolleGroesse.
  ///
  /// In de, this message translates to:
  /// **'JPEG – volle Grösse'**
  String get jpegVolleGroesse;

  /// No description provided for @jpegKante.
  ///
  /// In de, this message translates to:
  /// **'JPEG – {kante} px'**
  String jpegKante(int kante);

  /// No description provided for @teilenJpegHinweis.
  ///
  /// In de, this message translates to:
  /// **'Mit der Bearbeitung. Datum und Kamera kommen mit, der Ort nicht.'**
  String get teilenJpegHinweis;

  /// No description provided for @teilenOhneVideos.
  ///
  /// In de, this message translates to:
  /// **'Videos bleiben aussen vor.'**
  String get teilenOhneVideos;

  /// No description provided for @teilenWandelt.
  ///
  /// In de, this message translates to:
  /// **'Die Fotos werden als JPEG geholt …'**
  String get teilenWandelt;

  /// No description provided for @teilenJpegAusOriginal.
  ///
  /// In de, this message translates to:
  /// **'Entwickelte Fotos rechnet der Server dafür aus dem Original – bei grossen Fotos kann das eine Weile dauern.'**
  String get teilenJpegAusOriginal;

  /// No description provided for @teilenJpegGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Entwickelte Fotos kommen von diesem Server in ihrer gespeicherten Entwicklung, höchstens 4096 px.'**
  String get teilenJpegGespeichert;

  /// No description provided for @teilenEntwickelt.
  ///
  /// In de, this message translates to:
  /// **'Das Foto wird aus dem Original entwickelt … {prozent} %'**
  String teilenEntwickelt(int prozent);

  /// No description provided for @teilenEntwickeltVon.
  ///
  /// In de, this message translates to:
  /// **'Foto {nummer} von {anzahl} wird aus dem Original entwickelt … {prozent} %'**
  String teilenEntwickeltVon(int nummer, int anzahl, int prozent);

  /// No description provided for @teilenNurGespeichert.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Foto kam in seiner gespeicherten Entwicklung (höchstens 4096 px): Die Entwicklung liess sich nicht aus dem Original rechnen, etwa weil das Original, eine Maske oder die Farbtabelle fehlt.} other{{n} Fotos kamen in ihrer gespeicherten Entwicklung (höchstens 4096 px): Die Entwicklung liess sich nicht aus dem Original rechnen, etwa weil das Original, eine Maske oder die Farbtabelle fehlt.}}'**
  String teilenNurGespeichert(int n);

  /// No description provided for @teilenNurGespeichertWeil.
  ///
  /// In de, this message translates to:
  /// **'Das Foto kam in seiner gespeicherten Entwicklung (höchstens 4096 px). {grund}'**
  String teilenNurGespeichertWeil(String grund);

  /// No description provided for @teilenGrundMaske.
  ///
  /// In de, this message translates to:
  /// **'Eine Maske fehlt.'**
  String get teilenGrundMaske;

  /// No description provided for @teilenGrundFarbtabelle.
  ///
  /// In de, this message translates to:
  /// **'Die Farbtabelle fehlt.'**
  String get teilenGrundFarbtabelle;

  /// No description provided for @teilenGrundOriginal.
  ///
  /// In de, this message translates to:
  /// **'Das Original fehlt.'**
  String get teilenGrundOriginal;

  /// No description provided for @teilenGrundNichtLesbar.
  ///
  /// In de, this message translates to:
  /// **'Der Server kann das Original nicht lesen.'**
  String get teilenGrundNichtLesbar;

  /// No description provided for @teilenGrundZuGross.
  ///
  /// In de, this message translates to:
  /// **'Das Original ist zu gross.'**
  String get teilenGrundZuGross;

  /// No description provided for @teilenGrundZeit.
  ///
  /// In de, this message translates to:
  /// **'Die Rechnung dauerte zu lange.'**
  String get teilenGrundZeit;

  /// No description provided for @teilenGrundFremd.
  ///
  /// In de, this message translates to:
  /// **'Die Entwicklung stammt nicht aus den Reglern, etwa aus darktable.'**
  String get teilenGrundFremd;

  /// No description provided for @abgabeTitel.
  ///
  /// In de, this message translates to:
  /// **'Für eine andere App'**
  String get abgabeTitel;

  /// No description provided for @abgabeFuer.
  ///
  /// In de, this message translates to:
  /// **'Für {app}'**
  String abgabeFuer(String app);

  /// No description provided for @abgabeOhneOrt.
  ///
  /// In de, this message translates to:
  /// **'Ohne Ort'**
  String get abgabeOhneOrt;

  /// No description provided for @abgabeOhneOrtHinweis.
  ///
  /// In de, this message translates to:
  /// **'Fotos als JPEG mit der Bearbeitung, Videos als MP4. Datum und Kamera kommen bei Fotos mit, der Ort nie.'**
  String get abgabeOhneOrtHinweis;

  /// No description provided for @abgabeOriginalHinweis.
  ///
  /// In de, this message translates to:
  /// **'Wie aufgenommen, mit Ort. Aus einer Privatzone Fotos ohne Ort, Videos von dort gar nicht.'**
  String get abgabeOriginalHinweis;

  /// No description provided for @abgabeNurOhneOrt.
  ///
  /// In de, this message translates to:
  /// **'Die App nimmt nur einzelne Formate: Fotos kommen als JPEG, Videos als MP4, beide ohne Ort.'**
  String get abgabeNurOhneOrt;

  /// No description provided for @abgabeUebergeben.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 übergeben} other{{n} übergeben}}'**
  String abgabeUebergeben(int n);

  /// No description provided for @abgabeLaedt.
  ///
  /// In de, this message translates to:
  /// **'Lade {nr} von {von} …'**
  String abgabeLaedt(int nr, int von);

  /// No description provided for @abgabeWandelt.
  ///
  /// In de, this message translates to:
  /// **'Der Server wandelt das Video um …'**
  String get abgabeWandelt;

  /// No description provided for @abgabeTeils.
  ///
  /// In de, this message translates to:
  /// **'{geladen} von {von} sind da, die übrigen kamen nicht vom Server. Nur diese übergeben?'**
  String abgabeTeils(int geladen, int von);

  /// No description provided for @abgabeHeikelText.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Foto könnte heikel sein – etwa ohne Kleidung oder ein Kind in Badekleidung. Wer die Datei bekommt, kann sie weitergeben.} other{{n} Fotos könnten heikel sein – etwa ohne Kleidung oder Kinder in Badekleidung. Wer die Dateien bekommt, kann sie weitergeben.}}'**
  String abgabeHeikelText(int n);

  /// No description provided for @abgabeNichtAngemeldet.
  ///
  /// In de, this message translates to:
  /// **'Photo Vault ist auf diesem Gerät mit keinem Server verbunden. Öffne die App und melde dich an, dann stehen die Fotos aus dem Archiv hier zur Wahl.'**
  String get abgabeNichtAngemeldet;

  /// No description provided for @abgabeOhneNetz.
  ///
  /// In de, this message translates to:
  /// **'Der Server ist nicht zu erreichen. Die Fotos aus dem Archiv kommen von dort: mit dem Internet oder dem Heimnetz verbinden und erneut versuchen.'**
  String get abgabeOhneNetz;

  /// No description provided for @abgabeErneut.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get abgabeErneut;

  /// No description provided for @abgabeNichtsPassend.
  ///
  /// In de, this message translates to:
  /// **'Diese App nimmt weder Fotos noch Videos.'**
  String get abgabeNichtsPassend;

  /// No description provided for @albumOfflineSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Gerät offline behalten'**
  String get albumOfflineSpeichern;

  /// No description provided for @albumOfflineAufheben.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr offline behalten'**
  String get albumOfflineAufheben;

  /// No description provided for @albumOfflineFertig.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme ist offline verfügbar.} other{{n} Aufnahmen sind offline verfügbar.}}'**
  String albumOfflineFertig(int n);

  /// No description provided for @albumOfflineMobilTitel.
  ///
  /// In de, this message translates to:
  /// **'Nicht im WLAN'**
  String get albumOfflineMobilTitel;

  /// No description provided for @albumOfflineMobilText.
  ///
  /// In de, this message translates to:
  /// **'Für dieses Album fehlen auf dem Gerät noch etwa {groesse}. Jetzt über das Mobilfunknetz laden oder warten, bis das Gerät im WLAN ist?'**
  String albumOfflineMobilText(String groesse);

  /// No description provided for @albumOfflineMobilJetzt.
  ///
  /// In de, this message translates to:
  /// **'Jetzt laden'**
  String get albumOfflineMobilJetzt;

  /// No description provided for @albumOfflineMobilSpaeter.
  ///
  /// In de, this message translates to:
  /// **'Im WLAN laden'**
  String get albumOfflineMobilSpaeter;

  /// No description provided for @albumOfflineImWlan.
  ///
  /// In de, this message translates to:
  /// **'Das Album wird geladen, sobald das Gerät im WLAN ist.'**
  String get albumOfflineImWlan;

  /// No description provided for @albumOfflineEntfernt.
  ///
  /// In de, this message translates to:
  /// **'Das Album wird nicht mehr dauerhaft auf diesem Gerät behalten.'**
  String get albumOfflineEntfernt;

  /// No description provided for @albumOfflineFehler.
  ///
  /// In de, this message translates to:
  /// **'Noch nicht vollständig geladen. Das Gerät setzt den Download fort, sobald der Server erreichbar ist.'**
  String get albumOfflineFehler;

  /// No description provided for @eigenOidcTitel.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung über den Anbieter'**
  String get eigenOidcTitel;

  /// No description provided for @eigenOidcVerknuepft.
  ///
  /// In de, this message translates to:
  /// **'Verknüpft mit {anbieter}'**
  String eigenOidcVerknuepft(String anbieter);

  /// No description provided for @eigenOidcNicht.
  ///
  /// In de, this message translates to:
  /// **'Nicht verknüpft – die Anmeldung geht dann nur mit Passwort.'**
  String get eigenOidcNicht;

  /// No description provided for @eigenOidcVerknuepfen.
  ///
  /// In de, this message translates to:
  /// **'Verknüpfen'**
  String get eigenOidcVerknuepfen;

  /// No description provided for @eigenOidcLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Beim Anbieter anmelden – Photo Vault wartet …'**
  String get eigenOidcLaeuft;

  /// No description provided for @eigenOidcFertig.
  ///
  /// In de, this message translates to:
  /// **'Verknüpft. Künftig geht die Anmeldung auch über den Anbieter.'**
  String get eigenOidcFertig;

  /// No description provided for @eigenOidcAbgelehnt.
  ///
  /// In de, this message translates to:
  /// **'Nicht verknüpft – abgebrochen oder abgelehnt.'**
  String get eigenOidcAbgelehnt;

  /// No description provided for @eigenOidcZeitUm.
  ///
  /// In de, this message translates to:
  /// **'Nicht verknüpft – vom Anbieter kam keine Antwort.'**
  String get eigenOidcZeitUm;

  /// No description provided for @eigenOidcVergeben.
  ///
  /// In de, this message translates to:
  /// **'Dieses Konto beim Anbieter gehört schon zu einem anderen Konto.'**
  String get eigenOidcVergeben;

  /// No description provided for @eigenOidcSeite.
  ///
  /// In de, this message translates to:
  /// **'Fertig – zurück zu Photo Vault.'**
  String get eigenOidcSeite;

  /// No description provided for @variantenBilden.
  ///
  /// In de, this message translates to:
  /// **'Als Varianten stapeln'**
  String get variantenBilden;

  /// No description provided for @variantenHauptWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Hauptversion wählen'**
  String get variantenHauptWaehlen;

  /// No description provided for @variantenHauptText.
  ///
  /// In de, this message translates to:
  /// **'Die Hauptversion bleibt in Übersichten sichtbar. Alle Fassungen bleiben vollständig erhalten.'**
  String get variantenHauptText;

  /// No description provided for @variantenSchonGestapelt.
  ///
  /// In de, this message translates to:
  /// **'Mindestens eine Aufnahme gehört bereits zu einem Stapel. Löse diesen zuerst auf.'**
  String get variantenSchonGestapelt;

  /// No description provided for @variantenGebildet.
  ///
  /// In de, this message translates to:
  /// **'{anzahl} Fassungen als Varianten gestapelt'**
  String variantenGebildet(int anzahl);

  /// No description provided for @variantenRueckgaengig.
  ///
  /// In de, this message translates to:
  /// **'Rückgängig'**
  String get variantenRueckgaengig;

  /// No description provided for @variantenEinzeln.
  ///
  /// In de, this message translates to:
  /// **'Varianten einzeln zeigen'**
  String get variantenEinzeln;

  /// No description provided for @variantenEinzelnFrage.
  ///
  /// In de, this message translates to:
  /// **'Die {anzahl} Fassungen wieder einzeln zeigen? Keine Datei wird gelöscht.'**
  String variantenEinzelnFrage(int anzahl);

  /// No description provided for @albumOfflineBelegt.
  ///
  /// In de, this message translates to:
  /// **'Offline auf diesem Gerät · {groesse} · Neues kommt nur im WLAN nach'**
  String albumOfflineBelegt(String groesse);

  /// No description provided for @syncUebersicht.
  ///
  /// In de, this message translates to:
  /// **'Änderungen und Konflikte'**
  String get syncUebersicht;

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

  /// No description provided for @kammerFreigegeben.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{1 Foto in die Bibliothek übernommen} other{{anzahl} Fotos in die Bibliothek übernommen}}'**
  String kammerFreigegeben(int anzahl);

  /// No description provided for @kammerNichtErreichbar.
  ///
  /// In de, this message translates to:
  /// **'Server nicht erreichbar'**
  String get kammerNichtErreichbar;

  /// No description provided for @kammerFehler.
  ///
  /// In de, this message translates to:
  /// **'Fotokammer: {fehler}'**
  String kammerFehler(String fehler);

  /// No description provided for @kammerServerAlt.
  ///
  /// In de, this message translates to:
  /// **'Der Server kennt die Fotokammer noch nicht. Aktualisiere ihn auf die neue Fassung.'**
  String get kammerServerAlt;

  /// No description provided for @kammerAbschliessen.
  ///
  /// In de, this message translates to:
  /// **'Sichtung abschliessen'**
  String get kammerAbschliessen;

  /// No description provided for @kammerAbschliessenText.
  ///
  /// In de, this message translates to:
  /// **'{weg, plural, =1{1 abgelehntes Foto wird} other{{weg} abgelehnte Fotos werden}} endgültig verworfen. {rest, plural, =1{1 Foto kommt} other{{rest} Fotos kommen}} in die Bibliothek.'**
  String kammerAbschliessenText(int weg, int rest);

  /// No description provided for @kammerKeineVorschau.
  ///
  /// In de, this message translates to:
  /// **'Keine Vorschau'**
  String get kammerKeineVorschau;

  /// No description provided for @kammerAblehnen.
  ///
  /// In de, this message translates to:
  /// **'Ablehnen'**
  String get kammerAblehnen;

  /// No description provided for @kammerLeer.
  ///
  /// In de, this message translates to:
  /// **'Die Fotokammer ist leer.'**
  String get kammerLeer;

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

  /// No description provided for @syncZuEntscheiden.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Änderung wartet auf deine Entscheidung} other{{anzahl} Änderungen warten auf deine Entscheidung}}'**
  String syncZuEntscheiden(int anzahl);

  /// No description provided for @syncNichtUebernommen.
  ///
  /// In de, this message translates to:
  /// **'{anzahl, plural, =1{Eine Änderung wurde nicht übernommen, weil sich das Foto am Server inzwischen geändert hat.} other{{anzahl} Änderungen wurden nicht übernommen, weil sich die Fotos am Server inzwischen geändert haben.}}'**
  String syncNichtUebernommen(int anzahl);

  /// No description provided for @startfehlerTitel.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek konnte nicht geöffnet werden'**
  String get startfehlerTitel;

  /// No description provided for @startfehlerText.
  ///
  /// In de, this message translates to:
  /// **'Die App ist beim Start auf einen Fehler gestoßen. Die technischen Einzelheiten helfen bei der Fehlersuche.'**
  String get startfehlerText;

  /// No description provided for @startfehlerNeuerTitel.
  ///
  /// In de, this message translates to:
  /// **'Diese Bibliothek ist neuer als diese Fassung'**
  String get startfehlerNeuerTitel;

  /// No description provided for @startfehlerNeuerText.
  ///
  /// In de, this message translates to:
  /// **'Eine neuere Fassung der App hat die Kopie der Bibliothek zuletzt aufgestuft. Diese Fassung öffnet sie nicht, damit nichts zurückgestuft wird. Bitte die App aktualisieren.'**
  String get startfehlerNeuerText;

  /// No description provided for @startfehlerErneut.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get startfehlerErneut;

  /// No description provided for @fotosWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Fotos wählen'**
  String get fotosWaehlen;

  /// No description provided for @fotosHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Hinzufügen ({n})'**
  String fotosHinzufuegen(int n);

  /// No description provided for @fotosKeinZugriff.
  ///
  /// In de, this message translates to:
  /// **'Ohne Zugriff auf die Fotos lässt sich nichts auswählen.'**
  String get fotosKeinZugriff;

  /// No description provided for @fotosEinstellungen.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get fotosEinstellungen;

  /// No description provided for @sicherungSofort.
  ///
  /// In de, this message translates to:
  /// **'Sofort im Hintergrund'**
  String get sicherungSofort;

  /// No description provided for @sicherungSofortNochNie.
  ///
  /// In de, this message translates to:
  /// **'Eingeschaltet. Wann neue Fotos ohne offene App zum Server gehen, bestimmt iOS; gestartet hat es die Sicherung noch nicht.'**
  String get sicherungSofortNochNie;

  /// No description provided for @sicherungSofortBeimLaden.
  ///
  /// In de, this message translates to:
  /// **'Aus, solange „Im Hintergrund nur beim Laden“ eingeschaltet ist.'**
  String get sicherungSofortBeimLaden;

  /// No description provided for @sicherungSofortZugriff.
  ///
  /// In de, this message translates to:
  /// **'Braucht Zugriff auf alle Fotos.'**
  String get sicherungSofortZugriff;

  /// No description provided for @sicherungSofortSystem.
  ///
  /// In de, this message translates to:
  /// **'Braucht iOS 26.5 oder neuer.'**
  String get sicherungSofortSystem;

  /// No description provided for @sicherungSofortServer.
  ///
  /// In de, this message translates to:
  /// **'Der Server nimmt die Fotos so noch nicht an; er braucht ein Update.'**
  String get sicherungSofortServer;

  /// No description provided for @sicherungSofortFehler.
  ///
  /// In de, this message translates to:
  /// **'Das System hat das Einschalten abgelehnt.'**
  String get sicherungSofortFehler;

  /// No description provided for @sicherungSofortAndroid.
  ///
  /// In de, this message translates to:
  /// **'Neue Fotos gehen innerhalb von Sekunden zum Server, wenn Netz und Akku passen.'**
  String get sicherungSofortAndroid;

  /// No description provided for @sicherungSofortZuletzt.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt von iOS gestartet: {zeit}. {n, plural, =0{Noch keine Datei} =1{Eine Datei} other{{n} Dateien}} im Hintergrund gesichert.'**
  String sicherungSofortZuletzt(String zeit, int n);

  /// No description provided for @sicherungSofortAndroidGedrosselt.
  ///
  /// In de, this message translates to:
  /// **'Neue Fotos gehen zum Server, wenn Netz und Akku passen. Öffnest du die App selten, hält Android das bis zu rund 30 Minuten zurück.'**
  String get sicherungSofortAndroidGedrosselt;

  /// No description provided for @sicherungSofortAkku.
  ///
  /// In de, this message translates to:
  /// **'Nicht zurückhalten'**
  String get sicherungSofortAkku;

  /// No description provided for @entwMaskenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Masken vom Rechner rechnet nur der Rechner: Hier fehlen sie im Bild.'**
  String get entwMaskenHinweis;

  /// No description provided for @entwMaskenFrage.
  ///
  /// In de, this message translates to:
  /// **'Die Masken dieses Fotos fehlen dann im gespeicherten Bild, auf allen Geräten. Trotzdem speichern?'**
  String get entwMaskenFrage;

  /// No description provided for @sucheFilterHerkunft.
  ///
  /// In de, this message translates to:
  /// **'Herkunft'**
  String get sucheFilterHerkunft;

  /// No description provided for @sucheFilterHerkunftKamera.
  ///
  /// In de, this message translates to:
  /// **'Aus einer Kamera'**
  String get sucheFilterHerkunftKamera;

  /// No description provided for @sucheFilterHerkunftEmpfangen.
  ///
  /// In de, this message translates to:
  /// **'Empfangen'**
  String get sucheFilterHerkunftEmpfangen;

  /// No description provided for @sucheFilterOhneAlbum.
  ///
  /// In de, this message translates to:
  /// **'Nicht in einem Album'**
  String get sucheFilterOhneAlbum;

  /// No description provided for @ortSetzen.
  ///
  /// In de, this message translates to:
  /// **'Ort setzen'**
  String get ortSetzen;

  /// No description provided for @ortAendern.
  ///
  /// In de, this message translates to:
  /// **'Ort ändern'**
  String get ortAendern;

  /// No description provided for @ortEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Ort entfernen'**
  String get ortEntfernen;

  /// No description provided for @ortKeiner.
  ///
  /// In de, this message translates to:
  /// **'Kein Ort'**
  String get ortKeiner;

  /// No description provided for @ortSuchenBeispiel.
  ///
  /// In de, this message translates to:
  /// **'z. B. Goslar oder Paris, Frankreich'**
  String get ortSuchenBeispiel;

  /// No description provided for @ortKeinTreffer.
  ///
  /// In de, this message translates to:
  /// **'Kein Ort gefunden.'**
  String get ortKeinTreffer;

  /// No description provided for @ortKeinVerzeichnis.
  ///
  /// In de, this message translates to:
  /// **'Auf dem Server liegt kein Ortsverzeichnis.'**
  String get ortKeinVerzeichnis;

  /// No description provided for @ortKeineVerbindung.
  ///
  /// In de, this message translates to:
  /// **'Für die Ortssuche braucht es den Server.'**
  String get ortKeineVerbindung;

  /// No description provided for @auswahlOrt.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get auswahlOrt;

  /// No description provided for @auswahlSchlagwort.
  ///
  /// In de, this message translates to:
  /// **'Schlagwort'**
  String get auswahlSchlagwort;

  /// No description provided for @auswahlFarbe.
  ///
  /// In de, this message translates to:
  /// **'Farbe'**
  String get auswahlFarbe;

  /// No description provided for @auswahlFarbeFertig.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Farbmarke von 1 Aufnahme geändert} other{Farbmarke von {n} Aufnahmen geändert}}'**
  String auswahlFarbeFertig(int n);

  /// No description provided for @auswahlKiBeschreibung.
  ///
  /// In de, this message translates to:
  /// **'KI-Text'**
  String get auswahlKiBeschreibung;

  /// No description provided for @auswahlKiBeschreibungFertig.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Bei 1 Aufnahme die KI-Beschreibung übernommen} other{Bei {n} Aufnahmen die KI-Beschreibung übernommen}}'**
  String auswahlKiBeschreibungFertig(int n);

  /// No description provided for @auswahlKiBeschreibungKeine.
  ///
  /// In de, this message translates to:
  /// **'Keine der Aufnahmen ohne eigene Beschreibung hat eine KI-Beschreibung.'**
  String get auswahlKiBeschreibungKeine;

  /// No description provided for @auswahlTitelbild.
  ///
  /// In de, this message translates to:
  /// **'Titelbild'**
  String get auswahlTitelbild;

  /// No description provided for @auswahlTitelbildFertig.
  ///
  /// In de, this message translates to:
  /// **'Titelbild von „{album}“ gesetzt'**
  String auswahlTitelbildFertig(String album);

  /// No description provided for @auswahlAusAlbum.
  ///
  /// In de, this message translates to:
  /// **'Aus Album'**
  String get auswahlAusAlbum;

  /// No description provided for @auswahlAusAlbumFertig.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme aus „{album}“ genommen} other{{n} Aufnahmen aus „{album}“ genommen}}'**
  String auswahlAusAlbumFertig(int n, String album);

  /// No description provided for @ortFuerAufnahmen.
  ///
  /// In de, this message translates to:
  /// **'Ort für {n} Aufnahmen setzen'**
  String ortFuerAufnahmen(int n);

  /// No description provided for @kontoDatenschutz.
  ///
  /// In de, this message translates to:
  /// **'Datenschutzerklärung'**
  String get kontoDatenschutz;

  /// No description provided for @kontoLizenzen.
  ///
  /// In de, this message translates to:
  /// **'Lizenzen'**
  String get kontoLizenzen;

  /// No description provided for @kontoLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Konto löschen'**
  String get kontoLoeschen;

  /// No description provided for @kontoLoeschenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Löscht dein Konto auf dem Server; die Bibliothek folgt nach 30 Tagen.'**
  String get kontoLoeschenHinweis;

  /// No description provided for @kontoLoeschenText.
  ///
  /// In de, this message translates to:
  /// **'Dein Konto „{name}“ wird sofort gelöscht, und alle seine Geräte werden abgemeldet. Deine Fotos, Videos und Angaben auf dem Server legt Photo Vault noch {tage} Tage beiseite – so lange kann der Verwalter des Servers sie sichern – und löscht sie danach endgültig. Die Aufnahmen in der Fotomediathek dieses Geräts bleiben, wo sie sind.'**
  String kontoLoeschenText(String name, int tage);

  /// No description provided for @kontoLoeschenName.
  ///
  /// In de, this message translates to:
  /// **'Zur Bestätigung den Kontonamen eingeben'**
  String get kontoLoeschenName;

  /// No description provided for @kontoLoeschenKnopf.
  ///
  /// In de, this message translates to:
  /// **'Konto endgültig löschen'**
  String get kontoLoeschenKnopf;

  /// No description provided for @kontoLoeschenFalsch.
  ///
  /// In de, this message translates to:
  /// **'Passwort oder Code stimmt nicht.'**
  String get kontoLoeschenFalsch;

  /// No description provided for @kontoLoeschenLetzterVerwalter.
  ///
  /// In de, this message translates to:
  /// **'Das ist der letzte Verwalter dieses Servers. Lege zuerst ein anderes Verwalterkonto an.'**
  String get kontoLoeschenLetzterVerwalter;

  /// No description provided for @streckeTitel.
  ///
  /// In de, this message translates to:
  /// **'Strecke aufzeichnen'**
  String get streckeTitel;

  /// No description provided for @streckeErklaerung.
  ///
  /// In de, this message translates to:
  /// **'Für Fotos aus einer Kamera ohne GPS: Das Handy zeichnet deinen Weg auf, auch wenn es in der Tasche steckt. Gespeichert geht die Strecke als Spur an den Server. Am Rechner ordnet „Aus GPX oder Zeitachse verorten“ → „Aufgezeichnete Spur wählen“ die Kamerafotos danach über ihre Aufnahmezeit der Strecke zu.'**
  String get streckeErklaerung;

  /// No description provided for @streckeStarten.
  ///
  /// In de, this message translates to:
  /// **'Aufzeichnung starten'**
  String get streckeStarten;

  /// No description provided for @streckeFortsetzen.
  ///
  /// In de, this message translates to:
  /// **'Fortsetzen'**
  String get streckeFortsetzen;

  /// No description provided for @streckeAnhalten.
  ///
  /// In de, this message translates to:
  /// **'Anhalten'**
  String get streckeAnhalten;

  /// No description provided for @streckeSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Beenden und speichern'**
  String get streckeSpeichern;

  /// No description provided for @streckeVerwerfen.
  ///
  /// In de, this message translates to:
  /// **'Verwerfen'**
  String get streckeVerwerfen;

  /// No description provided for @streckeVerwerfenFrage.
  ///
  /// In de, this message translates to:
  /// **'Aufzeichnung verwerfen?'**
  String get streckeVerwerfenFrage;

  /// No description provided for @streckeVerwerfenText.
  ///
  /// In de, this message translates to:
  /// **'Die aufgezeichneten Punkte gehen verloren.'**
  String get streckeVerwerfenText;

  /// No description provided for @streckeLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Aufzeichnung läuft'**
  String get streckeLaeuft;

  /// No description provided for @streckeAngehalten.
  ///
  /// In de, this message translates to:
  /// **'Angehalten – die Punkte bleiben erhalten'**
  String get streckeAngehalten;

  /// No description provided for @streckeStand.
  ///
  /// In de, this message translates to:
  /// **'{km} km · {punkte} Punkte · {dauer}'**
  String streckeStand(String km, int punkte, String dauer);

  /// No description provided for @streckeFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Ortung ist ausgefallen: {fehler}'**
  String streckeFehler(String fehler);

  /// No description provided for @streckeZuKurz.
  ///
  /// In de, this message translates to:
  /// **'Zu kurz zum Speichern – unter zwei Punkten gibt es keine Strecke.'**
  String get streckeZuKurz;

  /// No description provided for @streckeGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Strecke gespeichert ({km} km). Sie geht mit dem nächsten Abgleich an den Server.'**
  String streckeGespeichert(String km);

  /// No description provided for @streckeName.
  ///
  /// In de, this message translates to:
  /// **'Strecke vom {beginn}'**
  String streckeName(String beginn);

  /// No description provided for @streckeKeineErlaubnis.
  ///
  /// In de, this message translates to:
  /// **'Ohne Zugriff auf den Standort kann die App keine Strecke aufzeichnen.'**
  String get streckeKeineErlaubnis;

  /// No description provided for @streckeErlaubnisAbgelehnt.
  ///
  /// In de, this message translates to:
  /// **'Der Zugriff auf den Standort ist abgelehnt. Erlaube ihn in den Einstellungen des Geräts.'**
  String get streckeErlaubnisAbgelehnt;

  /// No description provided for @streckeOrtungAus.
  ///
  /// In de, this message translates to:
  /// **'Die Ortungsdienste des Geräts sind aus.'**
  String get streckeOrtungAus;

  /// No description provided for @streckeEinstellungen.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get streckeEinstellungen;

  /// No description provided for @streckeMitteilungTitel.
  ///
  /// In de, this message translates to:
  /// **'Strecke wird aufgezeichnet'**
  String get streckeMitteilungTitel;

  /// No description provided for @streckeMitteilungText.
  ///
  /// In de, this message translates to:
  /// **'Für die Fotos deiner Kamera'**
  String get streckeMitteilungText;

  /// No description provided for @streckeAkku.
  ///
  /// In de, this message translates to:
  /// **'Die Aufzeichnung braucht Akku. Beende sie, wenn du nicht mehr fotografierst.'**
  String get streckeAkku;

  /// No description provided for @streckeNichtGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Die Strecke ließ sich nicht speichern. Sie bleibt angehalten hier liegen – versuch es noch einmal.'**
  String get streckeNichtGespeichert;

  /// No description provided for @streckeDateiUnvollstaendig.
  ///
  /// In de, this message translates to:
  /// **'Die Strecke ließ sich nicht vollständig auf dem Handy ablegen (Speicher voll?). Wird die App jetzt beendet, fehlt ein Teil davon – speichere sie bald.'**
  String get streckeDateiUnvollstaendig;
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
