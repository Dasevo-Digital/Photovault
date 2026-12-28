import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'teilen_texte_de.dart';
import 'teilen_texte_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of TeilenTexte
/// returned by `TeilenTexte.of(context)`.
///
/// Applications need to include `TeilenTexte.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/teilen_texte.dart';
///
/// return MaterialApp(
///   localizationsDelegates: TeilenTexte.localizationsDelegates,
///   supportedLocales: TeilenTexte.supportedLocales,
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
/// be consistent with the languages listed in the TeilenTexte.supportedLocales
/// property.
abstract class TeilenTexte {
  TeilenTexte(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static TeilenTexte of(BuildContext context) {
    return Localizations.of<TeilenTexte>(context, TeilenTexte)!;
  }

  static const LocalizationsDelegate<TeilenTexte> delegate =
      _TeilenTexteDelegate();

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

  /// No description provided for @erinnerungenLadeFehler.
  ///
  /// In de, this message translates to:
  /// **'Rückblicke konnten nicht geladen werden. Prüfe die Erinnerungsfilter und versuche es erneut.'**
  String get erinnerungenLadeFehler;

  /// No description provided for @erinnerungsfilterDefekt.
  ///
  /// In de, this message translates to:
  /// **'Die gespeicherten Ausschlüsse sind nicht lesbar. Automatische Rückblicke bleiben gesperrt. Mit Speichern ersetzt du die Ausschlüsse durch die hier gewählte Auswahl.'**
  String get erinnerungsfilterDefekt;

  /// No description provided for @beschriftungZurueck.
  ///
  /// In de, this message translates to:
  /// **'Vorherige Vorschläge'**
  String get beschriftungZurueck;

  /// No description provided for @beschriftungWeiter.
  ///
  /// In de, this message translates to:
  /// **'Weitere Vorschläge'**
  String get beschriftungWeiter;

  /// No description provided for @geteiltMitMir.
  ///
  /// In de, this message translates to:
  /// **'Geteilt mit mir'**
  String get geteiltMitMir;

  /// No description provided for @geteiltVon.
  ///
  /// In de, this message translates to:
  /// **'von {name}'**
  String geteiltVon(String name);

  /// No description provided for @geteiltAlbumVon.
  ///
  /// In de, this message translates to:
  /// **'Geteilt von {name}'**
  String geteiltAlbumVon(String name);

  /// No description provided for @geteiltBeigetragenVon.
  ///
  /// In de, this message translates to:
  /// **'Beigetragen von {name}'**
  String geteiltBeigetragenVon(String name);

  /// No description provided for @geteiltHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Fotos hinzufügen'**
  String get geteiltHinzufuegen;

  /// No description provided for @geteiltVerlassen.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr anzeigen'**
  String get geteiltVerlassen;

  /// No description provided for @geteiltVerlassenFrage.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ nicht mehr anzeigen? Die Fotos bleiben bei {besitzer}; teilen kann nur {besitzer} es wieder.'**
  String geteiltVerlassenFrage(String name, String besitzer);

  /// No description provided for @geteiltNichtMehr.
  ///
  /// In de, this message translates to:
  /// **'Dieses Album ist nicht mehr mit dir geteilt.'**
  String get geteiltNichtMehr;

  /// No description provided for @geteiltLaedtHoch.
  ///
  /// In de, this message translates to:
  /// **'Lade {i} von {n} hoch …'**
  String geteiltLaedtHoch(int i, int n);

  /// No description provided for @geteiltHinzugefuegt.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Aufnahme hinzugefügt} other{{n} Aufnahmen hinzugefügt}}'**
  String geteiltHinzugefuegt(int n);

  /// No description provided for @geteiltNurAnsehen.
  ///
  /// In de, this message translates to:
  /// **'Du darfst in dieses Album nichts mehr legen.'**
  String get geteiltNurAnsehen;

  /// No description provided for @geteiltSpeicherVoll.
  ///
  /// In de, this message translates to:
  /// **'Der Speicher des Servers ist voll.'**
  String get geteiltSpeicherVoll;

  /// No description provided for @geteiltFehler.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ ging nicht.'**
  String geteiltFehler(String name);

  /// No description provided for @geteiltOffline.
  ///
  /// In de, this message translates to:
  /// **'Der Server ist gerade nicht zu erreichen.'**
  String get geteiltOffline;

  /// No description provided for @geteiltLeer.
  ///
  /// In de, this message translates to:
  /// **'Das Album ist leer.'**
  String get geteiltLeer;

  /// No description provided for @uebernehmen.
  ///
  /// In de, this message translates to:
  /// **'In meine Bibliothek übernehmen'**
  String get uebernehmen;

  /// No description provided for @uebernehmenAlle.
  ///
  /// In de, this message translates to:
  /// **'Alle in meine Bibliothek übernehmen'**
  String get uebernehmenAlle;

  /// No description provided for @uebernehmenLaeuft.
  ///
  /// In de, this message translates to:
  /// **'Wird in deine Bibliothek übernommen …'**
  String get uebernehmenLaeuft;

  /// No description provided for @uebernommen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{In deine Bibliothek übernommen} other{{n} in deine Bibliothek übernommen}}'**
  String uebernommen(int n);

  /// No description provided for @uebernommenSchonDa.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Lag schon in deiner Bibliothek} other{{n} lagen schon in deiner Bibliothek}}'**
  String uebernommenSchonDa(int n);

  /// No description provided for @uebernehmenWartet.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Ein Video wird noch vorbereitet – bitte gleich noch einmal} other{{n} Videos werden noch vorbereitet – bitte gleich noch einmal}}'**
  String uebernehmenWartet(int n);

  /// No description provided for @uebernehmenVoll.
  ///
  /// In de, this message translates to:
  /// **'Der Speicher ist voll.'**
  String get uebernehmenVoll;

  /// No description provided for @uebernehmenFehler.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Eins ging nicht} other{{n} gingen nicht}}'**
  String uebernehmenFehler(int n);

  /// No description provided for @geteiltEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Aus dem Album entfernen'**
  String get geteiltEntfernen;

  /// No description provided for @geteiltEntfernenFrage.
  ///
  /// In de, this message translates to:
  /// **'Deinen Beitrag „{name}“ aus dem Album entfernen? Liegt er in keinem anderen Album, kommt er in den Papierkorb des Besitzers.'**
  String geteiltEntfernenFrage(String name);

  /// No description provided for @geteiltEntfernt.
  ///
  /// In de, this message translates to:
  /// **'Aus dem Album entfernt'**
  String get geteiltEntfernt;

  /// No description provided for @kontenTeilen.
  ///
  /// In de, this message translates to:
  /// **'Mit Konten teilen'**
  String get kontenTeilen;

  /// No description provided for @kontenTeilenTitel.
  ///
  /// In de, this message translates to:
  /// **'„{titel}“ mit Konten teilen'**
  String kontenTeilenTitel(String titel);

  /// No description provided for @kontenTeilenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Andere Konten dieses Servers sehen das Album unter „Geteilt mit mir“ – im Browser und auf dem Telefon.'**
  String get kontenTeilenHinweis;

  /// No description provided for @kontenBeitragenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Wer beitragen darf, legt Fotos und Videos direkt in dieses Album. Sie kommen in deine Bibliothek.'**
  String get kontenBeitragenHinweis;

  /// No description provided for @kontenAnsehen.
  ///
  /// In de, this message translates to:
  /// **'Ansehen'**
  String get kontenAnsehen;

  /// No description provided for @kontenBeitragen.
  ///
  /// In de, this message translates to:
  /// **'Beitragen'**
  String get kontenBeitragen;

  /// No description provided for @kontenOhneOrt.
  ///
  /// In de, this message translates to:
  /// **'Ohne Ort'**
  String get kontenOhneOrt;

  /// No description provided for @kontenMitOrt.
  ///
  /// In de, this message translates to:
  /// **'Mit Ort'**
  String get kontenMitOrt;

  /// No description provided for @kontenOrtHinweis.
  ///
  /// In de, this message translates to:
  /// **'„Mit Ort“: Die Originale lassen sich unverändert herunterladen, samt Aufnahmeort. „Ohne Ort“: Alle Fotos kommen ohne Ortsangaben, Aufnahmezeit und Kamera bleiben.'**
  String get kontenOrtHinweis;

  /// No description provided for @kontenNiemand.
  ///
  /// In de, this message translates to:
  /// **'Mit niemandem geteilt.'**
  String get kontenNiemand;

  /// No description provided for @kontenKeineAnderen.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Server gibt es kein weiteres Konto.'**
  String get kontenKeineAnderen;

  /// No description provided for @kontenTeilenKnopf.
  ///
  /// In de, this message translates to:
  /// **'Teilen'**
  String get kontenTeilenKnopf;

  /// No description provided for @familiengruppen.
  ///
  /// In de, this message translates to:
  /// **'Familiengruppen'**
  String get familiengruppen;

  /// No description provided for @familiengruppenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Fasse Konten zu Gruppen zusammen – etwa „Familie“ oder „Großeltern“ – und teile Alben und deine Bibliothek mit der ganzen Gruppe. Wer dazukommt, sieht gleich alles, was die Gruppe sieht; wer geht, sieht es nicht mehr. Die Gruppen sieht nur, wer sie anlegt.'**
  String get familiengruppenHinweis;

  /// No description provided for @familiengruppenKeine.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Gruppen.'**
  String get familiengruppenKeine;

  /// No description provided for @familiengruppenVerwalten.
  ///
  /// In de, this message translates to:
  /// **'Gruppen verwalten …'**
  String get familiengruppenVerwalten;

  /// No description provided for @familiengruppeNeu.
  ///
  /// In de, this message translates to:
  /// **'Neue Gruppe, etwa „Familie“'**
  String get familiengruppeNeu;

  /// No description provided for @familiengruppeAnlegen.
  ///
  /// In de, this message translates to:
  /// **'Anlegen'**
  String get familiengruppeAnlegen;

  /// No description provided for @familiengruppeName.
  ///
  /// In de, this message translates to:
  /// **'Name der Gruppe'**
  String get familiengruppeName;

  /// No description provided for @familiengruppeUmbenennen.
  ///
  /// In de, this message translates to:
  /// **'Umbenennen'**
  String get familiengruppeUmbenennen;

  /// No description provided for @familiengruppeNameVergeben.
  ///
  /// In de, this message translates to:
  /// **'Eine Gruppe „{name}“ gibt es schon.'**
  String familiengruppeNameVergeben(String name);

  /// No description provided for @familiengruppeLoeschen.
  ///
  /// In de, this message translates to:
  /// **'Gruppe löschen'**
  String get familiengruppeLoeschen;

  /// No description provided for @familiengruppeLoeschenFrage.
  ///
  /// In de, this message translates to:
  /// **'Die Gruppe „{name}“ löschen? Ihre Mitglieder sehen danach nicht mehr, was du mit der Gruppe geteilt hast.'**
  String familiengruppeLoeschenFrage(String name);

  /// No description provided for @familiengruppeNiemand.
  ///
  /// In de, this message translates to:
  /// **'Noch niemand in der Gruppe.'**
  String get familiengruppeNiemand;

  /// No description provided for @familiengruppeAufnehmen.
  ///
  /// In de, this message translates to:
  /// **'Aufnehmen'**
  String get familiengruppeAufnehmen;

  /// No description provided for @familiengruppeMitgliedEntfernen.
  ///
  /// In de, this message translates to:
  /// **'{name} aus der Gruppe nehmen'**
  String familiengruppeMitgliedEntfernen(String name);

  /// No description provided for @familiengruppeSieht.
  ///
  /// In de, this message translates to:
  /// **'Sieht: {was}'**
  String familiengruppeSieht(String was);

  /// No description provided for @familiengruppeSiehtNichts.
  ///
  /// In de, this message translates to:
  /// **'Sieht noch nichts – teile ein Album oder deine Bibliothek mit der Gruppe.'**
  String get familiengruppeSiehtNichts;

  /// Ein Albumname in der Liste dessen, was die Gruppe sieht – mit den Anführungszeichen der Sprache.
  ///
  /// In de, this message translates to:
  /// **'„{name}“'**
  String familiengruppeAlbum(String name);

  /// No description provided for @familiengruppeBibliothek.
  ///
  /// In de, this message translates to:
  /// **'die ganze Bibliothek'**
  String get familiengruppeBibliothek;

  /// No description provided for @familiengruppeMitglieder.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Mitglied} other{{n} Mitglieder}}'**
  String familiengruppeMitglieder(int n);

  /// No description provided for @familiengruppeUeber.
  ///
  /// In de, this message translates to:
  /// **'über „{gruppe}“'**
  String familiengruppeUeber(String gruppe);

  /// No description provided for @familiengruppeTitel.
  ///
  /// In de, this message translates to:
  /// **'Gruppe „{gruppe}“'**
  String familiengruppeTitel(String gruppe);

  /// No description provided for @familiengruppeTeilen.
  ///
  /// In de, this message translates to:
  /// **'Mit Gruppe teilen'**
  String get familiengruppeTeilen;

  /// No description provided for @familiengruppeTeilenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Mit einer Familiengruppe geteilt, sieht jedes Mitglied das Album – auch wer später dazukommt.'**
  String get familiengruppeTeilenHinweis;

  /// No description provided for @abbrechen.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get abbrechen;

  /// No description provided for @entfernen.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get entfernen;

  /// No description provided for @schliessen.
  ///
  /// In de, this message translates to:
  /// **'Schliessen'**
  String get schliessen;

  /// No description provided for @neueBeitraegeTitel.
  ///
  /// In de, this message translates to:
  /// **'Neu in deinen geteilten Alben'**
  String get neueBeitraegeTitel;

  /// No description provided for @neueBeitraegeAlbum.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{„{name}“: 1 neue Aufnahme} other{„{name}“: {n} neue Aufnahmen}}'**
  String neueBeitraegeAlbum(String name, int n);

  /// No description provided for @neueBeitraegeVon.
  ///
  /// In de, this message translates to:
  /// **'von {namen}'**
  String neueBeitraegeVon(String namen);

  /// No description provided for @neuesTitel.
  ///
  /// In de, this message translates to:
  /// **'Neues von der Familie'**
  String get neuesTitel;

  /// No description provided for @neuesAllesGesehen.
  ///
  /// In de, this message translates to:
  /// **'Alles gesehen'**
  String get neuesAllesGesehen;

  /// No description provided for @neuesNeuGeteilt.
  ///
  /// In de, this message translates to:
  /// **'Neu mit dir geteilt'**
  String get neuesNeuGeteilt;

  /// No description provided for @neuesNeuFreigegeben.
  ///
  /// In de, this message translates to:
  /// **'Neu für dich freigegeben'**
  String get neuesNeuFreigegeben;

  /// No description provided for @neuesZeitkapsel.
  ///
  /// In de, this message translates to:
  /// **'Zeitkapsel geöffnet'**
  String get neuesZeitkapsel;

  /// No description provided for @neuesFotos.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 neues Foto} other{{n} neue Fotos}}'**
  String neuesFotos(int n);

  /// No description provided for @neuesKommentare.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Kommentar} other{{n} Kommentare}}'**
  String neuesKommentare(int n);

  /// No description provided for @neuesGefaellt.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1-mal „Gefällt mir“} other{{n}-mal „Gefällt mir“}}'**
  String neuesGefaellt(int n);

  /// No description provided for @neuesBeschriftungen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Beschriftungsvorschlag} other{{n} Beschriftungsvorschläge}}'**
  String neuesBeschriftungen(int n);

  /// No description provided for @neuesVon.
  ///
  /// In de, this message translates to:
  /// **'von {namen} · {tag}'**
  String neuesVon(String namen, String tag);

  /// No description provided for @neuesKommentar.
  ///
  /// In de, this message translates to:
  /// **'{name}: „{text}“'**
  String neuesKommentar(String name, String text);

  /// No description provided for @neuesMarke.
  ///
  /// In de, this message translates to:
  /// **'{n} neu'**
  String neuesMarke(int n);

  /// No description provided for @neuesWeitere.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 weitere zeigen} other{{n} weitere zeigen}}'**
  String neuesWeitere(int n);

  /// No description provided for @partnerBibliothekVon.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek von {name}'**
  String partnerBibliothekVon(String name);

  /// No description provided for @partnerGanzeBibliothek.
  ///
  /// In de, this message translates to:
  /// **'Ganze Bibliothek'**
  String get partnerGanzeBibliothek;

  /// No description provided for @partnerNichtMehr.
  ///
  /// In de, this message translates to:
  /// **'Diese Bibliothek ist nicht mehr mit dir geteilt.'**
  String get partnerNichtMehr;

  /// No description provided for @partnerVerlassenFrage.
  ///
  /// In de, this message translates to:
  /// **'Die Bibliothek von {name} nicht mehr anzeigen? Teilen kann nur {name} sie wieder.'**
  String partnerVerlassenFrage(String name);

  /// No description provided for @bibliothekTeilen.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek teilen'**
  String get bibliothekTeilen;

  /// No description provided for @bibliothekTeilenTitel.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek teilen'**
  String get bibliothekTeilenTitel;

  /// No description provided for @bibliothekTeilenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Wer hier steht, sieht deine Bibliothek unter „Geteilt mit mir“ – ganz oder nur ab einem Tag und mit bestimmten Personen, ohne Gesperrtes und Papierkorb, nur zum Ansehen.'**
  String get bibliothekTeilenHinweis;

  /// No description provided for @kommentare.
  ///
  /// In de, this message translates to:
  /// **'Kommentare'**
  String get kommentare;

  /// No description provided for @kommentarSchreiben.
  ///
  /// In de, this message translates to:
  /// **'Kommentar schreiben …'**
  String get kommentarSchreiben;

  /// No description provided for @kommentarSenden.
  ///
  /// In de, this message translates to:
  /// **'Senden'**
  String get kommentarSenden;

  /// No description provided for @kommentarEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Kommentar entfernen'**
  String get kommentarEntfernen;

  /// No description provided for @kommentarEntfernenFrage.
  ///
  /// In de, this message translates to:
  /// **'Diesen Kommentar entfernen?'**
  String get kommentarEntfernenFrage;

  /// No description provided for @kommentareKeine.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Kommentare.'**
  String get kommentareKeine;

  /// No description provided for @kommentarZuFoto.
  ///
  /// In de, this message translates to:
  /// **'zu einem Foto'**
  String get kommentarZuFoto;

  /// No description provided for @kommentarFehler.
  ///
  /// In de, this message translates to:
  /// **'Das hat nicht geklappt. Bitte später noch einmal versuchen.'**
  String get kommentarFehler;

  /// No description provided for @fehlerAllgemein.
  ///
  /// In de, this message translates to:
  /// **'Das hat nicht geklappt.'**
  String get fehlerAllgemein;

  /// No description provided for @kommentareHinweis.
  ///
  /// In de, this message translates to:
  /// **'Alle, mit denen das Album geteilt ist, sehen die Kommentare.'**
  String get kommentareHinweis;

  /// No description provided for @gefaelltMir.
  ///
  /// In de, this message translates to:
  /// **'Gefällt mir'**
  String get gefaelltMir;

  /// No description provided for @gefaelltNamen.
  ///
  /// In de, this message translates to:
  /// **'Gefällt {namen}'**
  String gefaelltNamen(String namen);

  /// No description provided for @speichern.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get speichern;

  /// No description provided for @automatischFuellen.
  ///
  /// In de, this message translates to:
  /// **'Automatisch füllen'**
  String get automatischFuellen;

  /// No description provided for @automatischTitel.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ automatisch füllen'**
  String automatischTitel(String name);

  /// No description provided for @automatischHinweis.
  ///
  /// In de, this message translates to:
  /// **'Fotos der gewählten Personen kommen von selbst in dieses Album – auch solche, auf denen sie erst später erkannt werden. Was du herausnimmst, bleibt draussen.'**
  String get automatischHinweis;

  /// No description provided for @automatischAus.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr automatisch füllen'**
  String get automatischAus;

  /// No description provided for @automatischAusGemacht.
  ///
  /// In de, this message translates to:
  /// **'Das Album füllt sich nicht mehr selbst. Was darin liegt, bleibt.'**
  String get automatischAusGemacht;

  /// No description provided for @automatischDazu.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =0{Nichts Neues dazugelegt} =1{Eine Aufnahme dazugelegt} other{{n} Aufnahmen dazugelegt}}'**
  String automatischDazu(int n);

  /// No description provided for @regelEine.
  ///
  /// In de, this message translates to:
  /// **'Eine der Personen'**
  String get regelEine;

  /// No description provided for @regelAlle.
  ///
  /// In de, this message translates to:
  /// **'Alle zusammen'**
  String get regelAlle;

  /// No description provided for @regelMindestensEine.
  ///
  /// In de, this message translates to:
  /// **'Wähle mindestens eine Person.'**
  String get regelMindestensEine;

  /// No description provided for @regelHoechstens.
  ///
  /// In de, this message translates to:
  /// **'Höchstens 20 Personen.'**
  String get regelHoechstens;

  /// No description provided for @regelPersonenFehlen.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{Eine gewählte Person gibt es nicht mehr.} other{{n} gewählte Personen gibt es nicht mehr.}}'**
  String regelPersonenFehlen(int n);

  /// No description provided for @regelMit.
  ///
  /// In de, this message translates to:
  /// **'mit {namen}'**
  String regelMit(String namen);

  /// No description provided for @regelZusammen.
  ///
  /// In de, this message translates to:
  /// **'{namen} zusammen'**
  String regelZusammen(String namen);

  /// No description provided for @regelAb.
  ///
  /// In de, this message translates to:
  /// **'ab {tag}'**
  String regelAb(String tag);

  /// No description provided for @aufgenommenAb.
  ///
  /// In de, this message translates to:
  /// **'Aufgenommen ab'**
  String get aufgenommenAb;

  /// No description provided for @jedesDatum.
  ///
  /// In de, this message translates to:
  /// **'jedes Datum'**
  String get jedesDatum;

  /// No description provided for @personSuchen.
  ///
  /// In de, this message translates to:
  /// **'Person suchen'**
  String get personSuchen;

  /// No description provided for @keinePersonGefunden.
  ///
  /// In de, this message translates to:
  /// **'Keine Person gefunden.'**
  String get keinePersonGefunden;

  /// No description provided for @keinePersonenMitNamen.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Personen mit Namen.'**
  String get keinePersonenMitNamen;

  /// No description provided for @partnerEinschraenken.
  ///
  /// In de, this message translates to:
  /// **'Einschränken'**
  String get partnerEinschraenken;

  /// No description provided for @partnerWasSieht.
  ///
  /// In de, this message translates to:
  /// **'Was {name} sieht'**
  String partnerWasSieht(String name);

  /// No description provided for @partnerEinschraenkenHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ohne Auswahl sieht {name} deine ganze Bibliothek. Mit Personen nur Fotos, auf denen mindestens eine davon ist – das gilt für jede Datei, nicht nur für die Liste.'**
  String partnerEinschraenkenHinweis(String name);

  /// No description provided for @partnerGanz.
  ///
  /// In de, this message translates to:
  /// **'Die ganze Bibliothek'**
  String get partnerGanz;

  /// No description provided for @partnerInZeitleiste.
  ///
  /// In de, this message translates to:
  /// **'In meiner Zeitleiste zeigen'**
  String get partnerInZeitleiste;

  /// No description provided for @partnerInZeitleisteFern.
  ///
  /// In de, this message translates to:
  /// **'In der Zeitleiste zeigen (Handy und Browser)'**
  String get partnerInZeitleisteFern;

  /// No description provided for @partnerEingeschraenkt.
  ///
  /// In de, this message translates to:
  /// **'Nur ein Teil der Bibliothek'**
  String get partnerEingeschraenkt;

  /// No description provided for @nachlass.
  ///
  /// In de, this message translates to:
  /// **'Nachlasskontakt'**
  String get nachlass;

  /// No description provided for @nachlassHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ein Nachlasskontakt kann Zugang zu deiner Bibliothek verlangen – etwa, wenn dir etwas zustösst. Widersprichst du nicht innerhalb der Frist, sieht er danach deine ganze Bibliothek unter „Geteilt mit mir“, nur zum Ansehen und Herunterladen. Die Anfrage steht im Browser, am Handy und am Rechner.'**
  String get nachlassHinweis;

  /// No description provided for @nachlassMeine.
  ///
  /// In de, this message translates to:
  /// **'Deine Nachlasskontakte'**
  String get nachlassMeine;

  /// No description provided for @nachlassFuerMich.
  ///
  /// In de, this message translates to:
  /// **'Du bist Nachlasskontakt für'**
  String get nachlassFuerMich;

  /// No description provided for @nachlassKeine.
  ///
  /// In de, this message translates to:
  /// **'Noch niemand benannt.'**
  String get nachlassKeine;

  /// No description provided for @nachlassBenennen.
  ///
  /// In de, this message translates to:
  /// **'Benennen'**
  String get nachlassBenennen;

  /// No description provided for @nachlassAblehnen.
  ///
  /// In de, this message translates to:
  /// **'Ablehnen'**
  String get nachlassAblehnen;

  /// No description provided for @nachlassVerlangen.
  ///
  /// In de, this message translates to:
  /// **'Zugang verlangen'**
  String get nachlassVerlangen;

  /// No description provided for @nachlassZurueckziehen.
  ///
  /// In de, this message translates to:
  /// **'Anfrage zurückziehen'**
  String get nachlassZurueckziehen;

  /// No description provided for @nachlassFristTage.
  ///
  /// In de, this message translates to:
  /// **'{n} Tage Frist'**
  String nachlassFristTage(int n);

  /// No description provided for @nachlassOffen.
  ///
  /// In de, this message translates to:
  /// **'verlangt Zugang – ohne Widerspruch ab {tag}'**
  String nachlassOffen(String tag);

  /// No description provided for @nachlassHatZugang.
  ///
  /// In de, this message translates to:
  /// **'hat Zugang seit {tag}'**
  String nachlassHatZugang(String tag);

  /// No description provided for @nachlassDuHastZugang.
  ///
  /// In de, this message translates to:
  /// **'Zugang seit {tag} – unter „Geteilt mit mir“'**
  String nachlassDuHastZugang(String tag);

  /// No description provided for @nachlassVerlangenFrage.
  ///
  /// In de, this message translates to:
  /// **'Zugang zur Bibliothek von {name} verlangen? {name} sieht die Anfrage und kann {tage} Tage lang widersprechen. Danach siehst du die ganze Bibliothek, nur zum Ansehen und Herunterladen.'**
  String nachlassVerlangenFrage(String name, int tage);

  /// No description provided for @nachlassAnfrage.
  ///
  /// In de, this message translates to:
  /// **'{name} verlangt Zugang zu deiner Bibliothek (Nachlasskontakt). Ohne Widerspruch bekommt {name} ihn am {tag}.'**
  String nachlassAnfrage(String name, String tag);

  /// No description provided for @collage.
  ///
  /// In de, this message translates to:
  /// **'Collage'**
  String get collage;

  /// No description provided for @collageVorlage.
  ///
  /// In de, this message translates to:
  /// **'Vorlage'**
  String get collageVorlage;

  /// No description provided for @collageFormat.
  ///
  /// In de, this message translates to:
  /// **'Format'**
  String get collageFormat;

  /// No description provided for @collageAbstand.
  ///
  /// In de, this message translates to:
  /// **'Abstand'**
  String get collageAbstand;

  /// No description provided for @collageEcken.
  ///
  /// In de, this message translates to:
  /// **'Ecken'**
  String get collageEcken;

  /// No description provided for @collageHintergrund.
  ///
  /// In de, this message translates to:
  /// **'Hintergrund'**
  String get collageHintergrund;

  /// No description provided for @collageReihenfolge.
  ///
  /// In de, this message translates to:
  /// **'Reihenfolge'**
  String get collageReihenfolge;

  /// No description provided for @collageReihenfolgeHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ein Tipp setzt ein Foto an den Anfang – bei „Gross links“ und „Gross oben“ wird es das grosse.'**
  String get collageReihenfolgeHinweis;

  /// No description provided for @collageRaster.
  ///
  /// In de, this message translates to:
  /// **'Raster'**
  String get collageRaster;

  /// No description provided for @collageReihe.
  ///
  /// In de, this message translates to:
  /// **'Nebeneinander'**
  String get collageReihe;

  /// No description provided for @collageStapel.
  ///
  /// In de, this message translates to:
  /// **'Untereinander'**
  String get collageStapel;

  /// No description provided for @collageGrossLinks.
  ///
  /// In de, this message translates to:
  /// **'Gross links'**
  String get collageGrossLinks;

  /// No description provided for @collageGrossOben.
  ///
  /// In de, this message translates to:
  /// **'Gross oben'**
  String get collageGrossOben;

  /// No description provided for @collageQuadrat.
  ///
  /// In de, this message translates to:
  /// **'Quadrat'**
  String get collageQuadrat;

  /// No description provided for @collageQuer.
  ///
  /// In de, this message translates to:
  /// **'3:2'**
  String get collageQuer;

  /// No description provided for @collageHoch.
  ///
  /// In de, this message translates to:
  /// **'2:3'**
  String get collageHoch;

  /// No description provided for @collageStory.
  ///
  /// In de, this message translates to:
  /// **'9:16'**
  String get collageStory;

  /// No description provided for @collageGespeichert.
  ///
  /// In de, this message translates to:
  /// **'Collage gespeichert – sie steht in der Zeitleiste bei ihren Fotos.'**
  String get collageGespeichert;

  /// No description provided for @collageZweiBisNeun.
  ///
  /// In de, this message translates to:
  /// **'Eine Collage braucht 2 bis 9 Fotos.'**
  String get collageZweiBisNeun;

  /// No description provided for @erinnerungsfilterTitel.
  ///
  /// In de, this message translates to:
  /// **'Erinnerungen filtern'**
  String get erinnerungsfilterTitel;

  /// No description provided for @erinnerungsfilterHinweis.
  ///
  /// In de, this message translates to:
  /// **'Ausgewählte Personen, Alben und Zeiträume aus automatischen Rückblicken ausschließen. Diese Auswahl gilt auf allen verbundenen Geräten.'**
  String get erinnerungsfilterHinweis;

  /// No description provided for @erinnerungPersonen.
  ///
  /// In de, this message translates to:
  /// **'Personen'**
  String get erinnerungPersonen;

  /// No description provided for @erinnerungAlben.
  ///
  /// In de, this message translates to:
  /// **'Alben'**
  String get erinnerungAlben;

  /// No description provided for @erinnerungZeiten.
  ///
  /// In de, this message translates to:
  /// **'Zeiträume'**
  String get erinnerungZeiten;

  /// No description provided for @erinnerungEintragFehlt.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr vorhanden'**
  String get erinnerungEintragFehlt;

  /// No description provided for @erinnerungZeitraumEntfernen.
  ///
  /// In de, this message translates to:
  /// **'Zeitraum entfernen'**
  String get erinnerungZeitraumEntfernen;

  /// No description provided for @erinnerungZeitraumHinzufuegen.
  ///
  /// In de, this message translates to:
  /// **'Zeitraum hinzufügen'**
  String get erinnerungZeitraumHinzufuegen;

  /// No description provided for @erinnerungsfilterFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Filter konnten nicht gespeichert werden.'**
  String get erinnerungsfilterFehler;

  /// No description provided for @erinnerungsfilterSpeichern.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get erinnerungsfilterSpeichern;

  /// No description provided for @beschriftungTitel.
  ///
  /// In de, this message translates to:
  /// **'Beschriftungsvorschläge'**
  String get beschriftungTitel;

  /// No description provided for @beschriftungHinweis.
  ///
  /// In de, this message translates to:
  /// **'Schlage Personen, Orte oder ein ungefähres Aufnahmejahr vor. Der Besitzer prüft und übernimmt die Angaben.'**
  String get beschriftungHinweis;

  /// No description provided for @beschriftungFehler.
  ///
  /// In de, this message translates to:
  /// **'Die Aktion konnte nicht abgeschlossen werden. Aktualisiere die Liste und prüfe geänderte Angaben oder mehrdeutige Personen.'**
  String get beschriftungFehler;

  /// No description provided for @beschriftungPerson.
  ///
  /// In de, this message translates to:
  /// **'Person'**
  String get beschriftungPerson;

  /// No description provided for @beschriftungOrt.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get beschriftungOrt;

  /// No description provided for @beschriftungJahr.
  ///
  /// In de, this message translates to:
  /// **'Ungefähres Aufnahmejahr'**
  String get beschriftungJahr;

  /// No description provided for @beschriftungGesichtWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Gesicht im Foto wählen'**
  String get beschriftungGesichtWaehlen;

  /// No description provided for @beschriftungGesicht.
  ///
  /// In de, this message translates to:
  /// **'Gesicht {anzahl}'**
  String beschriftungGesicht(int anzahl);

  /// No description provided for @beschriftungVorschlagen.
  ///
  /// In de, this message translates to:
  /// **'Vorschlag senden'**
  String get beschriftungVorschlagen;

  /// No description provided for @beschriftungAktuell.
  ///
  /// In de, this message translates to:
  /// **'Aktuell {wert}'**
  String beschriftungAktuell(String wert);

  /// No description provided for @beschriftungAngenommen.
  ///
  /// In de, this message translates to:
  /// **'Angenommen'**
  String get beschriftungAngenommen;

  /// No description provided for @beschriftungAbgelehnt.
  ///
  /// In de, this message translates to:
  /// **'Abgelehnt'**
  String get beschriftungAbgelehnt;

  /// No description provided for @beschriftungOffen.
  ///
  /// In de, this message translates to:
  /// **'Offen'**
  String get beschriftungOffen;

  /// No description provided for @beschriftungAblehnen.
  ///
  /// In de, this message translates to:
  /// **'Ablehnen'**
  String get beschriftungAblehnen;

  /// No description provided for @beschriftungAnnehmen.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get beschriftungAnnehmen;

  /// No description provided for @beschriftungFoto.
  ///
  /// In de, this message translates to:
  /// **'Foto prüfen'**
  String get beschriftungFoto;

  /// No description provided for @beschriftungAktualisieren.
  ///
  /// In de, this message translates to:
  /// **'Aktualisieren'**
  String get beschriftungAktualisieren;

  /// No description provided for @beschriftungPersonAutomatisch.
  ///
  /// In de, this message translates to:
  /// **'Passende oder neue Person'**
  String get beschriftungPersonAutomatisch;

  /// No description provided for @erinnerungsfilterZeitbezug.
  ///
  /// In de, this message translates to:
  /// **'Die gespeicherten Zeiträume brauchen einen eindeutigen Zeitbezug. Speichern bestätigt sie nach der Zeitzone dieses Geräts. Bis dahin bleiben automatische Rückblicke gesperrt.'**
  String get erinnerungsfilterZeitbezug;

  /// No description provided for @beschriftungWeiterePersonen.
  ///
  /// In de, this message translates to:
  /// **'Weitere gleichnamige Personen'**
  String get beschriftungWeiterePersonen;

  /// No description provided for @zeitkapselTitel.
  ///
  /// In de, this message translates to:
  /// **'Zeitkapsel'**
  String get zeitkapselTitel;

  /// No description provided for @zeitkapselOeffnetAm.
  ///
  /// In de, this message translates to:
  /// **'Diese Zeitkapsel öffnet sich am {datum}.'**
  String zeitkapselOeffnetAm(String datum);

  /// No description provided for @zeitkapselVon.
  ///
  /// In de, this message translates to:
  /// **'Zeitkapsel von {name} · ab {datum}'**
  String zeitkapselVon(String name, String datum);

  /// No description provided for @zeitkapselBis.
  ///
  /// In de, this message translates to:
  /// **'Zeitkapsel: sichtbar ab {datum}'**
  String zeitkapselBis(String datum);

  /// No description provided for @zeitkapselSofort.
  ///
  /// In de, this message translates to:
  /// **'Sofort sichtbar'**
  String get zeitkapselSofort;

  /// No description provided for @zeitkapselTagWaehlen.
  ///
  /// In de, this message translates to:
  /// **'Erst ab einem Tag …'**
  String get zeitkapselTagWaehlen;

  /// No description provided for @zeitkapselWann.
  ///
  /// In de, this message translates to:
  /// **'Ab wann sichtbar?'**
  String get zeitkapselWann;

  /// No description provided for @zeitkapselHinweis.
  ///
  /// In de, this message translates to:
  /// **'Zeitkapsel: Bis zum gewählten Tag sieht das Konto nur, dass es das Album gibt und wann es aufgeht – etwa zum 18. Geburtstag.'**
  String get zeitkapselHinweis;
}

class _TeilenTexteDelegate extends LocalizationsDelegate<TeilenTexte> {
  const _TeilenTexteDelegate();

  @override
  Future<TeilenTexte> load(Locale locale) {
    return SynchronousFuture<TeilenTexte>(lookupTeilenTexte(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_TeilenTexteDelegate old) => false;
}

TeilenTexte lookupTeilenTexte(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return TeilenTexteDe();
    case 'en':
      return TeilenTexteEn();
  }

  throw FlutterError(
    'TeilenTexte.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
