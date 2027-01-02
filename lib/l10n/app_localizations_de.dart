// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppTexteDe extends AppTexte {
  AppTexteDe([String locale = 'de']) : super(locale);

  @override
  String get umzugBudgetFehler =>
      'Der Export enthält mehr als 200.000 Dateien oder insgesamt mehr als 128 MiB JSON-/XMP-Beilagen. Teile ihn bitte in kleinere Ordner oder Exporte auf.';

  @override
  String get umzugQuelleLesen => 'Export wird entpackt und geprüft …';

  @override
  String get umzugKonflikt =>
      'Die Beschreibungen widersprechen sich. Vorgeschlagen wird Takeout; ohne Übernahme bleiben die Datei-Angaben erhalten.';

  @override
  String get allgAbbrechen => 'Abbrechen';

  @override
  String get allgSpeichern => 'Speichern';

  @override
  String get allgSchliessen => 'Schließen';

  @override
  String get allgErstellen => 'Erstellen';

  @override
  String get allgStarten => 'Starten';

  @override
  String get allgName => 'Name';

  @override
  String get allgMehr => 'Mehr';

  @override
  String get allgAlleAnzeigen => 'Alle anzeigen';

  @override
  String get navFotos => 'Fotos';

  @override
  String get navArchiv => 'Archiv';

  @override
  String get auswArchiv => 'Archivieren oder aus dem Archiv holen';

  @override
  String auswRueckArchiviert(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return '$_temp0 archiviert';
  }

  @override
  String auswRueckAusArchiv(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return '$_temp0 aus dem Archiv geholt';
  }

  @override
  String get navFavoriten => 'Favoriten';

  @override
  String get navOrte => 'Orte';

  @override
  String get navStatistik => 'Statistik';

  @override
  String get navRueckblick => 'Rückblick';

  @override
  String get navDuplikate => 'Duplikate';

  @override
  String get navPapierkorb => 'Papierkorb';

  @override
  String get navBibliothek => 'Bibliothek';

  @override
  String get navGruppeEntdecken => 'Entdecken';

  @override
  String get navGruppeVerwalten => 'Verwalten';

  @override
  String get navImportieren => 'Importieren';

  @override
  String get navLeisteFixieren => 'Leiste fixieren';

  @override
  String get navLeisteLoesen => 'Fixierung lösen';

  @override
  String get navKalender => 'Kalender';

  @override
  String get navReisen => 'Reisen';

  @override
  String kuerzelUebrigeBereiche(String taste) {
    return 'Die Ziffern folgen der Leiste von oben: ${taste}1 Fotos bis ${taste}9 Stammbaum, ${taste}0 Einstellungen. Alles Weitere über ${taste}K.';
  }

  @override
  String get navKarte => 'Karte';

  @override
  String get navSuche => 'Suche';

  @override
  String get navPersonen => 'Personen';

  @override
  String get navAlben => 'Alben';

  @override
  String get navWerkzeuge => 'Werkzeuge';

  @override
  String get navEinstellungen => 'Einstellungen';

  @override
  String get importierenTooltip => 'Fotos/Videos importieren';

  @override
  String geoeffneteBibliothek(String name) {
    return 'Geöffnete Bibliothek: $name';
  }

  @override
  String get restaurierungWirdVorbereitet =>
      'KI-Restaurierung wird vorbereitet …';

  @override
  String restaurierungWartend(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos in der Warteschlange für die KI-Restaurierung',
      one: '1 Foto in der Warteschlange für die KI-Restaurierung',
    );
    return '$_temp0';
  }

  @override
  String analyseLaeuft(
    String stufe,
    int nummer,
    int gesamt,
    String fortschritt,
  ) {
    return '$stufe wird berechnet (Schritt $nummer von $gesamt$fortschritt)';
  }

  @override
  String get kuerzelTitel => 'Tastaturkürzel';

  @override
  String get kuerzelRaster => 'Raster (Zeitleiste, Kalender, Album, Suche)';

  @override
  String get kuerzelUmschaltKlick => 'Umschalt-Klick';

  @override
  String get kuerzelStrg => 'Strg';

  @override
  String kuerzelStrgKlick(String taste) {
    return '$taste-Klick';
  }

  @override
  String get kuerzelUmschaltPfeil => 'Umschalt + Pfeil';

  @override
  String get kuerzelBereichWaehlen => 'Alles bis hierher dazunehmen';

  @override
  String get kuerzelEinzelnWaehlen => 'Eine einzelne Kachel umschalten';

  @override
  String get kuerzelRahmenBewegen => 'Den Rahmen durchs Raster bewegen';

  @override
  String get kuerzelAuswahlZiehen => 'Die Auswahl mitziehen';

  @override
  String get kuerzelFarbmarkeSetzen => 'Farbmarke setzen';

  @override
  String get kuerzelAuswahlLeeren => 'Auswahl leeren';

  @override
  String get kuerzelFotoOeffnen => 'Foto öffnen';

  @override
  String get kuerzelWirktAuf =>
      'Die Tasten wirken auf die Auswahl. Gibt es keine, wirken sie auf die Kachel, auf der der Rahmen steht.';

  @override
  String get einstBeschrKuerzel => 'Alle Tastaturkürzel auf einen Blick';

  @override
  String get kuerzelNavigation => 'Navigation';

  @override
  String get kuerzelVollbild => 'Vollbildansicht';

  @override
  String get kuerzelSichtung => 'Sichtungs-Modus (Culling)';

  @override
  String get kuerzelBereicheWechseln => 'Zwischen den Hauptbereichen wechseln';

  @override
  String get kuerzelUebersichtOeffnen => 'Diese Übersicht öffnen';

  @override
  String get kuerzelVorherigesNaechstes => 'Vorheriges / nächstes Foto';

  @override
  String get kuerzelLeertaste => 'Leertaste';

  @override
  String get kuerzelNaechstesFoto => 'Nächstes Foto';

  @override
  String get kuerzelUmschaltZiffer => 'Umschalt + 0 – 9';

  @override
  String get kuerzelBewertenUndWeiter => 'Bewerten und zum nächsten Foto';

  @override
  String get kuerzelBewertungSetzen => 'Sternebewertung setzen';

  @override
  String get kuerzelFavoritUmschalten => 'Favorit umschalten';

  @override
  String get kuerzelPapierkorbMitBestaetigung =>
      'In den Papierkorb verschieben (mit Bestätigung)';

  @override
  String get kuerzelSofortAblehnen =>
      'Sofort ablehnen und weiter (ohne Bestätigung)';

  @override
  String get kuerzelWeiterNachBewertung =>
      'Mit „Nach dem Bewerten weiter“ in der Leiste: bewerten und weiter, auch ohne Umschalt';

  @override
  String kuerzelZoomWischen(String taste) {
    return '$taste + Wischen';
  }

  @override
  String get kuerzelZoomImBild =>
      'Ins Bild hinein- und herauszoomen (auch mit einer Magic Mouse)';

  @override
  String get kuerzelDrittelRaster => 'Drittel-Raster ein- oder ausblenden';

  @override
  String get kuerzelFokusPeaking => 'Fokus-Peaking ein- oder ausschalten';

  @override
  String get timelineLeer => 'Noch keine Fotos in der Bibliothek.';

  @override
  String get timelineJahre => 'Jahre';

  @override
  String get timelineDetails => 'Details';

  @override
  String loeschenTitel(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos löschen?',
      one: 'Foto löschen?',
    );
    return '$_temp0';
  }

  @override
  String loeschenHinweis(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Diese Fotos werden in den Papierkorb verschoben.',
      one: 'Wird in den Papierkorb verschoben.',
    );
    return '$_temp0';
  }

  @override
  String get albumNeu => 'Neues Album';

  @override
  String get albumName => 'Albumname';

  @override
  String get albenLeer => 'Noch keine Alben vorhanden.';

  @override
  String get albenIntelligente => 'Intelligente Alben';

  @override
  String get albenGewoehnliche => 'Alben';

  @override
  String get albenOrdnerNeu => 'Neuer Ordner';

  @override
  String get albenOrdnerName => 'Name des Ordners';

  @override
  String get albenOrdnerUmbenennen => 'Ordner umbenennen';

  @override
  String get albenOrdnerAufloesen => 'Ordner auflösen';

  @override
  String albenOrdnerAufloesenFrage(String name) {
    return '„$name“ auflösen? Die Alben darin bleiben erhalten und stehen danach oben.';
  }

  @override
  String albenOrdnerAufgeloest(String name) {
    return 'Ordner „$name“ aufgelöst';
  }

  @override
  String get albenOrdnerNachOben => 'Nach oben';

  @override
  String get albenOrdnerNachUnten => 'Nach unten';

  @override
  String get albenOrdnerLeer => 'Leer – Alben hierher ziehen.';

  @override
  String get albumInOrdner => 'In Ordner verschieben';

  @override
  String get albumOhneOrdner => 'Ohne Ordner';

  @override
  String albumVerschoben(String album) {
    return '„$album“ verschoben';
  }

  @override
  String get albumLoeschen => 'Album löschen';

  @override
  String albumLoeschenFrage(String name) {
    return '„$name“ löschen? Die Fotos bleiben in der Bibliothek, nur das Album verschwindet.';
  }

  @override
  String albumLoeschenFrageGeteilt(String name) {
    return '„$name“ löschen? Die Fotos bleiben in der Bibliothek, nur das Album verschwindet – auch bei den Konten, mit denen es geteilt ist.';
  }

  @override
  String get albumIntelligentLoeschen => 'Intelligentes Album löschen';

  @override
  String albumIntelligentLoeschenFrage(String name) {
    return '„$name“ entfernen? Die Aufnahmen bleiben, nur die gespeicherte Suche verschwindet.';
  }

  @override
  String get albenIntelligentWoher =>
      'Ein intelligentes Album ist eine gespeicherte Suche: Es sammelt keine Aufnahmen ein, sondern zeigt jedes Mal neu, was gerade passt. Angelegt wird es in der Suche über das Lesezeichen neben dem Suchfeld.';

  @override
  String get erkundenPersonen => 'Personen';

  @override
  String get erkundenOrte => 'Orte';

  @override
  String get erkundenLetzteAlben => 'Zuletzt hinzugefügte Alben';

  @override
  String get erkundenLetzteFotos => 'Zuletzt hinzugefügte Fotos';

  @override
  String get erkundenZuletztAngesehen => 'Zuletzt angesehen';

  @override
  String get erkundenZuletztBearbeitet => 'Zuletzt bearbeitet';

  @override
  String get erkundenZuletztGeteilt => 'Zuletzt geteilt';

  @override
  String get zuletztTitel => 'Zuletzt';

  @override
  String get zuletztAngesehen => 'Angesehen';

  @override
  String get zuletztBearbeitet => 'Bearbeitet';

  @override
  String get zuletztGeteilt => 'Geteilt';

  @override
  String get zuletztLeerAngesehen =>
      'Noch nichts angesehen. Ein Foto zählt, sobald es zwei Sekunden im Vollbild stand.';

  @override
  String get zuletztLeerBearbeitet => 'Noch nichts bearbeitet.';

  @override
  String get zuletztLeerGeteilt => 'Noch nichts geteilt oder exportiert.';

  @override
  String get zuletztAus => 'Der Verlauf ist ausgeschaltet.';

  @override
  String get zuletztVerlaufFuehren => 'Verlauf führen';

  @override
  String get zuletztVerlaufHinweis =>
      'Was du ansiehst, teilst und exportierst, merkt sich nur dieser Rechner. Gesperrte Fotos stehen nie darin. „Zuletzt bearbeitet“ kommt aus der Bibliothek und bleibt auch ausgeschaltet.';

  @override
  String get zuletztVerlaufLeeren => 'Verlauf leeren';

  @override
  String get zuletztVerlaufLeerenFrage => 'Verlauf leeren?';

  @override
  String get zuletztVerlaufLeerenText =>
      '„Zuletzt angesehen“ und „Zuletzt geteilt“ werden auf diesem Rechner geleert. Die Fotos, Links und Albumteilungen bleiben.';

  @override
  String get erkundenErinnerungen => 'Erinnerungen';

  @override
  String get ohneOrtLeer => 'Noch keine Fotos mit bekanntem Ort.';

  @override
  String get karteTitel => 'Karte';

  @override
  String get karteAnsicht => 'Kartenansicht';

  @override
  String get karteTexturNachweis =>
      'Erd-/Sternentextur: Solar System Scope (CC BY 4.0)';

  @override
  String karteLuftbildNachweis(String nennung) {
    return 'Luftbild: $nennung';
  }

  @override
  String get karteGlobusLuftbildHinweis =>
      'Der Globus zeigt hier Luftbilder. Straßen und Ortsnamen stehen in der Karte – tippe auf einen Pin, um an dieser Stelle zu wechseln.';

  @override
  String get kalenderLeer => 'Noch keine Fotos für eine Jahresübersicht.';

  @override
  String get kalenderJahrLeer => 'Keine Fotos in diesem Jahr.';

  @override
  String kalenderAnzahlFotos(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos/Videos',
      one: '$anzahl Foto/Video',
    );
    return '$_temp0';
  }

  @override
  String get sucheSpeichernTitel => 'Suche speichern';

  @override
  String get sucheModellFehlt =>
      'Für die Kontext-Suche fehlt das Bildsuche-Modell. Es lässt sich in den Einstellungen unter „KI-Modelle“ laden.';

  @override
  String get sucheModellLaedt => 'Modell für die Bildsuche wird geladen …';

  @override
  String get sucheOhneEmbeddings =>
      'Noch ist kein Foto für die KI-Bildsuche ausgewertet. Der Durchgang steht unter Werkzeuge → Aufgaben („CLIP-Embeddings“).';

  @override
  String get sucheOhneTexterkennung =>
      'Noch ist auf keinem Foto Text erkannt worden. Der Durchgang steht unter Werkzeuge → Aufgaben („Text erkennen (OCR)“).';

  @override
  String sucheModellUnbrauchbar(String datei) {
    return 'Das Modell $datei liegt zwar auf der Platte, lässt sich aber nicht öffnen. Lade es unter Einstellungen → KI-Modelle neu – die Suche und die KI-Schlagwörter brauchen es.';
  }

  @override
  String sucheFehlgeschlagen(String fehler) {
    return 'Suche fehlgeschlagen: $fehler';
  }

  @override
  String get suchePlatzhalterKontext =>
      'z.B. „Sonnenuntergang am Meer“, „Hund im Schnee“ …';

  @override
  String get suchePlatzhalterDateiname => 'Dateiname …';

  @override
  String get suchePlatzhalterBeschreibung => 'Beschreibung …';

  @override
  String get suchePlatzhalterText => 'Text im Foto …';

  @override
  String get suchePlatzhalterBildunterschrift => 'z.B. „dog“, „sunset“ …';

  @override
  String get werkzStaubText =>
      'Untersucht eine Stichprobe der Aufnahmen einer Kamera darauf, ob an immer derselben Stelle ein dunkler Fleck sitzt.';

  @override
  String get staubTitel => 'Sensorstaub suchen';

  @override
  String get staubErklaerung =>
      'Sensorstaub sitzt bei jeder Aufnahme derselben Kamera an derselben Stelle. Genau daran ist er zu erkennen: Die App untersucht eine über den ganzen Zeitraum verteilte Stichprobe und meldet nur, was immer wieder an derselben Stelle auftaucht. Ein einzelnes dunkles Pünktchen kann alles sein.';

  @override
  String get staubKeineKameras =>
      'In dieser Bibliothek ist keine Kamera vermerkt.';

  @override
  String get staubSuchen => 'Suchen';

  @override
  String staubFortschritt(int erledigt, int gesamt) {
    return '$erledigt von $gesamt Aufnahmen untersucht';
  }

  @override
  String staubNichtsGefunden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          'Auf $anzahl untersuchten Aufnahmen wurde kein Sensorstaub gefunden.',
      one: 'Auf der untersuchten Aufnahme wurde kein Sensorstaub gefunden.',
    );
    return '$_temp0';
  }

  @override
  String staubGefunden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Stellen, die immer wieder auftauchen',
      one: '1 Stelle, die immer wieder auftaucht',
    );
    return '$_temp0';
  }

  @override
  String staubAufWievielen(int treffer, int gesamt) {
    return 'auf $treffer von $gesamt untersuchten Aufnahmen';
  }

  @override
  String staubUebersprungen(int anzahl, int gesamt) {
    return '$anzahl von $gesamt Aufnahmen liessen sich nicht lesen und wurden übersprungen.';
  }

  @override
  String get staubImEditorOeffnen =>
      'Eine betroffene Aufnahme im Bildeditor öffnen';

  @override
  String get allgKamera => 'Kamera';

  @override
  String get sucheSatzVerwerfen => 'Deutung zurücknehmen und wörtlich suchen';

  @override
  String get sucheOptionen => 'Suchoptionen';

  @override
  String get sucheAusloesen => 'Suchen';

  @override
  String get sucheAnleitung =>
      'Gib einen Suchbegriff ein oder wähle Suchoptionen.';

  @override
  String get sucheKeineTreffer => 'Keine Treffer.';

  @override
  String get viewerInfo => 'Info';

  @override
  String get viewerTeilen => 'Teilen';

  @override
  String get viewerExportieren => 'Exportieren';

  @override
  String get viewerEntwickeln => 'Entwickeln';

  @override
  String get viewerBearbeiten => 'Bearbeiten';

  @override
  String get viewerZuschneiden => 'Video bearbeiten';

  @override
  String get viewerDiaschauStarten => 'Diaschau starten';

  @override
  String get viewerDiaschauStoppen => 'Diaschau stoppen';

  @override
  String get viewerFavoritSetzen => 'Als Favorit markieren (F)';

  @override
  String get viewerFavoritEntfernen => 'Favorit entfernen (F)';

  @override
  String get viewerInGesperrtenOrdner =>
      'In gesperrten Ordner verschieben (verschlüsselt)';

  @override
  String get viewerInPapierkorb => 'In den Papierkorb verschieben (⌫)';

  @override
  String get viewerVorherigesFoto => 'Vorheriges Foto';

  @override
  String get viewerNaechstesFoto => 'Nächstes Foto';

  @override
  String get viewerInTimelineZeigen => 'Foto in der Timeline anzeigen';

  @override
  String get viewerAehnlicheZeigen => 'Ähnliche Bilder anzeigen';

  @override
  String get viewerMetadatenBearbeiten => 'Metadaten bearbeiten';

  @override
  String get viewerGesichterBearbeiten => 'Gesichter bearbeiten';

  @override
  String get viewerGesichterZeigen => 'Gesichter zeigen';

  @override
  String get viewerGesichterVerbergen => 'Gesichter verbergen';

  @override
  String get viewerKeineGesichter =>
      'Auf diesem Foto ist kein Gesicht erkannt.';

  @override
  String get viewerOriginalNichtDa =>
      'Das Original liegt nicht hier, und der Server ist nicht erreichbar. Zu sehen ist die Vorschau.';

  @override
  String get viewerOriginalFehler => 'Das Original lässt sich nicht öffnen.';

  @override
  String get viewerGesichtBenennen => 'Gesicht benennen';

  @override
  String get viewerEntwicklungAnwenden => 'Kopierte Entwicklung anwenden';

  @override
  String get viewerEntwicklungAnwendenLang =>
      'Kopierte Entwicklung auf dieses Foto anwenden';

  @override
  String get viewerFokusPeaking =>
      'Fokus-Peaking: scharfe Kanten hervorheben (P)';

  @override
  String get viewerGesichtUnscharf => 'Auch das schärfste Gesicht ist unscharf';

  @override
  String get viewerTextZeigen => 'Erkannten Text hervorheben';

  @override
  String get viewerTextVerbergen => 'Texthervorhebung ausblenden';

  @override
  String get viewerKeinText => 'In diesem Foto wurde kein Text erkannt.';

  @override
  String get viewerTextNochNicht =>
      'Für dieses Foto sind noch keine Textstellen gespeichert – ein Lauf der Texterkennung holt sie nach.';

  @override
  String viewerZeileKopiert(String text) {
    return '„$text“ kopiert';
  }

  @override
  String get viewerFlachesSchwenken => 'Flaches Schwenken statt 3D-Kugel';

  @override
  String get viewerFlacheVorschau => 'Flache Vorschau statt 360°-Ansicht';

  @override
  String get viewerExportZielordner => 'Zielordner zum Exportieren wählen';

  @override
  String viewerExportiert(String dateien) {
    return 'Exportiert: $dateien';
  }

  @override
  String viewerExportFehlgeschlagen(String fehler) {
    return 'Export fehlgeschlagen: $fehler';
  }

  @override
  String viewerTeilenFehlgeschlagen(String fehler) {
    return 'Teilen fehlgeschlagen: $fehler';
  }

  @override
  String get personenTab => 'Personen';

  @override
  String get personenUnbenannteTab => 'Unbenannte Gesichter';

  @override
  String get personenLeer =>
      'Noch keine Personen angelegt. Wechsle zum Tab „Unbenannte Gesichter“, wähle ein paar Gesichter aus und ordne sie einer neuen Person zu.';

  @override
  String get tiereTab => 'Tiere';

  @override
  String get tiereLeer =>
      'Noch keine Tiere gefunden. Gesucht wird nach Hunden, Katzen und Pferden.';

  @override
  String get tiereOhneModell =>
      'Ohne das Modell „Tiere erkennen“ findet Photo Vault keine Tiere. Es lässt sich unter Einstellungen › KI-Modelle laden.';

  @override
  String get tiereAmServer =>
      'Der Server sucht nach Tieren; was er findet, kommt mit dem Abgleich.';

  @override
  String tiereOffen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos sind',
      one: '1 Foto ist',
    );
    return '$_temp0 noch nicht nach Tieren durchsucht.';
  }

  @override
  String get tiereJetztSuchen => 'Jetzt suchen';

  @override
  String get tiereSucheTitel => 'Nach Tieren suchen';

  @override
  String get tiereNichtsZuSuchen =>
      'Alle Fotos sind schon nach Tieren durchsucht.';

  @override
  String get tiereBenannt => 'Benannte Tiere';

  @override
  String tiereFotos(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return '$_temp0';
  }

  @override
  String tiereIstEs(String name) {
    return 'Ist das $name?';
  }

  @override
  String tiereDasIst(String name) {
    return 'Das ist $name';
  }

  @override
  String get tiereAlleBestaetigen => 'Alle bestätigen';

  @override
  String get tiereGruppen => 'Ähnliche ohne Namen';

  @override
  String get tiereEinzelne => 'Weitere ohne Namen';

  @override
  String tiereWeitere(int anzahl) {
    return '… und $anzahl weitere';
  }

  @override
  String get tiereBenennen => 'Benennen …';

  @override
  String get tiereBeiseitelegen => 'Beiseitelegen';

  @override
  String tiereBeiseitegelegt(int anzahl) {
    return 'Beiseitegelegt ($anzahl)';
  }

  @override
  String get tiereZurueckholen => 'Zurückholen';

  @override
  String get tiereFotoOeffnen => 'Foto öffnen';

  @override
  String get tiereWerIstDas => 'Wer ist das?';

  @override
  String get tiereNeuerName => 'Oder ein neues Tier: Name';

  @override
  String get tiereUmbenennen => 'Umbenennen …';

  @override
  String get tiereZusammenfuehrenMit => 'Ist dasselbe Tier wie …';

  @override
  String get tiereLoeschen => 'Tier löschen';

  @override
  String tiereLoeschenText(String name) {
    return '„$name“ löschen? Die Fotos bleiben; das Tier steht darauf danach wieder ohne Namen.';
  }

  @override
  String get personenLangeDruecken => 'lange drücken: zusammenführen';

  @override
  String get personenKeineUnbenannten =>
      'Keine unbenannten Gesichter (mehr). Neue erscheinen hier automatisch, sobald du weitere Fotos importierst oder erneut nach Gesichtern suchst. Einzelne kannst du auch selbst markieren: Foto öffnen, Rechtsklick → „Gesichter bearbeiten“ → „Gesicht nachtragen – Rahmen aufziehen“.';

  @override
  String get personenOhneGesichtsmodell =>
      'Ohne ein Modell für die Gesichtserkennung findet Photo Vault keine Gesichter.';

  @override
  String personenNochNichtDurchsucht(int offen) {
    String _temp0 = intl.Intl.pluralLogic(
      offen,
      locale: localeName,
      other: '$offen Aufnahmen sind noch nicht nach Gesichtern durchsucht.',
      one: 'Eine Aufnahme ist noch nicht nach Gesichtern durchsucht.',
    );
    return '$_temp0 Solange das aussteht, kann hier nichts stehen.';
  }

  @override
  String get personenJetztSuchen => 'Jetzt nach Gesichtern suchen';

  @override
  String get personenSucheLaeuft =>
      'Die Gesichtssuche läuft gerade. Die ersten Funde erscheinen hier, sobald sie durch ist.';

  @override
  String get personenSchwellenHinweis =>
      'Ähnlichkeitsschwelle einstellbar unter Werkzeuge → Gesichtserkennung.';

  @override
  String get personenDoppelklickHinweis =>
      'Doppelklick auf ein Gesicht öffnet das ganze Foto zur Kontrolle.';

  @override
  String get personenAutomatischGruppieren => 'Automatisch gruppieren';

  @override
  String get personenAehnlicheAuswaehlen => 'Ähnliche mit auswählen';

  @override
  String get personenAehnlicheAbwaehlen => 'Ähnliche abwählen';

  @override
  String personenZuordnen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Gesichter zuordnen',
      one: 'Gesicht zuordnen',
    );
    return '$_temp0';
  }

  @override
  String get personenModellFehlt =>
      'Für die Ähnlichkeitssuche wird das SFace-Modell benötigt (siehe Einstellungen → Modelle).';

  @override
  String personenKeineAehnlichen(String schwelle) {
    return 'Keine ähnlichen Gesichter über der Schwelle $schwelle gefunden.';
  }

  @override
  String get personenZuWenigeFuerClustering =>
      'Nicht genug unbenannte Gesichter mit Embedding für ein Clustering.';

  @override
  String get personenKeineGruppen => 'Keine ähnlichen Gruppen gefunden.';

  @override
  String get personenDauertTitel => 'Das kann etwas dauern';

  @override
  String personenDauertText(int anzahl) {
    return '$anzahl unbenannte Gesichter gefunden. Die automatische Gruppierung vergleicht jedes mit jedem und kann bei so vielen Gesichtern einige Zeit dauern (die App bleibt währenddessen bedienbar). Trotzdem starten?';
  }

  @override
  String personenZusammenfuehrenMit(String name) {
    return '„$name“ zusammenführen mit …';
  }

  @override
  String get personenZusammenfuehrenTitel => 'Zusammenführen bestätigen';

  @override
  String personenZusammenfuehrenText(String quelle, String ziel) {
    return 'Alle Fotos von „$quelle“ werden „$ziel“ zugeordnet. „$quelle“ wird danach gelöscht. Das lässt sich nicht rückgängig machen.';
  }

  @override
  String get personenZusammenfuehren => 'Zusammenführen';

  @override
  String get spracheTitel => 'Sprache';

  @override
  String get spracheSystem => 'Systemsprache';

  @override
  String get spracheDeutsch => 'Deutsch';

  @override
  String get spracheEnglisch => 'English';

  @override
  String get spracheHinweis =>
      'Betrifft nur die Oberfläche. Deine Alben, Schlagwörter und Personennamen bleiben, wie sie sind.';

  @override
  String get spracheVokabularTitel => 'Schlagwort-Vokabular mitübersetzen?';

  @override
  String spracheVokabularText(int bekannt, int gesamt) {
    return '$bekannt der $gesamt Begriffe im Vokabular stammen aus der mitgelieferten Startbestückung und lassen sich zuverlässig übersetzen. Bereits vergebene Schlagwörter wandern mit, es geht nichts verloren.';
  }

  @override
  String spracheVokabularSelbstAngelegt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl selbst hinzugefügte Begriffe bleiben unverändert.',
      one: 'Ein selbst hinzugefügter Begriff bleibt unverändert.',
      zero: '',
    );
    return '$_temp0';
  }

  @override
  String get spracheVokabularUebersetzen => 'Übersetzen';

  @override
  String get spracheVokabularBehalten => 'Unverändert lassen';

  @override
  String spracheVokabularFertig(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Begriffe übersetzt.',
      one: 'Ein Begriff übersetzt.',
    );
    return '$_temp0';
  }

  @override
  String get erkundenKeineOrte =>
      'Noch keine Orte aufgelöst (siehe Werkzeuge → Aufgaben, „Land/Bundesland/Stadt auflösen“).';

  @override
  String get erkundenKeineFotos => 'Noch keine Fotos importiert.';

  @override
  String get karteKeineOrteLang =>
      'Noch keine Fotos mit bekanntem Ort.\n\nDer Ort wird beim Import automatisch aus den GPS-Daten eines Fotos übernommen (falls vorhanden) oder lässt sich in der Info-Ansicht eines Fotos/Videos (Vollbildvorschau → ⓘ) manuell festlegen.';

  @override
  String einstOrdnerNichtGeoeffnet(String pfad) {
    return 'Ordner konnte nicht geöffnet werden: $pfad';
  }

  @override
  String einstBibWechselnTitel(String name) {
    return 'Zu „$name“ wechseln?';
  }

  @override
  String get einstBibWechselnText =>
      'Die App wird danach geschlossen und öffnet beim nächsten Start die gewählte Bibliothek.\n\nEs werden keine Fotos verschoben oder gelöscht – beide Bibliotheken bleiben unverändert an ihrem Ort.';

  @override
  String get einstBibGewechselt =>
      'Die Bibliothek wurde gewechselt. Es wurden keine Daten verschoben. Die App wird jetzt geschlossen – bitte danach manuell neu öffnen.';

  @override
  String get einstBibHinzufuegenAuswahl =>
      'Ordner einer bestehenden Bibliothek wählen – oder einen leeren Ordner für eine neue. Es wird nichts verschoben.';

  @override
  String get einstBibBestehendHinzugefuegt =>
      'Bestehende Bibliothek hinzugefügt.';

  @override
  String get einstBibLeerHinzugefuegt =>
      'Leerer Ordner hinzugefügt – beim Wechseln dorthin entsteht eine neue, leere Bibliothek.';

  @override
  String einstBibEntfernenTitel(String name) {
    return '„$name“ aus der Liste entfernen?';
  }

  @override
  String get einstBibEntfernenText =>
      'Die Bibliothek verschwindet nur aus dieser Liste. Fotos, Datenbank und Ordner bleiben unverändert erhalten und lassen sich jederzeit wieder hinzufügen.';

  @override
  String get einstBibNichtEntfernbar =>
      'Dieser Eintrag lässt sich nicht entfernen.';

  @override
  String get einstBibListe => 'Bibliotheken';

  @override
  String get einstBibStandard => 'Standard';

  @override
  String get einstBibHinzufuegen => 'Bibliothek hinzufügen…';

  @override
  String get einstBibAusListeEntfernen =>
      'Aus der Liste entfernen (löscht keine Fotos)';

  @override
  String get einstBibNichtGefunden =>
      'Ordner nicht gefunden – Laufwerk eingebunden?';

  @override
  String get einstBibWechselHinweis =>
      'Ein Wechsel biegt nur um, welche Bibliothek geöffnet wird – es werden keine Fotos verschoben. Zum Verlegen der aktuellen Bibliothek an einen anderen Ort dient „Speicherort ändern\" weiter unten.';

  @override
  String get einstBibVorigeFassung => 'Vorige Fassung wiederherstellen';

  @override
  String einstBibVorigeFassungStand(String datum) {
    return 'Stand vom $datum, bevor diese Fassung von Photo Vault die Bibliothek auf ein neues Format umgestellt hat.';
  }

  @override
  String get einstBibVorigeFassungAktion => 'Wiederherstellen';

  @override
  String get einstBibVorigeFassungTitel => 'Vorige Fassung wiederherstellen?';

  @override
  String einstBibVorigeFassungText(String datum) {
    return 'Die Bibliothek kehrt zum Stand vom $datum zurück. Was seitdem geändert wurde, fehlt danach: neu importierte Fotos, Alben, Bewertungen, Schlagwörter, Personen und Bearbeitungen. Die Dateien seitdem importierter Fotos bleiben im Bibliotheksordner; die Bibliotheks-Integritätsprüfung unter Werkzeuge findet sie.\n\nDer jetzige Stand wird vorher als library.vor-wiederherstellung.sqlite neben die Bibliothek gelegt. Danach schließt sich die App. Beim nächsten Start stellt diese Fassung die Bibliothek erneut auf das neue Format um. Wer mit der vorigen Fassung von Photo Vault weiterarbeiten will, installiert sie vor dem nächsten Start.';
  }

  @override
  String get einstBibVorigeFassungLaeuft =>
      'Stelle die vorige Fassung wieder her …';

  @override
  String get einstBibVorigeFassungFertig =>
      'Die vorige Fassung ist wiederhergestellt. Die App wird jetzt geschlossen – bitte danach manuell neu öffnen.';

  @override
  String get einstBibVorigeFassungFehler => 'Wiederherstellen fehlgeschlagen';

  @override
  String get einstSpeicherortTitel => 'Speicherort der aktiven Bibliothek';

  @override
  String get einstSpeicherortWaehlen =>
      'Fotos, Videos, Thumbnails und die Datenbank werden in diesen Ordner verschoben. Bitte einen bereits vorhandenen Ordner wählen (falls nötig vorher im Finder anlegen).';

  @override
  String get einstSpeicherortZuruecksetzenTitel => 'Speicherort zurücksetzen?';

  @override
  String get einstSpeicherortZuruecksetzenText =>
      'Die Bibliothek wird zurück in den Standard-App-Support-Ordner verschoben. Die App wird danach automatisch geschlossen – bitte anschließend neu öffnen.';

  @override
  String get einstSpeicherortZuruecksetzenLaeuft =>
      'Setze Speicherort zurück …';

  @override
  String get einstSpeicherortGeaendert =>
      'Der Speicherort wurde geändert. Die App wird jetzt geschlossen – bitte danach manuell neu öffnen, damit sie die Bibliothek am neuen Ort lädt.';

  @override
  String get einstImFinderAnzeigen => 'Im Finder anzeigen';

  @override
  String get einstAendern => 'Ändern…';

  @override
  String get einstZuruecksetzen => 'Zurücksetzen';

  @override
  String get einstWirdBerechnet => 'wird berechnet …';

  @override
  String get einstUeberwachtTitel => 'Überwachter Ordner';

  @override
  String get einstUeberwachtKeiner => 'Kein Ordner eingerichtet';

  @override
  String get einstUeberwachtErklaerung =>
      'Was in einem gewählten Ordner auftaucht, wird von selbst in die Bibliothek aufgenommen – alle fünf Minuten und bei jedem Start.';

  @override
  String get einstUeberwachtAktiv =>
      'Wird alle fünf Minuten geprüft. Eingelesen wird nur, was neu ist oder sich geändert hat; eine Datei, die gerade noch geschrieben wird, kommt beim nächsten Mal. Die Dateien bleiben dort liegen.';

  @override
  String get einstUeberwachtWaehlen => 'Ordner wählen…';

  @override
  String get einstUeberwachtAndererWaehlen => 'Anderen Ordner…';

  @override
  String get einstUeberwachtBeenden => 'Nicht mehr überwachen';

  @override
  String get einstUeberwachtAuswahl =>
      'Ordner wählen, der laufend auf neue Fotos geprüft werden soll. Die Dateien bleiben dort liegen; sie werden nur zusätzlich in die Bibliothek aufgenommen.';

  @override
  String einstUeberwachtUebernommen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl neue Fotos aus dem Ordner übernommen.',
      one: '1 neues Foto aus dem Ordner übernommen.',
    );
    return '$_temp0';
  }

  @override
  String get einstUrheberTitel => 'Urheber und Copyright';

  @override
  String get einstUrheberText =>
      'Fotos, deren Datei weder Urheber noch Copyright nennt, bekommen beim Import diese Angaben. Was in der Datei oder in ihrer XMP-Beilage steht, bleibt unverändert. Exportierte Fotos und XMP-Beilagen tragen die Angaben mit; der Export ohne Metadaten lässt sie weg.';

  @override
  String get einstUrheberFeld => 'Urheber';

  @override
  String get einstUrheberFeldHinweis => 'Vor- und Nachname';

  @override
  String get einstRechteFeld => 'Copyright';

  @override
  String einstRechteFeldHinweis(String platzhalter) {
    return '© $platzhalter Vor- und Nachname';
  }

  @override
  String einstRechteJahr(String platzhalter) {
    return '$platzhalter steht für das Aufnahmejahr des Fotos.';
  }

  @override
  String get einstUrheberGespeichert =>
      'Vorlage gespeichert. Sie gilt für alle Fotos, die von jetzt an hereinkommen.';

  @override
  String get einstUrheberAnwenden =>
      'Auf vorhandene Fotos ohne Angabe anwenden';

  @override
  String get einstUrheberAnwendenText =>
      'Ergänzt Fotos der Bibliothek, die weder Urheber noch Copyright tragen. Vorhandene Angaben bleiben, gesperrte Fotos bleiben unberührt.';

  @override
  String get einstUrheberLiestDateien =>
      'Lese zuerst, was die Dateien schon nennen …';

  @override
  String einstUrheberAngewendet(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos ergänzt.',
      one: '1 Foto ergänzt.',
      zero: 'Kein Foto ohne Angabe gefunden.',
    );
    return '$_temp0';
  }

  @override
  String get einstUrheberAmServer =>
      'Der Server ergänzt die Fotos; die Angaben kommen mit dem nächsten Abgleich.';

  @override
  String get einstUrheberKeineVorlage =>
      'Erst eine Vorlage eintragen und speichern.';

  @override
  String einstUrheberFehler(String fehler) {
    return 'Fehlgeschlagen: $fehler';
  }

  @override
  String get einstUrheberJeKamera => 'Für einzelne Kameras abweichend';

  @override
  String get einstUrheberJeKameraText =>
      'In den Kamera-Presets lässt sich je Kamera ein eigener Urheber und ein eigenes Copyright eintragen. Sie ersetzen dann diese Vorlage.';

  @override
  String get einstKiHinweis =>
      'Wie bei digiKam laufen alle KI-Funktionen offline auf diesem Rechner. Die Modelldateien werden nicht mitgeliefert, sondern bei Bedarf aus offiziellen Open-Source-Quellen heruntergeladen (einmalig, danach komplett offline nutzbar).';

  @override
  String get einstFormateStapelnTitel =>
      'Gleiche Aufnahme in mehreren Formaten stapeln';

  @override
  String einstFormateStapelnFehler(String fehler) {
    return 'Stapeln fehlgeschlagen: $fehler';
  }

  @override
  String get einstFormateStapelnText =>
      'Liegt ein Foto zugleich als HEIC und JPG oder als RAW und JPG vor, zeigt die Zeitleiste nur eine Fassung. Ebenso kommt eine verkleinerte Kopie aus einem Messenger hinter ihr Original, erkannt am Bildinhalt. Die anderen bleiben dahinter erhalten. Ausschalten zeigt sie wieder einzeln.';

  @override
  String get einstAutoAnalyseTitel =>
      'KI-Auswertung nach dem Import automatisch nachholen';

  @override
  String get einstAutoAnalyseText =>
      'Der Import legt die Fotos nur ab und bleibt dadurch schnell. Gesichter, Texterkennung, Bildsuche und Bildbeschreibung laufen danach im Hintergrund nach. Ausgeschaltet lässt sich das jederzeit unter Werkzeuge von Hand anstoßen.';

  @override
  String get einstNurErkennung =>
      'Nur Erkennung aktiv (Wiedererkennung: SFace-Modell fehlt noch)';

  @override
  String get einstAufgabenTitel => 'Aufgaben-Übersicht';

  @override
  String get einstAufgabenText =>
      'Alle Auswertungen mit Anzahl noch offener Fotos, einzeln anstoßbar';

  @override
  String get einstModellLoeschen => 'Modell löschen';

  @override
  String einstModellNichtGeladen(String beschreibung) {
    return '$beschreibung\n\nDas zugehörige Modell ist noch nicht geladen.';
  }

  @override
  String get einstVokabularText =>
      'Begriffe, die automatisch per KI-Bildsuche-Modell (CLIP) auf neu importierte Fotos angewendet werden. Änderungen hier gelten nur für künftige Fotos – um sie rückwirkend auf die vorhandene Bibliothek anzuwenden, siehe Werkzeuge → „Aufgaben“ → „KI-Tags“ → „Alle“.';

  @override
  String get einstBegriffHinzufuegenFeld => 'Begriff hinzufügen …';

  @override
  String get einstBegriffHinzufuegen => 'Begriff hinzufügen';

  @override
  String get einstOrteText =>
      'Ordnet dem GPS-Ort eines Fotos Land, Bundesland/Provinz und Stadt zu – komplett lokal über die nächstgelegene bekannte Stadt (GeoNames-Datensatz), ohne Anfrage an einen Online-Kartendienst. Für die Land-/Bundesland-/Stadt-Filter in den Suchoptionen nötig.';

  @override
  String get einstGeoTitel => 'GeoNames – Städte, Länder, Bundesländer';

  @override
  String einstGeoText(String lizenz) {
    return 'Städte ab 1000 Einwohnern weltweit (~10 MB). Lizenz: $lizenz.';
  }

  @override
  String get einstGeoLoeschen => 'GeoNames-Datensatz löschen';

  @override
  String get einstGesperrtText =>
      'Verschlüsselt private Fotos mit AES-256 (echte Verschlüsselung, nicht nur ein Anzeige-Filter) und blendet sie überall sonst (Timeline, Suche, Alben, Personen, Karte, Backup) aus. Ohne den PIN gibt es keine Wiederherstellung.';

  @override
  String get einstGesperrtEntsperrt =>
      'PIN eingerichtet – für diese Sitzung bereits entsperrt.';

  @override
  String get einstGesperrtOeffnen => 'Öffnen';

  @override
  String get einstPinAendern => 'PIN ändern';

  @override
  String get einstGesperrtAufloesenText =>
      'Alle Fotos im gesperrten Ordner werden entschlüsselt und wieder normal sichtbar (Timeline, Suche, Alben, Personen, Karte, Backup). Das lässt sich nicht rückgängig machen.';

  @override
  String get einstBackupVerschluesselungTitel => 'Backup-Verschlüsselung';

  @override
  String get einstBackupVerschluesselungText =>
      'Ermöglicht, manuelle und automatische Backups mit AES-256 zu verschlüsseln. Eigene Passphrase, unabhängig vom PIN des gesperrten Ordners – ein Backup landet oft extern und muss auch ohne diesen Rechner entschlüsselbar sein.';

  @override
  String get einstBackupEntsperrt =>
      'Eingerichtet – für diese Sitzung bereits entsperrt.';

  @override
  String get einstBackupGesperrt =>
      'Eingerichtet – wird beim nächsten Backup abgefragt.';

  @override
  String get einstBackupAendern => 'Ändern';

  @override
  String get einstBackupNieGesichert => 'Noch nie gesichert.';

  @override
  String get einstBackupVerschluesseln => 'Backup verschlüsseln';

  @override
  String get einstBackupPassphraseAbfrage =>
      'Fragt bei Bedarf die Backup-Passphrase von oben ab.';

  @override
  String get einstBackupZielWaehlen =>
      'Backup-Ziel wählen (z.B. dein Dropbox- oder Google-Drive-Ordner)';

  @override
  String get einstBackupOrdnerWaehlen =>
      'Backup-Ordner wählen (enthält \"PhotoVault-Backup\" bzw. \"originals\")';

  @override
  String get einstBackupEntschluesselnTitel =>
      'Backup-Verschlüsselung entfernen?';

  @override
  String get einstBackupEntschluesselnText =>
      'Neue Backups werden danach nicht mehr verschlüsselt. Bereits bestehende verschlüsselte Backups am Zielort bleiben unverändert und weiterhin nur mit der bisherigen Passphrase entschlüsselbar.';

  @override
  String einstBackupErgebnis(String text) {
    return 'Automatisches Backup: $text';
  }

  @override
  String einstBackupFehlgeschlagen(String fehler) {
    return 'Automatisches Backup fehlgeschlagen: $fehler';
  }

  @override
  String get einstBackupKeineNeuen =>
      'Keine neuen Dateien – Datenbank-Schnappschuss wird aktualisiert.';

  @override
  String get einstBackupZielHinweis =>
      'Wähle als Ziel z.B. deinen lokalen Dropbox- oder Google-Drive-Ordner – die Desktop-App des jeweiligen Anbieters lädt die Dateien dann automatisch in die Cloud hoch.';

  @override
  String get einstBackupAutoHinweis =>
      'Läuft nur, während die App geöffnet ist (kein Hintergrunddienst) – prüft beim Start und danach alle 30 Minuten, ob das Intervall abgelaufen ist. Sichert immer verschlüsselt, zusätzlich zu den Originaldateien auch einen Schnappschuss der gesamten Datenbank (Gesichter, Orte, Tags, Alben, Favoriten, …), damit sich bei Datenverlust der komplette Zustand wiederherstellen lässt. Löscht am Zielort nie etwas – lokale Löschungen werden bewusst nicht nachvollzogen.';

  @override
  String get einstBackupZuerstZiel => 'Zuerst einen Zielordner wählen.';

  @override
  String get einstBackupKeinOrdner => 'Kein Ordner gewählt.';

  @override
  String get einstBackupAutoZielWaehlen =>
      'Zielordner für automatisches Backup wählen';

  @override
  String get einstWaehlen => 'Wählen…';

  @override
  String get einstStuendlich => 'Stündlich';

  @override
  String get einstTaeglich => 'Täglich';

  @override
  String get einstWoechentlich => 'Wöchentlich';

  @override
  String get einstBackupGrenzeText =>
      'Begrenzt, wie viel pro Durchlauf ins Ziel geschrieben wird. Sinnvoll bei Cloud-Ordnern: Der Upload kommt sonst tagelang nicht hinterher. Der Rest folgt beim nächsten Intervall.';

  @override
  String get einstNieAusgefuehrt => 'Noch nie ausgeführt.';

  @override
  String get einstBackupPassphraseGesperrt =>
      'Backup-Passphrase muss für diese Sitzung noch entsperrt werden, bevor das automatische Backup laufen kann – z.B. über \"Jetzt synchronisieren\".';

  @override
  String get einstPapierkorbText =>
      'Löscht in den Papierkorb verschobene Fotos/Videos nach Ablauf der gewählten Frist endgültig – unwiderruflich, auch aus dem PIN-geschützten Papierkorb des gesperrten Ordners. Standardmäßig deaktiviert.';

  @override
  String get einstPapierkorbAus =>
      'Papierkorb-Ablauf ist standardmäßig ausgeschaltet.';

  @override
  String get einstResetText =>
      'Löscht unwiderruflich ALLE Fotos, Videos und die gesamte Datenbank dieser Bibliothek und beginnt danach mit einer leeren Bibliothek neu. Heruntergeladene KI-Modelle und Geodaten bleiben erhalten (kein erneuter Download nötig).';

  @override
  String get einstResetTitel => 'Datenbank zurücksetzen';

  @override
  String get einstResetKurz =>
      'Löscht alle Medien und Metadaten – nicht rückgängig zu machen.';

  @override
  String get einstResetKnopf => 'Zurücksetzen…';

  @override
  String get einstResetBestaetigenTitel => 'Datenbank wirklich zurücksetzen?';

  @override
  String get einstResetBestaetigenText =>
      'Löscht UNWIDERRUFLICH alle Fotos, Videos, Thumbnails und die gesamte Datenbank dieser Bibliothek (Alben, Personen, Tags, Orte, Favoriten, gesperrter Ordner, Papierkorb, gespeicherte Suchen, …). Heruntergeladene KI-Modelle und Geodaten bleiben erhalten. Erstelle vorher ein Backup, falls du dir nicht sicher bist – diese Aktion lässt sich NICHT rückgängig machen.';

  @override
  String get einstResetWort => 'ZURÜCKSETZEN';

  @override
  String get einstResetEndgueltig => 'Endgültig zurücksetzen';

  @override
  String get einstResetLaeuft => 'Lösche Bibliothek …';

  @override
  String get einstResetFertig =>
      'Die Bibliothek wurde vollständig gelöscht. Die App wird jetzt geschlossen – bitte danach manuell neu öffnen, um mit einer leeren Bibliothek neu zu beginnen.';

  @override
  String get einstResetFehlgeschlagen => 'Zurücksetzen fehlgeschlagen';

  @override
  String get einstResetTextVerbunden =>
      'Diese Bibliothek ist die Kopie einer Bibliothek auf dem Server. Zurücksetzen leert nur die Kopie auf diesem Rechner und lädt sie danach vom Server neu; auf dem Server wird nichts gelöscht.';

  @override
  String get einstResetKurzVerbunden =>
      'Leert die lokale Kopie und lädt sie vom Server neu.';

  @override
  String get einstResetBestaetigenTextVerbunden =>
      'Leert die Kopie dieser Bibliothek auf diesem Rechner – Datenbank, Vorschauen und zwischengespeicherte Originale – und lädt sie vom Server neu. Auf dem Server wird nichts gelöscht. Verbindung und Anmeldung bleiben bestehen, ebenso der PIN des gesperrten Ordners und die Einstellungen dieses Rechners. Änderungen, die der Server noch nicht übernommen hat, gehen verloren.';

  @override
  String get einstResetLaeuftVerbunden => 'Lade die Kopie vom Server neu …';

  @override
  String get einstResetFertigVerbunden =>
      'Die Kopie wurde vom Server neu geladen. Die App wird jetzt geschlossen – bitte danach wieder öffnen.';

  @override
  String get einstUeberTitel => 'Über diese App';

  @override
  String get einstKeineModelle => 'Keine KI-Modelle geladen';

  @override
  String einstModelleGeladen(int geladen, int gesamt) {
    return '$geladen von $gesamt KI-Modellen geladen';
  }

  @override
  String get einstModelleUnbenutzt =>
      'Die KI-Funktionen bleiben ohne sie unbenutzt.';

  @override
  String get einstAktualisierungHinweis =>
      'Die Prüfung fragt einmalig beim öffentlichen Veröffentlichungsverzeichnis nach der neuesten Versionsnummer. Es wird nichts über die Bibliothek übertragen, und es geschieht nur auf diesen Knopfdruck – nie von selbst.';

  @override
  String get einstAktualisierungAppStore =>
      'Aktualisierungen kommen über den Mac App Store.';

  @override
  String einstAktualisierungNeuer(String version) {
    return 'Neuere Fassung verfügbar: $version';
  }

  @override
  String get einstAktualisierungAktuell => 'Diese Fassung ist aktuell.';

  @override
  String einstAktualisierungFehler(String fehler) {
    return 'Prüfung fehlgeschlagen: $fehler';
  }

  @override
  String get einstVerschiebenFehlgeschlagen => 'Verschieben fehlgeschlagen';

  @override
  String einstVerschiebenKeinZugriff(String ordner) {
    return 'Photo Vault darf nicht in „$ordner“ schreiben. Prüfe die Zugriffsrechte dieses Ordners und der Ordner darin oder wähle einen anderen. Die Bibliothek bleibt am bisherigen Ort.';
  }

  @override
  String einstVerschiebenKeinPlatz(String ordner) {
    return 'In „$ordner“ ist nicht genug Platz für die Bibliothek. Die Bibliothek bleibt am bisherigen Ort.';
  }

  @override
  String einstVerschiebenKopieFehler(String ordner, String grund) {
    return 'Die Bibliothek konnte nicht vollständig nach „$ordner“ kopiert werden ($grund). Sie bleibt am bisherigen Ort.';
  }

  @override
  String get einstVerschiebenDateiUnvollstaendig =>
      'eine Datei kam nicht vollständig an';

  @override
  String get einstWechselnFehlgeschlagen => 'Wechseln fehlgeschlagen';

  @override
  String get einstNeustartTitel => 'Neustart erforderlich';

  @override
  String get einstNeustartNachFehler =>
      'Die Datenbank der Bibliothek war für diesen Vorgang schon geschlossen. Photo Vault muss deshalb neu gestartet werden – die App wird jetzt geschlossen, bitte danach manuell neu öffnen.';

  @override
  String get einstUebersetzeBeschreibungTitel =>
      'Bildbeschreibungen in die Oberflächensprache übersetzen';

  @override
  String get einstUebersetzeBeschreibungText =>
      'Das Beschreibungsmodell liefert nur Englisch – es gibt kein vergleichbar kleines deutsches. Ist das Modell „Übersetzung Englisch → Deutsch“ geladen, wird jede neue Beschreibung zusätzlich übersetzt. Das englische Original bleibt erhalten, die Suche findet beide.';

  @override
  String get einstUebersetzeSucheTitel => 'Suche und Schlagwörter übersetzen';

  @override
  String get einstUebersetzeSucheText =>
      'Der Text-Teil des Bildsuche-Modells versteht nur Englisch, das Schlagwort-Vokabular ist aber deutsch. Eingeschaltet wandern Suchanfrage und Vokabelbegriffe vorher durch die Übersetzung. An 103 Fotos gemessen trifft das bei 33 von 56 Begriffen genauer, bei 19 schlechter – und es vergibt deutlich weniger Schlagwörter. Deshalb zum Ausprobieren, nicht als Vorgabe.';

  @override
  String get allgEntfernen => 'Entfernen';

  @override
  String get allgEinrichten => 'Einrichten';

  @override
  String get allgHerunterladen => 'Herunterladen';

  @override
  String get allgAktiv => 'Aktiv';

  @override
  String get einstAbschnittErscheinungsbild => 'Erscheinungsbild';

  @override
  String get einstAbschnittModelle => 'KI-Modelle (lokal & quelloffen)';

  @override
  String get einstAbschnittHintergrund => 'Hintergrundaufgaben';

  @override
  String get einstAbschnittVokabular => 'KI-Tagging-Vokabular';

  @override
  String get einstAbschnittStandortdaten =>
      'Standortdaten (lokal & quelloffen)';

  @override
  String get einstAbschnittGesperrterOrdner => 'Gesperrter Ordner';

  @override
  String get einstAbschnittManuellesBackup => 'Manuelles Cloud-Backup';

  @override
  String get einstAbschnittAutoBackup => 'Automatisches Backup';

  @override
  String get einstAbschnittPapierkorb => 'Papierkorb';

  @override
  String get einstAbschnittGefahrenzone => 'Gefahrenzone';

  @override
  String get einstDesign => 'Design';

  @override
  String get einstDesignHell => 'Hell';

  @override
  String get einstDesignDunkel => 'Dunkel';

  @override
  String get einstDesignSystem => 'System';

  @override
  String get einstUeberwachtNichtsNeues =>
      'Ordner eingerichtet – nichts Neues gefunden.';

  @override
  String get einstBibWechselnAktion => 'Wechseln';

  @override
  String get einstBibWechselnLaeuft => 'Wechsle Bibliothek …';

  @override
  String get einstBibAktiv => 'aktiv';

  @override
  String get einstBibImmerVorhanden => 'immer vorhanden';

  @override
  String get einstSpeicherort => 'Speicherort';

  @override
  String get einstSpeicherortVerschiebenLaeuft => 'Verschiebe Bibliothek …';

  @override
  String einstSpeicherortFortschritt(
    String kopiert,
    String gesamt,
    int dateien,
    int dateienGesamt,
  ) {
    return '$kopiert von $gesamt · $dateien von $dateienGesamt Dateien';
  }

  @override
  String get einstSpeicherbedarf => 'Speicherbedarf';

  @override
  String get belegung_originals => 'Originale';

  @override
  String get belegung_previews => 'Vorschauen';

  @override
  String get belegung_thumbnails => 'Miniaturen';

  @override
  String get belegung_developed => 'Entwickelte Fassungen';

  @override
  String get belegung_restored => 'Restaurierte Fassungen';

  @override
  String get belegung_trimmed => 'Zugeschnittene Videos';

  @override
  String get belegung_masks => 'Masken';

  @override
  String get belegung_faces => 'Gesichtsausschnitte';

  @override
  String get belegung_tiere => 'Tierausschnitte';

  @override
  String get belegung_luts => 'Farbtabellen';

  @override
  String get belegung_trash => 'Papierkorb';

  @override
  String get belegung_datenbank => 'Datenbank';

  @override
  String get belegung_sonstiges => 'Sonstiges';

  @override
  String einstModellLaedt(String titel) {
    return 'Lade „$titel“ herunter …';
  }

  @override
  String get einstModellePruefenTitel => 'Modelle nachrechnen';

  @override
  String get einstModellePruefenText =>
      'Rechnet die Prüfsumme jeder installierten Modelldatei neu und vergleicht sie mit dem Katalog. Dauert wenige Sekunden. Findet Dateien, die sich nach dem Herunterladen verändert haben – beim Herunterladen selbst wird ohnehin geprüft.';

  @override
  String einstModellePruefenLaeuft(String datei) {
    return 'Rechnet nach: $datei';
  }

  @override
  String einstModellePruefenAlleGut(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Modelldateien geprüft, alle stimmen.',
      one: 'Eine Modelldatei geprüft, sie stimmt.',
    );
    return '$_temp0';
  }

  @override
  String get einstModellePruefenNichtsDa => 'Es ist kein Modell installiert.';

  @override
  String get einstModellePruefenBefundTitel => 'Auffällige Modelldateien';

  @override
  String get einstModellePruefenBefundText =>
      'Diese Dateien sind nicht die, die der Katalog nennt. Lösche das betroffene Modell und lade es neu – erst danach ist verlässlich, was es liefert.';

  @override
  String get einstModellZustandFehlt => 'fehlt';

  @override
  String get einstModellZustandZuKurz => 'falsche Länge';

  @override
  String get einstModellZustandWeichtAb => 'Inhalt weicht ab';

  @override
  String einstModelleBelegterPlatz(String groesse) {
    return 'Belegter Platz aller Modelle: $groesse';
  }

  @override
  String einstModellLizenzZeile(String lizenz) {
    return 'Lizenz: $lizenz';
  }

  @override
  String get einstGesichtserkennungAktiv => 'Gesichtserkennung aktiv';

  @override
  String get einstGesichtserkennungBeides =>
      'Erkennung + Wiedererkennungs-Embeddings aktiv';

  @override
  String get einstGesichtserkennungInaktiv =>
      'Inaktiv – YuNet-Modell oben herunterladen';

  @override
  String get einstGeoLaedt => 'Lade Standortdaten herunter …';

  @override
  String get einstPinEinrichten => 'PIN einrichten';

  @override
  String get einstGesperrterOrdner => 'Gesperrter Ordner';

  @override
  String get einstPinEingerichtet => 'PIN eingerichtet.';

  @override
  String get einstPinEntfernen => 'PIN entfernen';

  @override
  String get einstGesperrtAufloesenTitel => 'PIN-Schutz entfernen?';

  @override
  String get einstSitzungSperren => 'Sitzung jetzt sperren';

  @override
  String get einstPassphraseEinrichten => 'Passphrase einrichten';

  @override
  String get einstBackupPassphrase => 'Backup-Passphrase';

  @override
  String get einstBackupPassphraseEingeben => 'Backup-Passphrase eingeben';

  @override
  String get einstBackupSichertLaeuft => 'Sichere Bibliothek …';

  @override
  String get einstBackupWiederherstellenLaeuft =>
      'Stelle Bibliothek wieder her …';

  @override
  String get einstLetztesBackup => 'Letztes Backup';

  @override
  String einstBackupZusammenfassung(String datum, int anzahl, String ziel) {
    return '$datum – $anzahl Datei(en) nach $ziel';
  }

  @override
  String get einstJetztSichern => 'Jetzt sichern';

  @override
  String get einstWiederherstellen => 'Wiederherstellen';

  @override
  String get einstBackupPruefen => 'Backup prüfen';

  @override
  String get einstBackupPruefungLaeuft => 'Prüfe Wiederherstellbarkeit …';

  @override
  String einstBackupPruefungErfolgreich(int anzahl) {
    return '$anzahl Datei(en) sind vollständig wiederherstellbar.';
  }

  @override
  String einstBackupPruefungFehler(int gueltig, int fehlend, int beschaedigt) {
    return '$gueltig gültig, $fehlend fehlend, $beschaedigt beschädigt.';
  }

  @override
  String get einstZielordner => 'Zielordner';

  @override
  String get einstIntervall => 'Intervall';

  @override
  String get einstIntervallSechsStunden => 'Alle 6 Stunden';

  @override
  String get einstMengeJeLauf => 'Menge je Lauf';

  @override
  String get einstUnbegrenzt => 'Unbegrenzt';

  @override
  String get einstLetzterLauf => 'Letzter Lauf';

  @override
  String get einstJetztSynchronisieren => 'Jetzt synchronisieren';

  @override
  String get einstNachTagen => 'Nach';

  @override
  String einstTageDropdown(int tage) {
    return '$tage Tagen';
  }

  @override
  String get einstDatenbank => 'Datenbank';

  @override
  String einstDatenbankStand(int version) {
    return 'Stand $version';
  }

  @override
  String einstBauZeile(String bau, String system, String systemversion) {
    return 'Bau $bau · $system $systemversion';
  }

  @override
  String get einstLizenzen => 'Lizenzen';

  @override
  String get einstLizenzenText =>
      'Die Lizenzen der mitgelieferten Schriften und aller verwendeten Bibliotheken.';

  @override
  String get einstUnterstuetzen => 'Photo Vault unterstützen';

  @override
  String get einstUnterstuetzenText =>
      'Photo Vault ist kostenlos und ohne Werbung. Wer die Arbeit daran unterstützen möchte, kann auf Ko-fi einen Kaffee spendieren.';

  @override
  String get einstNachAktualisierungSuchen => 'Nach Aktualisierung suchen';

  @override
  String get modellYunetTitel => 'Gesichtserkennung – YuNet';

  @override
  String get modellYunetText =>
      'Erkennt Gesichter (Bounding Boxes) in Fotos. Leichtgewichtiges CNN, Teil von OpenCV Zoo.';

  @override
  String get modellYunetLizenz => 'Apache-2.0';

  @override
  String get modellSfaceTitel => 'Gesichts-Wiedererkennung – SFace';

  @override
  String get modellSfaceText =>
      'Berechnet ein Embedding pro Gesicht, um ähnliche/gleiche Gesichter beim manuellen Zuordnen leichter zu gruppieren. Teil von OpenCV Zoo.';

  @override
  String get modellSfaceLizenz => 'Apache-2.0';

  @override
  String get modellClipTitel => 'KI-Bildsuche – CLIP ViT-B/32';

  @override
  String einstAlleModelleLaden(int anzahl) {
    return 'Alle fehlenden laden ($anzahl)';
  }

  @override
  String get einstAlleModelleDa => 'Alle Modelle liegen bereit';

  @override
  String einstAlleModelleLaeuft(int nummer, int gesamt) {
    return 'Modell $nummer von $gesamt';
  }

  @override
  String get modellClipText =>
      'Ermöglicht die Suche nach Fotos in natürlicher Sprache (z.B. \"Sonnenuntergang am Meer\"). OpenAI-Originalgewichte, als separate Bild-/Text-Encoder-ONNX-Graphen exportiert.';

  @override
  String get modellClipLizenz => 'MIT (Gewichte: OpenAI CLIP, siehe Quelle)';

  @override
  String get modellSamTitel => 'KI-Objektmasken – SAM ViT-Base';

  @override
  String get modellSamText =>
      'Erlaubt gezielte Anpassungen nur auf einem ausgewählten Bereich (z.B. nur den Himmel aufhellen) im Entwickeln-Screen, statt jede Anpassung auf das ganze Bild anzuwenden. Nutzer setzt Vordergrund-/Hintergrund-Punkte, ein promptbares Segmentierungsmodell schlägt die passende Maske vor.';

  @override
  String get modellSamLizenz =>
      'Apache-2.0 (Gewichte: Meta Segment Anything, siehe Quelle)';

  @override
  String get modellCaptionTitel =>
      'KI-Bildbeschreibung – Florence-2 (Englisch)';

  @override
  String get modellCaptionText =>
      'Erzeugt automatisch eine Bildunterschrift pro Foto – für die Suche und als schnelle Übersicht. Liest dabei auch Schrift im Bild, etwa Ladenschilder oder Ortstafeln. Ausgabe ist Englisch; auf Wunsch übersetzt die App sie ins Deutsche (eigenes Modell). Ein vergleichbar kleines mehrsprachiges Modell gibt es nicht – die mehrsprachigen liegen im Gigabyte-Bereich.';

  @override
  String get modellCaptionLizenz =>
      'MIT (Basis: microsoft/Florence-2-base-ft, ONNX-Port: onnx-community)';

  @override
  String get modellOcecTitel => 'Geschlossene-Augen-Erkennung – OCEC';

  @override
  String get modellOcecText =>
      'Markiert Gesichter mit geschlossenen Augen in der Sichtung – schnelleres Aussortieren von Fotos mit Blinzlern in Porträt-/Gruppenserien.';

  @override
  String get modellOcecLizenz => 'MIT';

  @override
  String get modellTiereTitel => 'Tiere erkennen – YOLOX-S und DINOv2';

  @override
  String get modellTiereText =>
      'Findet Hunde, Katzen und Pferde auf Fotos und erkennt dasselbe Tier auf anderen Fotos wieder. Benannt wird unter Personen › Tiere. Gesucht wird nur auf Fotos, auf denen die Bildsuche (CLIP) ein Tier vermutet; ohne CLIP sieht der Erkenner jedes Foto.';

  @override
  String get modellTiereLizenz =>
      'Apache-2.0 (YOLOX: Megvii, über OpenCV Zoo; DINOv2: Meta, ONNX-Export: Xenova)';

  @override
  String get modellEsrganTitel => 'KI-Restaurierung – Real-ESRGAN x4';

  @override
  String get modellEsrganText =>
      'Skaliert ein Foto um Faktor 4 hoch und entrauscht dabei. Läuft als Hintergrund-Warteschlange (Einstellungen/Entwickeln) und dauert je nach Fotogröße mehrere Minuten. Auch „Hochskalieren …“ (2×, 3×, 4×) im Vollbild und im Entwickeln rechnet damit.';

  @override
  String get modellNafnetTitel => 'KI-Entrauschen (NAFNet)';

  @override
  String get modellNafnetText =>
      'Entfernt Bildrauschen aus Fotos mit hoher ISO, ohne die Auflösung zu ändern – im Entwickeln, mit einstellbarer Stärke. Trainiert auf echtem Sensorrauschen (SIDD). Rechnet auf dem Gerät, je Foto etwa eine halbe bis eine Minute.';

  @override
  String get modellNafnetLizenz => 'MIT (NAFNet, Megvii Research)';

  @override
  String get modellSchaerfenTitel => 'KI-Schärfen (NAFNet)';

  @override
  String get modellSchaerfenText =>
      'Schärft verwackelte Fotos nach, ohne die Auflösung zu ändern; das Ergebnis kommt als Variante neben das Original. Trainiert auf Bewegungsunschärfe, gegen einen verfehlten Fokus hilft es nur wenig. Rechnet auf dem Gerät in der Warteschlange der KI-Restaurierung, je nach Größe einige Minuten.';

  @override
  String get modellSchaerfenLizenz =>
      'MIT (NAFNet, Megvii Research), Apache 2.0 (BasicSR)';

  @override
  String get entwEntrauschen => 'KI-Entrauschen …';

  @override
  String get entwEntrauschenModellFehlt =>
      'KI-Entrauschen: erst das Modell unter Einstellungen → KI-Modelle laden';

  @override
  String get entwEntrauschenTitel => 'KI-Entrauschen';

  @override
  String get entwEntrauschenText =>
      'Das Foto geht in seiner jetzigen Entwicklung in voller Grösse durch ein Netz, das auf echtem Sensorrauschen trainiert ist. Das Ergebnis wird wie eine Restaurierung angezeigt und lässt sich mit „Restaurierung entfernen“ wieder zurücknehmen. Feine Strukturen glättet das Netz mit – mit der Stärke lässt sich davon etwas zurückholen.';

  @override
  String entwEntrauschenStaerke(String prozent) {
    return 'Stärke $prozent %';
  }

  @override
  String entwEntrauschenLaeuft(int fertig, int gesamt) {
    return 'Entrausche … $fertig von $gesamt Kacheln';
  }

  @override
  String get entwEntrauschenFertig => 'Entrauscht.';

  @override
  String entwEntrauschenFehler(String grund) {
    return 'Entrauschen fehlgeschlagen: $grund';
  }

  @override
  String get modellEsrganLizenz =>
      'BSD-3-Clause (Real-ESRGAN-Originalgewichte)';

  @override
  String get modellEnDeTitel => 'Übersetzung Englisch → Deutsch – OPUS-MT';

  @override
  String get modellEnDeText =>
      'Übersetzt die automatisch erzeugten Bildbeschreibungen ins Deutsche. Das Beschreibungsmodell selbst liefert nur Englisch; ohne diese Ergänzung muss man auf Englisch suchen, was man auf Deutsch sieht. Rund 100 MB.';

  @override
  String get modellEnDeLizenz =>
      'Apache-2.0 (Basis: Helsinki-NLP/opus-mt-en-de, ONNX-Port: Xenova)';

  @override
  String get modellDeEnTitel => 'Übersetzung Deutsch → Englisch – OPUS-MT';

  @override
  String get modellDeEnText =>
      'Übersetzt deutsche Suchanfragen und Schlagwörter, bevor sie an die KI-Bildsuche gehen – deren Text-Encoder versteht nur Englisch. Rund 100 MB.';

  @override
  String get modellDeEnLizenz =>
      'Apache-2.0 (Basis: Helsinki-NLP/opus-mt-de-en, ONNX-Port: Xenova)';

  @override
  String get werkzKeineUnbewerteten => 'Keine unbewerteten Fotos gefunden.';

  @override
  String get werkzKeinePassenden => 'Keine passenden Fotos gefunden.';

  @override
  String get werkzGesichterScannenTitel => 'Gesichter scannen';

  @override
  String get werkzScanneNeue => 'Scanne neue Fotos …';

  @override
  String get werkzScanneAlle => 'Scanne alle Fotos erneut …';

  @override
  String get werkzErstelleFehlende => 'Erstelle fehlende Vorschaubilder …';

  @override
  String get werkzErstelleAlle => 'Erstelle alle Vorschaubilder neu …';

  @override
  String get werkzRendereNeu => 'Rendere entwickelte Fotos neu …';

  @override
  String get werkzKeineEntwickelten => 'Keine entwickelten Fotos gefunden.';

  @override
  String werkzRendernBilanz(int getan, int gesamt, int uebersprungen) {
    String _temp0 = intl.Intl.pluralLogic(
      uebersprungen,
      locale: localeName,
      other: '$uebersprungen Fotos blieben, wie sie waren',
      one: 'ein Foto blieb, wie es war',
    );
    return '$getan von $gesamt neu gerendert – $_temp0: Ihre Farbtabelle fehlt auf diesem Rechner, oder das Rendern scheiterte.';
  }

  @override
  String get werkzPruefeLivePhotos => 'Prüfe auf Live-Photo-Paare …';

  @override
  String get werkzKeineUnverknuepften => 'Keine unverknüpften Fotos gefunden.';

  @override
  String get werkzBerechneEmbeddings => 'Berechne CLIP-Embeddings …';

  @override
  String get werkzAlleHabenEmbedding =>
      'Alle Fotos haben bereits ein Embedding.';

  @override
  String get werkzBerechneKiTags => 'Berechne KI-Tags …';

  @override
  String get werkzLeseOrte => 'Lese Orte aus Fotos ein …';

  @override
  String get werkzAlleHabenOrt =>
      'Alle Fotos haben bereits einen Ort (oder keine EXIF-GPS-Daten).';

  @override
  String get werkzLoeseOrteAuf => 'Löse Land/Bundesland/Stadt auf …';

  @override
  String get werkzAlleAufgeloest =>
      'Alle Fotos mit bekanntem Ort sind bereits aufgelöst.';

  @override
  String get werkzLeseKameradaten => 'Lese Kameradaten aus Fotos ein …';

  @override
  String get werkzAlleHabenKameradaten =>
      'Alle Fotos haben bereits Kameradaten (oder keine passenden EXIF-Daten).';

  @override
  String get werkzSchreibeXmp => 'Schreibe XMP-Sidecars …';

  @override
  String werkzXmpBilanz(int geschrieben, int gesamt, int uebersprungen) {
    return '$geschrieben von $gesamt geschrieben, $uebersprungen übersprungen (unlesbar oder doppelt)';
  }

  @override
  String get werkzKeineFotosGesperrt =>
      'Keine Fotos gefunden (gesperrte Fotos werden übersprungen).';

  @override
  String get werkzErkenneText => 'Erkenne Text in Fotos …';

  @override
  String get werkzAlleTextDurchsucht =>
      'Alle Fotos wurden bereits nach Text durchsucht.';

  @override
  String get werkzErzeugeBeschreibungen => 'Erzeuge Bildbeschreibungen …';

  @override
  String get werkzAlleHabenBeschreibung =>
      'Alle Fotos haben bereits eine KI-Beschreibung.';

  @override
  String get werkzBerechneUnschaerfe => 'Berechne Unschärfe-Scores …';

  @override
  String get werkzAlleHabenUnschaerfe =>
      'Für alle Fotos wurde bereits ein Unschärfe-Score berechnet.';

  @override
  String get werkzAbschnittStatistik => 'Statistik';

  @override
  String get werkzAnalyseseiteTitel => 'Analyseseite';

  @override
  String get werkzAnalyseseiteText =>
      'Anzahl Fotos/Videos, Speicherplatz, Aufnahmen pro Jahr/Monat, häufigste Kameras';

  @override
  String get werkzAbschnittGesichtserkennung => 'Gesichtserkennung';

  @override
  String get werkzSchwelleLabel =>
      'Ähnlichkeitsschwelle für\n\"Ähnliche mit auswählen\"';

  @override
  String get werkzSchwelleErklaerung =>
      'Höhere Werte = strengerer Abgleich (weniger, aber sicherere Treffer). Gilt für den Button \"Ähnliche mit auswählen\" im Personen-Tab bei \"Unbenannte Gesichter\".';

  @override
  String get werkzAbschnittVorschau => 'Vorschaubilder';

  @override
  String get werkzHeicTitel => 'HEIC/HEIF & RAW-Unterstützung';

  @override
  String get werkzHeicAktiv =>
      'Aktiv – iPhone-Fotos (HEIC) und RAW-Dateien (DNG, CR2/CR3, NEF, ARW, RAF, ORF, RW2 & Co.) werden über die native macOS-Bildkonvertierung unterstützt.';

  @override
  String get werkzHeicInaktiv =>
      'Inaktiv – native Swift-Datei muss noch ins Xcode-Projekt eingebunden werden (siehe README). JPG/PNG/WebP/GIF/BMP/TIFF funktionieren auch ohne das.';

  @override
  String get werkzHeicWerkzeugeAktiv =>
      'Aktiv – iPhone-Fotos (HEIC) und RAW-Dateien (DNG, CR2/CR3, NEF, ARW, RAF, ORF, RW2 & Co.) werden über die mitgelieferten Werkzeuge unterstützt.';

  @override
  String werkzHeicWerkzeugeFehlen(String namen) {
    return 'Eingeschränkt – es fehlen: $namen. Die davon abhängigen Formate bleiben ohne Vorschau; JPG/PNG/WebP/GIF/BMP/TIFF funktionieren weiter.';
  }

  @override
  String get werkzNeuRendernTitel => 'Entwickelte Fotos neu rendern';

  @override
  String get werkzAbschnittOrte => 'Orte';

  @override
  String get werkzOrteAufloesenTitel => 'Land/Bundesland/Stadt auflösen';

  @override
  String get werkzAbschnittKamera => 'Kamera';

  @override
  String get werkzPresetsTitel => 'Kamera-Presets verwalten';

  @override
  String get werkzPresetsText =>
      'Fotos einer bestimmten Kamera automatisch beim Import einem Album/Tag zuordnen oder favorisieren – analog zu Digikams \"Kamera für den Import voreinstellen\".';

  @override
  String get werkzRegelnTitel => 'Automatisierungsregeln verwalten';

  @override
  String get werkzRegelnText =>
      'Fotos automatisch anhand von Ort, KI-Tag oder Aufnahmedatum einem Album/Tag zuordnen oder favorisieren – wie Kamera-Presets, nur für andere Bedingungen.';

  @override
  String get werkzAllesNachholenTitel => 'Alle Auswertungen jetzt nachholen';

  @override
  String get werkzAllesNachholenText =>
      'Startet alle rechenintensiven Schritte nacheinander im Hintergrund: Bildanalyse (Unschärfe, Gesichter, Bildsuche), Videobilder, Texterkennung, Schlagwörter, Tiere, Bildbeschreibung, Spracherkennung und Wiedererkennung benannter Personen. Jeder Schritt überspringt, was er schon hat – die App bleibt bedienbar.';

  @override
  String get werkzAbschnittBibliothek => 'Bibliothek';

  @override
  String get werkzSichtenTitel => 'Unbewertete Fotos sichten';

  @override
  String get werkzSichtenText =>
      'Öffnet alle noch unbewerteten Fotos/Videos im Vollbild-Sichtungs-Modus, zum schnellen Durchgehen und Bewerten.';

  @override
  String get werkzDuplikateTitel => 'Duplikate & ähnliche Fotos suchen';

  @override
  String get werkzDuplikateText => 'Auf Basis der CLIP-Bild-Embeddings';

  @override
  String get aufrTitel => 'Aufräumen';

  @override
  String get aufrText =>
      'Listen zum Durchsehen: Bildschirmfotos, Empfangenes, Unscharfes, die größten Videos und Monat für Monat. Je Foto behalten, ins Archiv oder in den Papierkorb.';

  @override
  String get aufrListeBildschirmfotos => 'Bildschirmfotos';

  @override
  String get aufrListeBildschirmfotosText =>
      'Nach dem Dateinamen oder PNG ohne Kameradaten';

  @override
  String get aufrListeEmpfangen => 'Empfangenes';

  @override
  String get aufrListeEmpfangenText =>
      'Bilder aus Messengern und Fotos ohne Kameradaten';

  @override
  String get aufrListeUnscharf => 'Unscharfes';

  @override
  String get aufrListeUnscharfText => 'Das unschärfste Foto zuerst';

  @override
  String get aufrListeGrosseVideos => 'Größte Videos';

  @override
  String get aufrListeGrosseVideosText => 'Das größte Video zuerst';

  @override
  String get aufrListeMonat => 'Monat für Monat';

  @override
  String get aufrListeMonatText => 'Alles aus einem Monat, der älteste zuerst';

  @override
  String aufrAnzahl(int anzahl, String groesse) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen',
      one: '1 Aufnahme',
    );
    return '$_temp0 · $groesse';
  }

  @override
  String get aufrNichts => 'Hier ist nichts mehr durchzusehen.';

  @override
  String get aufrDurchsehen => 'Durchsehen';

  @override
  String get aufrBehalten => 'Behalten';

  @override
  String get aufrArchiv => 'Archiv';

  @override
  String get aufrPapierkorb => 'Papierkorb';

  @override
  String get aufrSpaeter => 'Später';

  @override
  String get aufrTasten =>
      'Tasten: → behalten, ↑ Archiv, ← oder Entf Papierkorb, ↓ später, Z rückgängig. Oder wischen: rechts, oben, links.';

  @override
  String aufrPosition(int nummer, int gesamt) {
    return '$nummer von $gesamt';
  }

  @override
  String get aufrVorgemerkt => 'Für den Papierkorb vorgemerkt';

  @override
  String get aufrFertigTitel => 'Durchgesehen';

  @override
  String aufrBilanz(int behalten, int archiv, int papierkorb) {
    return '$behalten behalten, $archiv ins Archiv, $papierkorb für den Papierkorb vorgemerkt.';
  }

  @override
  String aufrPapierkorbFrage(int anzahl, String groesse) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen',
      one: '1 Aufnahme',
    );
    return '$_temp0 in den Papierkorb legen? Sobald er geleert ist, werden $groesse frei.';
  }

  @override
  String get aufrInDenPapierkorb => 'In den Papierkorb legen';

  @override
  String get aufrVerwerfen => 'Vormerkungen verwerfen';

  @override
  String get aufrWeiter => 'Weiter durchsehen';

  @override
  String aufrGewonnen(String groesse) {
    return '$groesse gewonnen, sobald der Papierkorb geleert ist.';
  }

  @override
  String get aufrNichtsGewonnen =>
      'Kein Platz gewonnen: Nichts ging in den Papierkorb.';

  @override
  String aufrInPapierkorbGelegt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen',
      one: '1 Aufnahme',
    );
    return '$_temp0 in den Papierkorb gelegt.';
  }

  @override
  String get werkzStapelTitel => 'Serienbilder gruppieren';

  @override
  String get werkzStapelText =>
      'Findet zeitlich nahe, ähnliche Fotos (z.B. Serienbilder) und fasst sie auf Wunsch zu einem Stapel mit einem Titelbild zusammen.';

  @override
  String get werkzIntegritaetTitel => 'Bibliotheks-Integritätsprüfung';

  @override
  String get werkzIntegritaetText =>
      'Gleicht die Datenbank gegen die tatsächlichen Dateien auf der Platte ab: fehlende Dateien, verwaiste Dateien, optional Prüfsummen-Abweichungen.';

  @override
  String get werkzAbschnittInterop => 'Interoperabilität';

  @override
  String get werkzXmpSchreibenTitel => 'XMP-Sidecars schreiben';

  @override
  String get werkzXmpLesenTitel => 'XMP-Sidecars einlesen';

  @override
  String get werkzXmpLesenText =>
      'Liest vorhandene .xmp-Dateien (z.B. extern in Lightroom/darktable/digiKam bearbeitet) und zeigt Abweichungen zur Datenbank – Bewertung, Farbmarkierung, Beschreibung, Tags, Standort.';

  @override
  String sichtungHilfeleiste(int aktuell, int gesamt) {
    return '$aktuell / $gesamt   ·   0–5 Bewertung   ·   ⇧ + Ziffer: und weiter   ·   ⌫ Ablehnen   ·   ← → weiter';
  }

  @override
  String get sichtungWeiterNachBewertung =>
      'Nach dem Bewerten weiter: Ziffern gehen auch ohne Umschalt zum nächsten Foto';

  @override
  String get ansicht360 => '360°-Ansicht';

  @override
  String personenZuordnenKnopf(int anzahl) {
    return '$anzahl zuordnen';
  }

  @override
  String get aufgStatus => 'Status';

  @override
  String get aufgBereit => 'Bereit';

  @override
  String get aufgLaeuft => 'Auswertung läuft im Hintergrund.';

  @override
  String get aufgServerWertetAus =>
      'Diese Bibliothek ist mit dem Server verbunden – ausgewertet wird dort. Die Ergebnisse kommen mit dem Abgleich.';

  @override
  String get aufgJetztStarten => 'Jetzt starten';

  @override
  String get aufgWartend => 'Wartend';

  @override
  String get aufgWenigerGleichzeitig => 'Eine weniger';

  @override
  String get aufgMehrGleichzeitig => 'Eine mehr';

  @override
  String get aufgBetrifft => 'Betrifft';

  @override
  String aufgStufe(
    String stufe,
    int erledigt,
    int gesamt,
    int nummer,
    int stufenGesamt,
  ) {
    return '$stufe ($erledigt/$gesamt) – Stufe $nummer/$stufenGesamt';
  }

  @override
  String aufgModellNoetig(String modell, String wo) {
    return 'Dafür wird zuerst $modell benötigt ($wo).';
  }

  @override
  String get aufgYunetModell => 'das YuNet-Modell';

  @override
  String get aufgClipModell => 'das CLIP-Modell';

  @override
  String get aufgBeschreibungsmodell => 'das Bildbeschreibungs-Modell';

  @override
  String get aufgGeoDatensatz => 'der GeoNames-Datensatz';

  @override
  String get aufgWoModelle => 'Einstellungen → KI-Modelle';

  @override
  String get aufgWoStandortdaten => 'Einstellungen → Standortdaten';

  @override
  String get aufgGesichterText =>
      'Erkennt und ordnet Gesichter zu, sofern das YuNet-Modell installiert ist.';

  @override
  String get aufgVorschauText =>
      'Erzeugt Miniaturen und Vorschauen für Fotos und Videos. Bei einem Video entsteht dabei ein Standbild aus der ersten Sekunde – erst damit kann es überhaupt ausgewertet werden (Beschreibung, Schlagwörter, Gesichter, Text). Nach diesem Lauf lohnen die übrigen Aufgaben einen Durchgang.';

  @override
  String get aufgFehlende => 'Fehlende';

  @override
  String get aufgModusDarktable => 'Namen wie darktable';

  @override
  String get aufgGesichtsschaerfeTitel => 'Gesichtsschärfe';

  @override
  String get aufgGesichtsschaerfeText =>
      'Misst für jedes erkannte Gesicht, wie scharf es ist – auf dem bereits gespeicherten Ausschnitt, ohne die Fotos erneut zu dekodieren. Beim Sichten warnt die App danach, wenn auch das schärfste Gesicht einer Aufnahme unscharf ist.';

  @override
  String get werkzBerechneGesichtsschaerfe => 'Gesichtsschärfe berechnen';

  @override
  String get aufgOcrTitel => 'Text erkennen (OCR)';

  @override
  String get aufgOcrText =>
      'Erkennt sichtbaren Text in Fotos, rein lokal über Apples Vision-Framework.';

  @override
  String get aufgBeschreibungenTitel => 'Bildbeschreibungen';

  @override
  String get aufgBeschreibungenText =>
      'Erzeugt eine kurze, englische KI-Bildunterschrift pro Foto.';

  @override
  String get aufgEmbeddingsTitel => 'CLIP-Embeddings';

  @override
  String get aufgEmbeddingsText =>
      'Grundlage für KI-Bildsuche und Duplikatsuche.';

  @override
  String get aufgTiereTitel => 'Tiere finden';

  @override
  String get aufgTiereText =>
      'Sucht auf Fotos nach Hunden, Katzen und Pferden und schneidet sie für den Reiter „Tiere“ unter Personen aus. Mit der Bildsuche (CLIP) nur auf Fotos, auf denen sie ein Tier vermutet.';

  @override
  String get aufgKiTagsTitel => 'KI-Tags';

  @override
  String get aufgKiTagsText =>
      'Ordnet Fotos automatisch passende Tags aus dem Vokabular zu (auf CLIP-Basis).';

  @override
  String get aufgUnschaerfeTitel => 'Unschärfe';

  @override
  String get aufgUnschaerfeText =>
      'Ermöglicht den Suchfilter \"Nur unscharfe Fotos anzeigen\".';

  @override
  String get aufgOrteTitel => 'Orte einlesen';

  @override
  String get aufgOrteText =>
      'Liest EXIF-GPS-Daten aus Fotos nachträglich ein. Die Zahl ist die der Fotos ohne Ort – wie viele davon einen in der Datei tragen, weiss erst der Durchgang.';

  @override
  String get aufgOrteAufloesenText =>
      'Ordnet dem GPS-Ort eines Fotos Land, Bundesland/Provinz und Stadt zu.';

  @override
  String get aufgKameraTitel => 'Kameradaten einlesen';

  @override
  String get aufgKameraText =>
      'Liest Kamera, Objektiv, Brennweite, Blende, ISO und Belichtungszeit aus den Metadaten ein – bei Fotos aus EXIF, bei Videos aus dem Container. Die Zahl ist die der Aufnahmen ohne Kameraangabe, nach dem ersten Lauf nur die seitdem dazugekommenen; was gar keine Metadaten trägt, bleibt darunter.';

  @override
  String get aufgDateiartTitel => 'Dateiarten prüfen';

  @override
  String get aufgDateiartText =>
      'Manche Standbilder kommen unter einem Videonamen an – als Video geführt fallen sie aus jeder Auswertung heraus, bekommen kein Vorschaubild und keinen Ort. Der Lauf sieht in die Bytes und berichtigt die Art. Danach lohnt ein Durchgang der übrigen Aufgaben.';

  @override
  String get werkzPruefeDateiarten => 'Prüfe Dateiarten …';

  @override
  String get werkzAlleArtenStimmen =>
      'Alle Aufnahmen sind richtig eingeordnet.';

  @override
  String get aufgLivePhotoTitel => 'Live-Photo-Paare prüfen';

  @override
  String get aufgLivePhotoText =>
      'Verknüpft HEIC/JPG-Standbilder mit gleichnamigen MOV-Videos und löst aus Motion Photos von Google und Samsung das Video, das im JPEG steckt. Falsch verknüpfte Paare – Foto und Video liegen zeitlich weit auseinander – löst sie wieder. Die Zahl ist die der Fotos ohne Partner – die allermeisten haben keinen und bekommen auch keinen. Nach dem ersten Lauf zählt sie nur noch, was seitdem dazugekommen ist.';

  @override
  String get aufgRendernText =>
      'Rendert Fotos mit gespeicherten Entwicklungs-Anpassungen unverändert neu.';

  @override
  String get aufgXmpText =>
      'Legt für jedes Foto eine .xmp-Datei für Lightroom/darktable/digiKam daneben ab. Liegt dort schon eine von darktable oder Lightroom, kommen nur Sterne, Farbmarke, Beschreibung, Schlagwörter und Ort hinein – deren Bearbeitung bleibt.';

  @override
  String get auswAufheben => 'Auswahl aufheben';

  @override
  String auswAnzahl(int anzahl) {
    return '$anzahl ausgewählt';
  }

  @override
  String get auswFavorisieren => 'Favorisieren';

  @override
  String get auswZuAlbum => 'Zu Album hinzufügen';

  @override
  String get auswTagHinzufuegen => 'Tag hinzufügen';

  @override
  String get auswBewertungSetzen => 'Bewertung setzen';

  @override
  String get auswFarbeSetzen => 'Farbmarkierung setzen';

  @override
  String get auswMetadaten => 'Metadaten bearbeiten';

  @override
  String get auswEntwicklungUebertragen => 'Kopierte Entwicklung übertragen';

  @override
  String get auswExportieren => 'Exportieren';

  @override
  String get allgLoeschen => 'Löschen';

  @override
  String get allgHinzufuegen => 'Hinzufügen';

  @override
  String get allgWaehlen => 'Wählen';

  @override
  String auswBewertungTitel(int anzahl) {
    return 'Bewertung für $anzahl Foto(s)';
  }

  @override
  String get auswKeineBewertung => 'Keine Bewertung';

  @override
  String auswFarbeTitel(int anzahl) {
    return 'Farbmarkierung für $anzahl Foto(s)';
  }

  @override
  String get auswKeineFarbe => 'Keine Farbe';

  @override
  String auswMetadatenTitel(int anzahl) {
    return 'Metadaten für $anzahl Foto(s) bearbeiten';
  }

  @override
  String get auswBeschreibungFeld => 'Beschreibung (überschreibt bestehende)';

  @override
  String get auswDatumUnveraendert => 'Datum unverändert lassen';

  @override
  String auswDatumGesetzt(String datum) {
    return 'Datum: $datum';
  }

  @override
  String get auswOrtHinweis => 'Ort (unverändert lassen: nicht antippen)';

  @override
  String get auswOrtEntfernen => 'Ort entfernen';

  @override
  String get auswKiUebernehmen =>
      'Wo keine Beschreibung steht, die KI-Beschreibung übernehmen';

  @override
  String auswTagTitel(int anzahl) {
    return 'Tag zu $anzahl Foto(s) hinzufügen';
  }

  @override
  String get auswTagFeld => 'Tag';

  @override
  String auswExportTitel(int anzahl) {
    return '$anzahl Foto(s) exportieren';
  }

  @override
  String get auswVorgabeAnwenden => 'Vorgabe anwenden';

  @override
  String auswVorgabeAnwendenTitel(int anzahl) {
    return 'Vorgabe auf $anzahl Foto(s) anwenden';
  }

  @override
  String auswUebertragenTitel(int anzahl) {
    return 'Entwicklung auf $anzahl Foto(s) übertragen?';
  }

  @override
  String get auswUebertragenText =>
      'Übernommen wird alles, was für das ganze Bild gilt: Belichtung, Weissabgleich, Kontrast, Lichter, Schatten, Struktur, Klarheit, Dunst entfernen, Schärfe, Rauschunterdrückung, Vignettierung, Körnung, Farbsaum, Objektivkorrektur, Farbtabelle, Tonwertkurve und Farbmischer. Jedes Foto wird dabei neu gerendert.\n\nMasken werden nicht übertragen. Der bisherige Stand jedes Fotos bleibt in dessen Verlauf erhalten.';

  @override
  String get auswUebertragen => 'Übertragen';

  @override
  String get auswUebertrageLaeuft => 'Übertrage Entwicklung …';

  @override
  String auswUebertragenGescheitert(int anzahl, String namen) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos wurden nicht übertragen',
      one: 'Ein Foto wurde nicht übertragen',
    );
    return '$_temp0 – das Original oder die Farbtabelle fehlt auf diesem Rechner, oder das Rendern scheiterte: $namen';
  }

  @override
  String get auswKeineGeeigneten =>
      'Keine geeigneten Fotos – gesperrte Fotos und Videos bleiben aussen vor.';

  @override
  String auswZielordner(int anzahl) {
    return 'Zielordner für $anzahl Foto(s) wählen';
  }

  @override
  String auswExportiereLaeuft(int erledigt, int gesamt) {
    return 'Exportiere … ($erledigt / $gesamt)';
  }

  @override
  String auswExportFertig(int erledigt, int gesamt, String ziel) {
    return '$erledigt von $gesamt Foto(s) exportiert nach $ziel';
  }

  @override
  String auswExportWirdAbgebrochen(int erledigt, int gesamt) {
    return 'Wird abgebrochen … ($erledigt / $gesamt)';
  }

  @override
  String auswExportAbgebrochen(int erledigt, int gesamt, String ziel) {
    return 'Export abgebrochen: $erledigt von $gesamt Foto(s) liegen vollständig in $ziel';
  }

  @override
  String get exportOriginal => 'Original';

  @override
  String get exportGross => 'Gross – 4096 px';

  @override
  String get exportWeb => 'Web – 2048 px';

  @override
  String get exportEmail => 'E-Mail – 1024 px';

  @override
  String get exportUnveraendert => 'Datei unverändert, mit XMP-Datei daneben';

  @override
  String get einstHdrAnzeigenTitel => 'HDR anzeigen';

  @override
  String get einstHdrAnzeigenText =>
      'Fotos mit Gain Map – die HDR-Aufnahmen neuerer Telefone – zeigt das Vollbild auf einem HDR-Bildschirm so hell wie die Fotos-App, solange sie nicht vergrössert sind und keine Rahmen darüber liegen. Gilt für diesen Mac.';

  @override
  String get exportHdrTitel => 'HDR erhalten';

  @override
  String get exportHdrText =>
      'Fotos mit Gain Map bleiben im JPEG hell. Gilt nicht für entwickelte oder restaurierte Fotos, mit Wasserzeichen und mit einem anderen Ausgabeprofil als „Eingebetteten Farbraum beibehalten“.';

  @override
  String exportJpegKante(int kante) {
    return 'Als JPEG, lange Kante höchstens $kante px';
  }

  @override
  String get allgUebernehmen => 'Übernehmen';

  @override
  String get allgAlle => 'Alle';

  @override
  String get suchoptTagsWaehlen => 'Tags auswählen';

  @override
  String get suchoptTagsFiltern => 'Tags filtern …';

  @override
  String get suchoptKeineTags => 'Keine Tags gefunden.';

  @override
  String get suchoptTitel => 'Suchoptionen';

  @override
  String get suchoptKeineTreffer =>
      'Keine Fotos gefunden – diese Filterkombination liefert 0 Treffer.';

  @override
  String get suchoptAllesLeeren => 'Alles leeren';

  @override
  String get suchoptSuchen => 'Suche';

  @override
  String get suchoptPersonenFiltern => 'Personen filtern';

  @override
  String get suchoptKeinePersonenBenannt => 'Noch keine Personen benannt.';

  @override
  String get suchoptKeinePersonenGefunden => 'Keine Personen gefunden.';

  @override
  String get suchoptTypTitel => 'Suche nach Typ';

  @override
  String get suchoptTypKontext => 'Kontext';

  @override
  String get suchoptTypDateiname => 'Dateiname';

  @override
  String get suchoptTypBeschreibung => 'Beschreibung';

  @override
  String get suchoptTypOcr => 'Text im Foto (OCR)';

  @override
  String get suchoptTypCaption => 'KI-Beschreibung (Englisch)';

  @override
  String get suchoptNachKontext => 'Suche nach Kontext';

  @override
  String get suchoptNachDateiname => 'Suche nach Dateiname';

  @override
  String get suchoptNachBeschreibung => 'Suche nach Beschreibung';

  @override
  String get suchoptNachOcr => 'Suche nach erkanntem Text im Foto';

  @override
  String get suchoptNachCaption => 'Suche nach KI-Beschreibung (Englisch)';

  @override
  String get suchoptHintKontext =>
      'z.B. \"Sonnenaufgang am Strand\", \"Hund im Schnee\" …';

  @override
  String get suchoptHintDateiname => 'Dateiname …';

  @override
  String get suchoptHintBeschreibung => 'Beschreibung …';

  @override
  String get suchoptHintOcr => 'Text im Foto …';

  @override
  String get suchoptHintCaption => 'z.B. \"dog\", \"sunset\" (Englisch) …';

  @override
  String get suchoptClipFehlt =>
      'KI-Bildsuche nicht verfügbar – Modell fehlt (siehe Einstellungen → KI-Modelle).';

  @override
  String get suchoptCaptionFehlt =>
      'KI-Bildbeschreibung nicht verfügbar – Modell fehlt (siehe Einstellungen → KI-Modelle).';

  @override
  String get suchoptTagsTitel => 'Tags';

  @override
  String get suchoptTagsHint => 'Suche nach Tags …';

  @override
  String get suchoptOhneTag => 'Ohne Tag';

  @override
  String get suchoptMindestbewertung => 'Mindestbewertung';

  @override
  String get suchoptFarbmarkierung => 'Farbmarkierung';

  @override
  String get suchoptDateiformat => 'Dateiformat';

  @override
  String get suchoptNurRaw => 'Nur RAW';

  @override
  String get farbeRot => 'Rot';

  @override
  String get farbeGelb => 'Gelb';

  @override
  String get farbeGruen => 'Grün';

  @override
  String get farbeBlau => 'Blau';

  @override
  String get farbeLila => 'Lila';

  @override
  String get suchoptAufnahmewerte => 'Aufnahmewerte';

  @override
  String get suchoptIsoVon => 'ISO von';

  @override
  String get suchoptIsoBis => 'ISO bis';

  @override
  String get suchoptBlendeVon => 'Blende von (f/…)';

  @override
  String get suchoptBlendeBis => 'Blende bis (f/…)';

  @override
  String get suchoptBrennweiteVon => 'Brennweite von (mm)';

  @override
  String get suchoptBrennweiteBis => 'Brennweite bis (mm)';

  @override
  String get suchoptNurUnscharfe => 'Nur unscharfe Fotos anzeigen';

  @override
  String get suchoptMarke => 'Marke';

  @override
  String get suchoptModell => 'Modell';

  @override
  String get suchoptObjektiv => 'Objektiv';

  @override
  String get suchoptOrtTitel => 'Ort';

  @override
  String get suchoptLand => 'Land';

  @override
  String get suchoptBundesland => 'Bundesland';

  @override
  String get suchoptStadt => 'Stadt';

  @override
  String get suchoptGeoFehlt =>
      'Noch keine Orte aufgelöst – GeoNames-Datensatz herunterladen (Einstellungen → Standortdaten) und Fotos auflösen (Werkzeuge → Aufgaben, „Land/Bundesland/Stadt auflösen“).';

  @override
  String get suchoptAnfangsdatum => 'Anfangsdatum';

  @override
  String get suchoptEnddatum => 'Enddatum';

  @override
  String get suchoptDatumEntfernen => 'Datum entfernen';

  @override
  String get suchoptDatumPlatzhalter => 'tt.mm.jjjj';

  @override
  String get suchoptMedientyp => 'Medientyp';

  @override
  String get suchoptBild => 'Bild';

  @override
  String get suchoptVideo => 'Video';

  @override
  String get suchoptAnzeigeoptionen => 'Anzeigeoptionen';

  @override
  String get suchoptInKeinemAlbum => 'In keinem Album';

  @override
  String get suchoptFavoriten => 'Favoriten';

  @override
  String get entwTitel => 'Entwickeln';

  @override
  String get entwVerlaufSitzung => 'Diese Sitzung';

  @override
  String get entwVerlaufGespeichert => 'Gespeichert';

  @override
  String get entwVerlaufAusgangsstand => 'Stand beim Öffnen';

  @override
  String get entwVerlaufOhneAenderung => 'Ohne Änderung';

  @override
  String get entwVerlaufJetzt => 'Aktueller Stand';

  @override
  String get entwWerkzBelichtung => 'Belichtung';

  @override
  String get entwWerkzWeissabgleich => 'Weissabgleich';

  @override
  String get entwWerkzTemperatur => 'Temperatur';

  @override
  String get entwWerkzTint => 'Farbstich';

  @override
  String get entwWerkzKontrast => 'Kontrast';

  @override
  String get entwWerkzLichter => 'Lichter';

  @override
  String get entwWerkzSchatten => 'Schatten';

  @override
  String get entwWerkzSchaerfe => 'Schärfe';

  @override
  String get entwWerkzRauschen => 'Rauschunterdrückung';

  @override
  String get entwWerkzKlarheit => 'Klarheit';

  @override
  String get entwWerkzVignettierung => 'Vignettierung';

  @override
  String get entwWerkzDunst => 'Dunst entfernen';

  @override
  String get entwWerkzStruktur => 'Struktur';

  @override
  String get entwWerkzKoernung => 'Körnung';

  @override
  String get entwWerkzFarbsaum => 'Farbsaum';

  @override
  String get entwWerkzKurve => 'Tonwertkurve';

  @override
  String get entwWerkzFarbmischer => 'Farbmischer';

  @override
  String get entwWerkzFarbtabelle => 'Farbtabelle';

  @override
  String get entwWerkzObjektiv => 'Objektivkorrektur';

  @override
  String get entwKeinVerlauf =>
      'Noch kein Verlauf vorhanden – ein Eintrag entsteht, sobald du nach einer ersten Anpassung erneut speicherst.';

  @override
  String get entwKopiert =>
      'Einstellungen kopiert. Sie lassen sich jetzt auf andere Fotos übertragen – auch ohne dieses hier zu speichern.';

  @override
  String get entwEingesetzt =>
      'Kopierte Einstellungen eingesetzt – noch nicht gespeichert.';

  @override
  String get entwSpeichernFehlgeschlagen =>
      'Speichern fehlgeschlagen: Bild konnte nicht gerendert werden.';

  @override
  String get entwSpeichernServerFehlt =>
      'Speichern fehlgeschlagen: Der Server ist nicht erreichbar – das entwickelte Bild muss zu ihm.';

  @override
  String get entwRestaurierungLaeuft => 'KI-Restaurierung';

  @override
  String get entwRestaurierungEingereiht =>
      'Zur Warteschlange für KI-Restaurierung hinzugefügt.';

  @override
  String entwRestaurierungFehler(String fehler) {
    return 'Konnte nicht zur Warteschlange hinzugefügt werden: $fehler';
  }

  @override
  String entwKiAuswahlLadefehler(String fehler) {
    return 'KI-Auswahl konnte nicht geladen werden: $fehler';
  }

  @override
  String get entwVorschauNichtDekodiert =>
      'Vorschaubild konnte nicht für die Maskierung dekodiert werden.';

  @override
  String entwKiAuswahlFehler(String fehler) {
    return 'KI-Auswahl fehlgeschlagen: $fehler';
  }

  @override
  String entwMaskeNummer(int nummer) {
    return 'Maske $nummer';
  }

  @override
  String get entwAufloesungUnbekannt =>
      'Bildauflösung unbekannt – Maske kann nicht gespeichert werden.';

  @override
  String get entwRestaurierungEntfernen => 'KI-Restaurierung entfernen';

  @override
  String get entwRestaurierungModellFehlt =>
      'Benötigt das Restaurierungs-Modell (Einstellungen → KI-Modelle)';

  @override
  String get entwRestaurierungAnwenden =>
      'KI-Restaurierung anwenden (läuft im Hintergrund, dauert mehrere Minuten)';

  @override
  String get entwMaskeHinzufuegen => 'Maske hinzufügen';

  @override
  String get entwVerlauf => 'Verlauf';

  @override
  String get entwEinstellungenKopieren =>
      'Einstellungen kopieren (zum Übertragen auf andere Fotos)';

  @override
  String get entwEinstellungenEinsetzen =>
      'Kopierte Einstellungen in die Regler setzen';

  @override
  String get entwOriginal => 'Original';

  @override
  String get entwVergleichen => 'Zum Vergleichen gedrückt halten';

  @override
  String get entwVorher => 'Vorher';

  @override
  String get entwNachher => 'Nachher';

  @override
  String get entwTrennstrich =>
      'Vorher/Nachher nebeneinander (Strich zum Ziehen)';

  @override
  String get entwTrennstrichWartet =>
      'Das unbearbeitete Bild wird noch berechnet – einen Moment.';

  @override
  String get entwMaskeErstellen => 'Maske erstellen';

  @override
  String get entwFormKi => 'KI';

  @override
  String get entwFormKiFehlt =>
      'Benötigt das Segmentierungs-Modell (Einstellungen → KI-Modelle)';

  @override
  String get entwFormPinsel => 'Pinsel';

  @override
  String get entwFormEllipse => 'Ellipse';

  @override
  String get entwFormVerlauf => 'Verlauf';

  @override
  String get allgFertig => 'Fertig';

  @override
  String get entwKiHinweis =>
      'Auf den Bereich tippen, den du anpassen möchtest. Mehrere Tipps verfeinern die Auswahl.';

  @override
  String get entwPunktHinzufuegen => 'Hinzufügen';

  @override
  String get entwPunktEntfernen => 'Entfernen';

  @override
  String get entwLetztenPunktEntfernen => 'Letzten Punkt entfernen';

  @override
  String get entwPinselHinweis =>
      'Über den Bereich ziehen, den du anpassen möchtest.';

  @override
  String get entwNeuZeichnen => 'Neu zeichnen';

  @override
  String get entwEllipseHinweis =>
      'Über den Bereich ziehen, um die Ellipse aufzuziehen.';

  @override
  String get entwVerlaufHinweis =>
      'Von einer Kante zur anderen ziehen, um den Verlauf festzulegen.';

  @override
  String get entwAnpassungFuer => 'Anpassung für';

  @override
  String get entwGanzesBild => 'Ganzes Bild';

  @override
  String get entwFormBearbeiten => 'Form bearbeiten';

  @override
  String get entwAutoWeissabgleich => 'Automatischer Weißabgleich';

  @override
  String get entwObjektivkorrektur => 'Objektivkorrektur';

  @override
  String get entwObjektivkorrekturHinweis =>
      'Nur wirksam für RAW-Fotos, deren Kamera/Objektiv unterstützt wird.';

  @override
  String get entwMaskenHinweis =>
      'Diese Anpassungen wirken nur innerhalb der ausgewählten Maske.';

  @override
  String get entwBelichtung => 'Belichtung';

  @override
  String get entwTemperatur => 'Temperatur (K)';

  @override
  String get entwTint => 'Tint';

  @override
  String get entwKontrast => 'Kontrast';

  @override
  String get entwBeschneidungWarnung =>
      'Beschneidung anzeigen (Rot = ausgefressen, Blau = abgesoffen)';

  @override
  String get entwBeschneidungMitMasken =>
      'Beschneidung anzeigen geht nicht, solange Masken im Bild liegen – die Markierung entsteht in der Shader-Vorschau, und die kann Masken nicht darstellen.';

  @override
  String get entwVorgabeSichern => 'Als Vorgabe sichern';

  @override
  String get entwVorgabeAnwenden => 'Vorgabe anwenden';

  @override
  String get entwVorgabeWaehlen => 'Vorgabe wählen';

  @override
  String get entwVorgabeName => 'Name der Vorgabe';

  @override
  String get entwKeineVorgaben => 'Es gibt noch keine Entwicklungs-Vorgabe.';

  @override
  String entwVorgabeGesichert(String name) {
    return 'Vorgabe „$name“ gesichert';
  }

  @override
  String entwVorgabeNameVergeben(String name) {
    return 'Es gibt bereits eine Vorgabe namens „$name“.';
  }

  @override
  String get entwAutomatisch => 'Belichtung und Kontrast automatisch';

  @override
  String get entwAutomatikOhneHistogramm =>
      'Noch kein Histogramm – einen Moment.';

  @override
  String get entwTiefenmaske => 'Maske aus der Tiefenkarte';

  @override
  String get entwTiefenmaskeName => 'Tiefe';

  @override
  String get entwTiefenKeine =>
      'Dieses Foto bringt keine Tiefenkarte mit. Nur Porträtaufnahmen neuerer iPhones tragen eine.';

  @override
  String get entwTiefenNichtLesbar =>
      'Die Tiefenkarte liess sich nicht auswerten.';

  @override
  String get entwTiefenNurMacos =>
      'Dieses Foto könnte eine Tiefenkarte mitbringen, aber das installierte Bildwerkzeug kann ihre Hilfsebene nicht lesen. Aktualisiere die mitgelieferte libheif-Werkzeugschicht.';

  @override
  String get entwAutomasken => 'Automatisch';

  @override
  String get entwAutoMotiv => 'Motiv';

  @override
  String get entwAutoHimmel => 'Himmel';

  @override
  String get entwAutoHintergrund => 'Hintergrund';

  @override
  String get entwAutoPersonen => 'Personen';

  @override
  String get entwAutoColorKey => 'Color Key';

  @override
  String get entwAutoColorKeyHinweis =>
      'Hintergrund grau, das Motiv behält seine Farbe';

  @override
  String get entwAutoHinweis =>
      'Wird im Foto gesucht – auch beim Übertragen der Entwicklung auf andere Fotos.';

  @override
  String get entwAutoKeinePersonen =>
      'Auf diesem Foto ist kein Gesicht erkannt. Die Maske findet Personen über ihre Gesichter.';

  @override
  String entwAutoNichtGefunden(String art) {
    return '$art: Auf diesem Foto nichts gefunden.';
  }

  @override
  String entwAutoFehler(String fehler) {
    return 'Die automatische Maske ließ sich nicht berechnen: $fehler';
  }

  @override
  String get entwLichter => 'Lichter';

  @override
  String get entwSchatten => 'Schatten';

  @override
  String get entwSchaerfe => 'Schärfe';

  @override
  String get entwRauschunterdrueckung => 'Rauschunterdrückung';

  @override
  String get entwStrichbreite => 'Strichbreite';

  @override
  String get entwRotation => 'Rotation (°)';

  @override
  String get entwWeichzeichnung => 'Weichzeichnung';

  @override
  String get entwGesperrt =>
      'Entwickeln ist für Fotos im gesperrten Ordner nicht verfügbar.';

  @override
  String get entwVorschauFehlt =>
      'Vorschau konnte nicht erzeugt werden – native Bildkonvertierung nicht verfügbar?';

  @override
  String get entwModellLaedt => 'Modell für die KI-Auswahl wird geladen …';

  @override
  String get entwBildWirdVorbereitet =>
      'Bild wird für die Maskierung vorbereitet …';

  @override
  String get allgOder => '— oder —';

  @override
  String get albumBestehendes => 'Bestehendes Album';

  @override
  String get albumNeuAnlegen => 'Neues Album anlegen';

  @override
  String get personZuordnenTitel => 'Person zuordnen';

  @override
  String personAktuell(String name) {
    return 'Aktuell: $name';
  }

  @override
  String get personZuordnenAktion => 'Zuordnen';

  @override
  String get bestaetigEndgueltigLoeschen => 'Endgültig löschen';

  @override
  String get bestaetigTippeVor => 'Tippe zur Bestätigung ';

  @override
  String get bestaetigTippeNach => ' ein:';

  @override
  String fortschrittFehlgeschlagen(String fehler) {
    return 'Fehlgeschlagen: $fehler';
  }

  @override
  String sterneStern(int nummer) {
    return 'Stern $nummer von 5';
  }

  @override
  String sterneSternVoll(int nummer) {
    return 'Stern $nummer von 5, ausgefüllt';
  }

  @override
  String sterneSetzen(int nummer) {
    return 'Bewertung: $nummer von 5 Sternen setzen';
  }

  @override
  String sterneBewertungAnzeige(int nummer) {
    return 'Bewertung $nummer von 5 Sternen';
  }

  @override
  String get scrubberTooltip => 'Schnellnavigation zum Datum';

  @override
  String get farbeViolett => 'Violett';

  @override
  String farbeAusgewaehlt(String farbe) {
    return '$farbe, ausgewählt';
  }

  @override
  String farbeSetzen(String farbe) {
    return 'Farbmarkierung $farbe setzen';
  }

  @override
  String get histogrammTitel => 'Histogramm';

  @override
  String get histogrammKeineVorschau => 'Noch keine Vorschau';

  @override
  String get histogrammHelligkeit => 'Helligkeit';

  @override
  String get livePhotoHalten => 'Gedrückt halten zum Abspielen';

  @override
  String get metaBelichtungBeispiel => 'z.B. 1/125 oder 0.5';

  @override
  String get karteTippenFuerOrt => 'Tippen, um einen Ort festzulegen';

  @override
  String get rasterFotoNichtGefunden => 'Foto nicht in der Timeline gefunden.';

  @override
  String get kameraImportTitel => 'Von Kamera/SD-Karte importieren';

  @override
  String get kameraKeinDatentraeger =>
      'Kein Datenträger mit Fotos/Videos gefunden. Kamera oder SD-Karte per USB einstecken – die Liste aktualisiert sich automatisch, sobald sie erkannt wird.';

  @override
  String get kameraWechselmedienRecht =>
      'Steckt die Karte, erscheint aber nicht? Dann braucht Photo Vault das Recht für Wechselmedien: Systemeinstellungen → Datenschutz & Sicherheit → Dateien und Ordner.';

  @override
  String get mischerTitel => 'Farbmischer';

  @override
  String get mischerColorKey => 'Color Key';

  @override
  String mischerColorKeyHinweis(String band) {
    return 'Alles grau außer $band';
  }

  @override
  String get mischerFarbton => 'Farbton';

  @override
  String get mischerSaettigung => 'Sättigung';

  @override
  String get mischerHelligkeit => 'Helligkeit';

  @override
  String get mischerHinweis =>
      'Wirkt nur auf farbige Bildbereiche – Graustufen bleiben unberührt.';

  @override
  String get farbeDynamik => 'Dynamik';

  @override
  String get toenungTitel => 'Tönung';

  @override
  String get toenungSchatten => 'Schatten';

  @override
  String get toenungMitten => 'Mitten';

  @override
  String get toenungLichter => 'Lichter';

  @override
  String get toenungStaerke => 'Stärke';

  @override
  String get entwFormHelligkeit => 'Helligkeit';

  @override
  String get entwHelligkeitHinweis =>
      'Ausgewählt wird alles im eingestellten Helligkeitsbereich. Rot zeigt die Auswahl.';

  @override
  String get entwHelligkeitVon => 'Von';

  @override
  String get entwHelligkeitBis => 'Bis';

  @override
  String get entwGraupunkt => 'Graupunkt wählen';

  @override
  String get entwGraupunktAktiv =>
      'Klicke auf etwas, das grau oder weiss sein soll';

  @override
  String get entwGraupunktUngeeignet =>
      'Diese Stelle ist zu dunkel oder ausgebrannt. Wähle eine andere.';

  @override
  String get bandRot => 'Rot';

  @override
  String get bandOrange => 'Orange';

  @override
  String get bandGelb => 'Gelb';

  @override
  String get bandGruen => 'Grün';

  @override
  String get bandAqua => 'Aqua';

  @override
  String get bandBlau => 'Blau';

  @override
  String get bandViolett => 'Violett';

  @override
  String get bandMagenta => 'Magenta';

  @override
  String get kurveTitel => 'Tonwertkurve';

  @override
  String get kurveHinweis =>
      'Ziehen setzt oder verschiebt einen Punkt, langes Drücken entfernt ihn.';

  @override
  String get pinFeld => 'PIN';

  @override
  String get pinFestlegenTitel => 'PIN festlegen';

  @override
  String get pinNeuFeld => 'Neuer PIN (8-10 Ziffern)';

  @override
  String get pinWiederholen => 'PIN wiederholen';

  @override
  String get pinWarnung =>
      'Wichtig: Fotos im gesperrten Ordner werden echt verschlüsselt (AES-256). Ohne diesen PIN gibt es KEINE Möglichkeit, sie wiederherzustellen – auch nicht durch Zurücksetzen der App.';

  @override
  String get pinZiffernFehler => 'PIN muss aus 8-10 Ziffern bestehen.';

  @override
  String get pinUngleich => 'PINs stimmen nicht überein.';

  @override
  String get allgFestlegen => 'Festlegen';

  @override
  String get pinEingebenTitel => 'PIN eingeben';

  @override
  String get pinFalsch => 'Falscher PIN.';

  @override
  String get passphraseFeld => 'Passphrase';

  @override
  String get passphraseFestlegenTitel => 'Backup-Passphrase festlegen';

  @override
  String get passphraseNeuFeld => 'Neue Passphrase (mind. 8 Zeichen)';

  @override
  String get passphraseWiederholen => 'Passphrase wiederholen';

  @override
  String get passphraseWarnung =>
      'Wichtig: Backups werden echt verschlüsselt (AES-256). Ohne diese Passphrase gibt es KEINE Möglichkeit, sie wiederherzustellen – auch nicht auf einem anderen Rechner. Am besten zusätzlich an einem sicheren Ort notieren.';

  @override
  String get passphraseUngleich => 'Passphrasen stimmen nicht überein.';

  @override
  String get passphraseFalsch => 'Falsche Passphrase.';

  @override
  String get allgFoto => 'Foto';

  @override
  String get allgVideo => 'Video';

  @override
  String get kachelFavorisiert => 'favorisiert';

  @override
  String kachelBeschreibung(String typ, String name, String datum) {
    return '$typ $name, $datum';
  }

  @override
  String albumFotosLoeschenTitel(int anzahl) {
    return '$anzahl Foto(s) löschen?';
  }

  @override
  String get albumFotosLoeschenText =>
      'Diese Fotos werden aus dem Album entfernt und in den Papierkorb verschoben.';

  @override
  String albumZielordner(String album) {
    return 'Zielordner für \"$album\" wählen';
  }

  @override
  String get albumExportieren => 'Album exportieren';

  @override
  String get albumLeer => 'Dieses Album enthält noch keine Fotos.';

  @override
  String albumRitualTaeglich(String uhrzeit) {
    return 'Fotoritual: jeden Tag um $uhrzeit';
  }

  @override
  String albumRitualWoche(String tage, String uhrzeit) {
    return 'Fotoritual: $tage um $uhrzeit';
  }

  @override
  String albumRitualMonat(int tag, String uhrzeit) {
    return 'Fotoritual: jeden Monat am $tag. um $uhrzeit';
  }

  @override
  String albumRitualJahr(String datum, String uhrzeit) {
    return 'Fotoritual: jedes Jahr am $datum um $uhrzeit';
  }

  @override
  String get albumFotosHinzufuegen => 'Fotos hinzufügen';

  @override
  String get albumTitelbildSetzen => 'Als Titelbild';

  @override
  String get albumTitelbildGesetzt => 'Titelbild gesetzt';

  @override
  String get albumBeschreibung => 'Beschreibung';

  @override
  String get albumBeschreibungBearbeiten => 'Beschreibung bearbeiten';

  @override
  String get albumBeschreibungGeaendert => 'Beschreibung geändert';

  @override
  String get albumEigeneReihenfolge => 'Eigene Reihenfolge';

  @override
  String get albumReihenfolgeZiehen =>
      'Fotos lassen sich jetzt an ihren Platz ziehen.';

  @override
  String get albumReihenfolgeGeaendert => 'Reihenfolge geändert';

  @override
  String albumFotosWaehlenTitel(String album) {
    return 'Fotos für „$album“';
  }

  @override
  String get regelLoeschenTitel => 'Regel löschen?';

  @override
  String regelLoeschenText(String name) {
    return 'Die Regel \"$name\" wirklich löschen? Bereits angewendete Aktionen bleiben erhalten.';
  }

  @override
  String get regelOrtUnvollstaendig => 'Ort: unvollständig konfiguriert';

  @override
  String get regelDatumUnvollstaendig =>
      'Datumsbereich: unvollständig konfiguriert';

  @override
  String get regelTitel => 'Automatisierungsregeln';

  @override
  String get regelNeu => 'Neue Regel';

  @override
  String get regelLeer =>
      'Noch keine Automatisierungsregeln.\n\nLege eine Regel an, um Fotos automatisch anhand von Ort, KI-Tag oder Aufnahmedatum einem Album/Tag zuzuordnen oder zu favorisieren – wie Kamera-Presets, nur für andere Bedingungen.';

  @override
  String get allgBearbeiten => 'Bearbeiten';

  @override
  String get regelNameNoetig => 'Ein Name für die Regel ist erforderlich.';

  @override
  String get regelKoordinatenUngueltig =>
      'Breiten- und Längengrad müssen gültige Zahlen sein.';

  @override
  String get regelBreitengradBereich =>
      'Der Breitengrad muss zwischen -90 und 90 liegen.';

  @override
  String get regelLaengengradBereich =>
      'Der Längengrad muss zwischen -180 und 180 liegen.';

  @override
  String get regelTagWaehlen => 'Bitte einen KI-Tag-Begriff wählen.';

  @override
  String get regelDatumWaehlen => 'Bitte Start- und Enddatum wählen.';

  @override
  String get regelDatumReihenfolge =>
      'Das Startdatum muss vor dem Enddatum liegen.';

  @override
  String get regelBreitengrad => 'Breitengrad';

  @override
  String get regelLaengengrad => 'Längengrad';

  @override
  String get regelKeinVokabular =>
      'Kein KI-Tag-Vokabular vorhanden (Einstellungen → KI-Tagging-Vokabular).';

  @override
  String get regelTagBegriff => 'KI-Tag-Begriff';

  @override
  String get regelNameFeld => 'Name (z.B. \"Urlaub Italien\")';

  @override
  String get regelBedingung => 'Bedingung';

  @override
  String get presetZielalbum => 'Zielalbum (optional)';

  @override
  String get presetKeinAlbum => 'Kein Album';

  @override
  String get presetNeuesAlbum => 'oder: neues Album anlegen';

  @override
  String get presetFavorisieren => 'Automatisch favorisieren';

  @override
  String get presetTagsWaehlenPlatzhalter => 'Tags auswählen …';

  @override
  String get presetKeineTags => 'Keine Tags vorhanden.';

  @override
  String get presetLoeschenTitel => 'Preset löschen?';

  @override
  String presetLoeschenText(String kamera) {
    return 'Das Kamera-Preset für \"$kamera\" wirklich löschen? Bereits importierte Fotos bleiben unverändert.';
  }

  @override
  String get presetTitel => 'Kamera-Presets';

  @override
  String get presetNeu => 'Neues Preset';

  @override
  String get presetLeer =>
      'Noch keine Kamera-Presets.\n\nLege ein Preset für eine bestimmte Kamera an, um künftig importierte Fotos dieser Kamera automatisch einem Album/Tag zuzuordnen – auch schon bevor das erste Foto dieser Kamera importiert wurde.';

  @override
  String get presetHerstellerModellNoetig =>
      'Hersteller und Modell sind beide erforderlich.';

  @override
  String get presetBekannteKamera => 'Bekannte Kamera übernehmen (optional)';

  @override
  String get presetHersteller => 'Hersteller (z.B. Canon, Apple)';

  @override
  String get presetModell => 'Modell (z.B. EOS R5, iPhone 15 Pro)';

  @override
  String get allgClipNoetigKurz =>
      'Benötigt das CLIP-Modell (Einstellungen → KI-Modelle).';

  @override
  String get duplNichtsLoeschbar =>
      'Nichts automatisch löschbar: In allen Gruppen sind mehrere Fotos favorisiert oder bewertet – die bitte von Hand durchsehen.';

  @override
  String get duplNichtsZuLoeschen => 'Nichts zu löschen.';

  @override
  String get duplPapierkorbTitel => 'Kopien in den Papierkorb?';

  @override
  String duplPapierkorbAnzahl(int fotos, int gruppen) {
    return '$fotos Foto(s) aus $gruppen Gruppe(n) werden in den Papierkorb verschoben.';
  }

  @override
  String get duplBehaltenRegel =>
      'Behalten wird je Gruppe: Favorit, sonst höchste Bewertung, sonst die Fassung in voller Auflösung (keine verkleinerte Kopie, RAW vor anderen Formaten), sonst das schärfste, sonst das mit den meisten Pixeln.';

  @override
  String duplUebersprungen(int anzahl) {
    return '$anzahl Gruppe(n) bleiben unangetastet, weil dort mehrere Fotos favorisiert oder bewertet sind.';
  }

  @override
  String get duplRueckgaengig =>
      'Rückgängig: über den Papierkorb wiederherstellbar.';

  @override
  String get duplInPapierkorb => 'In den Papierkorb';

  @override
  String duplVerschoben(int anzahl) {
    return '$anzahl Foto(s) in den Papierkorb verschoben.';
  }

  @override
  String get duplTitel => 'Duplikate & ähnliche Fotos';

  @override
  String get duplZweiteBibliothek => 'Zweite Bibliothek';

  @override
  String get duplAehnlichkeit => 'Ähnlichkeit:';

  @override
  String get duplSchwelleHinweis =>
      'Höhere Werte = nur sehr ähnliche Fotos werden als Gruppe erkannt. Niedrigere Werte finden mehr, aber auch weniger sichere Treffer.';

  @override
  String get duplKeineGruppen => 'Keine ähnlichen Fotogruppen gefunden.';

  @override
  String duplZusammengefuehrt(int anzahl) {
    return '$anzahl Foto(s) zusammengeführt und in den Papierkorb verschoben.';
  }

  @override
  String get clusterTitel => 'Vorschläge prüfen';

  @override
  String get clusterFertig => 'Alle Vorschläge durchgesehen.';

  @override
  String clusterAehnlichZu(String name) {
    return 'Ähnlich zu: $name';
  }

  @override
  String get clusterUeberspringen => 'Überspringen';

  @override
  String get gesichtUmbenennen => 'Person umbenennen/ändern';

  @override
  String get gesichtNeuBenennen => 'Neues Gesicht benennen';

  @override
  String get gesichtGesperrt =>
      'Gesichts-Bearbeitung ist für Fotos im gesperrten Ordner nicht verfügbar.';

  @override
  String get gesichtManuellHinzufuegen => 'Gesicht manuell hinzufügen';

  @override
  String get gesichtHinzufuegenBeenden => 'Hinzufügen beenden';

  @override
  String get gesichtRechteckHinweis =>
      'Ziehe ein Rechteck über ein Gesicht, um es manuell zu markieren.';

  @override
  String get bearbBildNichtLesbar => 'Bild konnte nicht gelesen werden.';

  @override
  String bearbBildNichtLesbarFehler(String fehler) {
    return 'Bild konnte nicht gelesen werden: $fehler';
  }

  @override
  String get bearbSpeichernTitel => 'Änderungen speichern?';

  @override
  String get bearbSpeichernText =>
      'Das Foto zeigt danach die bearbeitete Fassung. Das bisherige Original bleibt als Variante im selben Stapel erhalten.';

  @override
  String get bearbNichtFinalisiert => 'Bild konnte nicht finalisiert werden.';

  @override
  String get bearbZuschneidenAnwenden => 'Zuschneiden anwenden';

  @override
  String get bearbTitel => 'Bearbeiten';

  @override
  String get importWasTitel => 'Was möchtest du importieren?';

  @override
  String get importWasText =>
      'Wähle einzelne Fotos/Videos aus, importiere einen kompletten Ordner (inkl. aller Unterordner), oder importiere direkt von einer angeschlossenen Kamera/SD-Karte.';

  @override
  String get importEinzelneDateien => 'Einzelne Dateien wählen';

  @override
  String get importGanzerOrdner => 'Ganzen Ordner wählen';

  @override
  String get importVonKamera => 'Von Kamera/SD-Karte';

  @override
  String get importOrdnerWaehlen => 'Ordner zum Importieren wählen';

  @override
  String get importNichtsImOrdner =>
      'Keine unterstützten Fotos/Videos in diesem Ordner gefunden.';

  @override
  String get importNichtsAufDatentraeger =>
      'Keine unterstützten Fotos/Videos auf diesem Datenträger gefunden.';

  @override
  String get importAbgeschlossen => 'Import abgeschlossen';

  @override
  String importBilanzNeu(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl neu hereingekommen',
      one: '1 neu hereingekommen',
    );
    return '$_temp0';
  }

  @override
  String importBilanzDuplikate(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl lagen schon in der Bibliothek und wurden übersprungen',
      one: '1 lag schon in der Bibliothek und wurde übersprungen',
    );
    return '$_temp0';
  }

  @override
  String importBilanzFehler(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl kamen nicht herein',
      one: '1 kam nicht herein',
    );
    return '$_temp0';
  }

  @override
  String get importFehlerWarum => 'Warum?';

  @override
  String get importFehlerUnbekannt => 'Grund unbekannt';

  @override
  String get importFehlerKeineVerbindung => 'Server nicht erreichbar';

  @override
  String importFehlerServer(int status, String text) {
    return 'Server antwortete mit $status: $text';
  }

  @override
  String get importFehlerQuelleGeaendert =>
      'Die Datei hat sich seit der Prüfung verändert';

  @override
  String importErneutVersuchen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Dateien erneut versuchen',
      one: '1 Datei erneut versuchen',
    );
    return '$_temp0';
  }

  @override
  String get importLaeuft => 'Importiere Fotos & Videos …';

  @override
  String get importJetztSichten => 'Jetzt sichten';

  @override
  String get importImHintergrund => 'Im Hintergrund weiter';

  @override
  String get importAbgebrochen => 'Import abgebrochen';

  @override
  String get importAnzeigen => 'Anzeigen';

  @override
  String integPruefungFehlgeschlagen(String fehler) {
    return 'Prüfung fehlgeschlagen: $fehler';
  }

  @override
  String get integOriginalFehlt =>
      'Das Original fehlt auf der Platte – das gesamte Foto/Video wird aus der Bibliothek entfernt.';

  @override
  String get integMaskeFehlt =>
      'Die Maskendatei fehlt – der Maskeneintrag wird entfernt.';

  @override
  String get integCropFehlt =>
      'Der Gesichts-Crop fehlt – nur die Vorschau wird entfernt, die Zuordnung zur Person bleibt erhalten.';

  @override
  String get integPfadEntfernt =>
      'Der Datei-Pfad wird aus der Datenbank entfernt – die Datei lässt sich unter Werkzeuge → Aufgaben („Vorschaubilder erzeugen“) wieder herstellen.';

  @override
  String get integDateiLoeschenTitel => 'Datei löschen?';

  @override
  String integDateiLoeschenText(String pfad) {
    return '$pfad wird unwiderruflich von der Platte gelöscht.';
  }

  @override
  String get integErneutPruefen => 'Erneut prüfen';

  @override
  String get integPruefsummen => 'Prüfsummen prüfen';

  @override
  String get integPruefsummenHinweis =>
      'Liest jede Originaldatei komplett ein und vergleicht sie mit der beim Import gespeicherten Prüfsumme – bei großen Bibliotheken deutlich langsamer als die reine Existenz-/Verwaisten-Prüfung.';

  @override
  String integKeineProbleme(int anzahl) {
    return 'Keine Probleme gefunden ($anzahl Dateien geprüft).';
  }

  @override
  String get integAusDbEntfernen => 'Aus DB entfernen';

  @override
  String get integVerbundenHinweis =>
      'Diese Bibliothek ist mit einem Server verbunden. Originale und Vorschauen liegen dort; was hier fehlt, holt die App bei Bedarf. Geprüft wird deshalb nur, was hier liegt.';

  @override
  String get integDateiLoeschen => 'Datei löschen';

  @override
  String integAbweichungen(int anzahl) {
    return 'Prüfsummen-Abweichungen ($anzahl)';
  }

  @override
  String get integInhaltGeaendert => 'Inhalt hat sich seit dem Import geändert';

  @override
  String get integAnsehen => 'Ansehen';

  @override
  String get integVorschauTitel => 'Vorschau';

  @override
  String get integKeineVorschau =>
      'Für diese Datei lässt sich keine Vorschau zeigen.';

  @override
  String get integVorschauVerschluesselt =>
      'Das Foto ist gesperrt – die Vorschau wurde nur zum Ansehen entschlüsselt.';

  @override
  String get integFotoOeffnen => 'Foto öffnen';

  @override
  String integHeaderProbleme(int anzahl) {
    return 'Verschlüsselte Dateien mit ungültigem Header ($anzahl)';
  }

  @override
  String get integBeschaedigt =>
      'Datei ist evtl. beschädigt – keine gültige verschlüsselte Datei';

  @override
  String get gesperrtLeer =>
      'Keine gesperrten Fotos. In der Vollbildansicht eines Fotos lässt es sich über das Schloss-Symbol oben rechts hierher verschieben (dabei verschlüsselt).';

  @override
  String get gesperrtEntfernen =>
      'Aus dem gesperrten Ordner entfernen (entschlüsseln)';

  @override
  String get gesperrtEndgueltigTitel => 'Endgültig löschen?';

  @override
  String get gesperrtEndgueltigText =>
      'Die Datei wird unwiderruflich gelöscht – auch mit dem richtigen PIN gibt es danach keine Wiederherstellung mehr.';

  @override
  String get gesperrtPapierkorbLeer =>
      'Der gesperrte Papierkorb ist leer.\n\nAus dem gesperrten Ordner gelöschte Fotos landen hier statt im normalen (ungeschützten) Papierkorb.';

  @override
  String get gesperrtWiederherstellen => 'Wiederherstellen (bleibt gesperrt)';

  @override
  String get personKeineGesichter => 'Keine Gesichter dieser Person vorhanden.';

  @override
  String get personProfilbildWaehlen => 'Profilbild auswählen';

  @override
  String get personProfilbildAendern => 'Profilbild ändern';

  @override
  String get personKeineFotos => 'Noch keine Fotos für diese Person.';

  @override
  String get personDoppelklickHinweis =>
      'Doppelklick auf ein Foto öffnet es zur Kontrolle mit allen erkannten Gesichtern.';

  @override
  String get personGelerntesVerworfen =>
      'Gelerntes verworfen – es gilt wieder die allgemeine Schwelle.';

  @override
  String personSchwelleAngepasst(String schwelle, String allgemein) {
    return 'angepasst auf $schwelle statt $allgemein';
  }

  @override
  String personSchwelleWiderspruch(String allgemein) {
    return 'weiterhin $allgemein – die Entscheidungen widersprechen sich, ein abgelehntes Gesicht war ähnlicher als ein bestätigtes';
  }

  @override
  String personSchwelleWirdAngepasst(int anzahl) {
    return 'ab $anzahl Entscheidungen wird angepasst';
  }

  @override
  String get personVerwerfen => 'Verwerfen';

  @override
  String get restaurWartet => 'Wartet in der Warteschlange';

  @override
  String restaurProzentLaeuft(int prozent) {
    return 'KI-Restaurierung läuft – $prozent %';
  }

  @override
  String restaurProzentMitRest(int prozent, String rest) {
    return 'KI-Restaurierung läuft – $prozent %, noch etwa $rest';
  }

  @override
  String restaurProzentMitWarteschlange(int prozent, int wartend) {
    return 'KI-Restaurierung läuft – $prozent %, $wartend in Warteschlange';
  }

  @override
  String restaurZeileLaeuft(int prozent) {
    return 'Läuft – $prozent %';
  }

  @override
  String restaurZeileMitRest(int prozent, String rest) {
    return 'Läuft – $prozent %, noch etwa $rest';
  }

  @override
  String restaurDauerMinuten(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Minuten',
      one: 'eine Minute',
    );
    return '$_temp0';
  }

  @override
  String restaurDauerSekunden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Sekunden',
      one: 'eine Sekunde',
    );
    return '$_temp0';
  }

  @override
  String get restaurWasPassiert =>
      'Real-ESRGAN rechnet das Foto auf die vierfache Kantenlänge hoch und glättet dabei Rauschen und Kompressionsspuren. Das Original bleibt unangetastet; das Ergebnis liegt daneben und lässt sich jederzeit wieder entfernen.';

  @override
  String get restaurTitel => 'KI-Restaurierung – Warteschlange';

  @override
  String get restaurLeer =>
      'Keine Restaurierungs-Aufträge vorhanden.\nIm Entwickeln-Screen eines Fotos lässt sich eine KI-Restaurierung anstoßen.';

  @override
  String get restaurAusListe => 'Aus der Liste entfernen';

  @override
  String restaurFehlgeschlagen(String grund) {
    return 'Fehlgeschlagen: $grund';
  }

  @override
  String get restaurFehlgeschlagenKurz => 'Fehlgeschlagen';

  @override
  String get zweitOrdnerWaehlen =>
      'Ordner der zweiten PhotoVault-Bibliothek wählen';

  @override
  String get zweitTitel => 'Zweite Bibliothek vergleichen';

  @override
  String get allgErneutVersuchen => 'Erneut versuchen';

  @override
  String get zweitErklaerung =>
      'Vergleicht die eigene Bibliothek gegen eine zweite, unabhängige PhotoVault-Bibliothek (z.B. auf einer externen Platte oder einem alten Rechner) per KI-Bildähnlichkeit – findet Fotos, die dort schon liegen, bevor du sie erneut importierst.\n\nGesperrte Fotos der zweiten Bibliothek werden dabei nie einbezogen, ohne dass deren PIN gebraucht wird.';

  @override
  String get zweitOrdnerKnopf => 'Ordner der zweiten Bibliothek wählen';

  @override
  String get zweitSchwelleHinweis =>
      'Höhere Werte = nur sehr ähnliche Fotos gelten als Übereinstimmung.';

  @override
  String get zweitKeineTreffer =>
      'Keine ähnlichen Fotos in der zweiten Bibliothek gefunden.';

  @override
  String zweitTreffer(int anzahl) {
    return '$anzahl mögliche Übereinstimmung(en)';
  }

  @override
  String get zweitAndererOrdner => 'Anderer Ordner';

  @override
  String zweitAehnlichProzent(String prozent) {
    return '$prozent % ähnlich';
  }

  @override
  String get zweitBibliothek => 'zweite Bibliothek';

  @override
  String get aehnlTitel => 'Ähnliche Fotos';

  @override
  String get aehnlClipFehlt =>
      'KI-Bildsuche nicht verfügbar – CLIP-Modell fehlt (siehe Einstellungen → KI-Modelle).';

  @override
  String get aehnlKeineTreffer =>
      'Für dieses Foto liegt noch kein KI-Embedding vor (der Durchgang steht unter Werkzeuge → Aufgaben („CLIP-Embeddings“)), oder es gibt keine ähnlichen Fotos in der Bibliothek.';

  @override
  String get stapelErklaerung =>
      'Fotos, die sich ähneln UND innerhalb weniger Sekunden aufgenommen wurden, werden hier als Serie vorgeschlagen. \"Übernehmen\" fasst eine Gruppe zu einem Stapel zusammen – nur das Titelbild bleibt danach in der Übersicht sichtbar, nichts wird gelöscht.';

  @override
  String stapelAlleUebernehmen(int anzahl) {
    return 'Alle $anzahl übernehmen';
  }

  @override
  String get stapelAlleFrageTitel => 'Alle Serien übernehmen?';

  @override
  String stapelAlleFrage(int anzahl) {
    return '$anzahl Gruppen werden zu Stapeln zusammengefasst. Titelbild ist jeweils das schärfste Foto. Nichts geht dabei verloren – „Serie auflösen“ im Info-Blatt nimmt jede Gruppierung wieder zurück.';
  }

  @override
  String werkzStapelGefunden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Serien warten',
      one: '1 Serie wartet',
      zero: 'Keine Serien gefunden',
    );
    return '$_temp0';
  }

  @override
  String get serienvergleichTitel => 'Serie vergleichen';

  @override
  String get serienvergleichErklaerung =>
      'Dieselben Gesichter nebeneinander. Auf einem ganzen Foto sieht man nicht, wer blinzelt – auf den Ausschnitten sofort. Der Rahmen markiert die Aufnahme mit dem schärfsten Gesicht; das ist ein Vorschlag, keine Entscheidung.';

  @override
  String get serienvergleichOhneGesichter =>
      'Auf diesen Aufnahmen wurde kein Gesicht erkannt – verglichen werden nur die Bilder selbst.';

  @override
  String get serienvergleichSchaerfstes => 'Schärfstes Gesicht der Serie';

  @override
  String serienvergleichSchaerfe(int wert) {
    return 'Schärfe $wert';
  }

  @override
  String serienvergleichAugen(int prozent) {
    return 'Augen offen: $prozent %';
  }

  @override
  String get serienvergleichOhneWert => 'Schärfe noch nicht gemessen';

  @override
  String get serienvergleichOeffnen => 'Gesichter vergleichen';

  @override
  String get serienvergleichZuKurz =>
      'Zum Vergleichen braucht es mindestens zwei Aufnahmen.';

  @override
  String get variantenvergleichTitel => 'Varianten vergleichen';

  @override
  String get variantenvergleichErklaerung =>
      'Fassungen derselben Aufnahme nebeneinander. Die Hauptversion ist in den Übersichten sichtbar; alle Varianten bleiben als eigenständige Dateien erhalten.';

  @override
  String get variantenvergleichOeffnen => 'Varianten vergleichen';

  @override
  String get variantenvergleichHaupt => 'Hauptversion';

  @override
  String get variantenvergleichAlsHaupt => 'Als Hauptversion verwenden';

  @override
  String get stapelKeine => 'Keine Serienbilder gefunden.';

  @override
  String get allgVerwerfen => 'Verwerfen';

  @override
  String get statTitel => 'Statistik';

  @override
  String get allgAktualisieren => 'Aktualisieren';

  @override
  String get statLeer => 'Noch keine Fotos oder Videos in der Bibliothek.';

  @override
  String get statProJahr => 'Fotos & Videos pro Jahr';

  @override
  String get statSaisonalitaet => 'Saisonalität – Aufnahmen pro Monat';

  @override
  String get statKameras => 'Häufigste Kameras';

  @override
  String get statInsgesamt => 'Medien insgesamt';

  @override
  String get statFotos => 'Fotos';

  @override
  String get statVideos => 'Videos';

  @override
  String get statSpeicherplatz => 'Speicherplatz';

  @override
  String get statImPapierkorb => 'Im Papierkorb';

  @override
  String statDiagrammJahr(String werte) {
    return 'Balkendiagramm, Fotos und Videos pro Jahr: $werte';
  }

  @override
  String statDiagrammMonat(String werte) {
    return 'Balkendiagramm, Saisonalität pro Monat: $werte';
  }

  @override
  String get papierkorbTitel => 'Papierkorb';

  @override
  String get papierkorbEndgueltigTitel => 'Endgültig löschen?';

  @override
  String papierkorbEndgueltigText(int anzahl) {
    return '$anzahl Datei(en) unwiderruflich löschen.';
  }

  @override
  String papierkorbAnzahl(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: 'ein Foto',
    );
    return '$_temp0';
  }

  @override
  String papierkorbUmfang(int anzahl, String platz) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: 'ein Foto',
    );
    return '$_temp0 · $platz';
  }

  @override
  String get papierkorbLeer => 'Der Papierkorb ist leer.';

  @override
  String get papierkorbLeeren => 'Papierkorb leeren';

  @override
  String papierkorbLeerenText(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: 'Ein Foto',
    );
    return '$_temp0 unwiderruflich löschen? Im verbundenen Betrieb gilt das auf allen Geräten.';
  }

  @override
  String get papierkorbServerZuAlt =>
      'Der Server kann noch nicht endgültig löschen. Bitte erst den Server aktualisieren.';

  @override
  String papierkorbLoeschenFehler(String fehler) {
    return 'Endgültig löschen fehlgeschlagen: $fehler';
  }

  @override
  String get videoNichtGeoeffnet => 'Video konnte nicht geöffnet werden.';

  @override
  String get videoZuschneidenFehler => 'Das Video ließ sich nicht bearbeiten.';

  @override
  String get videoZuschneiden => 'Video bearbeiten';

  @override
  String get xmpAlleUebernehmen => 'Alle übernehmen';

  @override
  String get xmpErneutEinlesen => 'Erneut einlesen';

  @override
  String xmpKeineAbweichungen(int anzahl) {
    return '$anzahl Sidecar(s) geprüft – keine Abweichungen zur Datenbank gefunden.';
  }

  @override
  String get restaurWirdGestartet => 'Wird gestartet …';

  @override
  String get restaurAbgebrochen => 'Abgebrochen';

  @override
  String get restaurGrundModellLaedtNicht =>
      'Das Restaurierungs-Modell liess sich nicht laden.';

  @override
  String get restaurGrundModellWeg => 'Modell nicht mehr verfügbar.';

  @override
  String get restaurGrundFotoWeg => 'Foto wurde inzwischen gelöscht.';

  @override
  String get restaurGrundGesperrt =>
      'KI-Restaurierung ist für gesperrte Fotos nicht verfügbar.';

  @override
  String get restaurGrundAufloesung => 'Bildauflösung unbekannt.';

  @override
  String get restaurGrundNichtGerendert =>
      'Bild konnte nicht gerendert werden.';

  @override
  String get restaurGrundNichtDekodiert =>
      'Gerendertes Bild konnte nicht dekodiert werden.';

  @override
  String get restaurNichtVerfuegbar =>
      'KI-Restaurierung ist nicht verfügbar – Modell nicht installiert.';

  @override
  String get hochskalierenMenue => 'Hochskalieren …';

  @override
  String get freistellenMenue => 'Motiv freistellen …';

  @override
  String get freistellenTitel => 'Motiv freistellen';

  @override
  String get freistellenText =>
      'Das Motiv wird mit der Motiv-Maske des Entwickelns erkannt und als PNG in den Stapel des Fotos gelegt. Das Foto selbst bleibt unverändert.';

  @override
  String get freistellenDurchsichtig => 'Durchsichtig';

  @override
  String get freistellenWeiss => 'Weiß';

  @override
  String get freistellenSchwarz => 'Schwarz';

  @override
  String get freistellenStarten => 'Freistellen';

  @override
  String get freistellenDateizusatz => 'freigestellt';

  @override
  String get freistellenSamModell => 'das Segmentierungsmodell (SAM)';

  @override
  String get freistellenLaeuftSchon => 'Es wird schon ein Motiv freigestellt.';

  @override
  String get freistellenFertig =>
      'Das freigestellte Motiv liegt im Stapel des Fotos.';

  @override
  String get freistellenUnlesbar => 'Das Foto ließ sich nicht lesen.';

  @override
  String get freistellenNichtsGefunden =>
      'Auf diesem Foto ließ sich kein Motiv erkennen.';

  @override
  String freistellenFehler(String grund) {
    return 'Freistellen fehlgeschlagen: $grund';
  }

  @override
  String get hochskalierenTitel => 'Hochskalieren';

  @override
  String get hochskalierenText =>
      'Real-ESRGAN rechnet das Foto so, wie seine Entwicklung gespeichert ist, auf die vierfache Kantenlänge hoch; für 2× und 3× wird das Ergebnis danach verkleinert. Es kommt als eigene Variante neben das Original, das unverändert Hauptbild bleibt. Gerechnet wird in der Warteschlange der KI-Restaurierung, sobald die App eine Weile ruht – je nach Größe mehrere Minuten.';

  @override
  String hochskalierenQuelle(int breite, int hoehe, double megapixel) {
    final intl.NumberFormat breiteNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String breiteString = breiteNumberFormat.format(breite);
    final intl.NumberFormat hoeheNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String hoeheString = hoeheNumberFormat.format(hoehe);
    final intl.NumberFormat megapixelNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String megapixelString = megapixelNumberFormat.format(megapixel);

    return 'Jetzt $breiteString × $hoeheString px ($megapixelString MP)';
  }

  @override
  String hochskalierenFaktor(int faktor) {
    return '$faktor×';
  }

  @override
  String hochskalierenZiel(int breite, int hoehe, double megapixel) {
    final intl.NumberFormat breiteNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String breiteString = breiteNumberFormat.format(breite);
    final intl.NumberFormat hoeheNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String hoeheString = hoeheNumberFormat.format(hoehe);
    final intl.NumberFormat megapixelNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String megapixelString = megapixelNumberFormat.format(megapixel);

    return '$breiteString × $hoeheString px · $megapixelString MP';
  }

  @override
  String hochskalierenGesperrtKante(int kante) {
    final intl.NumberFormat kanteNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String kanteString = kanteNumberFormat.format(kante);

    return 'Gesperrt: Die längste Kante läge über $kanteString px.';
  }

  @override
  String hochskalierenGesperrtPixel(int megapixel) {
    return 'Gesperrt: Das Ergebnis hätte mehr als $megapixel Megapixel.';
  }

  @override
  String get hochskalierenModellFehlt =>
      'Hochskalieren braucht das Modell „KI-Restaurierung – Real-ESRGAN x4“. Es lässt sich unter Einstellungen → KI-Modelle laden.';

  @override
  String get hochskalierenEingereiht =>
      'Zum Hochskalieren eingereiht. Das Ergebnis erscheint als Variante neben dem Original.';

  @override
  String hochskalierenAuftrag(int faktor) {
    return 'Hochskalieren ($faktor×)';
  }

  @override
  String hochskalierenAuftragName(String name, int faktor) {
    return '$name – hochskalieren ($faktor×)';
  }

  @override
  String hochskalierenBand(String auftrag, String stand) {
    return '$auftrag: $stand';
  }

  @override
  String hochskalierenWartend(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos warten aufs Hochskalieren',
      one: '1 Foto wartet aufs Hochskalieren',
    );
    return '$_temp0';
  }

  @override
  String restaurGrundZuGross(int kante, int megapixel) {
    final intl.NumberFormat kanteNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String kanteString = kanteNumberFormat.format(kante);

    return 'Das Ergebnis wäre zu groß – höchstens $kanteString px Kantenlänge und $megapixel Megapixel.';
  }

  @override
  String get restaurGrundKeinFoto => 'Nur Fotos lassen sich hochskalieren.';

  @override
  String get restaurGrundUnbekannteArt =>
      'Diese Art von Auftrag kennt diese Fassung der App nicht.';

  @override
  String get hochskalierenVorlageRestaurierung =>
      'Vergrößert wird das KI-Entrauschen, das das Foto gerade zeigt.';

  @override
  String get hochskalierenRestaurierungUebergangen =>
      'Die KI-Restaurierung dieses Fotos ist schon vergrößert und wird nicht verwendet; gerechnet wird die gespeicherte Entwicklung.';

  @override
  String get hochskalierenUngespeichert =>
      'Noch nicht gespeicherte Änderungen zählen nicht – gerechnet wird die zuletzt gespeicherte Entwicklung.';

  @override
  String get schaerfenMenue => 'KI-Schärfen';

  @override
  String get schaerfenModellFehlt =>
      'KI-Schärfen braucht das Modell „KI-Schärfen (NAFNet)“. Es lässt sich unter Einstellungen → KI-Modelle laden.';

  @override
  String get schaerfenEingereiht =>
      'Zum KI-Schärfen eingereiht. Das Ergebnis erscheint als Variante neben dem Original.';

  @override
  String get schaerfenAuftrag => 'KI-Schärfen';

  @override
  String schaerfenAuftragName(String name) {
    return '$name – KI-Schärfen';
  }

  @override
  String personSchwelleWieAllgemein(String allgemein) {
    return 'weiterhin $allgemein';
  }

  @override
  String personWiedererkennung(
    String erklaerung,
    int bestaetigt,
    int abgelehnt,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      bestaetigt,
      locale: localeName,
      other: '$bestaetigt Bestätigungen',
      one: 'einer Bestätigung',
    );
    String _temp1 = intl.Intl.pluralLogic(
      abgelehnt,
      locale: localeName,
      other: '$abgelehnt Korrekturen',
      one: 'einer Korrektur',
    );
    return 'Wiedererkennung: $erklaerung. Aus $_temp0 und $_temp1.';
  }

  @override
  String get infoKeineUnbenannten =>
      'Keine unbenannten Gesichter auf diesem Foto gefunden – falls noch keine Gesichtserkennung gelaufen ist, siehe Werkzeuge → Gesichter scannen.';

  @override
  String get infoTitel => 'Info';

  @override
  String infoHerkunftPartner(String name) {
    return 'Aus der Bibliothek von $name';
  }

  @override
  String infoHerkunftAlbum(String album, String name) {
    return 'Aus dem Album „$album“ von $name';
  }

  @override
  String infoHerkunftAm(String tag) {
    return 'Übernommen am $tag';
  }

  @override
  String get infoGesperrtNurLesen =>
      'Im gesperrten Ordner lassen sich die Angaben nur ansehen. Zum Bearbeiten das Foto zuerst aus dem gesperrten Ordner nehmen.';

  @override
  String get infoVideoStandbild =>
      'Die Beschreibung beruht auf einem Standbild aus der ersten Sekunde. Bildsuche, Schlagwörter und Gesichter werten bei Videos ab 10 Sekunden zusätzlich bis zu fünf Standbilder aus dem ganzen Film aus.';

  @override
  String get infoBeschreibungHinzufuegen => 'Beschreibung hinzufügen';

  @override
  String get infoKiBeschreibung => 'KI-Beschreibung';

  @override
  String get infoErkannterText => 'Erkannter Text';

  @override
  String get infoTextKopieren => 'Text kopieren';

  @override
  String get infoTextKopiert => 'Text in die Zwischenablage kopiert';

  @override
  String infoTextStellen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Textstellen im Bild',
      one: '1 Textstelle im Bild',
    );
    return '$_temp0';
  }

  @override
  String get infoBewertung => 'Bewertung';

  @override
  String get infoNiemandZugeordnet => 'Noch niemand zugeordnet.';

  @override
  String get infoDetails => 'Details';

  @override
  String get infoStandortBekannt => 'Standort bekannt';

  @override
  String get infoOrtOhneKoordinaten => 'ohne Koordinaten';

  @override
  String get infoOrtNichtAufgeloest =>
      'Ort noch nicht aufgelöst (Werkzeuge → Aufgaben, „Land/Bundesland/Stadt auflösen“)';

  @override
  String get infoOrtEntfernen => 'Ort entfernen';

  @override
  String get infoBearbeitet => 'Bearbeitet';

  @override
  String get infoBearbeitetEntwickelt => 'entwickelt';

  @override
  String get infoBearbeitetRestauriert => 'restauriert';

  @override
  String get infoBearbeitetZugeschnitten => 'zugeschnitten';

  @override
  String infoOriginalUnberuehrt(String arten) {
    return '$arten – die Originaldatei ist unverändert';
  }

  @override
  String get infoOriginalHerstellen => 'Original wiederherstellen';

  @override
  String get infoOriginalHerstellenFrage =>
      'Alle Bearbeitungen dieser Aufnahme zurücknehmen? Die abgeleiteten Dateien werden gelöscht; das Original bleibt, wie es ist.';

  @override
  String get infoOriginalHergestellt => 'Original wiederhergestellt.';

  @override
  String infoSerie(int anzahl) {
    return 'Serie: $anzahl Fotos';
  }

  @override
  String infoFormate(String liste) {
    return 'Formate: $liste – nur das Titelbild ist in der Übersicht sichtbar';
  }

  @override
  String infoFassungExportieren(String name) {
    return '$name exportieren';
  }

  @override
  String get infoNurTitelbild =>
      'Nur das Titelbild ist in der Übersicht sichtbar';

  @override
  String get infoSerieAufloesen => 'Serie auflösen';

  @override
  String infoVarianten(int anzahl) {
    return 'Varianten: $anzahl Fassungen';
  }

  @override
  String get infoVariantenAufloesen => 'Varianten einzeln zeigen';

  @override
  String get infoTagHinzufuegenPlatzhalter => 'Tag hinzufügen …';

  @override
  String get infoTagUmbenennen => 'Tag umbenennen';

  @override
  String get infoTagUmbenennenFeld =>
      'Neuer Name – gilt für alle Fotos mit diesem Tag';

  @override
  String get infoTagUmbenennenHinweis => 'Antippen zum Umbenennen';

  @override
  String infoTagVorhanden(String name) {
    return 'Einen Tag „$name“ gibt es schon.';
  }

  @override
  String get stufeBildanalyse => 'Bildanalyse';

  @override
  String get stufeTexterkennung => 'Texterkennung';

  @override
  String get stufeSchlagwoerter => 'Schlagwörter';

  @override
  String get stufeTiere => 'Tiere';

  @override
  String get stufeBildbeschreibung => 'Bildbeschreibung';

  @override
  String get aktualisierungKeineVeroeffentlichungen =>
      'Keine Veröffentlichungen gefunden.';

  @override
  String get aktualisierungKeineVersion =>
      'Keine Versionsangabe in der Antwort gefunden.';

  @override
  String backupGrenzeErreicht(int anzahl, String menge) {
    return 'Grenze erreicht – $anzahl Datei(en) ($menge) folgen beim nächsten Lauf';
  }

  @override
  String backupUebernommen(int anzahl) {
    return '$anzahl Einträge aus dem Datenbank-Schnappschuss übernommen (Personen, Stammbaum, Reisen, Aktivitäten …)';
  }

  @override
  String get backupAusschnitteNeu =>
      'Gesichtsausschnitte werden neu gezeichnet …';

  @override
  String get ausschnitteFarbigLauf =>
      'Graue Gesichtsausschnitte werden farbig neu gezeichnet';

  @override
  String get ausschnitteFarbigLeer =>
      'Es gab keine grauen Gesichtsausschnitte.';

  @override
  String ausschnitteFarbigFertig(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl graue Gesichtsausschnitte wurden farbig neu gezeichnet.',
      one: 'Ein grauer Gesichtsausschnitt wurde farbig neu gezeichnet.',
    );
    return '$_temp0';
  }

  @override
  String get einstBackupManuellHinweis =>
      'Eine Sicherung mit Passphrase nimmt zusätzlich einen verschlüsselten Schnappschuss der Datenbank mit – Personen, Stammbaum, Reisen, Aktivitäten und gespeicherte Suchen kommen damit beim Wiederherstellen zurück. Ohne Passphrase enthält die Sicherung nur die Originale und die Beilagen daneben (Beschreibung, Sterne, Farbmarke, Ort, Schlagwörter, Alben, Serien und Varianten, Paare der Live Photos, eigene Bildbeschreibungen); alles Übrige liesse sich danach nicht wiederherstellen.';

  @override
  String backupNichtGesichert(int anzahl) {
    return '$anzahl Datei(en) konnten nicht gesichert werden – sie werden beim nächsten Lauf erneut versucht';
  }

  @override
  String get backupPassphraseNoetig =>
      'Dieses Backup ist verschlüsselt – eine Passphrase wird benötigt.';

  @override
  String get backupOrdnerFehlt => 'Im gewählten Ordner liegt kein Backup.';

  @override
  String get backupManifestFehlt =>
      'Im Ordner fehlt das Dateiverzeichnis eines Backups (metadata.json) – er enthält kein Backup von Photo Vault.';

  @override
  String get backupManifestUnlesbar =>
      'Das Dateiverzeichnis des Backups (metadata.json) ist beschädigt oder hat kein gültiges Format.';

  @override
  String get backupManifestLeer =>
      'Das Backup enthält keine Dateien, die sich prüfen ließen.';

  @override
  String get entschluesselnFehlgeschlagen =>
      'Eine verschlüsselte Datei ließ sich nicht entschlüsseln – sie ist beschädigt oder gehört zu einem anderen Schlüssel.';

  @override
  String downloadPruefsummeFehler(
    String datei,
    String erhalten,
    String erwartet,
  ) {
    return 'Prüfsumme von $datei stimmt nicht mit der erwarteten SHA-256 überein (erhalten $erhalten, erwartet $erwartet) – Download verworfen. Die Datei am Server hat sich möglicherweise geändert oder wurde beim Transfer verändert.';
  }

  @override
  String downloadFehlgeschlagen(String datei, String fehler) {
    return 'Download von $datei fehlgeschlagen: $fehler';
  }

  @override
  String downloadEntpackenFehler(String datei, String fehler) {
    return 'Entpacken von $datei fehlgeschlagen: $fehler';
  }

  @override
  String downloadZuGross(String datei, int grenze) {
    return '$datei überschreitet die erlaubte Größe von $grenze Byte.';
  }

  @override
  String downloadNichtImZip(String datei) {
    return '$datei nicht im Zip gefunden.';
  }

  @override
  String get regelAusloeserOrt => 'Ort (Umkreis)';

  @override
  String get regelAusloeserTag => 'KI-Tag';

  @override
  String get regelAusloeserDatum => 'Datumsbereich';

  @override
  String regelUmkreisUm(String km, String breite, String laenge) {
    return 'Umkreis $km km um $breite, $laenge';
  }

  @override
  String regelTagWert(String begriff) {
    return 'KI-Tag: $begriff';
  }

  @override
  String regelDatumBereich(String von, String bis) {
    return '$von – $bis';
  }

  @override
  String regelUmkreis(String km) {
    return 'Umkreis: $km km';
  }

  @override
  String regelAlbumTeil(String name) {
    return 'Album: $name';
  }

  @override
  String regelTagsTeil(String namen) {
    return 'Tags: $namen';
  }

  @override
  String duplGruppe(int nummer, int anzahl) {
    return 'Gruppe $nummer · $anzahl Fotos';
  }

  @override
  String stapelSerie(int nummer, int anzahl) {
    return 'Serie $nummer · $anzahl Fotos';
  }

  @override
  String clusterGesichterZuordnen(int anzahl) {
    return '$anzahl Gesichter zuordnen';
  }

  @override
  String clusterGesichterAnzahl(int anzahl) {
    return '$anzahl Gesichter';
  }

  @override
  String gesichtEmbeddingFehler(String fehler) {
    return 'Wiedererkennungs-Embedding fehlgeschlagen: $fehler';
  }

  @override
  String bearbSpeichernFehler(String fehler) {
    return 'Speichern fehlgeschlagen: $fehler';
  }

  @override
  String integFehlendeDateien(int anzahl) {
    return 'Fehlende Dateien ($anzahl)';
  }

  @override
  String integVerwaisteDateien(int anzahl) {
    return 'Verwaiste Dateien ($anzahl)';
  }

  @override
  String get viewerKugelSchwenken => '3D-Kugel statt flachem Schwenken';

  @override
  String get regelNeuTitel => 'Neue Automatisierungsregel';

  @override
  String get regelBearbeitenTitel => 'Regel bearbeiten';

  @override
  String presetZeileAlbum(String album) {
    return 'Album: $album';
  }

  @override
  String presetZeileTags(String tags) {
    return 'Tags: $tags';
  }

  @override
  String presetZeileUrheber(String urheber) {
    return 'Urheber: $urheber';
  }

  @override
  String presetZeileRechte(String rechte) {
    return 'Copyright: $rechte';
  }

  @override
  String get presetUrheber => 'Urheber (optional)';

  @override
  String get presetRechte => 'Copyright (optional)';

  @override
  String presetUrheberText(String platzhalter) {
    return 'Ersetzt für diese Kamera die Vorlage aus den Einstellungen unter „Urheber und Copyright“. $platzhalter steht für das Aufnahmejahr.';
  }

  @override
  String get presetKeineAktion => 'Keine Aktion konfiguriert';

  @override
  String get presetNeuTitel => 'Neues Kamera-Preset';

  @override
  String get presetBearbeitenTitel => 'Kamera-Preset bearbeiten';

  @override
  String allgSucheFehlgeschlagen(String fehler) {
    return 'Suche fehlgeschlagen: $fehler';
  }

  @override
  String get allgUnbekannterFehler => 'Unbekannter Fehler';

  @override
  String erkundenVorJahren(int jahre) {
    String _temp0 = intl.Intl.pluralLogic(
      jahre,
      locale: localeName,
      other: 'Vor $jahre Jahren',
      one: 'Vor 1 Jahr',
    );
    return '$_temp0';
  }

  @override
  String erkundenImMonatVorJahren(String monat, int jahre) {
    String _temp0 = intl.Intl.pluralLogic(
      jahre,
      locale: localeName,
      other: 'Im $monat vor $jahre Jahren',
      one: 'Im $monat vor 1 Jahr',
    );
    return '$_temp0';
  }

  @override
  String get gesichtBenennen => 'Gesicht benennen';

  @override
  String get gesichtUnbenannt => 'Unbenannt';

  @override
  String get gesichtImFoto => 'Im Foto zeigen';

  @override
  String get bearbZuschneiden => 'Zuschneiden';

  @override
  String get bearbLinksDrehen => 'Nach links drehen';

  @override
  String get bearbRechtsDrehen => 'Nach rechts drehen';

  @override
  String get bearbHorizontalSpiegeln => 'Horizontal spiegeln';

  @override
  String get bearbVertikalSpiegeln => 'Vertikal spiegeln';

  @override
  String get integAusDbEntfernenTitel => 'Aus Datenbank entfernen?';

  @override
  String get integArtOriginal => 'Original';

  @override
  String get integArtThumbnail => 'Thumbnail';

  @override
  String get integArtVorschau => 'Vorschau';

  @override
  String get integArtEntwickelt => 'Entwickeltes Bild';

  @override
  String get integArtRestauriert => 'KI-restauriertes Bild';

  @override
  String get integArtVideoZuschnitt => 'Geschnittenes Video';

  @override
  String get integArtGesichtsCrop => 'Gesichts-Crop';

  @override
  String get integArtMaske => 'KI-Maske';

  @override
  String get integAlleVerwaistenLoeschen => 'Alle löschen';

  @override
  String get integAlleVerwaistenTitel => 'Alle verwaisten Dateien löschen?';

  @override
  String integAlleVerwaistenText(int anzahl, String groesse) {
    return '$anzahl Dateien mit zusammen $groesse werden unwiderruflich von der Platte gelöscht. Sie sind in keiner Datenbankzeile verzeichnet – die Bibliothek verliert dadurch nichts, was sie anzeigen könnte.';
  }

  @override
  String integVerwaisteGeloescht(int anzahl) {
    return '$anzahl verwaiste Dateien gelöscht.';
  }

  @override
  String integWeitereEintraege(int anzahl, int gezeigt) {
    return '… und $anzahl weitere. Die Liste zeigt nur die ersten $gezeigt; „Alle löschen“ räumt auch den Rest weg.';
  }

  @override
  String get gesperrtTabFotos => 'Fotos';

  @override
  String get gesperrtTabPapierkorb => 'Papierkorb';

  @override
  String get karteHell => 'Hell';

  @override
  String get karteDunkel => 'Dunkel';

  @override
  String get karteTopografie => 'Topografie';

  @override
  String get karteGlobus => 'Globus';

  @override
  String zweitVergleichFehlgeschlagen(String fehler) {
    return 'Vergleich fehlgeschlagen: $fehler';
  }

  @override
  String zweitKeineBibliothek(String ordner) {
    return 'Kein Photo-Vault-Ordner: library.sqlite fehlt unter „$ordner“.';
  }

  @override
  String xmpEinlesenFehlgeschlagen(String fehler) {
    return 'Einlesen fehlgeschlagen: $fehler';
  }

  @override
  String get xmpFeldBewertung => 'Bewertung';

  @override
  String get darktableGeoeffnet =>
      'In darktable geöffnet. Exportiere das Ergebnis als JPEG und übernimm es dann über das Kontextmenü.';

  @override
  String get darktableNichtGestartet =>
      'darktable liess sich nicht starten. Der Ordner mit der Arbeitskopie ist geöffnet.';

  @override
  String get darktableKeinErgebnis =>
      'Noch kein JPEG gefunden. Exportiere das Foto in darktable als JPEG in den vorgeschlagenen Ordner.';

  @override
  String get darktableUebernommen =>
      'Übernommen. Das Original liegt als Variante dahinter.';

  @override
  String darktableFehler(String fehler) {
    return 'darktable: $fehler';
  }

  @override
  String get viewerBearbeitenIn => 'Bearbeiten in';

  @override
  String get viewerAnderesProgramm => 'Anderes Programm …';

  @override
  String viewerErgebnisAus(String programm) {
    return 'Ergebnis aus $programm übernehmen';
  }

  @override
  String get fremdProgrammWaehlen => 'Programm zum Bearbeiten wählen';

  @override
  String fremdGeoeffnet(String programm) {
    return 'In $programm geöffnet. Speichere das Ergebnis als JPEG, TIFF oder PNG im Ordner der Arbeitskopie und übernimm es dann über das Kontextmenü.';
  }

  @override
  String get fremdGeoeffnetOn1 =>
      'In ON1 Photo RAW geöffnet. ON1 hält die Bearbeitung in einer .on1-Datei fest; exportiere das Ergebnis über „Exportieren“ als JPEG oder TIFF in den Ordner der Arbeitskopie und übernimm es dann über das Kontextmenü.';

  @override
  String fremdNichtGestartet(String programm) {
    return '$programm liess sich nicht starten. Der Ordner mit der Arbeitskopie ist geöffnet.';
  }

  @override
  String fremdKeinErgebnis(String programm) {
    return 'Noch kein Ergebnis gefunden. Speichere das Bild in $programm als JPEG, TIFF oder PNG im geöffneten Ordner.';
  }

  @override
  String get fremdKeinErgebnisOn1 =>
      'Noch kein Ergebnis gefunden. Die .on1-Datei enthält nur die Bearbeitung – exportiere das Bild in ON1 Photo RAW als JPEG oder TIFF in den geöffneten Ordner.';

  @override
  String fremdNurUnlesbar(String datei) {
    return '„$datei“ kann Photo Vault nicht lesen. Speichere das Ergebnis zusätzlich als JPEG oder TIFF im geöffneten Ordner.';
  }

  @override
  String fremdErgebnisUnlesbar(String datei) {
    return '„$datei“ liess sich nicht lesen. Speichere das Ergebnis als JPEG im geöffneten Ordner.';
  }

  @override
  String get fremdUebernommen =>
      'Übernommen. Das Original liegt als Variante dahinter.';

  @override
  String fremdFehler(String programm, String fehler) {
    return '$programm: $fehler';
  }

  @override
  String viewerArbeitsdateienAus(String programm) {
    return 'Arbeitsdateien aus $programm zeigen';
  }

  @override
  String fremdErgebnisUnvollstaendig(String datei) {
    return '„$datei“ ist unvollständig – vermutlich wurde das Speichern abgebrochen. Speichere das Ergebnis noch einmal im geöffneten Ordner.';
  }

  @override
  String fremdErgebnisZuGross(String datei, int megapixel, int grenze) {
    return '„$datei“ hat $megapixel Megapixel. Ohne die Bildwerkzeuge des Systems wandelt Photo Vault höchstens $grenze Megapixel um; speichere das Ergebnis als JPEG im geöffneten Ordner.';
  }

  @override
  String fremdErgebnisNurMitWerkzeug(String datei) {
    return '„$datei“ lässt sich ohne die Bildwerkzeuge des Systems (unter Linux und Windows libvips) nicht zuverlässig umwandeln: Kompression, Farbtiefe oder Farbprofil liest Photo Vault selbst nicht richtig. Speichere das Ergebnis als JPEG oder als unkomprimiertes TIFF im geöffneten Ordner.';
  }

  @override
  String fremdNochNichtFertig(String datei) {
    return '„$datei“ wird gerade noch geschrieben. Übernimm das Ergebnis gleich noch einmal, wenn das Programm mit dem Speichern fertig ist.';
  }

  @override
  String get fremdNeuereArbeitsdateiTitel => 'Neuere Arbeitsdatei';

  @override
  String fremdNeuereArbeitsdatei(String arbeitsdatei, String ergebnis) {
    return '„$arbeitsdatei“ wurde nach „$ergebnis“ gespeichert. Vermutlich steckt der letzte Stand nur darin, und diese Datei kann Photo Vault nicht lesen. Speichere ihn zusätzlich als JPEG oder TIFF – oder übernimm den älteren Stand.';
  }

  @override
  String get fremdAelterenUebernehmen => 'Älteren Stand übernehmen';

  @override
  String fremdUebernommenArbeitsdateien(String programm) {
    return 'Übernommen. Das Original liegt als Variante dahinter. Die übrigen Dateien aus $programm bleiben im Arbeitsordner; das Rechtsklick-Menü zeigt ihn.';
  }

  @override
  String fremdArbeitsdateienGeblieben(String ordner) {
    return 'Photo Vault hat seine Arbeitskopien entfernt. Was ein anderes Programm aus dem Foto gespeichert hat, liegt noch unter $ordner – lösche es dort selbst, wenn es nicht bleiben soll.';
  }

  @override
  String einstBearbeitenInEntfernenTitel(String programm) {
    return '$programm entfernen';
  }

  @override
  String einstBearbeitenInEntfernenText(String ordner, String programm) {
    return 'Unter $ordner liegen noch Arbeitskopien für $programm. Sollen sie mit entfernt werden? Was das Programm selbst gespeichert hat, bleibt liegen.';
  }

  @override
  String get einstBearbeitenInNurProgramm => 'Nur das Programm';

  @override
  String get einstBearbeitenInMitKopien => 'Auch die Kopien';

  @override
  String get einstAbschnittBearbeitenIn => 'Bearbeiten in anderen Programmen';

  @override
  String get einstBeschrBearbeitenIn =>
      'Welche Programme das Vollbild unter „Bearbeiten in“ anbietet – darktable, Photoshop, GIMP, Affinity, ON1 oder ein eigenes';

  @override
  String get einstAbschnittZuletzt => 'Zuletzt angesehen und geteilt';

  @override
  String get einstBeschrZuletzt =>
      'Ob dieser Rechner sich merkt, was du ansiehst und teilst – und den Verlauf leeren';

  @override
  String get einstBearbeitenInText =>
      'Das Programm bekommt eine Kopie des Fotos in einem eigenen Ordner, die Bibliothek bleibt unberührt. Das Ergebnis holst du im Vollbild über das Rechtsklick-Menü ab; das Original bleibt als Variante dahinter.';

  @override
  String get einstBearbeitenInNichtGefunden => 'Nicht gefunden';

  @override
  String get einstBearbeitenInHinzufuegen => 'Programm hinzufügen …';

  @override
  String get einstBearbeitenInEntfernen => 'Entfernen';

  @override
  String get einstBearbeitenInFlatpak =>
      'Als Flatpak kann Photo Vault keine anderen Programme starten. Es legt die Arbeitskopie bereit und öffnet ihren Ordner; dort öffnest du sie selbst im Programm.';

  @override
  String einstBearbeitenInOrdner(String ordner) {
    return 'Arbeitskopien liegen unter $ordner.';
  }

  @override
  String get xmpOrdnerWaehlen => 'Aus Ordner einlesen';

  @override
  String get xmpFeldAbgelehnt => 'Abgelehnt, kommt in den Papierkorb';

  @override
  String get xmpFeldFarbmarkierung => 'Farbmarkierung';

  @override
  String get xmpFeldBeschreibung => 'Beschreibung';

  @override
  String get xmpFeldNeueTags => 'Neue Tags';

  @override
  String get xmpFeldStandort => 'Standort';

  @override
  String get xmpFeldGesichter => 'Namen für erkannte Gesichter';

  @override
  String xmpGesichterOhneNamen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Gesichter ohne Namen',
      one: '1 Gesicht ohne Namen',
    );
    return '$_temp0';
  }

  @override
  String get xmpKeineSidecars => 'Keine XMP-Sidecars gefunden.';

  @override
  String get liveWiedergabeStoppen => 'Wiedergabe stoppen';

  @override
  String get liveDauerschleife => 'In Dauerschleife abspielen';

  @override
  String get liveEffekte => 'Live-Effekte';

  @override
  String get liveLangzeitbelichtung => 'Langzeitbelichtung';

  @override
  String get liveAbpraller => 'Abpraller';

  @override
  String get liveLaufLangzeit => 'Langzeitbelichtung rechnen';

  @override
  String get liveLaufAbpraller => 'Abpraller schreiben';

  @override
  String get liveFertigLangzeit =>
      'Die Langzeitbelichtung liegt im Stapel des Live Photos.';

  @override
  String get liveFertigAbpraller =>
      'Der Abpraller liegt als Video im Stapel des Live Photos.';

  @override
  String get liveLaeuftSchon =>
      'Es wird schon ein Live-Effekt gerechnet. Der nächste lässt sich starten, sobald er fertig ist.';

  @override
  String get liveFehlerOhneVideo =>
      'Zu diesem Live Photo gibt es kein Video mehr.';

  @override
  String get liveFehlerUnlesbar =>
      'Das Video des Live Photos ließ sich nicht lesen.';

  @override
  String get liveFehlerKeinVideoschreiber =>
      'Auf diesem Rechner lässt sich kein Video schreiben: ffmpeg fehlt.';

  @override
  String liveFehlerAllgemein(String fehler) {
    return 'Der Live-Effekt ist gescheitert: $fehler';
  }

  @override
  String get metaHersteller => 'Kamera-Hersteller';

  @override
  String get metaModell => 'Kamera-Modell';

  @override
  String get metaObjektiv => 'Objektiv';

  @override
  String get metaBrennweite => 'Brennweite (mm)';

  @override
  String get metaBlende => 'Blende (f/…)';

  @override
  String get metaBelichtungszeit => 'Belichtungszeit';

  @override
  String passphraseZuKurz(int anzahl) {
    return 'Die Passphrase muss mindestens $anzahl Zeichen lang sein.';
  }

  @override
  String get exportVorgabenTitel => 'Export-Voreinstellungen';

  @override
  String get exportVorgabenLeer =>
      'Noch keine Voreinstellung. Eine Voreinstellung merkt sich Grösse, Qualität und Dateibenennung – für alles, was Sie öfter als einmal exportieren.';

  @override
  String get exportVorgabeNeu => 'Neue Voreinstellung';

  @override
  String get exportVorgabeNeuTitel => 'Neue Export-Voreinstellung';

  @override
  String get exportVorgabeBearbeitenTitel => 'Voreinstellung bearbeiten';

  @override
  String get exportVorgabeName => 'Name';

  @override
  String get exportVorgabeNameNoetig => 'Bitte einen Namen vergeben.';

  @override
  String get exportVorgabeNachJpeg => 'Neu rendern';

  @override
  String get exportVorgabeNachJpegHinweis =>
      'Als JPEG oder 16-Bit-TIFF in der gewählten Grösse. Ohne das wird die Datei unverändert kopiert – der einzige Weg, der RAW und Videos unangetastet lässt.';

  @override
  String get exportVorgabeKante => 'Längere Kante (Pixel)';

  @override
  String get exportVorgabeKanteLeer => 'leer = volle Auflösung';

  @override
  String get exportVorgabeKanteUngueltig =>
      'Die Kantenlänge muss zwischen 64 und 20000 liegen.';

  @override
  String exportVorgabeQualitaet(int prozent) {
    return 'JPEG-Qualität: $prozent %';
  }

  @override
  String get exportVorgabeMuster => 'Namensmuster';

  @override
  String get exportVorgabeMusterNoetig =>
      'Das Namensmuster darf nicht leer sein.';

  @override
  String get exportVorgabeMusterHinweis =>
      'Die Endung wird immer selbst ergänzt. Die laufende Nummer zählt innerhalb eines Export-Laufs und wird vierstellig aufgefüllt.';

  @override
  String get exportVorgabeXmp => 'XMP-Beistelldatei mitschreiben';

  @override
  String get exportVorgabeXmpHinweis =>
      'Bewertung, Schlagwörter und benannte Gesichter für andere Programme – als eigene Datei neben dem Foto. Den Ort enthält sie wie das Foto selbst nur, wenn die Datei unverändert kopiert wird oder „Ort mitgeben“ an ist.';

  @override
  String get exportVorgabeOrt => 'Ort mitgeben';

  @override
  String get exportVorgabeOrtHinweis =>
      'Schreibt die GPS-Position ins Bild und in die XMP-Beilage. Ohne den Schalter geht kein Ort mit.';

  @override
  String exportVorgabeJpegVoll(int prozent) {
    return 'JPEG, volle Auflösung, $prozent %';
  }

  @override
  String exportVorgabeJpegKante(int kante, int prozent) {
    return 'JPEG, lange Kante $kante px, $prozent %';
  }

  @override
  String get exportVorgabeMitOrt => 'mit Ort';

  @override
  String get exportVorgabeOhneXmp => 'ohne XMP';

  @override
  String get exportVorgabeMitWasserzeichen => 'mit Wasserzeichen';

  @override
  String get wasserzeichen => 'Wasserzeichen';

  @override
  String get wasserzeichenHinweis =>
      'Wird in jedes exportierte Foto eingerechnet.';

  @override
  String get wasserzeichenNurGerendert =>
      'Nur mit „Neu rendern“: Unverändert kopierte Originale bekommen kein Wasserzeichen.';

  @override
  String get wasserzeichenArtText => 'Text';

  @override
  String get wasserzeichenArtLogo => 'Logo';

  @override
  String get wasserzeichenText => 'Text des Wasserzeichens';

  @override
  String get wasserzeichenTextBeispiel => 'z. B. © 2026 Name';

  @override
  String get wasserzeichenLogoWaehlen => 'Logo wählen …';

  @override
  String get wasserzeichenLogoHinweis =>
      'PNG mit transparentem Hintergrund. Große Logos werden auf 1600 Pixel verkleinert.';

  @override
  String get wasserzeichenLogoUngueltig =>
      'Diese Datei lässt sich nicht als Logo verwenden. Bitte ein PNG wählen.';

  @override
  String get wasserzeichenLage => 'Position';

  @override
  String get wasserzeichenLageObenLinks => 'Oben links';

  @override
  String get wasserzeichenLageOben => 'Oben';

  @override
  String get wasserzeichenLageObenRechts => 'Oben rechts';

  @override
  String get wasserzeichenLageLinks => 'Links';

  @override
  String get wasserzeichenLageMitte => 'Mitte';

  @override
  String get wasserzeichenLageRechts => 'Rechts';

  @override
  String get wasserzeichenLageUntenLinks => 'Unten links';

  @override
  String get wasserzeichenLageUnten => 'Unten';

  @override
  String get wasserzeichenLageUntenRechts => 'Unten rechts';

  @override
  String wasserzeichenGroesse(int prozent) {
    return 'Größe: $prozent % der Bildbreite';
  }

  @override
  String wasserzeichenDeckkraft(int prozent) {
    return 'Deckkraft: $prozent %';
  }

  @override
  String wasserzeichenRand(int prozent) {
    return 'Randabstand: $prozent % der Bildbreite';
  }

  @override
  String get wasserzeichenVorschau => 'Vorschau';

  @override
  String get wasserzeichenFehlt =>
      'Für das Wasserzeichen fehlt noch ein Text oder ein Logo.';

  @override
  String get exportVorgabeLoeschenTitel => 'Voreinstellung löschen?';

  @override
  String exportVorgabeLoeschenText(String name) {
    return '„$name\" wird entfernt. Bereits exportierte Dateien bleiben unberührt.';
  }

  @override
  String get exportEigeneVorgaben => 'Eigene Voreinstellungen';

  @override
  String get exportVorgabenVerwalten => 'Voreinstellungen verwalten …';

  @override
  String get werkzExportVorgabenTitel => 'Export-Voreinstellungen';

  @override
  String get werkzExportVorgabenText =>
      'Benannte Ausgabe-Vorgaben für den Export: Grösse, JPEG-Qualität, Dateibenennung und ob eine XMP-Beistelldatei mitgeschrieben wird.';

  @override
  String get exportVorgabeNameVergeben => 'Diesen Namen gibt es schon.';

  @override
  String get entwObjektivkorrekturKeinRaw =>
      'Kein RAW – die Kamera hat Verzeichnung und Vignettierung bereits korrigiert.';

  @override
  String get entwObjektivkorrekturVerfuegbar =>
      'Kamera und Objektiv sind bekannt: Verzeichnung und Vignettierung werden korrigiert.';

  @override
  String get entwObjektivkorrekturUnbekanntesObjektiv =>
      'Für diese Kamera gibt es kein Profil. Bei ProRAW-Aufnahmen ist das kein Mangel – die Korrektur steckt schon in der Datei.';

  @override
  String get entwObjektivkorrekturAusDerDatei =>
      'Die Kamera hat ihre Korrekturdaten in die Datei geschrieben: Die Verzeichnung wird danach korrigiert.';

  @override
  String get entwObjektivkorrekturNichtLesbar =>
      'Die RAW-Daten dieser Datei lassen sich nicht öffnen. Auch die übrigen Regler wirken deshalb nur auf die eingebettete Vorschau.';

  @override
  String get einstSuche => 'Suche nach Einstellungen';

  @override
  String get einstNichtsGefunden => 'Keine Einstellung passt zu dieser Suche.';

  @override
  String get einstBeschrErscheinungsbild => 'Hell, dunkel oder wie das System';

  @override
  String get einstBeschrSprache =>
      'Sprache der Oberfläche und der Schlagwörter';

  @override
  String get einstBeschrUeberwacht =>
      'Ordner, aus denen neue Fotos von selbst hereinkommen';

  @override
  String get einstBeschrUrheber =>
      'Wer die Fotos gemacht hat und wem die Rechte gehören – beim Import und im Export';

  @override
  String get einstBeschrBibliotheken =>
      'Zwischen mehreren Bibliotheken wechseln';

  @override
  String get einstBeschrSpeicherort =>
      'Wo die Bibliothek liegt und wie viel Platz sie braucht';

  @override
  String get einstBeschrModelle =>
      'Herunterladen und entfernen der lokalen Modelle; ob nach dem Import automatisch ausgewertet wird';

  @override
  String get einstBeschrHintergrund =>
      'Alle Auswertungen mit Anzahl noch offener Fotos';

  @override
  String get einstBeschrVokabular =>
      'Die Begriffe, nach denen Fotos beschlagwortet werden';

  @override
  String get einstAbschnittKarte => 'Karte';

  @override
  String get einstBeschrKarte => 'Kachelquelle der dunklen Karte';

  @override
  String get einstAbschnittKalender => 'Familienkalender';

  @override
  String get einstBeschrKalender =>
      'Termine geben Tagen, Reisen und Alben ihre Namen';

  @override
  String get einstKalenderText =>
      'Termine aus einem Kalender (ICS) benennen die Tage in der Zeitleiste, Reisevorschläge und Erinnerungen, schlagen Alben vor, und die Suche findet Fotos über den Termintitel. Es zählen nur Termine, an denen Fotos entstanden sind. Die Termine sieht nur dieses Konto.';

  @override
  String get einstKalenderKeiner => 'Noch kein Kalender eingerichtet.';

  @override
  String einstKalenderTermineMitFotos(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Termine mit Fotos',
      one: 'Ein Termin mit Fotos',
      zero: 'Noch kein Termin mit Fotos',
    );
    return '$_temp0';
  }

  @override
  String get einstKalenderDatei => 'ICS-Datei einlesen …';

  @override
  String get einstKalenderNurDatei =>
      'Ohne Server lässt sich eine ICS-Datei einlesen, die der Kalender exportiert hat. Abo-Adressen, die sich selbst aktualisieren, gibt es mit einem Photo-Vault-Server.';

  @override
  String get einstKalenderAboFeld => 'Abo-Adresse';

  @override
  String get einstKalenderAboFeldHinweis => 'https://… oder webcal://…';

  @override
  String get einstKalenderAboText =>
      'Die Adresse liegt verschlüsselt auf dem Server, wird nicht wieder angezeigt und alle sechs Stunden abgerufen. Wer sie kennt, kann den ganzen Kalender lesen – geben Sie sie nicht weiter.';

  @override
  String get einstKalenderAbonnieren => 'Abonnieren';

  @override
  String einstKalenderEintraege(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Einträge',
      one: '1 Eintrag',
    );
    return '$_temp0';
  }

  @override
  String einstKalenderAbgerufen(String wann) {
    return 'abgerufen $wann';
  }

  @override
  String get einstKalenderAbrufen => 'Jetzt abrufen';

  @override
  String get einstKalenderEntfernen => 'Kalender entfernen';

  @override
  String einstKalenderEntfernenFrage(String name) {
    return '„$name“ entfernen? Die Titel seiner Termine verschwinden überall.';
  }

  @override
  String einstKalenderHinzugefuegt(String name) {
    return 'Kalender „$name“ eingerichtet';
  }

  @override
  String get einstKalenderAusschlussFeld => 'Ausschlusswörter';

  @override
  String get einstKalenderAusschlussHinweis =>
      'Termine mit einem dieser Wörter im Titel bleiben unbeachtet, durch Komma getrennt – z. B. Zahnarzt, Müllabfuhr';

  @override
  String get einstKalenderAusschlussGespeichert =>
      'Ausschlusswörter gespeichert';

  @override
  String get einstKalenderAnPartner => 'Termine auch Partnern zeigen';

  @override
  String get einstKalenderAnPartnerText =>
      'Wer Ihre Bibliothek als Partner sieht, bekommt die Titel der Termine mit Fotos dazu – nicht die Kalender selbst.';

  @override
  String get kalenderFehlerKeinKalender => 'Das ist keine Kalenderdatei (ICS).';

  @override
  String get kalenderFehlerZuGross =>
      'Der Kalender ist zu groß (höchstens 4 MB).';

  @override
  String get kalenderFehlerZuViele => 'Mehr als 20 Kalender gehen nicht.';

  @override
  String get kalenderFehlerNurHttps =>
      'Nur Adressen mit https:// oder webcal:// gehen.';

  @override
  String get kalenderFehlerAdresse => 'Das ist keine Adresse.';

  @override
  String get kalenderFehlerAbruf => 'Der Kalender ließ sich nicht abrufen.';

  @override
  String get kalenderFehlerVerweigert =>
      'Der Kalenderdienst kennt die Adresse nicht oder verweigert den Zugriff.';

  @override
  String kalenderFehlerAllgemein(String kennung) {
    return 'Das ging nicht ($kennung).';
  }

  @override
  String get einstKartenNetzHinweis =>
      'Die Karte holt ihre Kacheln beim Anzeigen von OpenStreetMap, OpenTopoMap, Esri und – beim Gelände – von AWS Open Data. Deren Server erfahren dabei, welchen Ausschnitt du ansiehst, und damit ungefähr, wo deine Fotos entstanden sind. Ohne Karte verlässt nichts davon den Rechner: Land, Region und Stadt zu einem GPS-Ort schlägt die App im heruntergeladenen Ortsverzeichnis nach.';

  @override
  String get einstCartoText =>
      'Die dunkle Karte zeichnet von Haus aus umgefärbte OpenStreetMap-Kacheln – ohne Anmeldung und ohne Schlüssel. Wer den feineren CARTO-Schnitt möchte, trägt hier einen Schlüssel ein.';

  @override
  String get einstCartoAktiv => 'CARTO Dark Matter, bis Zoomstufe 20.';

  @override
  String get einstCartoOhne =>
      'Umgefärbte OpenStreetMap-Kacheln, bis Zoomstufe 19.';

  @override
  String get einstCartoFeld => 'CARTO-Schlüssel';

  @override
  String get einstCartoFeldHinweis => 'Leer lassen für OpenStreetMap';

  @override
  String get einstCartoQuelle =>
      'Kostenlos und ohne Konto unter carto.com/basemaps/apikey. CARTO stellt seine Rasterkacheln nach eigener Aussage ein – ohne Schlüssel bleibt die Karte davon unberührt.';

  @override
  String get einstCartoGespeichert => 'CARTO-Schlüssel gespeichert';

  @override
  String get einstCartoEntfernt =>
      'CARTO-Schlüssel entfernt – die Karte nutzt wieder OpenStreetMap';

  @override
  String get einstBeschrStandortdaten =>
      'Ortsnamen zu GPS-Koordinaten, offline';

  @override
  String get einstBeschrGesperrt => 'PIN, Verschlüsselung und was darin liegt';

  @override
  String get einstBeschrBackupSchluessel =>
      'Passphrase für verschlüsselte Sicherungen';

  @override
  String get einstBeschrBackupManuell => 'Eine Sicherung von Hand anstoßen';

  @override
  String get einstBeschrBackupAuto =>
      'Regelmäßig sichern, ohne daran zu denken';

  @override
  String get einstBeschrPapierkorb =>
      'Gelöschte Fotos ansehen, zurückholen, endgültig entfernen';

  @override
  String get einstBeschrGefahr =>
      'Schritte, die sich nicht rückgängig machen lassen';

  @override
  String get einstBeschrUeber => 'Version, Lizenzen und Aktualisierungen';

  @override
  String get allgRueckgaengig => 'Rückgängig';

  @override
  String get personenIgnoriertTab => 'Ignoriert';

  @override
  String tabMitZahl(String beschriftung, int anzahl) {
    return '$beschriftung ($anzahl)';
  }

  @override
  String get personenIgnorierenTooltip => 'Ausgewählte Gesichter ignorieren';

  @override
  String personenZugeordnetMeldung(int anzahl, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Gesichter „$name“ zugeordnet.',
      one: 'Ein Gesicht „$name“ zugeordnet.',
    );
    return '$_temp0';
  }

  @override
  String personenIgnoriertMeldung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Gesichter ignoriert.',
      one: 'Ein Gesicht ignoriert.',
    );
    return '$_temp0';
  }

  @override
  String get personenIgnoriertLeer =>
      'Keine ignorierten Gesichter. Was du unter „Unbenannte Gesichter“ beiseitelegst – Plakate, Spiegelungen, Statuen –, sammelt sich hier und lässt sich jederzeit zurückholen.';

  @override
  String get personenIgnoriertHinweis =>
      'Ignorierte Gesichter erscheinen nicht mehr im Raster und werden nicht mehr gruppiert. Doppelklick öffnet das ganze Foto.';

  @override
  String personenIgnoriertTeilHinweis(int gezeigt, int gesamt) {
    return '$gezeigt von $gesamt ignorierten Gesichtern. Doppelklick öffnet das ganze Foto.';
  }

  @override
  String personenZurueckholenKnopf(int anzahl) {
    return '$anzahl zurückholen';
  }

  @override
  String get clusterPhaseLaden => 'Gesichter werden geladen …';

  @override
  String get clusterPhaseVergleichen => 'Gesichter werden verglichen …';

  @override
  String get clusterPhaseVorschlaege => 'Vorschläge werden vorbereitet …';

  @override
  String get clusterOhneProzent => 'Läuft …';

  @override
  String clusterFehlgeschlagen(String fehler) {
    return 'Die automatische Gruppierung ist fehlgeschlagen: $fehler';
  }

  @override
  String get clusterIgnorierenTooltip => 'Ganze Gruppe ignorieren';

  @override
  String get gesichtIgnorieren => 'Ignorieren';

  @override
  String get gesichtIgnoriert => 'Ignoriert';

  @override
  String get gesichtZurueckgeholt => 'Gesicht wird wieder berücksichtigt.';

  @override
  String get gesichtAutomatisch => 'Automatisch zugeordnet';

  @override
  String get gesichtAutomatischBestaetigen =>
      'Automatisch zugeordnet – zum Bestätigen antippen';

  @override
  String get gesichtAutomatischBestaetigt => 'Zuordnung bestätigt.';

  @override
  String gesichtPosition(int nummer, int gesamt) {
    return '$nummer von $gesamt';
  }

  @override
  String get gesichtVoriges => 'Vorheriges Foto (Pfeil links)';

  @override
  String get gesichtNaechstes => 'Nächstes Foto (Pfeil rechts)';

  @override
  String get clusterUnerwartetBeendet =>
      'Die automatische Gruppierung wurde unerwartet beendet.';

  @override
  String get aufgAktiv => 'Aktiv';

  @override
  String aufgStufeKurz(int nummer, int gesamt) {
    return 'Stufe $nummer/$gesamt';
  }

  @override
  String get personenAlleIgnorieren => 'Alle unbenannten Gesichter ignorieren';

  @override
  String personenAlleIgnorierenHinweis(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Gesichter wandern nach „Ignoriert“',
      one: 'Ein Gesicht wandert nach „Ignoriert“',
      zero: 'Nichts mehr offen',
    );
    return '$_temp0';
  }

  @override
  String personenAlleIgnoriertMeldung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl Gesichter ignoriert. Unter „Ignoriert“ holst du einzelne zurück.',
      one: 'Ein Gesicht ignoriert. Unter „Ignoriert“ holst du einzelne zurück.',
      zero: 'Es war nichts zu ignorieren.',
    );
    return '$_temp0';
  }

  @override
  String get personenAlleErkennungenLoeschen =>
      'Alle unbenannten Erkennungen löschen';

  @override
  String get personenAlleErkennungenLoeschenHinweis =>
      'Gibt Platz frei, kommt beim nächsten Scan aber wieder';

  @override
  String get personenErkennungenLoeschenTitel =>
      'Erkennungen wirklich löschen?';

  @override
  String get personenErkennungenLoeschenText =>
      'Alle unbenannten Erkennungen werden samt ihrer Ausschnitte von der Platte gelöscht – auch die bereits ignorierten. Benannte Personen bleiben unberührt.\n\nDas ist nicht dauerhaft: Der nächste Gesichts-Scan findet dieselben Stellen wieder. Wenn du sie dauerhaft loswerden willst, nimm stattdessen „Alle unbenannten Gesichter ignorieren“ – das überlebt auch einen erneuten Scan.';

  @override
  String personenErkennungenGeloeschtMeldung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Erkennungen gelöscht.',
      one: 'Eine Erkennung gelöscht.',
      zero: 'Es gab keine Erkennungen zum Löschen.',
    );
    return '$_temp0';
  }

  @override
  String get gesichtZuordnungLoesen => 'Zuordnung lösen';

  @override
  String get gesichtNichtMehrIgnorieren => 'Nicht mehr ignorieren';

  @override
  String get gesichtFotoLoeschen => 'Foto löschen';

  @override
  String get zeitraumName => 'Name';

  @override
  String get zeitraumArt => 'Art';

  @override
  String get zeitraumZaehlt => 'Fotos werden gezählt …';

  @override
  String zeitraumFotos(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Fotos in diesem Zeitraum',
      one: '1 Foto in diesem Zeitraum',
      zero: 'Kein Foto in diesem Zeitraum',
    );
    return '$_temp0';
  }

  @override
  String get reisenSelbstAnlegen => 'Reise von Hand anlegen';

  @override
  String reisenSelbstAngelegt(String name) {
    return 'Reise „$name\" angelegt.';
  }

  @override
  String get aktivitaetenSelbstAnlegen => 'Aktivität von Hand anlegen';

  @override
  String aktivitaetenSelbstAngelegt(String name) {
    return 'Aktivität „$name\" angelegt.';
  }

  @override
  String get infoOrtSuchen => 'Ort suchen';

  @override
  String get infoOrtSuchenBeispiel => 'z. B. Goslar';

  @override
  String get infoOrtKeinVerzeichnis =>
      'Dafür fehlt das Ortsverzeichnis. Es lässt sich unter Einstellungen → Standortdaten laden.';

  @override
  String infoOrtNichtGefunden(String name) {
    return 'Kein Ort namens „$name\" im Verzeichnis.';
  }

  @override
  String infoOrtGesetzt(String ort) {
    return 'Ort auf $ort gesetzt.';
  }

  @override
  String infoOrtGesetztMehrdeutig(String ort, int weitere) {
    return 'Ort auf $ort gesetzt – es gibt $weitere weitere gleichen Namens.';
  }

  @override
  String get gesichtNichtMehrDurchsuchen =>
      'Nicht mehr nach Gesichtern durchsuchen';

  @override
  String get gesichtWiederDurchsuchen => 'Wieder nach Gesichtern durchsuchen';

  @override
  String get gesichtNichtMehrDurchsuchtHinweis =>
      'Dieses Foto wird beim erneuten Durchsuchen übersprungen. Erkannte Gesichter bleiben.';

  @override
  String get gesichtWiederDurchsuchtHinweis =>
      'Dieses Foto wird wieder mitdurchsucht.';

  @override
  String get gesichtInGesperrtemOrdner =>
      'Das Foto liegt jetzt im gesperrten Ordner.';

  @override
  String get gesichtFavoritGesetzt => 'Als Favorit gesetzt.';

  @override
  String get gesichtFavoritEntfernt => 'Favorit entfernt.';

  @override
  String get gesichtSperrenFehlgeschlagen =>
      'Das Foto konnte nicht in den gesperrten Ordner gelegt werden.';

  @override
  String get gesichtErkennungLoeschen => 'Erkennung löschen';

  @override
  String gesichtAlleUnbenanntenIgnorieren(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl unbenannte Gesichter ignorieren',
      one: 'Unbenanntes Gesicht ignorieren',
      zero: 'Keine unbenannten Gesichter',
    );
    return '$_temp0';
  }

  @override
  String gesichtAlleUnbenanntenLoeschen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl unbenannte Erkennungen löschen',
      one: 'Unbenannte Erkennung löschen',
      zero: 'Keine unbenannten Erkennungen',
    );
    return '$_temp0';
  }

  @override
  String gesichtUnbenannteLoeschenFrage(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          'Die $anzahl unbenannten Erkennungen auf diesem Foto löschen? Benannte Gesichter bleiben.',
      one:
          'Die unbenannte Erkennung auf diesem Foto löschen? Benannte Gesichter bleiben.',
    );
    return '$_temp0';
  }

  @override
  String get personWeitereFotosSuchen => 'Weitere Fotos suchen';

  @override
  String vorschlagTitel(String name) {
    return 'Vorschläge für $name';
  }

  @override
  String get vorschlagHinweis =>
      'Alles ist ausgewählt. Nimm heraus, was nicht stimmt – auch das lernt die Erkennung: Eine Ablehnung schiebt die Schwelle für diese Person nach oben.';

  @override
  String get vorschlagAlleWaehlen => 'Alle wählen';

  @override
  String get vorschlagKeineWaehlen => 'Keine wählen';

  @override
  String vorschlagUebernehmen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Gesichter zuordnen',
      one: 'Ein Gesicht zuordnen',
      zero: 'Nichts ausgewählt',
    );
    return '$_temp0';
  }

  @override
  String vorschlagUebernommenMeldung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos hinzugefügt.',
      one: 'Ein Foto hinzugefügt.',
      zero: 'Nichts übernommen – die Rückmeldung ist trotzdem gespeichert.',
    );
    return '$_temp0';
  }

  @override
  String get vorschlagKeineEmbeddings =>
      'Für diese Person gibt es noch keine Wiedererkennungs-Daten. Sie entstehen beim Gesichts-Scan, sobald das SFace-Modell installiert ist.';

  @override
  String get vorschlagKeineKandidaten =>
      'Es gibt keine unbenannten Gesichter, die vorgeschlagen werden könnten.';

  @override
  String vorschlagNichtsGefunden(String schwelle) {
    return 'Kein unbenanntes Gesicht liegt über der Schwelle $schwelle dieser Person.';
  }

  @override
  String get gesichtRahmenAusblenden => 'Rahmen ausblenden';

  @override
  String get gesichtRahmenEinblenden => 'Rahmen einblenden';

  @override
  String get entwKlarheit => 'Klarheit';

  @override
  String get entwVignettierung => 'Vignettierung';

  @override
  String get entwDunst => 'Dunst entfernen';

  @override
  String get entwStruktur => 'Struktur';

  @override
  String get entwKoernung => 'Körnung';

  @override
  String get entwFarbsaumViolett => 'Farbsaum Violett';

  @override
  String get entwFarbsaumGruen => 'Farbsaum Grün';

  @override
  String get entwObjektivVerzeichnung => 'Verzeichnung';

  @override
  String get entwObjektivRandabdunklung => 'Randabdunklung';

  @override
  String get entwObjektivRot => 'Farbquerfehler Rot';

  @override
  String get entwObjektivBlau => 'Farbquerfehler Blau';

  @override
  String get entwObjektivTeilVerzeichnung => 'Verzeichnung';

  @override
  String get entwObjektivTeilFarbquerfehler => 'Farbquerfehler';

  @override
  String get entwObjektivTeilRandabdunklung => 'Randabdunklung';

  @override
  String get entwObjektivHandHinweis =>
      'Die Regler darunter korrigieren von Hand – zusätzlich zum Profil oder ohne eines.';

  @override
  String entwObjektivprofilGefunden(
    String objektiv,
    String kamera,
    String teile,
  ) {
    return 'Profil aus Lensfun: $objektiv an $kamera. Korrigiert: $teile.';
  }

  @override
  String get entwObjektivprofilOhneVerzeichnung =>
      'Die Verzeichnung korrigieren die Daten der Kamera, Farbquerfehler und Randabdunklung das Profil.';

  @override
  String get entwObjektivprofilKeineDatenbank =>
      'Kein Objektivprofil: Die Objektivprofile (Lensfun) sind nicht geladen – unter Einstellungen → KI-Modelle.';

  @override
  String get entwObjektivprofilKeineAngaben =>
      'Kein Objektivprofil: Die Datei nennt die Kamera nicht.';

  @override
  String entwObjektivprofilKameraUnbekannt(String kamera) {
    return 'Kein Objektivprofil: Lensfun kennt die Kamera $kamera nicht.';
  }

  @override
  String entwObjektivprofilObjektivUnbekannt(String objektiv) {
    return 'Kein Objektivprofil: Lensfun kennt das Objektiv $objektiv an dieser Kamera nicht.';
  }

  @override
  String get entwObjektivprofilOhneObjektivname =>
      'Kein Objektivprofil: Die Datei nennt das Objektiv nicht.';

  @override
  String get entwObjektivprofilKeineBrennweite =>
      'Kein Objektivprofil: Die Datei nennt die Brennweite nicht.';

  @override
  String get entwLutKeine => 'Keine Farbtabelle';

  @override
  String get entwLutWaehlen => 'Farbtabelle wählen (.cube)';

  @override
  String get entwLutEntfernen => 'Farbtabelle entfernen';

  @override
  String get entwLutStaerke => 'Stärke';

  @override
  String entwLutFehlt(String name) {
    return 'Die Farbtabelle „$name“ fehlt auf diesem Rechner oder lässt sich nicht lesen. Das Bild erscheint ohne sie, sie bleibt aber eingetragen.';
  }

  @override
  String entwLutFehltSpeichern(String name) {
    return 'Die Farbtabelle „$name“ fehlt auf diesem Rechner. Ohne sie verlöre das Bild seinen Look – entferne sie, wenn du ohne sie speichern willst.';
  }

  @override
  String get entwLutNichtAbgelegt =>
      'Der Server hat die Farbtabelle nicht angenommen – sie ist nicht gespeichert.';

  @override
  String entwLutNichtLesbar(String fehler) {
    return 'Die Datei lässt sich nicht lesen: $fehler';
  }

  @override
  String get entwLutEindimensional =>
      'Das ist eine eindimensionale Tabelle – sie beschreibt eine Kurve, keinen Farbraum. Dafür gibt es hier die Tonwertkurve.';

  @override
  String get entwLutOhneGroesse => 'In der Datei fehlt die Angabe LUT_3D_SIZE.';

  @override
  String entwLutGroesse(int zeile) {
    return 'Die Kantenlänge in Zeile $zeile liegt außerhalb des Erlaubten (2 bis 256).';
  }

  @override
  String get entwLutZeilenzahl =>
      'Die Datei enthält nicht so viele Werte, wie ihre Kantenlänge verlangt.';

  @override
  String entwLutZeile(int zeile) {
    return 'Zeile $zeile lässt sich nicht lesen.';
  }

  @override
  String get histogrammWaveform => 'Waveform';

  @override
  String get histogrammParade => 'Parade';

  @override
  String get entwFormRechteck => 'Rechteck';

  @override
  String get entwFormFarbe => 'Farbe';

  @override
  String get entwRechteckHinweis =>
      'Ziehe ein Rechteck auf. Drehung und weiche Kante stellst du darunter ein.';

  @override
  String get entwFarbauswahlHinweis =>
      'Tippe auf eine Farbe im Bild. Ausgewählt wird alles, was ihr ähnlich genug ist – auch heller oder dunkler, denn Farbe zählt mehr als Helligkeit.';

  @override
  String entwFarbeAufgenommen(int rot, int gruen, int blau) {
    return 'R $rot · G $gruen · B $blau';
  }

  @override
  String get entwToleranz => 'Toleranz';

  @override
  String get vergleichTitel => 'Zwei Fotos vergleichen';

  @override
  String get vergleichNebeneinander => 'Nebeneinander';

  @override
  String get vergleichUebereinander => 'Übereinander';

  @override
  String get vergleichKoppeln => 'Ansichten koppeln';

  @override
  String get vergleichEntkoppeln => 'Ansichten entkoppeln';

  @override
  String get vergleichZuruecksetzen => 'Zoom zurücksetzen';

  @override
  String get auswVergleichen => 'Die zwei ausgewählten Fotos vergleichen';

  @override
  String get auswVariantenBilden => 'Auswahl als Varianten stapeln';

  @override
  String get variantenDialogTitel => 'Hauptversion wählen';

  @override
  String get variantenDialogText =>
      'Die Hauptversion bleibt in Übersichten sichtbar. Alle ausgewählten Fassungen bleiben vollständig erhalten.';

  @override
  String get variantenSchonGestapelt =>
      'Mindestens eine Aufnahme gehört bereits zu einem Stapel. Löse diesen zuerst auf.';

  @override
  String variantenGebildet(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fassungen als Varianten gestapelt',
      two: '2 Fassungen als Varianten gestapelt',
    );
    return '$_temp0';
  }

  @override
  String get listeOhneKamera => 'Ohne Kameraangabe';

  @override
  String get zeitleisteGroesser => 'Grössere Kacheln';

  @override
  String get zeitleisteKleiner => 'Kleinere Kacheln – mehr Monate auf einmal';

  @override
  String get zeitleisteFormReihen =>
      'Bündige Reihen – jedes Foto in seinem Format';

  @override
  String get zeitleisteFormQuadrate => 'Quadratisches Raster';

  @override
  String get listeSpalten => 'Spalten';

  @override
  String get listeSpalteDateiname => 'Dateiname';

  @override
  String get listeSpalteDatum => 'Aufgenommen';

  @override
  String get listeSpalteKamera => 'Kamera';

  @override
  String get listeSpalteObjektiv => 'Objektiv';

  @override
  String get listeSpalteBelichtung => 'Belichtung';

  @override
  String get listeSpalteBewertung => 'Bewertung';

  @override
  String get listeSpalteFarbe => 'Farbe';

  @override
  String get listeSpalteMasse => 'Masse';

  @override
  String get listeSpalteGroesse => 'Dateigrösse';

  @override
  String get listeSpalteArt => 'Art';

  @override
  String get listeSpalteOrt => 'Ort';

  @override
  String get listeSpalteBreiteAendern => 'Breite ändern';

  @override
  String get ansichtRaster => 'Raster';

  @override
  String get ansichtListe => 'Liste';

  @override
  String get gruppeMonat => 'Nach Monat';

  @override
  String get gruppeTag => 'Nach Tag';

  @override
  String get zeitleisteNachTagen =>
      'Nach Tagen gliedern – kleine Tage nebeneinander';

  @override
  String get zeitleisteNachMonaten => 'Nur nach Monaten gliedern';

  @override
  String get zeitleisteOhneEmpfangene =>
      'Empfangenes ausblenden – Bildschirmfotos, Bilder aus Messengern und Fotos ohne Kameradaten';

  @override
  String get zeitleisteMitEmpfangenen => 'Empfangenes wieder zeigen';

  @override
  String get zeitleisteEmpfangeneFuerSprung =>
      'Empfangenes wird wieder gezeigt, damit das Foto zu sehen ist.';

  @override
  String get tagHeute => 'Heute';

  @override
  String get tagGestern => 'Gestern';

  @override
  String get gruppeKamera => 'Nach Kamera';

  @override
  String get gruppeKeine => 'Ohne Gliederung';

  @override
  String get sortReihenfolge => 'Reihenfolge';

  @override
  String get sortAufnahmeNeu => 'Aufnahmedatum, neueste zuerst';

  @override
  String get sortAufnahmeAlt => 'Aufnahmedatum, älteste zuerst';

  @override
  String get sortImportNeu => 'Zuletzt hinzugefügt';

  @override
  String get sortName => 'Dateiname, A–Z';

  @override
  String get sortBewertung => 'Bewertung, beste zuerst';

  @override
  String get sortGroesse => 'Dateigrösse, grösste zuerst';

  @override
  String get sortFundreihenfolge => 'Fundreihenfolge';

  @override
  String get bearbGeradeziehen => 'Geradeziehen';

  @override
  String get bearbPerspektive => 'Perspektive';

  @override
  String get bearbPerspektiveAnwenden => 'Entzerren';

  @override
  String get modellLamaTitel => 'Objektentfernung (LaMa)';

  @override
  String get modellLamaText =>
      'Füllt eine markierte Stelle aus der Umgebung neu auf – für Staubflecken, Passanten oder den Mülleimer am Bildrand. Mit 208 MB das grösste Modell hier; ein Durchgang dauert rund eine Sekunde.';

  @override
  String get modellLamaLizenz =>
      'Apache 2.0 (Samsung Research), ONNX-Export von Carve';

  @override
  String get bearbRetusche => 'Objekt entfernen';

  @override
  String get aufgLamaModell => 'das LaMa-Modell';

  @override
  String get bearbRetuscheNichtsMarkiert =>
      'Nichts markiert – male über das, was verschwinden soll.';

  @override
  String get bearbRetuscheAnwenden => 'Entfernen';

  @override
  String get bearbRetuscheZurueck => 'Letzten Strich zurücknehmen';

  @override
  String get bearbPinselbreite => 'Pinselbreite';

  @override
  String bearbRetuscheFehler(String fehler) {
    return 'Das Entfernen ist fehlgeschlagen: $fehler';
  }

  @override
  String get stammbaumTitel => 'Stammbaum';

  @override
  String stammbaumTitelVon(String name) {
    return 'Stammbaum: $name';
  }

  @override
  String get stammbaumElternteilHinzufuegen => 'Elternteil hinzufügen';

  @override
  String get stammbaumPartnerHinzufuegen => 'Partner hinzufügen';

  @override
  String get stammbaumKindHinzufuegen => 'Kind hinzufügen';

  @override
  String get stammbaumInDieMitte => 'In die Mitte rücken';

  @override
  String get stammbaumLebensdaten => 'Lebensdaten …';

  @override
  String get stammbaumFotosZeigen => 'Fotos dieser Person';

  @override
  String get stammbaumVerbindungEntfernen => 'Verbindung entfernen';

  @override
  String stammbaumVerbindungEntfernenFrage(String eine, String andere) {
    return 'Die Verwandtschaft zwischen $eine und $andere wird gelöst. Beide Personen und ihre Fotos bleiben erhalten.';
  }

  @override
  String get stammbaumFehlerSelbst =>
      'Eine Person kann nicht mit sich selbst verwandt sein.';

  @override
  String get stammbaumFehlerKreis =>
      'Das ginge im Kreis: Die Person steht bereits weiter unten im selben Zweig.';

  @override
  String get stammbaumFehlerVorhanden =>
      'Diese Verwandtschaft ist schon eingetragen.';

  @override
  String stammbaumZuVieleHaushalte(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl weitere Haushalte passen nicht ins Bild.',
      one: 'Ein weiterer Haushalt passt nicht ins Bild.',
    );
    return '$_temp0';
  }

  @override
  String get stammbaumLeer =>
      'Für diese Person ist noch keine Verwandtschaft eingetragen. Oben rechts lassen sich Eltern, Partner und Kinder hinzufügen – entweder aus den bereits benannten Personen oder als neuer Name, auch ohne ein einziges Foto.';

  @override
  String get stammbaumPersonFehlt => 'Diese Person gibt es nicht mehr.';

  @override
  String get stammbaumGeboren => 'Geboren';

  @override
  String get stammbaumGestorben => 'Gestorben';

  @override
  String get stammbaumUnbekannt => 'unbekannt';

  @override
  String get stammbaumNurJahrHinweis =>
      'Ist nur das Jahr bekannt, wähle einen beliebigen Tag darin – angezeigt wird ohnehin nur die Jahreszahl.';

  @override
  String get gradSelbst => 'diese Person';

  @override
  String gradEltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Mutter',
      'm': 'Vater',
      'other': 'Elternteil',
    });
    return '$_temp0';
  }

  @override
  String gradGrosseltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Großmutter',
      'm': 'Großvater',
      'other': 'Großelternteil',
    });
    return '$_temp0';
  }

  @override
  String gradUrgrosseltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Urgroßmutter',
      'm': 'Urgroßvater',
      'other': 'Urgroßelternteil',
    });
    return '$_temp0';
  }

  @override
  String gradUrurgrosseltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Ururgroßmutter',
      'm': 'Ururgroßvater',
      'other': 'Ururgroßelternteil',
    });
    return '$_temp0';
  }

  @override
  String gradVorfahreN(int stufe) {
    return 'Vorfahre der $stufe. Generation';
  }

  @override
  String gradKind(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Tochter',
      'm': 'Sohn',
      'other': 'Kind',
    });
    return '$_temp0';
  }

  @override
  String gradEnkel(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Enkelin',
      'm': 'Enkel',
      'other': 'Enkelkind',
    });
    return '$_temp0';
  }

  @override
  String gradUrenkel(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Urenkelin',
      'm': 'Urenkel',
      'other': 'Urenkelkind',
    });
    return '$_temp0';
  }

  @override
  String gradUrurenkel(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Ururenkelin',
      'm': 'Ururenkel',
      'other': 'Ururenkelkind',
    });
    return '$_temp0';
  }

  @override
  String gradNachkommeN(int stufe) {
    return 'Nachkomme der $stufe. Generation';
  }

  @override
  String gradGeschwister(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Schwester',
      'm': 'Bruder',
      'other': 'Geschwister',
    });
    return '$_temp0';
  }

  @override
  String gradHalbgeschwister(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Halbschwester',
      'm': 'Halbbruder',
      'other': 'Halbgeschwister',
    });
    return '$_temp0';
  }

  @override
  String gradNeffeNichte(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Nichte',
      'm': 'Neffe',
      'other': 'Geschwisterkind',
    });
    return '$_temp0';
  }

  @override
  String gradGrossneffeNichte(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Großnichte',
      'm': 'Großneffe',
      'other': 'Großgeschwisterkind',
    });
    return '$_temp0';
  }

  @override
  String gradGeschwisterNachkommeN(int stufe) {
    return 'Nachkomme eines Geschwisters, $stufe Stufen entfernt';
  }

  @override
  String gradOnkelTante(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Tante',
      'm': 'Onkel',
      'other': 'Elterngeschwister',
    });
    return '$_temp0';
  }

  @override
  String gradGrossonkelTante(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Großtante',
      'm': 'Großonkel',
      'other': 'Großelterngeschwister',
    });
    return '$_temp0';
  }

  @override
  String gradVorfahrengeschwisterN(int stufe) {
    return 'Geschwister eines Vorfahren der $stufe. Generation';
  }

  @override
  String gradCousin(String geschlecht, int stufe) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Cousine',
      'm': 'Cousin',
      'other': 'Cousin/Cousine',
    });
    return '$_temp0 $stufe. Grades';
  }

  @override
  String gradEntfernt(int stufe, String bezeichnung) {
    return '$bezeichnung, $stufe-fach entfernt';
  }

  @override
  String gradPartner(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Partnerin',
      'm': 'Partner',
      'other': 'Partner',
    });
    return '$_temp0';
  }

  @override
  String gradSchwager(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Schwägerin',
      'm': 'Schwager',
      'other': 'Schwager/Schwägerin',
    });
    return '$_temp0';
  }

  @override
  String gradSchwiegereltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Schwiegermutter',
      'm': 'Schwiegervater',
      'other': 'Schwiegerelternteil',
    });
    return '$_temp0';
  }

  @override
  String gradSchwiegerkind(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Schwiegertochter',
      'm': 'Schwiegersohn',
      'other': 'Schwiegerkind',
    });
    return '$_temp0';
  }

  @override
  String gradStiefeltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Stiefmutter',
      'm': 'Stiefvater',
      'other': 'Stiefelternteil',
    });
    return '$_temp0';
  }

  @override
  String gradStiefkind(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Stieftochter',
      'm': 'Stiefsohn',
      'other': 'Stiefkind',
    });
    return '$_temp0';
  }

  @override
  String gradStiefgeschwister(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Stiefschwester',
      'm': 'Stiefbruder',
      'other': 'Stiefgeschwister',
    });
    return '$_temp0';
  }

  @override
  String get gradAngeheiratet => 'angeheiratet';

  @override
  String gradUeberWeg(String schritt, String bezug, String name) {
    return '$schritt von $bezug $name';
  }

  @override
  String get gradKeine => 'nicht verwandt';

  @override
  String get navStammbaum => 'Stammbaum';

  @override
  String get stammbaumAndereWaehlen => 'Andere Person in die Mitte';

  @override
  String get stammbaumAnsichtBaum => 'Baum';

  @override
  String get stammbaumAnsichtListe => 'Verwandte';

  @override
  String stammbaumListeKopf(String name, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl Personen sind mit $name verwandt – von den nächsten zu den entferntesten.',
      one: 'Eine Person ist mit $name verwandt.',
    );
    return '$_temp0';
  }

  @override
  String get stammbaumKeinePersonen =>
      'Es sind noch keine Personen angelegt. Benenne im Tab „Personen\" ein paar Gesichter, oder lege hier über „Andere Person in die Mitte\" jemanden von Hand an.';

  @override
  String get stammbaumGeschlecht => 'Geschlecht';

  @override
  String get stammbaumGeschlechtWeiblich => 'weiblich';

  @override
  String get stammbaumGeschlechtMaennlich => 'männlich';

  @override
  String get stammbaumGeschlechtDivers => 'divers';

  @override
  String get stammbaumGeschlechtOffen => 'keine Angabe';

  @override
  String get stammbaumGeschlechtHinweis =>
      'Wird nur für die Verwandtschaftsbezeichnungen gebraucht – ohne Angabe steht dort „Geschwister\" statt „Schwester\".';

  @override
  String get stammbaumAngaben => 'Angaben zur Person';

  @override
  String get stammbaumAnsichtFaecher => 'Fächer';

  @override
  String get stammbaumAnsichtNachfahren => 'Nachfahren';

  @override
  String get stammbaumKeineVorfahren =>
      'Für diese Person sind noch keine Vorfahren eingetragen. Der Fächer zeigt Eltern, Großeltern und Urgroßeltern – füge oben rechts einen Elternteil hinzu, und er füllt sich von innen nach außen.';

  @override
  String get stammbaumKeineNachfahren =>
      'Für diese Person sind noch keine Kinder eingetragen. Die Gliederung zeigt alle Nachkommen, eingerückt nach Generation.';

  @override
  String get stammbaumFamilienfotos => 'Fotos der Familie';

  @override
  String stammbaumFamilienfotosVon(String name) {
    return 'Fotos der Familie von $name';
  }

  @override
  String get stammbaumGedcomImport => 'GEDCOM einlesen …';

  @override
  String get gedcomImportTitel => 'In der Datei steht';

  @override
  String gedcomImportGefunden(int personen, int kanten, int ereignisse) {
    return '$personen Personen, $kanten Verwandtschaften und $ereignisse Ereignisse.';
  }

  @override
  String get gedcomImportNeuHinweis =>
      'Alle werden neu angelegt. Nichts Bestehendes wird verändert oder zusammengeführt.';

  @override
  String get gedcomImportUebernehmen => 'Einlesen';

  @override
  String gedcomImportFertig(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Personen eingelesen.',
      one: 'Eine Person eingelesen.',
    );
    return '$_temp0';
  }

  @override
  String get gedcomFehlerTitel => 'Datei nicht lesbar';

  @override
  String get gedcomFehlerKeinKopf =>
      'Die Datei beginnt nicht mit einem GEDCOM-Kopf. Vermutlich ist es keine GEDCOM-Datei.';

  @override
  String gedcomFehlerKodierung(String kodierung) {
    return 'Die Datei ist in $kodierung geschrieben. Diese Kodierung lässt sich nicht sicher entziffern, und halb entzifferte Namen wären schlimmer als ein ehrliches Nein. Bitte im Herkunftsprogramm noch einmal als UTF-8 ausgeben.';
  }

  @override
  String get gedcomFehlerKeinePersonen =>
      'In der Datei steht keine einzige Person.';

  @override
  String get gedcomBerichtTitel => 'Was beim Einlesen auffiel';

  @override
  String get gedcomBerichtSauber => 'Nichts zu beanstanden.';

  @override
  String gedcomBerichtDoppelte(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Personen könnte es schon geben.',
      one: 'Eine Person könnte es schon geben.',
    );
    return '$_temp0';
  }

  @override
  String get gedcomBerichtDoppelteHinweis =>
      'Zusammengeführt wurde nichts. Wer wirklich dieselbe Person ist, entscheidest du im Personen-Bildschirm.';

  @override
  String gedcomBerichtUngenaueDaten(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl Daten waren nur ungefähr angegeben und blieben deshalb leer.',
      one: 'Ein Datum war nur ungefähr angegeben und blieb deshalb leer.',
    );
    return '$_temp0';
  }

  @override
  String gedcomBerichtUebersprungen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Einträge gehören zu etwas, das diese App nicht führt.',
      one: 'Ein Eintrag gehört zu etwas, das diese App nicht führt.',
    );
    return '$_temp0';
  }

  @override
  String gedcomBerichtKreise(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl Verwandtschaften hätten einen Kreis geschlossen und blieben weg.',
      one: 'Eine Verwandtschaft hätte einen Kreis geschlossen und blieb weg.',
    );
    return '$_temp0';
  }

  @override
  String gedcomBerichtOhneNamen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Personen standen ohne Namen in der Datei.',
      one: 'Eine Person stand ohne Namen in der Datei.',
    );
    return '$_temp0';
  }

  @override
  String get gedcomOrtGeburt => 'Geburtsort';

  @override
  String get gedcomOrtTod => 'Sterbeort';

  @override
  String get gedcomOrtTaufe => 'Taufe';

  @override
  String get gedcomOrtBestattung => 'Bestattung';

  @override
  String get gedcomOhneNamen => 'Ohne Namen';

  @override
  String get stammbaumZeitleisteOhneDaten =>
      'Auf der Zeitleiste steht noch nichts: Bei keiner Person dieser Familie ist ein Datum eingetragen.';

  @override
  String get stammbaumAnsichtZeitleiste => 'Zeitleiste';

  @override
  String get zeitleisteOhneDatum => 'kein Datum bekannt';

  @override
  String zeitleisteEreignisse(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Ereignisse',
      one: 'ein Ereignis',
    );
    return '$_temp0';
  }

  @override
  String get stammbaumFamilienstatistik => 'Familienstatistik';

  @override
  String get famstatAufFotos => 'Auf den Fotos';

  @override
  String get famstatAusLebensdaten => 'Aus den Lebensdaten';

  @override
  String get famstatAufnahmenGesamt => 'Aufnahmen';

  @override
  String get famstatImBild => 'Im Bild';

  @override
  String get famstatZeitraum => 'Zeitraum';

  @override
  String famstatOhneBild(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Personen sind auf keinem Bild',
      one: 'Eine Person ist auf keinem Bild',
    );
    return '$_temp0';
  }

  @override
  String get famstatAufnahmenJeJahr => 'Aufnahmen je Jahr';

  @override
  String get famstatOftZusammen => 'Oft zusammen im Bild';

  @override
  String famstatVonBis(String von, String bis) {
    return '$von bis $bis';
  }

  @override
  String famstatAlterVonBis(int von, int bis) {
    return '$von bis $bis Jahre alt';
  }

  @override
  String famstatInJahren(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'in $anzahl Jahren',
      one: 'in einem Jahr',
    );
    return '$_temp0';
  }

  @override
  String get famstatFehlendeLebensdaten =>
      'Sterbealter, Heiratsalter und Alter je Generation stehen erst da, wenn Sterbe- und Hochzeitsdaten eingetragen sind. Photo Vault schätzt sie nicht.';

  @override
  String get famstatKeineFotos =>
      'Von dieser Familie ist noch niemand auf einem Foto erkannt worden.';

  @override
  String get famstatLeer => 'Zu dieser Familie ist niemand eingetragen.';

  @override
  String get famstatPersonen => 'Personen';

  @override
  String get famstatLebensalter => 'Lebensalter';

  @override
  String get famstatHeiratsalter => 'Heiratsalter';

  @override
  String get famstatHaeufigsterName => 'Häufigster Nachname';

  @override
  String famstatJahre(String jahre) {
    return '$jahre Jahre';
  }

  @override
  String famstatSpanne(int von, int bis) {
    return '$von bis $bis Jahre';
  }

  @override
  String get famstatOhneWert => 'keine Angabe';

  @override
  String famstatEingerechnet(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Personen eingerechnet',
      one: 'eine Person eingerechnet',
    );
    return '$_temp0';
  }

  @override
  String famstatOhneSterbedatum(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Personen ohne Sterbedatum sind nicht eingerechnet.',
      one: 'Eine Person ohne Sterbedatum ist nicht eingerechnet.',
    );
    return '$_temp0';
  }

  @override
  String get famstatWarumOhneSterbedatum =>
      'Wer noch lebt, hat kein Sterbedatum. Als „null Jahre“ mitgezählt käme ein Durchschnitt heraus, der plausibel aussieht und grob falsch ist.';

  @override
  String famstatOhneGeburtsdatum(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          'Bei $anzahl Hochzeiten fehlt das Geburtsdatum; sie sind nicht eingerechnet.',
      one:
          'Bei einer Hochzeit fehlt das Geburtsdatum; sie ist nicht eingerechnet.',
    );
    return '$_temp0';
  }

  @override
  String get famstatAlterJeGeneration => 'Lebensalter über die Generationen';

  @override
  String famstatGeneration(int nummer) {
    return '$nummer. Generation';
  }

  @override
  String famstatGenerationKurz(int nummer) {
    return '$nummer.';
  }

  @override
  String get famstatGenerationHinweis =>
      'Die erste ist die älteste, die in dieser Familie vorkommt. Generationen, aus denen niemand verstorben ist, fehlen.';

  @override
  String get famstatKinderzahl => 'Kinder je Person';

  @override
  String get famstatKinderHinweis =>
      'Eine Verteilung, kein Durchschnitt: Die jüngste Generation steht bei null, weil sie ihre Kinder noch vor sich hat. Gezählt werden nur Kinder, die in dieser Familie auch stehen.';

  @override
  String famstatKinderAchse(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Kinder',
      one: 'ein Kind',
      zero: 'ohne Kinder',
    );
    return '$_temp0';
  }

  @override
  String get famstatNachnamen => 'Nachnamen';

  @override
  String get famstatVornamen => 'Vornamen';

  @override
  String famstatDiagrammGenerationen(String inhalt) {
    return 'Lebensalter über die Generationen: $inhalt';
  }

  @override
  String famstatDiagrammKinder(String inhalt) {
    return 'Kinder je Person: $inhalt';
  }

  @override
  String get erkundenReisen => 'Reisen';

  @override
  String get erkundenAktivitaeten => 'Aktivitäten';

  @override
  String get gelaendeKarte => 'Karte auf der Landschaft';

  @override
  String get kalenderGanzesJahr => 'Ganzes Jahr';

  @override
  String get einstSchwebeVorschauTitel => 'Videos beim Schweben abspielen';

  @override
  String get einstSchwebeVorschauText =>
      'Bleibt die Maus einen Augenblick über einem Video oder einem Live Photo stehen, läuft es in der Kachel an – ohne Ton und in Dauerschleife, bis der Zeiger weiterwandert. Es läuft immer nur eines. Gesperrte Aufnahmen bleiben still: Sie abzuspielen hiesse, sie nebenbei zu entschlüsseln. Ausgeschaltet bleiben die Kacheln Standbilder.';

  @override
  String get gelaendeStimmung => 'Tageszeit';

  @override
  String get einstKarteScharfTitel => 'Karte in doppelter Auflösung';

  @override
  String get einstKarteScharfText =>
      'Auf einem Bildschirm mit doppelter Punktdichte holt die Karte vier Kacheln der nächsttieferen Stufe und setzt sie an die Stelle einer: viermal so viele Bildpunkte, Hausnummern und Ladennamen werden lesbar. Der Preis sind rund zweieinhalbmal so viele Kacheln je Bildschirm – auf einer langsameren Maschine ruckelt das Zoomen dadurch spürbar. Ausgeschaltet zeichnet die Karte wie zuvor.';

  @override
  String get routeVergroessern => 'Karte vergrössern';

  @override
  String get routeVerkleinern => 'Karte verkleinern';

  @override
  String get reisenTitel => 'Reisen';

  @override
  String get reisenLeer =>
      'Noch keine Reise. Photo Vault trägt sie nicht ein, sondern erkennt sie: Sobald genug verortete Aufnahmen aus der Ferne beisammen sind, erscheint hier ein Vorschlag zum Bestätigen.';

  @override
  String get reisenSuchtNoch => 'Sucht nach Reisen …';

  @override
  String get reisenVorschlaege => 'Vorschläge';

  @override
  String get reisenBestaetigte => 'Deine Reisen';

  @override
  String get reisenIstEineReise => 'War eine Reise';

  @override
  String get reisenKeineReise => 'Keine Reise';

  @override
  String get reisenBenennen => 'Reise benennen';

  @override
  String get reisenName => 'Name';

  @override
  String get reisenNotiz => 'Notiz';

  @override
  String get reisenTagesnotiz => 'Notiz zu diesem Tag';

  @override
  String reisenTagesnotizTitel(String datum) {
    return '$datum';
  }

  @override
  String get reisenTagesnotizSchreiben => 'Notiz zu diesem Tag schreiben';

  @override
  String get reisenTagesnotizAendern => 'Notiz zu diesem Tag ändern';

  @override
  String get reisenUmbenennen => 'Umbenennen';

  @override
  String get reisenLoeschen => 'Reise entfernen';

  @override
  String reisenLoeschenFrage(String name) {
    return '„$name“ entfernen? Die Aufnahmen bleiben, wo sie sind.';
  }

  @override
  String get reisenOhneOrt => 'Unbekannte Gegend';

  @override
  String reisenSpanne(String von, String bis) {
    return '$von bis $bis';
  }

  @override
  String reisenNaechte(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Nächte',
      one: 'eine Nacht',
    );
    return '$_temp0';
  }

  @override
  String reisenAnzahl(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Reisen',
      one: 'eine Reise',
      zero: 'keine Reise',
    );
    return '$_temp0';
  }

  @override
  String ortsbezugOrte(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Orte',
      one: 'ein Ort',
    );
    return '$_temp0';
  }

  @override
  String ortsbezugWeitere(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl weitere Orte',
      one: 'ein weiterer Ort',
    );
    return '$_temp0';
  }

  @override
  String aktivitaetenAnzahl(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aktivitäten',
      one: 'eine Aktivität',
      zero: 'keine Aktivität',
    );
    return '$_temp0';
  }

  @override
  String aktivitaetenMitReise(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl mit Reise',
      one: 'eine mit Reise',
    );
    return '$_temp0';
  }

  @override
  String aktivitaetenOhneReiseZahl(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl einzelne',
      one: 'eine einzelne',
    );
    return '$_temp0';
  }

  @override
  String reisenAufnahmen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen',
      one: 'eine Aufnahme',
    );
    return '$_temp0';
  }

  @override
  String get reisenOrte => 'Besuchte Orte';

  @override
  String get reisenAktualisieren => 'Erneut suchen';

  @override
  String get reisenRoute => 'Route';

  @override
  String get reisenKeineRoute =>
      'Ohne verortete Aufnahme gibt es keine Strecke.';

  @override
  String get reisenAlsTitelbild => 'Als Titelbild';

  @override
  String get reisenTitelbildGesetzt => 'Titelbild gesetzt.';

  @override
  String reisenTag(String datum) {
    return '$datum';
  }

  @override
  String fortschrittLaender(int besucht, int gesamt) {
    return '$besucht von $gesamt Ländern';
  }

  @override
  String fortschrittRegionen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Regionen',
      one: 'eine Region',
    );
    return '$_temp0';
  }

  @override
  String fortschrittOrte(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Orte',
      one: 'ein Ort',
    );
    return '$_temp0';
  }

  @override
  String get fortschrittOhneGeodaten =>
      'Ohne den GeoNames-Datensatz lässt sich keine Aufnahme einem Land zuordnen. Er wird unter „Werkzeuge“ geladen.';

  @override
  String fortschrittHinweis(int gesamt) {
    return 'Gezählt wird gegen die $gesamt Länder und Gebiete des GeoNames-Datensatzes – Überseegebiete eingeschlossen, nicht nur die 195 souveränen Staaten. Eine eigene, gepflegte Liste wäre eine zweite Wahrheit neben der, nach der die Fotos tatsächlich eingeordnet werden.';
  }

  @override
  String get weltkarteTitel => 'Weltkarte';

  @override
  String get weltkarteEbenen => 'Ebenen';

  @override
  String get weltkarteLaender => 'Länder';

  @override
  String get weltkarteRegionen => 'Regionen';

  @override
  String get weltkarteOrte => 'Orte';

  @override
  String get weltkarteKeinOrt =>
      'An dieser Stelle kennt der Datensatz keinen Ort.';

  @override
  String weltkarteMarkeGesetzt(String name) {
    return '„$name“ ist markiert.';
  }

  @override
  String get weltkarteOeffnen => 'Weltkarte';

  @override
  String get laenderTitel => 'Länderliste';

  @override
  String laenderKopf(int gesamt, int besucht, int teilweise) {
    return '$gesamt Länder · $besucht besucht · $teilweise teilweise';
  }

  @override
  String get laenderSuchen => 'Land oder Hauptstadt suchen';

  @override
  String get laenderFilter => 'Filtern nach';

  @override
  String get laenderAlle => 'Alle';

  @override
  String get laenderLegende => 'Legende';

  @override
  String get laenderAusFotos => 'Durch Fotos belegt';

  @override
  String get laenderNurVonHand => 'Von Hand ausgewählt';

  @override
  String get laenderVollstaendig => 'Vollständig';

  @override
  String get laenderTeilweise => 'Teilweise';

  @override
  String get laenderNichtBesucht => 'Nicht besucht';

  @override
  String get laenderBesucht => 'Besucht';

  @override
  String get laenderGeplant => 'Geplant';

  @override
  String get laenderVerbleibend => 'Verbleibend';

  @override
  String laenderRegionen(int besucht, int gesamt) {
    return '$besucht von $gesamt Regionen';
  }

  @override
  String get laenderOhneRegionen => 'Keine Regionen verzeichnet';

  @override
  String laenderAufnahmen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen',
      one: 'eine Aufnahme',
      zero: 'keine Aufnahme',
    );
    return '$_temp0';
  }

  @override
  String get laenderNichtsGefunden => 'Kein Land passt zur Suche.';

  @override
  String get laenderMarkeBesucht => 'Als besucht markieren';

  @override
  String get laenderMarkeGeplant => 'Als geplant markieren';

  @override
  String get laenderMarkeWeg => 'Marke entfernen';

  @override
  String get laenderVonHand => 'von Hand';

  @override
  String get laenderOhneGeodaten =>
      'Ohne den GeoNames-Datensatz gibt es kein Länderverzeichnis. Er wird unter „Werkzeuge“ geladen.';

  @override
  String get laenderHinweisMarke =>
      'Was die Fotos belegen, steht hier von selbst. Von Hand markiert wird, wovon es kein Bild gibt – die Reise vor der ersten Digitalkamera oder das Ziel für nächstes Jahr.';

  @override
  String get erdteilEU => 'Europa';

  @override
  String get erdteilAS => 'Asien';

  @override
  String get erdteilNA => 'Nordamerika';

  @override
  String get erdteilSA => 'Südamerika';

  @override
  String get erdteilAF => 'Afrika';

  @override
  String get erdteilOC => 'Ozeanien';

  @override
  String get erdteilAN => 'Antarktis';

  @override
  String get erdteilUnbekannt => 'Ohne Erdteil';

  @override
  String get werkzGpxTitel => 'Aus einer GPX-Spur verorten';

  @override
  String get werkzGpxText =>
      'Eine Aufzeichnung trägt Zeitstempel. Damit bekommen auch Aufnahmen aus Kameras ohne GPS ihren Ort.';

  @override
  String get gpxTitel => 'Aus GPX oder Zeitachse verorten';

  @override
  String get gpxDateiWaehlen => 'GPX-Datei oder Google-Zeitachse wählen …';

  @override
  String get gpxErklaerung =>
      'Wähle eine Aufzeichnung: eine GPX-Datei, die Zeitachse aus Google Maps (JSON aus Takeout oder vom Telefon exportiert) oder eine Strecke, die die Handy-App aufgezeichnet hat. Photo Vault legt die Aufnahmezeiten deiner Fotos gegen die Spur und trägt die Koordinate nach – nur bei Aufnahmen, die noch keine haben.';

  @override
  String gpxSpur(int punkte, String von, String bis) {
    return '$punkte Punkte · $von bis $bis';
  }

  @override
  String get gpxVersatz => 'Zeitversatz';

  @override
  String get gpxVersatzHinweis =>
      'EXIF schreibt die Aufnahmezeit ohne Zeitzone, GPX schreibt UTC. Der Vorschlag ist der Versatz, bei dem die meisten Aufnahmen auf die Spur passen – er fängt auch eine falsch gehende Kamerauhr ab.';

  @override
  String gpxTreffer(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen bekommen einen Ort.',
      one: 'Eine Aufnahme bekommt einen Ort.',
      zero: 'Keine Aufnahme passt auf die Spur.',
    );
    return '$_temp0';
  }

  @override
  String get gpxVerorten => 'Verorten';

  @override
  String gpxFertig(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen verortet.',
      one: 'Eine Aufnahme verortet.',
    );
    return '$_temp0';
  }

  @override
  String get gpxKeineKandidaten =>
      'Im Zeitraum dieser Spur hat jede Aufnahme schon einen Ort.';

  @override
  String get gpxFehlerKeinGpx => 'Das ist keine GPX-Datei.';

  @override
  String get gpxFehlerOhneZeit =>
      'In dieser Spur trägt kein Punkt einen Zeitstempel. Ohne Zeit lässt sich keine Aufnahme zuordnen.';

  @override
  String get gpxFehlerLeer => 'Die Datei enthält keinen einzigen Punkt.';

  @override
  String get gpxFehlerUnlesbar =>
      'Die Datei lässt sich nicht lesen. Eine GPX-Datei ist eine Textdatei (UTF-8).';

  @override
  String get stammbaumKeineFamilienfotos =>
      'Auf keinem Foto wurde bisher jemand aus dieser Familie erkannt.';

  @override
  String get stammbaumGedcomExport => 'Als GEDCOM ausgeben …';

  @override
  String stammbaumGedcomFertig(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Personen ausgegeben.',
      one: 'Eine Person ausgegeben.',
    );
    return '$_temp0';
  }

  @override
  String gradAdoptiveltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Adoptivmutter',
      'm': 'Adoptivvater',
      'other': 'Adoptivelternteil',
    });
    return '$_temp0';
  }

  @override
  String gradPflegeeltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Pflegemutter',
      'm': 'Pflegevater',
      'other': 'Pflegeelternteil',
    });
    return '$_temp0';
  }

  @override
  String gradAdoptivkind(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Adoptivtochter',
      'm': 'Adoptivsohn',
      'other': 'Adoptivkind',
    });
    return '$_temp0';
  }

  @override
  String gradPflegekind(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Pflegetochter',
      'm': 'Pflegesohn',
      'other': 'Pflegekind',
    });
    return '$_temp0';
  }

  @override
  String get stammbaumLeiblich => 'Leiblich';

  @override
  String get stammbaumAdoptiv => 'Adoptiv';

  @override
  String get stammbaumPflege => 'Pflege';

  @override
  String get stammbaumAnsichtSanduhr => 'Sanduhr';

  @override
  String get stammbaumSeitenlinien => 'Seitenlinie';

  @override
  String get stammbaumSeitenlinienHinweis =>
      'Geschwister neben der Person, deren Kinder darunter – so werden auch Neffen, Nichten und Schwäger sichtbar.';

  @override
  String lebenslaufVon(String name) {
    return 'Lebenslauf: $name';
  }

  @override
  String get lebenslaufHinzufuegen => 'Ereignis hinzufügen';

  @override
  String get lebenslaufLeer =>
      'Für diese Person ist noch nichts eingetragen. Geburt und Tod stehen bei den Angaben zur Person; hier kommen Hochzeit, Umzug, Beruf und alles Weitere hin.';

  @override
  String get lebenslaufGeburt => 'Geboren';

  @override
  String get lebenslaufTod => 'Gestorben';

  @override
  String get lebenslaufHochzeit => 'Hochzeit';

  @override
  String get lebenslaufUmzug => 'Umzug';

  @override
  String get lebenslaufBeruf => 'Beruf';

  @override
  String get lebenslaufAusbildung => 'Ausbildung';

  @override
  String get lebenslaufSonstiges => 'Sonstiges';

  @override
  String get lebenslaufOhneDatum => 'ohne Datum';

  @override
  String get lebenslaufOrt => 'Ort';

  @override
  String get lebenslaufOrtAufKarte => 'Ort auf der Karte';

  @override
  String get lebenslaufOrtErkannt =>
      'Auf der Karte gefunden – tippen, um den Punkt zu berichtigen.';

  @override
  String get lebenslaufOrtUnbekannt =>
      'Dieser Ort ist im Ortsverzeichnis nicht enthalten. Tippen Sie auf die Karte, um ihn selbst zu setzen.';

  @override
  String get lebenslaufOrtEntfernen => 'Verortung entfernen';

  @override
  String get lebenslaufOrtOhneVerzeichnis =>
      'Ohne das Ortsverzeichnis lassen sich Orte nicht automatisch finden. Ein Punkt lässt sich trotzdem von Hand setzen.';

  @override
  String get lebenslaufNotiz => 'Notiz';

  @override
  String get stammbaumLebenslauf => 'Lebenslauf …';

  @override
  String get orteIch => 'Diese Person';

  @override
  String get orteVorfahren => 'Vorfahren';

  @override
  String get orteNachkommen => 'Nachkommen';

  @override
  String get orteSeitenlinie => 'Seitenlinie';

  @override
  String get orteAngeheiratet => 'Angeheiratet';

  @override
  String get orteEreignisse => 'Ereignisse';

  @override
  String get orteNichtsGewaehlt => 'Keine Gruppe ausgewählt.';

  @override
  String get stammbaumFamilienorte => 'Orte der Familie';

  @override
  String get stammbaumMenue => 'Mehr zu dieser Person';

  @override
  String get stammbaumVerbindungsart => 'Art der Verbindung …';

  @override
  String stammbaumVerbindungsartTitel(String kind, String elternteil) {
    return 'Wie ist $kind mit $elternteil verbunden?';
  }

  @override
  String get stammbaumVerbindungsartHinweis =>
      'Adoptiv- und Pflegeeltern zählen überall als Eltern – nur die Bezeichnung und die gestrichelte Linie unterscheiden sie.';

  @override
  String get stammbaumNichtsEntfernt => 'Diese Verbindung war schon gelöst.';

  @override
  String get stammbaumWeitereVerwandte => 'Weitere Verwandte';

  @override
  String get stammbaumVerwandtenHinzufuegen => 'Verwandten hinzufügen …';

  @override
  String get stammbaumGruppeVorfahren => 'Vorfahren';

  @override
  String get stammbaumGruppeNachkommen => 'Nachkommen';

  @override
  String get stammbaumGruppeSeitenlinie => 'Seitenlinie';

  @override
  String get stammbaumGruppeAngeheiratet => 'Angeheiratet';

  @override
  String get stammbaumGradGrosselternteil => 'Großelternteil';

  @override
  String get stammbaumGradUrgrosselternteil => 'Urgroßelternteil';

  @override
  String get stammbaumGradEnkelkind => 'Enkelkind';

  @override
  String get stammbaumGradUrenkelkind => 'Urenkelkind';

  @override
  String get stammbaumGradGeschwisterkind => 'Geschwisterkind';

  @override
  String get stammbaumGradHalbgeschwisterkind => 'Halbgeschwisterkind';

  @override
  String get stammbaumGradOnkelTante => 'Onkel oder Tante';

  @override
  String get stammbaumGradNeffeNichte => 'Neffe oder Nichte';

  @override
  String get stammbaumGradCousin => 'Cousin oder Cousine';

  @override
  String get stammbaumGradSchwiegerelternteil => 'Schwiegerelternteil';

  @override
  String get stammbaumGradSchwiegerkind => 'Schwiegerkind';

  @override
  String get stammbaumGradSchwager => 'Schwager oder Schwägerin';

  @override
  String get stammbaumGradStiefelternteil => 'Stiefelternteil';

  @override
  String get stammbaumGradStiefkind => 'Stiefkind';

  @override
  String stammbaumFehltElternteil(String name) {
    return 'Dafür braucht $name zuerst einen Elternteil.';
  }

  @override
  String stammbaumFehltGrosselternteil(String name) {
    return 'Dafür braucht $name zuerst Großeltern.';
  }

  @override
  String stammbaumFehltKind(String name) {
    return 'Dafür braucht $name zuerst ein Kind.';
  }

  @override
  String stammbaumFehltEnkelkind(String name) {
    return 'Dafür braucht $name zuerst ein Enkelkind.';
  }

  @override
  String stammbaumFehltGeschwister(String name) {
    return 'Dafür braucht $name zuerst ein Geschwisterkind.';
  }

  @override
  String stammbaumFehltOnkelTante(String name) {
    return 'Dafür braucht $name zuerst einen Onkel oder eine Tante.';
  }

  @override
  String stammbaumFehltPartner(String name) {
    return 'Dafür braucht $name zuerst einen Partner.';
  }

  @override
  String stammbaumFehltGeschwisterOderPartner(String name) {
    return 'Dafür braucht $name zuerst ein Geschwisterkind oder einen Partner.';
  }

  @override
  String stammbaumUeberWen(String grad) {
    return '$grad – über wen?';
  }

  @override
  String stammbaumErstElternVon(String name) {
    return 'Erst die Eltern von $name eintragen';
  }

  @override
  String stammbaumVerbindungenVon(String name) {
    return 'Verbindungen von $name …';
  }

  @override
  String stammbaumVerbindungenVonTitel(String name) {
    return 'Verbindungen von $name';
  }

  @override
  String get stammbaumVerbindungenHinweis =>
      'Welche Verbindung soll gelöst werden? Beide Personen und ihre Fotos bleiben erhalten.';

  @override
  String stammbaumKanteElternteil(String art) {
    return 'Elternteil · $art';
  }

  @override
  String get stammbaumKanteKind => 'Kind';

  @override
  String get stammbaumKantePartner => 'Partner';

  @override
  String stammbaumVerwandterEingetragen(String name, String bezeichnung) {
    return '$name ist eingetragen – $bezeichnung.';
  }

  @override
  String stammbaumNurEintragbares(String name) {
    return 'Gezeigt wird, was sich für $name eintragen lässt. Grau bedeutet: Dafür fehlt noch eine Zwischenperson.';
  }

  @override
  String stammbaumFamilienorteVon(String name) {
    return 'Orte der Familie von $name';
  }

  @override
  String get stammbaumKeineFamilienorte =>
      'Von dieser Familie ist kein Foto mit Ortsangabe vorhanden.';

  @override
  String get stammbaumZierbaumDrucken => 'Zierbaum als PDF …';

  @override
  String get stammbaumTafelDrucken => 'Tafel als PDF …';

  @override
  String get stammbaumTafelFertig => 'Die Tafel wurde geschrieben.';

  @override
  String get stammbaumNichtGeschrieben =>
      'Die Datei ließ sich dort nicht schreiben. Wähle einen anderen Ort.';

  @override
  String get aufgWirdErmittelt => 'Wird ermittelt …';

  @override
  String aufgAbgebrochenBei(int erledigt, int gesamt) {
    return 'Abgebrochen bei $erledigt von $gesamt';
  }

  @override
  String aufgFertigMit(int gesamt) {
    return 'Fertig – $gesamt bearbeitet';
  }

  @override
  String get beendenTitel => 'Es wird noch ausgewertet';

  @override
  String get beendenText =>
      'Beim Beenden geht die gerade bearbeitete Datei verloren; alles bereits Ausgewertete bleibt erhalten. Noch am Laufen:';

  @override
  String get beendenTrotzdem => 'Trotzdem beenden';

  @override
  String get beendenWeiterlaufen => 'Weiterlaufen lassen';

  @override
  String get aufgUebersetzenTitel => 'Beschreibungen übersetzen';

  @override
  String get aufgUebersetzenText =>
      'Überträgt die vorhandenen englischen KI-Bildunterschriften ins Deutsche – ohne das Beschreibungsmodell erneut laufen zu lassen.';

  @override
  String get aufgUebersetzungsmodell =>
      'das Übersetzungsmodell Englisch → Deutsch';

  @override
  String get werkzUebersetzeBeschreibungen => 'Übersetze Bildbeschreibungen …';

  @override
  String get werkzAlleUebersetzt => 'Alle Beschreibungen sind übersetzt.';

  @override
  String get aufgLaeuftSchon => 'Diese Auswertung läuft bereits.';

  @override
  String get infoKiBeschreibungVonHand => 'KI-Beschreibung, von Hand geändert';

  @override
  String get infoKiVonHandHinweis =>
      'Bleibt bei „Alle“ erhalten. Zum Neuberechnen das Feld leeren.';

  @override
  String get infoSpracheDe => 'DE';

  @override
  String get infoSpracheEn => 'EN';

  @override
  String get infoKiPlatzhalterDe => 'Deutsche Fassung eintragen';

  @override
  String get infoKiPlatzhalterEn => 'Englische Fassung eintragen';

  @override
  String get infoKiAlsBeschreibung => 'Als Beschreibung übernehmen';

  @override
  String get infoKiAlsBeschreibungHinweis =>
      'Kopiert diese Fassung in die eigene Beschreibung – nur die geht in XMP, Export, Fotobuch und Sicherung.';

  @override
  String get infoKiErsetzenTitel => 'Eigene Beschreibung ersetzen?';

  @override
  String get infoKiErsetzenText =>
      'Das Foto hat schon eine eigene Beschreibung. Sie wird durch die KI-Beschreibung ersetzt.';

  @override
  String get infoKiErsetzen => 'Ersetzen';

  @override
  String get infoKiBearbeitbar => 'Bearbeitbar – hineinklicken und ändern';

  @override
  String duplGefunden(int gruppen, int fotos) {
    return '$gruppen Gruppen mit $fotos Fotos';
  }

  @override
  String get duplNichtsGefunden => 'Keine Gruppen gefunden';

  @override
  String get duplGruppeIgnorieren => 'Keine Duplikate';

  @override
  String duplGruppeIgnoriert(int anzahl) {
    return '$anzahl Fotos werden bei der Duplikatsuche künftig übergangen.';
  }

  @override
  String duplAusnahmenZahl(int anzahl) {
    return '$anzahl übergangen';
  }

  @override
  String get duplAusnahmenTitel => 'Übergangene wieder anzeigen';

  @override
  String duplAusnahmenFrage(int anzahl) {
    return '$anzahl Paare sind von der Suche ausgenommen. Sollen alle wieder berücksichtigt werden?';
  }

  @override
  String get duplAusnahmenLoeschen => 'Alle wieder anzeigen';

  @override
  String get entwNurMitCoreImage =>
      'Schärfe, Rauschunterdrückung, Klarheit und Vignettierung brauchen Rechenschritte, die es nur unter macOS gibt. Die übrigen Regler wirken hier vollständig.';

  @override
  String get modellOcrTitel => 'Texterkennung (PaddleOCR)';

  @override
  String get modellOcrText =>
      'Findet Text in Fotos und liest ihn – zwei Modelle, zusammen 12,8 MB. Deckt das lateinische Alphabet samt Umlauten und ß ab. Unter macOS nicht nötig: Dort erledigt das Apples Vision-Framework ohne Download.';

  @override
  String get modellOcrLizenz => 'Apache 2.0 (PaddleOCR)';

  @override
  String get modellLensfunTitel => 'Objektivprofile (Lensfun)';

  @override
  String get modellLensfunText =>
      'Verzeichnung, Farbquerfehler und Randabdunklung von gut 1500 Objektiven an über 1000 Kameras, für RAW-Fotos im Entwickeln – vor allem unter Linux und Windows; am Mac nur, wo Core Image das Objektiv nicht selbst kennt. 56 Dateien, zusammen 5,2 MB. Ein fester Stand der Lensfun-Datenbank, der mit Photo Vault aktualisiert wird.';

  @override
  String get modellLensfunLizenz => 'CC BY-SA 3.0 (Lensfun-Projekt)';

  @override
  String get aufgOcrModell => 'das Texterkennungs-Modell';

  @override
  String get werkzDatumTitel => 'Aufnahmedatum aus RAW und Videos nachtragen';

  @override
  String get werkzDatumFrageTitel => 'Aufnahmedatum richtigstellen?';

  @override
  String get werkzDatumFrage =>
      'Fotos, deren Aufnahmedatum bisher vom Dateizeitstempel stammte, bekommen das echte Datum aus der RAW-Datei. Sie rücken damit in der Zeitleiste und im Kalender an die richtige Stelle und werden auf der Festplatte in den passenden Monatsordner verschoben.\n\nDie Fotos selbst werden nicht verändert. Rückgängig machen lässt sich der Lauf nicht.';

  @override
  String get werkzDatumStarten => 'Richtigstellen';

  @override
  String get werkzKorrigiereDatum => 'Lese Aufnahmedaten aus RAW und Videos …';

  @override
  String get werkzKeineRawFotos =>
      'Keine RAW-Aufnahmen und keine Videos in der Bibliothek.';

  @override
  String get karteGlobusZoomHinweis =>
      'Weiter heranzoomen zeigt keine zusätzlichen Details – die Erdtextur ist ein einzelnes Bild. Tippe auf einen Pin, um an dieser Stelle in die Karte zu wechseln.';

  @override
  String get karteHineinzoomen => 'Näher heran';

  @override
  String get karteHerauszoomen => 'Weiter weg';

  @override
  String get zoomEinpassen => 'Ganz zeigen';

  @override
  String get karteEreignisseEinblenden => 'Lebensereignisse einblenden';

  @override
  String get karteEreignisseAusblenden => 'Lebensereignisse ausblenden';

  @override
  String get karteStandortZeigen => 'Mein Standort';

  @override
  String get karteStandortNichtErmittelbar =>
      'Standort nicht ermittelbar. Prüfe unter Systemeinstellungen → Datenschutz & Sicherheit → Ortungsdienste, ob Photo Vault fragen darf.';

  @override
  String get karteStandortSuche => 'Standort wird ermittelt …';

  @override
  String get karteNurUeberServer =>
      'Die Karte kommt über den Server. Er liefert gerade keine Kacheln.';

  @override
  String get gelaendeWanderobjekteNurUeberServer =>
      'Gipfel, Hütten und Quellen kommen über den Server. Er liefert gerade keine.';

  @override
  String get weltkarteKlickMarkiert => 'Ein Klick markiert';

  @override
  String weltkarteMarkeWeggenommen(String name) {
    return '„$name“ ist nicht mehr markiert.';
  }

  @override
  String weltkarteSchonBelegt(String name) {
    return '„$name“ belegen deine Fotos bereits.';
  }

  @override
  String get weltkarteLegende => 'Woher eine Marke stammt';

  @override
  String get weltkarteLegendeFotos =>
      'Ausgefüllt, durchgezogener Rand: durch verortete Aufnahmen belegt.';

  @override
  String get weltkarteLegendeHand =>
      'Blass, gepunkteter Rand: von Hand markiert, ohne Foto.';

  @override
  String get weltkarteLegendeGeplant =>
      'Fast leer, gestrichelter Rand: geplant – zählt nicht als besucht.';

  @override
  String get weltkarteOhneUmriss =>
      'Für kleine Gebiete wie den Vatikan liegt kein Umriss vor; sie bleiben ein Punkt.';

  @override
  String ortRegionen(int besucht, int gesamt) {
    return 'Regionen · $besucht von $gesamt';
  }

  @override
  String ortOrte(int besucht, int gesamt) {
    return 'Orte · $besucht von $gesamt';
  }

  @override
  String ortFotos(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: 'Ein Foto',
    );
    return '$_temp0';
  }

  @override
  String get ortNichtsHier =>
      'Von hier gibt es noch nichts – kein Foto, und der Datensatz kennt keine weitere Ebene darunter.';

  @override
  String get meldungenTitel => 'Meldungen';

  @override
  String get meldungenKeine => 'Bisher nichts zu melden.';

  @override
  String get meldungenGlocke => 'Meldungen ansehen';

  @override
  String get meldungSchliessen => 'Meldung schliessen';

  @override
  String get meldungenAlleSchliessen => 'Alle ausblenden';

  @override
  String get meldungenVerlaufLeeren => 'Verlauf leeren';

  @override
  String meldungWiederholt(int anzahl) {
    return '$anzahl×';
  }

  @override
  String get meldungArtHinweis => 'Hinweis';

  @override
  String get meldungArtErfolg => 'Erledigt';

  @override
  String get meldungArtWarnung => 'Warnung';

  @override
  String get meldungArtFehler => 'Fehler';

  @override
  String get aktivitaetenTitel => 'Aktivitäten';

  @override
  String get aktivitaetenOeffnen => 'Aktivitäten ansehen';

  @override
  String get aktivitaetenVorschlaege => 'Vorschläge';

  @override
  String get aktivitaetenBestaetigte => 'Auf Reisen';

  @override
  String get aktivitaetenOhneReise => 'Für sich';

  @override
  String get aktivitaetenLeer =>
      'Noch keine Aktivität. Wanderungen, Radtouren und Ausflüge werden aus den Aufnahmen eines Tages erkannt – gebraucht werden eine Handvoll verortete Bilder über mindestens eine Dreiviertelstunde.';

  @override
  String get aktivitaetenSuchtNoch => 'Sucht nach Unternehmungen …';

  @override
  String get aktivitaetenBenennen => 'Aktivität benennen';

  @override
  String get aktivitaetenUmbenennen => 'Umbenennen';

  @override
  String get aktivitaetenName => 'Name';

  @override
  String get aktivitaetenLoeschen => 'Aktivität löschen';

  @override
  String aktivitaetenLoeschenFrage(String name) {
    return '„$name\" aus der Liste nehmen? Die Fotos bleiben, wo sie sind.';
  }

  @override
  String get aktivitaetenNotiz => 'Notiz';

  @override
  String get aktivitaetenArtAendern => 'Art ändern';

  @override
  String aktivitaetenStrecke(String km) {
    return '$km km';
  }

  @override
  String aktivitaetenDauer(int stunden, int minuten) {
    return '$stunden h $minuten min';
  }

  @override
  String aktivitaetenDauerKurz(int minuten) {
    return '$minuten min';
  }

  @override
  String aktivitaetenAufnahmen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: 'Ein Foto',
    );
    return '$_temp0';
  }

  @override
  String get aktivitaetenOhneOrt => 'Unterwegs';

  @override
  String aktivitaetenZuReise(String reise) {
    return 'Gehört zu: $reise';
  }

  @override
  String get aktivitaetenKeineRoute =>
      'Zu wenige verortete Aufnahmen für eine Strecke.';

  @override
  String get aktivitaetenInDieserReise => 'Unternehmungen';

  @override
  String get reiseartReise => 'Reise';

  @override
  String get reisenZusammenfuehren => 'Zusammenführen';

  @override
  String get reisenZusammenfuehrenAllein =>
      'Es gibt keine zweite Reise, mit der sich diese zusammenführen liesse.';

  @override
  String reisenZusammenfuehrenTitel(String name) {
    return 'Zu „$name\" hinzufügen';
  }

  @override
  String reisenZusammenfuehrenHinweis(String name) {
    return 'Die gewählten Reisen gehen in „$name\" auf: Aufnahmen, Unternehmungen, Spuren und Tagesnotizen kommen mit, die Namen der gewählten verschwinden.';
  }

  @override
  String reisenZusammengefuehrt(String name, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Reisen gingen',
      one: 'Eine Reise ging',
    );
    return '$_temp0 in „$name\" auf.';
  }

  @override
  String get reiseartUnternehmung => 'Unternehmung';

  @override
  String get reiseartGeschaeftlich => 'Dienstlich';

  @override
  String get reiseartBesuch => 'Besuch';

  @override
  String get reiseartSonstiges => 'Sonstiges';

  @override
  String get reisenArtAendern => 'Art der Reise';

  @override
  String get reisenAktivitaetAnlegen => 'Unternehmung anlegen';

  @override
  String get reisenOhneAktivitaeten =>
      'Noch keine – „Unternehmung anlegen\" macht aus der ganzen Reise oder einem Abschnitt daraus eine.';

  @override
  String get reisenAktivitaetLeer =>
      'In diesem Zeitraum liegt keine Aufnahme dieser Reise.';

  @override
  String reisenAktivitaetAngelegt(String name, int anzahl) {
    return 'Unternehmung „$name\" angelegt, $anzahl Aufnahmen.';
  }

  @override
  String aktivitaetenAngelegt(String name) {
    return '„$name\" eingetragen.';
  }

  @override
  String aktivitaetenEntfernt(String name) {
    return '„$name\" entfernt.';
  }

  @override
  String get aufnahmenWahlTitelAktivitaet => 'Fotos der Aktivität';

  @override
  String get aufnahmenWahlTitelReise => 'Fotos der Reise';

  @override
  String aufnahmenWahlZeitraum(String von, String bis) {
    return 'Zeitraum ($von – $bis)';
  }

  @override
  String get aufnahmenWahlAlle => 'Alle Fotos';

  @override
  String aufnahmenWahlGewaehlt(num anzahl) {
    final intl.NumberFormat anzahlNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahlString Fotos gewählt',
      one: '1 Foto gewählt',
      zero: 'nichts gewählt',
    );
    return '$_temp0';
  }

  @override
  String aufnahmenWahlAusserhalb(num anzahl) {
    final intl.NumberFormat anzahlNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahlString davon ausserhalb der Ansicht',
      one: '1 davon ausserhalb der Ansicht',
    );
    return '$_temp0';
  }

  @override
  String get aufnahmenWahlLeer =>
      'In diesem Zeitraum liegt kein Foto. Über „Alle Fotos“ lässt sich eines von ausserhalb dazunehmen.';

  @override
  String aufnahmenWahlGeaendert(num dazu, num weg) {
    final intl.NumberFormat dazuNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String dazuString = dazuNumberFormat.format(dazu);
    final intl.NumberFormat wegNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String wegString = wegNumberFormat.format(weg);

    String _temp0 = intl.Intl.pluralLogic(
      dazu,
      locale: localeName,
      other: '$dazuString Fotos dazu',
      one: '1 Foto dazu',
      zero: '',
    );
    String _temp1 = intl.Intl.pluralLogic(
      weg,
      locale: localeName,
      other: ', $wegString entfernt',
      one: ', 1 entfernt',
      zero: '',
    );
    return '$_temp0$_temp1';
  }

  @override
  String get aufnahmenWahlUnveraendert => 'Nichts geändert.';

  @override
  String get aktivitaetenArtNeu => 'Neue Art …';

  @override
  String get aktivitaetenArtNeuFrage => 'Wie soll die Art heissen?';

  @override
  String get aktArtSpaziergang => 'Spaziergang';

  @override
  String get aktArtWanderung => 'Wanderung';

  @override
  String get aktArtRadtour => 'Radtour';

  @override
  String get aktArtAusflug => 'Ausflug';

  @override
  String get aktArtBesichtigung => 'Besichtigung';

  @override
  String get aktArtBootsfahrt => 'Bootsfahrt';

  @override
  String get aktArtSonstiges => 'Sonstiges';

  @override
  String get aktivitaetenIstEine => 'War eine Unternehmung';

  @override
  String get aktivitaetenKeine => 'War keine';

  @override
  String get spurHinzufuegen => 'GPX-Spur hinzufügen';

  @override
  String get spurEntfernen => 'Spur entfernen';

  @override
  String get spurEntferntMeldung => 'Spur entfernt.';

  @override
  String spurHinzugefuegtMeldung(String name, String km) {
    return 'Spur „$name“ hinzugefügt: $km km.';
  }

  @override
  String get spurTitel => 'Aufgezeichnete Spur';

  @override
  String spurKm(String km) {
    return '$km km';
  }

  @override
  String spurKennzahlen(String km, int auf, int ab) {
    return '$km km · ▲ $auf m · ▼ $ab m';
  }

  @override
  String spurKennzahlenOhneHoehe(String km) {
    return '$km km · keine Höhenangaben';
  }

  @override
  String spurPunkte(int anzahl) {
    return '$anzahl Punkte';
  }

  @override
  String get spurHoehenprofil => 'Höhenprofil';

  @override
  String get spurOhneHoehen =>
      'Diese Datei führt keine Höhen – ohne sie gibt es kein Profil.';

  @override
  String spurProfilBeschreibung(String km, int tief, int hoch, int auf) {
    return 'Höhenprofil über $km km, von $tief bis $hoch Meter, $auf Meter Aufstieg.';
  }

  @override
  String get spurSchonDa => 'Diese Aktivität hat schon eine Spur.';

  @override
  String get flugVideo => 'Als Video ausgeben';

  @override
  String flugVideoFertig(String datei) {
    return 'Video gespeichert: $datei';
  }

  @override
  String get flugVideoAbgebrochen => 'Ausgabe abgebrochen';

  @override
  String get flugVideoKeinWerkzeug =>
      'Für die Videoausgabe fehlt der Videoschreiber. Unter macOS gehört er zum System, unter Linux und Windows liegt er im Paket – erscheint diese Meldung, ist die Installation unvollständig.';

  @override
  String flugVideoFehler(String grund) {
    return 'Die Videoausgabe ist fehlgeschlagen: $grund';
  }

  @override
  String get gelaendeOeffnen => 'Gelände ansehen';

  @override
  String get karteLuftbild => 'Luftbild';

  @override
  String get einstKiTagsZurueck => 'KI-Schlagwörter zurücknehmen';

  @override
  String get einstKiTagsZurueckText => 'Wird gezählt …';

  @override
  String einstKiTagsZurueckAnzahl(int anzahl) {
    return '$anzahl von der Bilderkennung vergeben – von Hand vergebene bleiben';
  }

  @override
  String einstKiTagsZurueckFrage(int anzahl) {
    return '$anzahl Schlagwörter der Bilderkennung werden entfernt. Von Hand vergebene bleiben unangetastet. Danach vergibt die Bilderkennung sie nach der neuen Regel neu.';
  }

  @override
  String get einstKiTagsZurueckJetzt => 'Zurücknehmen';

  @override
  String einstKiTagsZurueckFertig(int anzahl) {
    return '$anzahl Schlagwörter zurückgenommen.';
  }

  @override
  String papierkorbAusgewaehlt(int anzahl) {
    return '$anzahl ausgewählt';
  }

  @override
  String get papierkorbHinweis =>
      'Zum Wiederherstellen den Pfeil auf dem Bild antippen. Lange drücken wählt mehrere aus.';

  @override
  String aktivitaetenWeitere(int anzahl) {
    return '+$anzahl weitere';
  }

  @override
  String get einstVorladenTitel => 'Kartengebiete vorladen';

  @override
  String get einstVorladenText =>
      'Holt die Kacheln der eigenen Fotogebiete auf die Platte – danach braucht die Karte dort kein Netz mehr';

  @override
  String get einstVorladenKeineOrte =>
      'Es gibt noch keine verorteten Aufnahmen.';

  @override
  String get einstVorladenBegrenzt =>
      'Die feinsten Stufen bleiben außen vor – es wären zu viele Kacheln für die gespendeten Kartenserver. Sie kommen beim Ansehen aus dem Netz.';

  @override
  String einstVorladenFrage(int gebiete, int kacheln, int mb) {
    return '$gebiete Gebiete, $kacheln Kacheln, rund $mb MB. Das dauert eine Weile und läuft im Hintergrund weiter, solange die Einstellungen offen sind.';
  }

  @override
  String get einstVorladenStarten => 'Vorladen';

  @override
  String einstVorladenStand(int fertig, int gesamt) {
    return '$fertig von $gesamt';
  }

  @override
  String einstVorladenFertig(int geladen, int fehler) {
    return '$geladen Kacheln geladen, $fehler nicht erreichbar.';
  }

  @override
  String get mitschnittTitel => 'Kachel-Mitschnitt';

  @override
  String get mitschnittErklaerung =>
      'Schreibt für jede Kartenkachel mit, was das Netz wirklich zurückgibt: Statuscode, Ausnahme, Dauer und ob der Server die Verbindung offen lässt. Kacheln aus dem Kartenspeicher tauchen nicht auf – sie kommen nie am Netz an.';

  @override
  String get mitschnittStarten => 'Mitschnitt starten';

  @override
  String get mitschnittAnhalten => 'Anhalten';

  @override
  String get mitschnittLeeren => 'Leeren';

  @override
  String get mitschnittLaeuft =>
      'Läuft. Jetzt die Karte öffnen und so lange zoomen, bis die grauen Kacheln auftreten.';

  @override
  String get mitschnittAus => 'Angehalten.';

  @override
  String get mitschnittNochNichts => 'Noch nichts mitgeschrieben.';

  @override
  String get mitschnittVerbJeAbruf => 'Verbindungen je Abruf';

  @override
  String get mitschnittAbrufeJeKachel => 'Abrufe je Kachel';

  @override
  String get mitschnittAbrufe => 'Abrufe';

  @override
  String get mitschnittVerbindungen => 'Verbindungen';

  @override
  String get mitschnittKacheln => 'verschiedene Kacheln';

  @override
  String get mitschnittGeglueckt => 'geglückt';

  @override
  String get mitschnittFehlgeschlagen => 'fehlgeschlagen';

  @override
  String get mitschnittAbgebrochen => 'abgebrochen';

  @override
  String get mitschnittWiederholte => 'mehrfach geholt';

  @override
  String get mitschnittOhneDauer => 'Server schloss die Verbindung';

  @override
  String get mitschnittStatusTitel => 'Statuscodes';

  @override
  String get mitschnittFehlerTitel => 'Fehler';

  @override
  String get mitschnittLetzteTitel => 'Die letzten Abrufe';

  @override
  String get mitschnittKopieren => 'Bericht kopieren';

  @override
  String get mitschnittKopiert => 'Der Bericht liegt in der Zwischenablage.';

  @override
  String get einstMitschnittTitel => 'Kachel-Mitschnitt';

  @override
  String get einstMitschnittText =>
      'Aufzeichnen, was beim Laden der Karte wirklich passiert.';

  @override
  String mitschnittDauer(int ms, int max) {
    return 'Im Mittel $ms ms, längste $max ms';
  }

  @override
  String mitschnittDaten(String mb) {
    return '$mb MB geladen';
  }

  @override
  String mitschnittVerworfen(int anzahl) {
    return '$anzahl ältere Einträge sind der Grenze zum Opfer gefallen.';
  }

  @override
  String mitschnittMalGeholt(int anzahl) {
    return '${anzahl}x';
  }

  @override
  String get aufgTitel => 'Aufgaben';

  @override
  String get aufgModusAlle => 'Alle';

  @override
  String get aufgErstellen => 'Aufgabe erstellen';

  @override
  String get aufgErstellenText =>
      'Mehrere Aufgaben auf einmal einreihen. Sie laufen der Reihe nach ab – wie viele nebeneinander, steht unter „Gleichzeitige Ausführungen verwalten\".';

  @override
  String get aufgEinreihen => 'Einreihen';

  @override
  String get aufgGleichzeitigTitel => 'Gleichzeitige Ausführungen verwalten';

  @override
  String get aufgGleichzeitigText =>
      'Wie viele rechenintensive Aufgaben nebeneinander laufen dürfen. Jede hält ein KI-Modell im Speicher und liest dieselben Fotos noch einmal von der Platte – mehr ist nicht immer schneller. Aufgaben ohne Modell laufen ohnehin sofort.';

  @override
  String get aufgDatumText =>
      'Liest bei RAW-Aufnahmen und Videos das Aufnahmedatum aus der Datei nach und rückt sie im Zeitstrahl an die richtige Stelle. Schreibt Daten um und verschiebt Dateien – deshalb mit Rückfrage.';

  @override
  String get aufgAblageTitel => 'Ablage nach Datum ordnen';

  @override
  String get aufgAblageText =>
      'Legt Aufnahmen in den Ordner ihres Aufnahmemonats, wenn sie dort nicht liegen, und legt liegengebliebene .xmp-Beipackzettel wieder neben ihr Foto. Ändert kein Datum – nur den Ort auf der Platte. Verschiebt Dateien, deshalb mit Rückfrage.';

  @override
  String get werkzOrdneAblage => 'Ordne die Ablage …';

  @override
  String get werkzAblageStimmt => 'Jede Aufnahme liegt im Ordner ihres Datums.';

  @override
  String werkzAblageBilanz(int verschoben, int gesamt) {
    return '$verschoben von $gesamt umgelegt';
  }

  @override
  String get werkzAblageFrageTitel => 'Ablage neu ordnen?';

  @override
  String get werkzAblageFrage =>
      'Aufnahmen, deren Ordner nicht zu ihrem Aufnahmedatum passt, werden in den richtigen Monatsordner verschoben. Die Aufnahmedaten selbst bleiben unverändert. In der App ändert sich dadurch nichts Sichtbares – wohl aber die Ordnerstruktur der Bibliothek auf der Platte.';

  @override
  String get werkzAblageStarten => 'Ablage ordnen';

  @override
  String aufgOffeneFotos(int anzahl) {
    return '$anzahl Fotos offen';
  }

  @override
  String aufgEingereiht(int anzahl) {
    return '$anzahl Aufgaben eingereiht.';
  }

  @override
  String get werkzZuAufgabenText =>
      'Gesichter, Vorschaubilder, Texterkennung, Orte, Schlagwörter und alles Weitere, was einen Durchgang über die Bibliothek startet. Sie stehen dort und nur dort.';

  @override
  String get aufgVorschauTitel => 'Vorschaubilder erzeugen';

  @override
  String get sperreTitel => 'Diese Bibliothek ist bereits geöffnet';

  @override
  String get sperreText =>
      'Ein anderes Fenster von Photo Vault arbeitet gerade mit denselben Daten. Zwei Fenster auf einer Bibliothek zeigen verschiedene Stände und lassen Hintergrundaufgaben doppelt laufen.\n\nEs ist nichts kaputtgegangen – diese Bibliothek wird nur nicht ein zweites Mal geöffnet.';

  @override
  String get sperreOrt => 'Ort';

  @override
  String get sperreErneut => 'Erneut versuchen';

  @override
  String get sperreNochBelegt => 'Sie ist weiterhin geöffnet.';

  @override
  String get sperreAndere => 'Andere Bibliothek öffnen';

  @override
  String get sperreBeenden => 'Photo Vault beenden';

  @override
  String get sperreAuswahlTitel => 'Andere Bibliothek öffnen';

  @override
  String get sperreAuswahlLeer =>
      'Es ist keine weitere Bibliothek eingetragen.';

  @override
  String get personVorschlag => 'Vorschlag der Wiedererkennung';

  @override
  String get personSuchenOderAnlegen => 'Person suchen oder neu anlegen';

  @override
  String get allgLeeren => 'Leeren';

  @override
  String get personNochKeine =>
      'Es gibt noch keine Person. Tippe einen Namen ein, um die erste anzulegen.';

  @override
  String personKeinTreffer(String suche) {
    return 'Keine Person heisst „$suche“. Der Knopf legt sie neu an.';
  }

  @override
  String personAnlegenAktion(String name) {
    return '„$name“ anlegen';
  }

  @override
  String get viewerGesichtAufziehen => 'Gesicht nachtragen – Rahmen aufziehen';

  @override
  String get viewerGesichtAufziehenEnde => 'Nachtragen beenden';

  @override
  String viewerBeiseitegelegteZeigen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl ignorierte Gesichter zeigen',
      one: 'Ignoriertes Gesicht zeigen',
    );
    return '$_temp0';
  }

  @override
  String get viewerBeiseitegelegteVerbergen => 'Ignorierte Gesichter verbergen';

  @override
  String get viewerGesichtNachtragen => 'Nachgetragenes Gesicht benennen';

  @override
  String get viewerRahmenZuKlein =>
      'Der Rahmen ist zu klein. Ziehe einen Kasten um das Gesicht.';

  @override
  String get viewerRahmenNichtLesbar =>
      'Das Foto liess sich nicht lesen – kein Gesicht angelegt.';

  @override
  String get viewerAufziehenHinweis =>
      'Ziehe einen Rahmen um das fehlende Gesicht.';

  @override
  String get karteEigene => 'Eigene Karte';

  @override
  String get eigeneOrte => 'Eigene Orte';

  @override
  String get eigeneOrteLeer =>
      'Noch keine eigenen Orte. Ein Rechtsklick oder langes Drücken auf die Karte legt einen an.';

  @override
  String get eigenerOrtNeu => 'Eigenen Ort hier anlegen';

  @override
  String get eigenerOrtBearbeiten => 'Eigenen Ort bearbeiten';

  @override
  String get eigenerOrtName => 'Name, etwa „Zuhause“ oder „Kita“';

  @override
  String eigenerOrtRadius(String radius) {
    return 'Radius: $radius';
  }

  @override
  String get eigenerOrtPrivatzone => 'Privatzone';

  @override
  String get eigenerOrtPrivatzoneHinweis =>
      'Wer Fotos aus diesem Kreis bekommt – Export, Teilen, Freigabe-Link, geteiltes Album, Partner –, bekommt sie ohne Ort, auch wenn „Ort mitgeben“ an ist.';

  @override
  String get eigenerOrtZuhause => 'Mein Zuhause';

  @override
  String get eigenerOrtZuhauseHinweis =>
      'Die Reiseerkennung rechnet von hier aus, statt das Zuhause aus den Fotos zu schätzen.';

  @override
  String get eigenerOrtLoeschen => 'Ort löschen';

  @override
  String eigenerOrtGeloescht(String name) {
    return '„$name“ gelöscht';
  }

  @override
  String get eigenerOrtFotos => 'Fotos darin zeigen';

  @override
  String get eigenerOrtImInfo => 'Eigener Ort';

  @override
  String get einstEigeneKarteTitel => 'Eigene Kartenquelle';

  @override
  String get einstEigeneKarteText =>
      'Die mitgelieferten Karten hören früh auf: OpenStreetMap liefert echte Kacheln bis Stufe 19, OpenTopoMap bis 17. Wer Hausnummern, Gebäudeumrisse oder ein Luftbild braucht, trägt hier eine eigene Quelle ein. Sie erscheint danach als vierter Eintrag im Kartenmenü.';

  @override
  String einstEigeneKarteAktiv(String name) {
    return '$name ist eingerichtet';
  }

  @override
  String get einstEigeneKarteOhne => 'Keine eigene Quelle eingerichtet';

  @override
  String get einstEigeneKarteVorlage => 'Vorlage übernehmen';

  @override
  String einstEigeneKarteVorlageGemessen(String stufe) {
    return 'bis Stufe $stufe, nachgemessen';
  }

  @override
  String einstEigeneKarteVorlageLautAnbieter(String stufe) {
    return 'bis Stufe $stufe, laut Anbieter';
  }

  @override
  String get einstEigeneKarteName => 'Name';

  @override
  String get einstEigeneKarteAdresse => 'Kacheladresse';

  @override
  String einstEigeneKarteAdresseHinweis(String muster) {
    return 'https://…/$muster.png';
  }

  @override
  String get einstEigeneKarteNennung => 'Namensnennung';

  @override
  String get einstEigeneKarteNennungHinweis =>
      '© Anbieter, © OpenStreetMap contributors';

  @override
  String get einstEigeneKarteStufe => 'Höchste Zoomstufe';

  @override
  String einstEigeneKarteSchluesselHinweis(String marke) {
    return 'Der Schlüssel gehört mit in die Adresse – ersetze $marke durch deinen eigenen.';
  }

  @override
  String einstEigeneKarteWoher(String quelle) {
    return 'Schlüssel gibt es bei $quelle';
  }

  @override
  String get einstEigeneKarteSitzung => 'Google-Sitzung holen';

  @override
  String get einstEigeneKarteSitzungText =>
      'Google liefert Kacheln erst nach einer Sitzungskennung. Trage deinen Schlüssel in die Adresse ein und hole sie hier; sie hält rund zwei Wochen.';

  @override
  String get einstEigeneKarteSitzungOk =>
      'Sitzung geholt und in die Adresse eingesetzt';

  @override
  String einstEigeneKarteSitzungFehler(String fehler) {
    return 'Google gab keine Sitzung: $fehler';
  }

  @override
  String get einstEigeneKarteSitzungOhneSchluessel =>
      'In der Adresse steht noch kein Schlüssel';

  @override
  String get einstEigeneKarteEntfernen => 'Quelle entfernen';

  @override
  String get einstEigeneKarteGespeichert => 'Eigene Kartenquelle gespeichert';

  @override
  String get einstEigeneKarteEntfernt => 'Eigene Kartenquelle entfernt';

  @override
  String get einstEigeneKarteFehlerLeer => 'Ohne Adresse geht es nicht';

  @override
  String get einstEigeneKarteFehlerHttp =>
      'Die Adresse muss mit http:// oder https:// anfangen';

  @override
  String einstEigeneKarteFehlerPlatzhalter(String teile) {
    return 'In der Adresse fehlen $teile';
  }

  @override
  String einstEigeneKarteFehlerUnbekannt(String teile) {
    return 'Die Adresse enthält einen Platzhalter in geschweiften Klammern, den die Karte nicht kennt – erlaubt sind nur $teile';
  }

  @override
  String get einstEigeneKarteFehlerNennung =>
      'Die Namensnennung ist eine Lizenzauflage und darf nicht leer bleiben';

  @override
  String get einstEigeneKarteWarnungTitel =>
      'Bevor du eine fremde Kartenquelle einschaltest';

  @override
  String get einstEigeneKarteWarnungUebermittlung =>
      'Jede Kachel ist ein Abruf bei diesem Anbieter. Er sieht daran, welchen Ausschnitt der Welt du dir gerade ansiehst, wie tief du hineinzoomst und wie lange du bleibst. Bei den mitgelieferten Karten steht am anderen Ende ein gespendeter Server ohne Konto – hier steht ein Schlüssel, der auf dich ausgestellt ist.';

  @override
  String get einstEigeneKarteWarnungOffline =>
      'Angesehene Kacheln bleiben auf der Platte und stehen auch ohne Netz wieder zur Verfügung; das Vorladen ganzer Gebiete gilt ebenso für diese Quelle. Ohne Vorladen bleibt ohne Netz grau, was du noch nie angesehen hast.';

  @override
  String get einstEigeneKarteWarnungBedingungen =>
      'Wie weit ein Anbieter das Zwischenspeichern erlaubt, steht in seinen Nutzungsregeln – manche gestatten es befristet, manche gar nicht, und Google untersagt die Offline-Nutzung ausdrücklich. Genau das tut diese App: Kacheln behalten und ohne Netz wieder zeigen. Ob das für deinen Anbieter zulässig ist, kann dir die App nicht abnehmen.';

  @override
  String get einstEigeneKarteWarnungAnnehmen => 'Verstanden, einschalten';

  @override
  String get einstEigeneKarteFehlerSchluessel =>
      'In der Adresse steht noch die Marke aus der Vorlage – setze dort deinen eigenen Schlüssel ein';

  @override
  String get aufnahmenHinzufuegen => 'Fotos hinzufügen';

  @override
  String get aufnahmenAusAktivitaetEntfernen => 'Aus der Aktivität entfernen';

  @override
  String get aufnahmenAusReiseEntfernen => 'Aus der Reise entfernen';

  @override
  String aufnahmenEntferntAktivitaet(int anzahl) {
    return '$anzahl Foto(s) aus der Aktivität entfernt';
  }

  @override
  String aufnahmenEntferntReise(int anzahl) {
    return '$anzahl Foto(s) aus der Reise entfernt';
  }

  @override
  String get auswAuswaehlen => 'Auswählen';

  @override
  String get einstKartenquellenTitel => 'Verfügbare Kartenquellen';

  @override
  String get einstKartenquellenText =>
      'Wie tief eine Karte trägt, entscheidet der Anbieter – darüber vergrössert die App nur noch. Die Angabe in Metern ist die Breite von hundert Bildpunkten auf mittlerer Breite; bei 300 m erkennt man Strassenzüge, bei 20 m einzelne Häuser.';

  @override
  String get einstKartenquellenMitgeliefert => 'mitgeliefert';

  @override
  String get einstKartenquellenVorlage => 'Vorlage';

  @override
  String einstKartenquellenTiefe(String stufe, String meter) {
    return 'bis Stufe $stufe · rund $meter';
  }

  @override
  String get einstKartenquellenGemessen => 'nachgemessen';

  @override
  String get einstKartenquellenLautAnbieter => 'laut Anbieter';

  @override
  String get einstKartenquellenSchluessel => 'Schlüssel nötig';

  @override
  String get einstKartenquellenHochaufloesend => 'liefert doppelte Auflösung';

  @override
  String get einstKartenquellenSimuliert =>
      'doppelte Auflösung wird nachgebildet';

  @override
  String get einstKartenquellenKnoepfe =>
      'Der Knopf rechts macht eine Karte zur Standardansicht – bei einer Vorlage ohne Schlüssel schaltet er sie zugleich ein. Das Vorladen weiter unten füllt den Vorrat danach für genau diese Karte.';

  @override
  String get einstKartenquellenSeite => 'Seite des Anbieters öffnen';

  @override
  String einstKartenquellenSeiteFehler(String adresse) {
    return 'Die Seite liess sich nicht öffnen: $adresse';
  }

  @override
  String get einstKartenquellenStandard => 'Standard';

  @override
  String get einstKartenquellenAlsStandard => 'Als Standard';

  @override
  String get einstKartenquellenAlsStandardHinweis =>
      'Diese Karte zeigen, sobald die Kartenansicht das nächste Mal geöffnet wird';

  @override
  String einstKartenquellenStandardGesetzt(String name) {
    return '$name ist ab dem nächsten Öffnen der Karte die Standardansicht.';
  }

  @override
  String get einstKartenquellenUebernehmen => 'Übernehmen';

  @override
  String get einstKartenquellenUebernehmenHinweis =>
      'Diese Quelle als eigene Karte einschalten und als Standard merken';

  @override
  String einstKartenquellenUebernommen(String name) {
    return '$name ist eingeschaltet und ab dem nächsten Öffnen der Karte die Standardansicht.';
  }

  @override
  String get einstKartenquellenEintragen => 'Eintragen';

  @override
  String get einstKartenquellenEintragenHinweis =>
      'Diese Vorlage unten ins Formular schreiben – der Schlüssel fehlt dann noch';

  @override
  String einstKartenquellenEingetragen(String name) {
    return '$name steht unten im Formular. Trage deinen Schlüssel ein und speichere.';
  }

  @override
  String get aufgDatumsherkunftTitel => 'Herkunft der Aufnahmedaten';

  @override
  String get aufgDatumsherkunftText =>
      'Sieht in jeder Datei nach, ob wirklich ein Aufnahmedatum darin steht. Wo keines steht, stammt das Datum aus dem Dateisystem – also vom letzten Kopieren, nicht vom Auslösen. Diese Aufnahmen werden gekennzeichnet und aus Erinnerungen und Serien herausgehalten. Im selben Zug wird der Zeitzonenversatz gelesen, den jede vierte Datei trägt.';

  @override
  String get werkzPruefeDatumsherkunft =>
      'Prüfe, woher die Aufnahmedaten stammen …';

  @override
  String get werkzAlleDatumGeprueft =>
      'Bei allen Aufnahmen wurde schon nachgesehen.';

  @override
  String get infoDatumGeschaetzt => 'Datum geschätzt – die Datei trägt keines';

  @override
  String get infoDatumGeschaetztKurz => 'geschätzt';

  @override
  String get sucheDatumGeschaetzt => 'Nur mit geschätztem Datum';

  @override
  String get ortVorschlagTitel => 'Orte von Nachbarn';

  @override
  String get ortVorschlagErklaerung =>
      'Diese Aufnahmen tragen keinen Ort – aber die Aufnahmen kurz davor und danach tun es, und sie sind sich einig. Übernommene Orte werden als geerbt gekennzeichnet: Sie sind eine begründete Vermutung, keine Messung.';

  @override
  String get ortVorschlagKeine =>
      'Keine Aufnahme lässt sich über ihre Nachbarn verorten.';

  @override
  String ortVorschlagAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen',
      one: '1 Aufnahme',
    );
    return '$_temp0';
  }

  @override
  String ortVorschlagBegruendung(int nachbarn, int minuten) {
    String _temp0 = intl.Intl.pluralLogic(
      nachbarn,
      locale: localeName,
      other: '$nachbarn verortete Nachbarn',
      one: '1 verorteter Nachbar',
    );
    return '$_temp0, höchstens $minuten Minuten entfernt';
  }

  @override
  String ortVorschlagAlleUebernehmen(int n) {
    return 'Alle $n übernehmen';
  }

  @override
  String get ortVorschlagAlleFrageTitel => 'Alle Vorschläge übernehmen?';

  @override
  String ortVorschlagAlleFrage(int gruppen, int aufnahmen) {
    return '$gruppen Gruppen mit zusammen $aufnahmen Aufnahmen bekommen den Ort ihrer Nachbarn. Der Ort bleibt als geerbt gekennzeichnet und lässt sich einzeln wieder entfernen.';
  }

  @override
  String get ortVorschlagWerkzTitel => 'Orte von Nachbarn erben';

  @override
  String get ortVorschlagWerkzText =>
      'Aufnahmen ohne Ort, deren zeitliche Nachbarn alle am selben Ort waren.';

  @override
  String get infoOrtGeerbt => 'Von den Nachbaraufnahmen geerbt';

  @override
  String get aufgVideobilderTitel => 'Videos: mehr als ein Standbild';

  @override
  String get aufgVideobilderText =>
      'Ein Video wurde bisher aus einem einzigen Standbild ausgewertet. Ab zehn Sekunden Laufzeit werden bis zu fünf über die Länge verteilte Bilder ausgewertet – für die Suche, die Schlagwörter und die Gesichter. Die Bilder werden nicht aufgehoben.';

  @override
  String get werkzVideobilder => 'Werte weitere Standbilder aus …';

  @override
  String get werkzAlleVideobilder =>
      'Bei allen Videos wurde schon nachgesehen.';

  @override
  String get suchoptIso => 'ISO';

  @override
  String get startFehlerTitel => 'Die Bibliothek konnte nicht geöffnet werden';

  @override
  String get startFehlerText =>
      'Photo Vault ist beim Start auf einen Fehler gestoßen. Die technischen Einzelheiten helfen bei der Fehlersuche.';

  @override
  String get startFehlerErneut => 'Erneut versuchen';

  @override
  String get befehlspaletteTitel => 'Suchen und springen';

  @override
  String get befehlspaletteHinweis =>
      'Bereich, Person, Album, Ort, Reise oder Schlagwort';

  @override
  String get befehlspaletteLeer => 'Nichts Passendes gefunden';

  @override
  String get befehlspalettePraefixe =>
      '@ Personen · # Schlagwörter · / Alben · > Befehle';

  @override
  String get befehlspaletteBefehle => 'Befehle';

  @override
  String get befehlspaletteSchlagwoerter => 'Schlagwörter';

  @override
  String get befehlspaletteLand => 'Land';

  @override
  String get befehlspaletteIntelligent => 'Intelligentes Album';

  @override
  String befehlspaletteGeteilt(String name) {
    return 'Geteilt von $name';
  }

  @override
  String befehlspaletteSatz(String text) {
    return '„$text“ als Satz suchen';
  }

  @override
  String get kuerzelBefehlspalette =>
      'Suchen und springen: Bereiche, Personen, Alben, Orte';

  @override
  String get gesundheitTitel => 'Bibliothekszustand';

  @override
  String get gesundheitWerkzeugText =>
      'Sicherung, Datenbank, Speicher und lokale Modelle gemeinsam prüfen.';

  @override
  String get gesundheitEinleitung =>
      'Hier stehen die Punkte, die darüber entscheiden, ob die Bibliothek vollständig, gesichert und arbeitsbereit ist.';

  @override
  String get gesundheitAktualisieren => 'Zustand aktualisieren';

  @override
  String get gesundheitDatenbank => 'Datenbank';

  @override
  String get gesundheitDatenbankOk =>
      'SQLite meldet keine strukturellen Fehler.';

  @override
  String get gesundheitDatenbankFehler =>
      'SQLite hat einen strukturellen Fehler gemeldet.';

  @override
  String get gesundheitIntegritaetOeffnen => 'Dateien vollständig prüfen';

  @override
  String get gesundheitSicherung => 'Automatische Sicherung';

  @override
  String get gesundheitSicherungAus =>
      'Die automatische Sicherung ist ausgeschaltet.';

  @override
  String get gesundheitSicherungNie =>
      'Die automatische Sicherung ist eingerichtet, aber noch nie erfolgreich gelaufen.';

  @override
  String gesundheitLetzteSicherung(String datum) {
    return 'Letzter erfolgreicher Lauf: $datum';
  }

  @override
  String gesundheitSicherungOffen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen warten auf die Sicherung.',
      one: '1 Aufnahme wartet auf die Sicherung.',
      zero: 'Alle aktuellen Aufnahmen sind gesichert.',
    );
    return '$_temp0';
  }

  @override
  String get gesundheitSpeicher => 'Speicherbelegung';

  @override
  String get gesundheitSpeicherWirdGezaehlt => 'wird gezählt …';

  @override
  String gesundheitMedien(int fotos, int videos) {
    return '$fotos Fotos, $videos Videos';
  }

  @override
  String get gesundheitModelle => 'Lokale Funktionen';

  @override
  String gesundheitModelleStand(int bereit, int gesamt) {
    return '$bereit von $gesamt lokalen Daten- und KI-Funktionen sind bereit.';
  }

  @override
  String get gesundheitOrteTitel => 'Orte zum Erben';

  @override
  String gesundheitOrteOffen(int anzahl) {
    return '$anzahl Aufnahme(n) ohne Ort haben einen verorteten Nachbarn in zeitlicher Nähe.';
  }

  @override
  String get gesundheitOrteAnsehen => 'Vorschläge ansehen';

  @override
  String get gesundheitGesichterTitel => 'Gesichter ohne Person';

  @override
  String gesundheitGesichterOffen(int anzahl) {
    return '$anzahl erkannte(s) Gesicht(er) gehören noch zu niemandem. Unter Personen lassen sie sich in Gruppen zuordnen.';
  }

  @override
  String get gesundheitGesichterZuordnen => 'Zu den Personen';

  @override
  String get gesundheitDatumTitel => 'Fragwürdige Aufnahmedaten';

  @override
  String gesundheitDatumOffen(int anzahl) {
    return '$anzahl Aufnahme(n) tragen einen Zeitstempel auf voller Stunde – bei einem echten Auslösezeitpunkt wären das rund zwei. Der Lauf sieht in der Datei nach, was wirklich dort steht.';
  }

  @override
  String get gesundheitDatumPruefen => 'Datumsherkunft prüfen';

  @override
  String get gesundheitVideobilderTitel => 'Videos aus einem Standbild';

  @override
  String gesundheitVideobilderOffen(int anzahl) {
    return '$anzahl Video(s) sind länger als zehn Sekunden und werden trotzdem nur nach ihrem ersten Standbild durchsucht.';
  }

  @override
  String get gesundheitVideobilderHolen => 'Weitere Standbilder holen';

  @override
  String get stufeWiedererkennung => 'Wiedererkennung';

  @override
  String get aufgWiedererkennungTitel => 'Wer könnte das sein?';

  @override
  String get aufgWiedererkennungText =>
      'Vergleicht namenlose Gesichter mit den benannten Personen und schlägt vor, wer zu sehen sein könnte. Zugeordnet wird nichts – das bleibt Ihre Entscheidung.';

  @override
  String get werkzWiedererkennung => 'Gesichter vergleichen';

  @override
  String get werkzAlleVerglichen => 'Alle Gesichter sind bereits verglichen.';

  @override
  String get gesundheitVorschlaegeTitel => 'Erkannte Gesichter warten';

  @override
  String gesundheitVorschlaegeOffen(int anzahl) {
    return '$anzahl namenlose(s) Gesicht(er) ähneln einer benannten Person genug für einen Vorschlag.';
  }

  @override
  String get gesundheitVorschlaegeAnsehen => 'Vorschläge ansehen';

  @override
  String get vorschlaegeTitel => 'Wer könnte das sein?';

  @override
  String get vorschlaegeEinleitung =>
      'Vorgeschlagen, nicht zugeordnet. Sie sehen je Person, was die Erkennung gefunden hat, und entscheiden.';

  @override
  String vorschlaegeAnzahl(int anzahl) {
    return '$anzahl Vorschlag/Vorschläge';
  }

  @override
  String get vorschlaegeKeine => 'Zurzeit gibt es keine Vorschläge.';

  @override
  String get vorschlaegeBeiseite => 'Beiseitegelegte einbeziehen';

  @override
  String get vorschlaegeBeiseiteHinweis =>
      'Sie haben diese Gesichter einmal weggelegt – damals gab es die heutigen Personen zum Teil noch nicht. Hier steht, was die Erkennung darin jetzt findet.';

  @override
  String get vorschlaegeBeiseiteLeer =>
      'Unter den beiseitegelegten Gesichtern findet die Erkennung nichts.';

  @override
  String get vorschlaegeLaufHinweis =>
      'Noch nichts verglichen. Der Lauf „Wer könnte das sein?“ füllt diese Liste.';

  @override
  String get gesundheitBeiseiteTitel =>
      'Beiseitegelegte Gesichter, nie verglichen';

  @override
  String gesundheitBeiseiteOffen(int anzahl) {
    return '$anzahl beiseitegelegte(s) Gesicht(er) wurden nie mit Ihren benannten Personen verglichen – weggelegt wurde, bevor es diese Personen gab.';
  }

  @override
  String get gesundheitBeiseiteAnsehen => 'Nachsehen';

  @override
  String get vorschlaegeJetztVergleichen => 'Jetzt vergleichen';

  @override
  String vorschlaegeBeiseiteNieVerglichen(int anzahl) {
    return '$anzahl beiseitegelegte(s) Gesicht(er) wurden noch nie verglichen. Der Durchgang ändert nichts – er sagt nur, wer darunter zu einer benannten Person passen könnte.';
  }

  @override
  String get vorschlaegeLaeuft => 'Der Durchgang läuft …';

  @override
  String get vorschlaegeTermineTitel => 'Termine als Album';

  @override
  String get vorschlaegeTermineText =>
      'Aus dem Familienkalender: Termine mit mehreren Fotos, zu denen es noch kein Album gibt.';

  @override
  String vorschlaegeTerminFotos(String zeitraum, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return '$zeitraum · $_temp0';
  }

  @override
  String get vorschlaegeTerminAnlegen => 'Als Album anlegen';

  @override
  String vorschlaegeTerminAngelegt(String name) {
    return 'Album „$name“ angelegt';
  }

  @override
  String get datenschutzExportTitel => 'Datenschutzexport';

  @override
  String get datenschutzExportText =>
      'JPEG bis 2048 Pixel, ohne EXIF, GPS oder XMP; bekannte Gesichter und erkannte Kennzeichen werden lokal unkenntlich gemacht.';

  @override
  String datenschutzAusgelassen(int anzahl) {
    return '$anzahl Aufnahme(n) ausgelassen: Videos und nicht renderbare Bilder lassen sich nicht von ihren Metadaten befreien.';
  }

  @override
  String wasserzeichenAusgelassen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen ausgelassen',
      one: '1 Aufnahme ausgelassen',
    );
    return '$_temp0: Videos und Bilder, die sich nicht rendern lassen, bekommen kein Wasserzeichen.';
  }

  @override
  String privatzoneAusgelassen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen aus einer Privatzone ausgelassen',
      one: '1 Aufnahme aus einer Privatzone ausgelassen',
    );
    return '$_temp0: Aus Videos und Bildern, die sich nicht rendern lassen, lässt sich der Ort nicht entfernen.';
  }

  @override
  String exportNurGespeicherteFassung(int anzahl, int kante) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl entwickelte Fotos kamen in ihrer gespeicherten Fassung',
      one: '1 entwickeltes Foto kam in seiner gespeicherten Fassung',
    );
    return '$_temp0 (höchstens $kante px): Die Entwicklung liess sich nicht aus dem Original rechnen, etwa weil das Original, eine Maske oder die Farbtabelle fehlt.';
  }

  @override
  String get heikelTitel => 'Vor dem Teilen ansehen';

  @override
  String heikelText(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n Fotos könnten heikel sein – etwa ohne Kleidung oder Kinder in Badekleidung. Wer sie bekommt, kann sie weitergeben.',
      one:
          '1 Foto könnte heikel sein – etwa ohne Kleidung oder ein Kind in Badekleidung. Wer es bekommt, kann es weitergeben.',
    );
    return '$_temp0';
  }

  @override
  String get heikelHinweis =>
      'Die Prüfung ist nur ein Hinweis und kann sich irren. Gemerkt wird nur „Trotzdem teilen“ – bei diesen Fotos wird danach nicht mehr gefragt, auch nicht im Browser und auf dem Telefon.';

  @override
  String get heikelTrotzdem => 'Trotzdem teilen';

  @override
  String get heikelWeglassen => 'Weglassen';

  @override
  String get heikelNichtsUebrig =>
      'Ohne die heiklen Fotos bleibt nichts zum Teilen.';

  @override
  String get sicherTeilenTitel => 'Verschlüsseltes Austauschpaket';

  @override
  String get sicherTeilenText =>
      'Originale und Dateinamen in einer passwortgeschützten .pvshare-Datei weitergeben.';

  @override
  String get sicherTeilenZiel => 'Austauschpaket speichern';

  @override
  String get sicherTeilenPassphraseTitel => 'Passphrase für das Austauschpaket';

  @override
  String get sicherTeilenPassphraseWarnung =>
      'Wer das Paket öffnen soll, braucht diese Passphrase – ohne sie lässt es sich nicht entschlüsseln. Gib sie auf einem anderen Weg weiter als das Paket selbst.';

  @override
  String get sicherTeilenDateiname => 'PhotoVault-Austausch.pvshare';

  @override
  String sicherTeilenFertig(String pfad) {
    return 'Verschlüsseltes Austauschpaket gespeichert: $pfad';
  }

  @override
  String sicherTeilenFehler(String fehler) {
    return 'Austauschpaket konnte nicht erstellt werden: $fehler';
  }

  @override
  String get einstPrivateMetadatenTitel => 'Private Metadaten schützen';

  @override
  String get einstPrivateMetadatenText =>
      'Entfernt bei neu gesperrten Aufnahmen Dateiname, Datum, Standort, Beschreibung, Schlagwörter und Albumzuordnungen aus der lesbaren Datenbank. Die Angaben werden mit dem Tresorschlüssel verschlüsselt und beim dauerhaften Entsperren wiederhergestellt.';

  @override
  String get gesundheitBereinigen => 'Temporäre Dateien bereinigen';

  @override
  String gesundheitBereinigt(int anzahl, String groesse) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl temporäre Dateien entfernt ($groesse).',
      one: '1 temporäre Datei entfernt ($groesse).',
      zero: 'Keine temporären Reste gefunden.',
    );
    return '$_temp0';
  }

  @override
  String get sicherTeilenImportTitel => 'Austauschpaket öffnen';

  @override
  String get sicherTeilenImportText =>
      'Eine passwortgeschützte .pvshare-Datei prüfen, entschlüsseln und in diese Bibliothek importieren.';

  @override
  String get sicherTeilenImportPassphrase => 'Passphrase des Austauschpakets';

  @override
  String sicherTeilenImportFertig(int importiert, int duplikate) {
    return '$importiert Aufnahmen importiert, $duplikate Duplikate übersprungen.';
  }

  @override
  String sicherTeilenImportFehler(String fehler) {
    return 'Austauschpaket konnte nicht geöffnet werden: $fehler';
  }

  @override
  String get gesundheitModellwechselTitel => 'KI-Ergebnisse aktualisieren';

  @override
  String gesundheitModellwechselText(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl Verarbeitungen stammen von älteren Fassungen der Modelle oder der Auswertung.',
      one:
          'Eine Verarbeitung stammt von einer älteren Fassung des Modells oder der Auswertung.',
    );
    return '$_temp0 Die bisherigen Ergebnisse bleiben sichtbar, bis Sie die jeweilige Aufgabe vollständig neu ausführen.';
  }

  @override
  String get gesundheitModellwechselAufgaben => 'Aufgaben öffnen';

  @override
  String get einstBackupGenerationenTitel => 'Wiederherstellungspunkte';

  @override
  String get einstBackupGenerationenText =>
      'Das automatische Backup bewahrt die sieben jüngsten verschlüsselten Datenbankstände auf. Originale liegen weiterhin nur einmal im gemeinsamen verschlüsselten Datenbestand.';

  @override
  String get einstBackupWiederherstellungspunktTitel =>
      'Wiederherstellungspunkt wählen';

  @override
  String get einstBackupAktuellerStand => 'Aktueller Stand';

  @override
  String get einstBackupAktuellerStandText =>
      'Den neuesten Datenbankstand des Backups wiederherstellen.';

  @override
  String einstBackupGenerationZeit(String datum) {
    return 'Gesichert am $datum';
  }

  @override
  String get einstBackupGenerationText =>
      'Datenbankstand; die verschlüsselten Originale werden gemeinsam verwendet.';

  @override
  String get sicherTeilenAblaufTitel => 'Freigabe begrenzen?';

  @override
  String get sicherTeilenAblaufText =>
      'Optional lehnt Photo Vault dieses Austauschpaket nach einem Datum ab. Die Frist steht verschlüsselt im Paket; sie hält einen ehrlichen Empfänger davon ab, es später noch einzuspielen – gegen jemanden, der das Paket samt Passphrase behält und seine Uhr stellt, schützt sie nicht.';

  @override
  String get sicherTeilenAblaufSetzen => 'Datum festlegen';

  @override
  String get sicherTeilenOhneAblauf => 'Ohne Ablauf';

  @override
  String get sicherTeilenAblaufDatum => 'Ablaufdatum auswählen';

  @override
  String get sicherTeilenImportAbgelaufen =>
      'Dieses Austauschpaket ist abgelaufen und wurde nicht importiert.';

  @override
  String get kontaktblattTitel => 'Kontaktblatt als PDF';

  @override
  String get kontaktblattText =>
      'Druckbare Übersicht mit Vorschaubildern und Aufnahmedatum erstellen.';

  @override
  String get kontaktblattZiel => 'Kontaktblatt speichern';

  @override
  String get kontaktblattDateiname => 'PhotoVault-Kontaktblatt.pdf';

  @override
  String get kontaktblattLeer =>
      'Keine ausgewählte Aufnahme lässt sich für ein Kontaktblatt darstellen.';

  @override
  String kontaktblattFertig(int enthalten, int ausgelassen) {
    return 'Kontaktblatt gespeichert: $enthalten Aufnahmen, $ausgelassen ausgelassen.';
  }

  @override
  String kontaktblattFehler(String fehler) {
    return 'Kontaktblatt konnte nicht erstellt werden: $fehler';
  }

  @override
  String get unerreichbarTitel => 'Bibliothek nicht erreichbar';

  @override
  String unerreichbarText(String name) {
    return 'Photo Vault kann die Bibliothek „$name“ gerade nicht öffnen. Ist das Laufwerk angeschlossen?\n\nUnter macOS muss der Ordner nach dem Wechsel auf die neue Programmkennung außerdem einmal neu freigegeben werden. Dabei bleibt alles, wie es ist – es wird nur der Zugriff erneuert.';
  }

  @override
  String get unerreichbarFreigeben => 'Ordner freigeben …';

  @override
  String unerreichbarDialog(String name) {
    return 'Ordner der Bibliothek „$name“ wählen';
  }

  @override
  String get unerreichbarStandard => 'Standardbibliothek öffnen';

  @override
  String get unerreichbarNochImmer =>
      'Die Bibliothek ist weiterhin nicht erreichbar.';

  @override
  String get unerreichbarKeineBibliothek =>
      'In diesem Ordner liegt keine Bibliothek (keine library.sqlite). Bitte den Ordner wählen, in dem die Bibliothek liegt – nicht den darüber oder darunter.';

  @override
  String get fruehereTitel => 'Bisherige Daten freigeben';

  @override
  String get fruehereText =>
      'Diese Fassung von Photo Vault hat eine neue Programmkennung. Deine Bibliothek, die Einstellungen und die Modelle liegen noch im Ordner der bisherigen Fassung, und das System gibt ihn erst frei, wenn du ihn einmal auswählst.\n\nDer folgende Dialog zeigt den Ordner schon. Klicke darin nichts an und bestätige direkt mit „Öffnen“. Photo Vault benennt den Ordner dann nur um: Es wird nichts kopiert und nichts gelöscht.';

  @override
  String get fruehereTextAndere =>
      'Die Daten der bisherigen Fassung liegen noch im unten genannten Ordner, aber Photo Vault darf ihn nicht lesen. Prüfe die Zugriffsrechte des Ordners und versuche es dann erneut.';

  @override
  String fruehereFehler(String fehler) {
    return 'Das hat nicht geklappt: $fehler';
  }

  @override
  String get fruehereFreigeben => 'Ordner freigeben …';

  @override
  String get fruehereDialog =>
      'Den angezeigten Ordner direkt mit „Öffnen“ bestätigen';

  @override
  String get fruehereAndererOrdner =>
      'Das war ein anderer Ordner. Bitte im Dialog nichts anklicken und den angezeigten Ordner direkt mit „Öffnen“ bestätigen.';

  @override
  String get fruehereGescheitert =>
      'Der Ordner ist freigegeben, ließ sich aber nicht übernehmen. Die Daten liegen unverändert am bisherigen Ort.';

  @override
  String get fruehereNeuBeginnen => 'Ohne die bisherigen Daten beginnen';

  @override
  String get fruehereNeuFrage => 'Ohne die bisherigen Daten beginnen?';

  @override
  String get fruehereNeuText =>
      'Photo Vault beginnt dann mit einer leeren Bibliothek und fragt nicht wieder. Die bisherigen Daten bleiben unverändert am alten Ort. Eine Bibliothek darin kannst du später in den Einstellungen unter „Bibliotheken“ mit „Bibliothek hinzufügen…“ öffnen.';

  @override
  String get fruehereNeuBestaetigen => 'Neu beginnen';

  @override
  String get stammbaumAnsichtLebensbaum => 'Lebensbaum';

  @override
  String get lebensbaumVorfahren => 'Vorfahren';

  @override
  String get lebensbaumNachkommen => 'Nachkommen';

  @override
  String get lebensbaumPaar => 'Paar';

  @override
  String get lebensbaumFamilie => 'Familie';

  @override
  String get lebensbaumKeineFamilie =>
      'Für diese Person sind noch keine Verwandten eingetragen. Füge oben rechts Eltern, Geschwister, einen Partner oder Kinder hinzu.';

  @override
  String lebensbaumUntertitelFamilie(String name) {
    return 'Die Familie von $name';
  }

  @override
  String get lebensbaumStilPergament => 'Pergament';

  @override
  String get lebensbaumStilLandschaft => 'Landschaft';

  @override
  String get lebensbaumStilWappen => 'Wappen';

  @override
  String get lebensbaumStilGold => 'Gold';

  @override
  String lebensbaumGenerationen(int anzahl) {
    return '$anzahl Generationen';
  }

  @override
  String lebensbaumFamilieOben(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Generationen darüber',
      one: '1 Generation darüber',
      zero: 'Keine Generation darüber',
    );
    return '$_temp0';
  }

  @override
  String lebensbaumFamilieUnten(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Generationen darunter',
      one: '1 Generation darunter',
      zero: 'Keine Generation darunter',
    );
    return '$_temp0';
  }

  @override
  String get lebensbaumKreisLinie => 'Nur die direkte Linie';

  @override
  String get lebensbaumKreisGeschwister => 'Mit Geschwistern';

  @override
  String get lebensbaumKreisAlle => 'Mit angeheirateten Familien';

  @override
  String get stammbaumKreisCousins => 'Mit Cousins und Cousinen';

  @override
  String get stammbaumKreisCousinsZweitenGrades => 'Mit Cousins 2. Grades';

  @override
  String get stammbaumNachOben => 'Nach oben';

  @override
  String get stammbaumNachUnten => 'Nach unten';

  @override
  String get stammbaumKreis => 'Kreis';

  @override
  String get lebensbaumFamilieNichtsImAusschnitt =>
      'In dieser Auswahl steht niemand außer der Person in der Mitte. Wähle mehr Generationen oder einen weiteren Kreis.';

  @override
  String get fotobuchTitel => 'Fotobuch (PDF)';

  @override
  String get fotobuchText =>
      'Druckfertig in 300 dpi, mit 1, 2 oder 4 Fotos je Seite und Bildunterschriften';

  @override
  String get fotobuchAlsPdf => 'Als Fotobuch (PDF)';

  @override
  String get fotobuchDateiname => 'Fotobuch.pdf';

  @override
  String get fotobuchGestalten => 'Fotobuch gestalten';

  @override
  String get fotobuchTitelseite => 'Titel';

  @override
  String get fotobuchTitelseiteHinweis =>
      'Leer lassen für ein Buch ohne Titelseite';

  @override
  String get fotobuchFormat => 'Format';

  @override
  String get fotobuchA4Hoch => 'A4 hoch';

  @override
  String get fotobuchA4Quer => 'A4 quer';

  @override
  String get fotobuchQuadrat => '21 × 21 cm';

  @override
  String get fotobuchJeSeite => 'Fotos je Seite';

  @override
  String get fotobuchUnterschrift => 'Bildunterschrift';

  @override
  String get fotobuchMitDatum => 'Datum';

  @override
  String get fotobuchMitOrt => 'Ort';

  @override
  String get fotobuchMitPersonen => 'Personen';

  @override
  String get fotobuchMitBeschreibung => 'Beschreibung';

  @override
  String get fotobuchErstellen => 'PDF erstellen';

  @override
  String get fotobuchSpeichern => 'Fotobuch speichern';

  @override
  String get fotobuchWirdErstellt => 'Fotobuch wird erstellt …';

  @override
  String fotobuchUmfang(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return '$_temp0';
  }

  @override
  String fotobuchUmJahr(int jahr) {
    final intl.NumberFormat jahrNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String jahrString = jahrNumberFormat.format(jahr);

    return 'um $jahrString';
  }

  @override
  String fotobuchFertig(String datei, int seiten) {
    String _temp0 = intl.Intl.pluralLogic(
      seiten,
      locale: localeName,
      other: '$seiten Seiten',
      one: '1 Seite',
    );
    return 'Fotobuch gespeichert: $datei, $_temp0.';
  }

  @override
  String fotobuchGekuerzt(int anzahl) {
    return 'Ein Fotobuch fasst höchstens $anzahl Fotos; die ersten $anzahl sind darin.';
  }

  @override
  String fotobuchUebersprungen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen blieben draußen',
      one: '1 Aufnahme blieb draußen',
    );
    return '$_temp0 (Videos, gesperrte oder nicht lesbare Dateien).';
  }

  @override
  String get fotobuchKeineFotos =>
      'Keine Fotos für ein Fotobuch – Videos und gesperrte Aufnahmen bleiben draußen.';

  @override
  String get fotobuchAbgebrochen => 'Fotobuch abgebrochen.';

  @override
  String fotobuchFehler(String fehler) {
    return 'Das Fotobuch ließ sich nicht erstellen: $fehler';
  }

  @override
  String get fotobuchWasserzeichenOhne => 'Ohne';

  @override
  String fotobuchWasserzeichenAusVorgabe(String name) {
    return 'Aus der Vorgabe „$name“';
  }

  @override
  String get fotobuchWasserzeichenEigenes => 'Eigenes';

  @override
  String get fotobuchWasserzeichenHinweis =>
      'Wird in jedes Foto des Buches eingerechnet.';

  @override
  String get suchePlatzhalterTranskript => 'z.B. „Geburtstag“, „Hamburg“ …';

  @override
  String get suchoptTypTranskript => 'Gesprochenes (Videos)';

  @override
  String get suchoptNachTranskript => 'Suche nach Gesprochenem in Videos';

  @override
  String get suchoptHintTranskript => 'z.B. \"Geburtstag\", \"Kuchen\" …';

  @override
  String get suchePlatzhalterUeberall => 'Name, Ort, Person, Schlagwort …';

  @override
  String get suchoptTypUeberall => 'Überall';

  @override
  String get suchoptNachUeberall =>
      'Suche überall – Namen, Beschreibungen, Text im Foto, Schlagwörter, Orte und Personen';

  @override
  String get suchoptHintUeberall => 'z.B. „Anna Rom“ …';

  @override
  String get suchoptTranskriptFehlt =>
      'Spracherkennung nicht verfügbar – Modell fehlt (siehe Einstellungen → KI-Modelle).';

  @override
  String get stufeSpracherkennung => 'Spracherkennung';

  @override
  String get aufgTranskripteTitel => 'Gesprochenes in Videos';

  @override
  String get aufgTranskripteText =>
      'Hört, was in Videos gesagt wird, und macht es durchsuchbar. Bei langen Videos die erste halbe Stunde.';

  @override
  String get aufgSprachmodell => 'das Spracherkennungs-Modell';

  @override
  String get werkzHoereVideos => 'Höre Videos ab …';

  @override
  String get werkzKeineVideos => 'Keine Videos gefunden.';

  @override
  String get werkzAlleVideosGehoert => 'Alle Videos sind schon abgehört.';

  @override
  String get modellWhisperTitel => 'Spracherkennung – Whisper small';

  @override
  String get modellWhisperText =>
      'Hört, was in Videos gesprochen wird, und macht es über die Suche auffindbar – auf Deutsch, Englisch und rund 100 weiteren Sprachen. Läuft vollständig auf diesem Rechner.';

  @override
  String get modellWhisperLizenz =>
      'Apache-2.0 (Basis: openai/whisper-small, ONNX-Port: onnx-community)';

  @override
  String get infoGesprochen => 'Gesprochen';

  @override
  String get lebensbaumDrucken => 'Lebensbaum als PDF';

  @override
  String get lebensbaumPortraitsAn => 'Porträts zeigen';

  @override
  String get lebensbaumPortraitsAus => 'Porträts ausblenden';

  @override
  String lebensbaumTitel(String name) {
    return 'Stammbaum der Familie $name';
  }

  @override
  String get lebensbaumTitelOhneName => 'Stammbaum';

  @override
  String lebensbaumTitelKurz(String name) {
    return 'Familie $name';
  }

  @override
  String lebensbaumUntertitelVorfahren(String name) {
    return 'Die Vorfahren von $name';
  }

  @override
  String lebensbaumUntertitelNachkommen(String name) {
    return 'Die Nachkommen von $name';
  }

  @override
  String get lebensbaumKeineVorfahren =>
      'Für diese Person sind noch keine Vorfahren eingetragen. Der Lebensbaum wächst aus ihr nach oben – füge oben rechts einen Elternteil hinzu.';

  @override
  String get lebensbaumKeineNachkommen =>
      'Für diese Person sind noch keine Kinder eingetragen. Der Lebensbaum wächst aus ihr nach oben – füge oben rechts ein Kind hinzu.';

  @override
  String lebensbaumAusgelassen(int anzahl) {
    return '$anzahl weitere Personen haben im Bild keinen Platz mehr. Weniger Generationen zeigen, oder eine Person darüber antippen, damit sie an den Stamm rückt.';
  }

  @override
  String get familientageTitel => 'Familientage';

  @override
  String get familientagHeute => 'Heute';

  @override
  String get familientagMorgen => 'Morgen';

  @override
  String familientagInTagen(int tage) {
    return 'In $tage Tagen';
  }

  @override
  String familientagGeburtstag(String name, int jahre) {
    return '$name wird $jahre';
  }

  @override
  String familientagGeburtstagVerstorben(String name, int jahre) {
    return '$name wäre $jahre geworden';
  }

  @override
  String familientagTodestag(String name, int jahre) {
    String _temp0 = intl.Intl.pluralLogic(
      jahre,
      locale: localeName,
      other: '$name starb vor $jahre Jahren',
      one: '$name starb vor einem Jahr',
    );
    return '$_temp0';
  }

  @override
  String familientagHochzeitstag(String namen, int jahre) {
    return '$jahre. Hochzeitstag von $namen';
  }

  @override
  String get entwLupe => 'Lupe (dreifach)';

  @override
  String get entwAnsicht =>
      'Ansicht: einpassen, 100 % oder 200 % des gespeicherten Bildes';

  @override
  String get entwAnsichtEinpassen => 'Einpassen';

  @override
  String get entwAnsicht100 => '100 %';

  @override
  String get entwAnsicht200 => '200 %';

  @override
  String get entwAnsichtHinweis =>
      'Ziehen verschiebt den Ausschnitt · Doppelklick passt ein';

  @override
  String get entwAnsichtOhneMasse =>
      'Pixelansicht nicht möglich: Die Bildgrösse ist nicht bekannt';

  @override
  String get diashowAlsVideo => 'Als Video speichern';

  @override
  String get diashowSpeichern => 'Diashow als Video speichern';

  @override
  String get diashowWirdErstellt => 'Video wird erstellt …';

  @override
  String diashowUmfang(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return '$_temp0';
  }

  @override
  String get diashowKeineFotos =>
      'Hier sind keine Fotos, aus denen sich eine Diashow machen ließe – Videos und gesperrte Aufnahmen bleiben draußen.';

  @override
  String diashowGekuerzt(int anzahl) {
    return 'Eine Diashow zeigt höchstens $anzahl Fotos; die ersten $anzahl sind darin.';
  }

  @override
  String jahresrueckblickTitel(int jahr) {
    return 'Dein Jahr $jahr';
  }

  @override
  String get jahresrueckblickUntertitel =>
      'In Zahlen und Bildern – mit Personen, Reisen und den besten Fotos';

  @override
  String get jahresrueckblickVorjahr => 'Vorjahr';

  @override
  String get jahresrueckblickFolgejahr => 'Folgejahr';

  @override
  String jahresrueckblickLeer(int jahr) {
    return 'Aus $jahr gibt es keine Aufnahmen.';
  }

  @override
  String get jahresrueckblickFotos => 'Fotos';

  @override
  String get jahresrueckblickVideos => 'Videos';

  @override
  String get jahresrueckblickTage => 'Tage mit Fotos';

  @override
  String get jahresrueckblickLaender => 'Länder';

  @override
  String get jahresrueckblickOrte => 'Orte';

  @override
  String get jahresrueckblickStaerksterMonat => 'stärkster Monat';

  @override
  String get jahresrueckblickAuswahl => 'Die besten Fotos';

  @override
  String get jahresrueckblickPersonen => 'Am häufigsten dabei';

  @override
  String get jahresrueckblickReisen => 'Reisen';

  @override
  String jahresrueckblickAufnahmen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen',
      one: '1 Aufnahme',
    );
    return '$_temp0';
  }

  @override
  String jahresrueckblickUmfang(int fotos, int tage) {
    return '$fotos Fotos an $tage Tagen';
  }

  @override
  String jahresendeFotos(int anzahl) {
    final intl.NumberFormat anzahlNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahlString Fotos',
      one: '1 Foto',
    );
    return '$_temp0';
  }

  @override
  String jahresendeVideos(int anzahl) {
    final intl.NumberFormat anzahlNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahlString Videos',
      one: '1 Video',
    );
    return '$_temp0';
  }

  @override
  String jahresendeTage(int anzahl) {
    final intl.NumberFormat anzahlNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahlString Tage',
      one: '1 Tag',
    );
    return '$_temp0';
  }

  @override
  String jahresendeLaender(int anzahl) {
    final intl.NumberFormat anzahlNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahlString Länder',
      one: '1 Land',
    );
    return '$_temp0';
  }

  @override
  String get jahresendeText =>
      'Mit Höhepunkten, Jahresfilm und Collage „12 Monate“';

  @override
  String get jahresendeAnsehen => 'Ansehen';

  @override
  String jahresendeOeffnen(int jahr) {
    return 'Jahresrückblick $jahr öffnen';
  }

  @override
  String jahresendeAusblenden(int jahr) {
    return 'Für $jahr ausblenden';
  }

  @override
  String get jahresrueckblickJetzt =>
      'Rechtzeitig zum Jahreswechsel – mit Höhepunkten, Jahresfilm und Collage „12 Monate“';

  @override
  String get jahresrueckblickHoehepunkte => 'Höhepunkte';

  @override
  String get hoehepunktStaerksterTag => 'Tag mit den meisten Aufnahmen';

  @override
  String get hoehepunktTagZeigen => 'Die Aufnahmen dieses Tages zeigen';

  @override
  String get hoehepunktZumErstenMal => 'Zum ersten Mal in …';

  @override
  String hoehepunktErstmalsOrte(String orte) {
    return 'Neue Orte: $orte';
  }

  @override
  String hoehepunktWeitere(String namen, int anzahl) {
    return '$namen und $anzahl weitere';
  }

  @override
  String hoehepunktVorjahr(int jahr) {
    return 'Im Vergleich zu $jahr';
  }

  @override
  String hoehepunktVorjahrZahlen(int jahr, String zahlen) {
    return '$jahr: $zahlen';
  }

  @override
  String get hoehepunktPerson => 'Am häufigsten im Bild';

  @override
  String get hoehepunktReise => 'Längste Reise';

  @override
  String get jahresfilm => 'Jahresfilm';

  @override
  String get jahresfilmTooltip =>
      'Jahresfilm mit einem Kapitel je Monat als Video speichern';

  @override
  String get jahresfilmUntertitel => 'Ein Jahr in Bildern';

  @override
  String get jahresfilmWirdErstellt => 'Jahresfilm wird erstellt …';

  @override
  String get jahrescollage => '12 Monate';

  @override
  String get jahrescollageTooltip => 'Collage mit dem besten Foto jedes Monats';

  @override
  String get modellDdcolorTitel => 'Kolorieren (DDColor)';

  @override
  String get modellDdcolorText =>
      'Färbt alte Schwarzweiss-Fotos ein. Die Farbe rät das Modell aus dem, was im Bild zu sehen ist; die Schärfe bleibt die des Originals. Rund 130 MB, ein Foto dauert etwa eine Sekunde.';

  @override
  String get modellDdcolorLizenz =>
      'Apache 2.0 (DDColor, Kang u. a.), ONNX-Export von edgetools';

  @override
  String get aufgDdcolorModell => 'das DDColor-Modell';

  @override
  String get bearbKolorieren => 'Einfärben';

  @override
  String bearbKolorierenFehler(String grund) {
    return 'Einfärben fehlgeschlagen: $grund';
  }

  @override
  String get bearbNegativ => 'Negativ umkehren';

  @override
  String get bearbNegativFarbe => 'Farbe';

  @override
  String get bearbNegativSchwarzweiss => 'Schwarzweiß';

  @override
  String get bearbNegativMaskeAuto => 'Filmmaske automatisch bestimmen';

  @override
  String get bearbNegativPipette =>
      'Filmmaske mit der Pipette vom Filmrand nehmen';

  @override
  String get bearbNegativPipetteHinweis =>
      'Auf den unbelichteten Filmrand tippen';

  @override
  String get bearbNegativSchwarz => 'Schwarz';

  @override
  String get bearbNegativWeiss => 'Weiß';

  @override
  String get bearbNegativAnwenden => 'Umkehren';

  @override
  String bearbNegativFehler(String grund) {
    return 'Negativ umkehren fehlgeschlagen: $grund';
  }

  @override
  String get bearbRoteAugen => 'Rote Augen entfernen';

  @override
  String get bearbRoteAugenHinweis =>
      'Auf ein rotes Auge tippen, um es zu korrigieren; auf einen Kreis tippen, um ihn zu entfernen.';

  @override
  String get bearbRoteAugenOhneModell =>
      'Ohne Gesichtserkennung: auf die roten Augen tippen.';

  @override
  String get bearbRoteAugenKeinGesicht =>
      'Kein Gesicht erkannt: auf die roten Augen tippen.';

  @override
  String bearbRoteAugenGefunden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl rote Augen korrigiert.',
      one: '1 rotes Auge korrigiert.',
      zero: 'In den erkannten Gesichtern keine roten Augen gefunden.',
    );
    return '$_temp0';
  }

  @override
  String get bearbRoteAugenNichtsRot =>
      'An dieser Stelle ist kein rotes Auge zu finden.';

  @override
  String get bearbRoteAugenZurueck => 'Letzte Stelle zurücknehmen';

  @override
  String get bearbRoteAugenGroesse => 'Kreisgröße';

  @override
  String get bearbRoteAugenAnwenden => 'Korrigieren';

  @override
  String bearbRoteAugenFehler(String grund) {
    return 'Rote Augen entfernen fehlgeschlagen: $grund';
  }

  @override
  String auswRueckFavorit(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return '$_temp0 als Favorit markiert';
  }

  @override
  String auswRueckBewertung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return 'Bewertung für $_temp0 gesetzt';
  }

  @override
  String auswRueckFarbe(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return 'Farbmarkierung für $_temp0 gesetzt';
  }

  @override
  String auswRueckSchlagwort(String tag, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return '„$tag“ an $_temp0 vergeben';
  }

  @override
  String auswRueckAlbum(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return '$_temp0 ins Album gelegt';
  }

  @override
  String get suchOhnePerson => 'ohne Person';

  @override
  String get suchOhneSchlagwort => 'ohne Schlagwort';

  @override
  String get suchoptPersonenAusschliessen =>
      'Ein Tipp wählt eine Person, ein zweiter schließt sie aus („ohne“), ein dritter hebt beides auf.';

  @override
  String get suchoptOhneTagsHint => 'Ohne diese Schlagwörter …';

  @override
  String get soziogrammTitel => 'Wer mit wem';

  @override
  String get soziogrammLeer =>
      'Noch keine Verbindungen: Dafür müssen zwei benannte Personen auf mindestens zwei Fotos gemeinsam zu sehen sein.';

  @override
  String get soziogrammStaerkste => 'Die engsten Verbindungen';

  @override
  String soziogrammVerbindungenVon(String name) {
    return 'Mit $name auf Fotos';
  }

  @override
  String soziogrammGemeinsam(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return '$_temp0';
  }

  @override
  String get soziogrammHinweis =>
      'Je dicker die Linie, desto mehr gemeinsame Fotos. Ein Tipp auf eine Person zeigt ihre Verbindungen, ein Tipp auf eine Verbindung die gemeinsamen Fotos. Gezeigt werden die dreißig Personen mit den meisten Fotos.';

  @override
  String get dokumenteTitel => 'Ausweise und Karten';

  @override
  String get dokumenteEinleitung =>
      'Diese Fotos zeigen dem erkannten Text nach einen Ausweis, einen Pass, einen Führerschein oder eine Bankkarte. Im gesperrten Ordner sind sie verschlüsselt und nur mit PIN zu sehen. Ein Tipp wählt ab, ein Doppeltipp öffnet das Foto.';

  @override
  String get dokumenteKeine =>
      'Unter den Fotos mit erkanntem Text ist kein Ausweis und keine Karte, die offen liegt.';

  @override
  String dokumenteSperren(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos sperren',
      one: '1 Foto sperren',
    );
    return '$_temp0';
  }

  @override
  String get dokumenteVerwerfen => 'Nicht mehr vorschlagen';

  @override
  String dokumenteGesperrt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos liegen jetzt im gesperrten Ordner',
      one: '1 Foto liegt jetzt im gesperrten Ordner',
    );
    return '$_temp0';
  }

  @override
  String get dokumentArtReisepass => 'Reisepass';

  @override
  String get dokumentArtAusweis => 'Ausweis';

  @override
  String get dokumentArtFuehrerschein => 'Führerschein';

  @override
  String get dokumentArtAufenthaltstitel => 'Aufenthaltstitel';

  @override
  String get dokumentArtKarte => 'Bankkarte';

  @override
  String get dokumentGrundPruefzeile => 'Prüfzeile';

  @override
  String get dokumentGrundKartennummer => 'Kartennummer';

  @override
  String get dokumentGrundSchluesselwort => 'Aufdruck';

  @override
  String get gesundheitDokumenteTitel => 'Ausweise liegen offen';

  @override
  String gesundheitDokumenteOffen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl Fotos zeigen dem Text nach einen Ausweis oder eine Karte und liegen nicht im gesperrten Ordner.',
      one:
          '1 Foto zeigt dem Text nach einen Ausweis oder eine Karte und liegt nicht im gesperrten Ordner.',
    );
    return '$_temp0';
  }

  @override
  String get gesundheitDokumenteAnsehen => 'Ansehen';

  @override
  String get viewerVideobildSichern => 'Dieses Bild als Foto sichern';

  @override
  String viewerVideobildGesichert(String stelle) {
    return 'Bild bei $stelle als Foto gesichert – mit Datum und Ort des Videos';
  }

  @override
  String get viewerVideobildSchonDa =>
      'Genau dieses Bild ist schon als Foto gesichert.';

  @override
  String get viewerVideobildFehler =>
      'Aus dem Video ließ sich an dieser Stelle kein Bild greifen.';

  @override
  String get datierungTitel => 'Datierung festlegen';

  @override
  String get datierungOhneMonat => 'Monat unbekannt';

  @override
  String get datierungEinleitung =>
      'Diese Fotos tragen kein echtes Aufnahmedatum – geraten beim Import oder vom Scanner gesetzt – und sehen alt aus. Die Bildsuche schätzt daraus das Jahrzehnt. Angegeben ist eine Spanne; ist sie zu breit, weiß das Modell es nicht, und es gibt nichts zu übernehmen. Übernommen wird die Mitte des Jahres, und das Datum bleibt als geschätzt markiert.';

  @override
  String get datierungOhneModell =>
      'Für die Schätzung braucht es das Modell der Bildsuche (CLIP). Es lässt sich unter Einstellungen → KI-Modelle laden.';

  @override
  String get datierungKeine =>
      'Unter den Fotos ohne echtes Aufnahmedatum sieht keines alt aus.';

  @override
  String datierungUm(String jahr) {
    return 'um $jahr';
  }

  @override
  String datierungSpanne(String von, String bis) {
    return '$von bis $bis';
  }

  @override
  String datierungUnsicher(String von, String bis) {
    return 'zu unsicher ($von bis $bis)';
  }

  @override
  String datierungEingegrenzt(String namen) {
    return 'nach den Lebensdaten von $namen';
  }

  @override
  String get datierungUebernehmen => 'Übernehmen';

  @override
  String get datierungIstUebernommen => 'Übernommen';

  @override
  String datierungAlleUebernehmen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Schätzungen übernehmen',
      one: '1 Schätzung übernehmen',
    );
    return '$_temp0';
  }

  @override
  String datierungUebernommen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos zeitlich eingeordnet',
      one: '1 Foto zeitlich eingeordnet',
    );
    return '$_temp0';
  }

  @override
  String get werkzDatierungText =>
      'Schätzt für eingescannte und undatierte Fotos das Jahrzehnt – aus der Bildsuche, ohne neues Modell.';

  @override
  String get diashowMusikTitel => 'Musik unterlegen?';

  @override
  String get diashowMusikText =>
      'Ein Musikstück von der Platte läuft unter der Diashow – wiederholt, wenn es kürzer ist, sonst mit dem Video beendet, am Ende ausgeblendet. Das Stück wird nur in das Video geschrieben, nicht in die Bibliothek übernommen.';

  @override
  String get diashowOhneMusik => 'Ohne Musik';

  @override
  String get diashowMusikWaehlen => 'Musik wählen …';

  @override
  String get erinnerungenTitel => 'Erinnerungen';

  @override
  String get erinnerungenUntertitel =>
      'Die letzten zwei Wochen, was du dir gemerkt hast, und die schönsten Reisen';

  @override
  String get erinnerungenGemerkt => 'Gemerkt';

  @override
  String get erinnerungenLetzteTage => 'Die letzten zwei Wochen';

  @override
  String get erinnerungenKeine =>
      'An keinem der letzten vierzehn Tage gibt es Fotos aus früheren Jahren.';

  @override
  String erinnerungenTagVorJahren(String datum, int jahre) {
    String _temp0 = intl.Intl.pluralLogic(
      jahre,
      locale: localeName,
      other: 'vor $jahre Jahren',
      one: 'vor einem Jahr',
    );
    return '$datum · $_temp0';
  }

  @override
  String get erinnerungenMerken => 'Merken';

  @override
  String get erinnerungenVergessen => 'Nicht mehr merken';

  @override
  String get erinnerungenSchoensteReisen => 'Die schönsten Reisen';

  @override
  String erinnerungenReise(String name, String jahr, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Lieblingsfotos',
      one: '1 Lieblingsfoto',
    );
    return '$name $jahr · $_temp0';
  }

  @override
  String get karteAusschnittListe => 'Fotos im Ausschnitt';

  @override
  String karteImAusschnitt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos im Ausschnitt',
      one: '1 Foto im Ausschnitt',
      zero: 'Keine Fotos im Ausschnitt',
    );
    return '$_temp0';
  }

  @override
  String get karteAusschnittLeer =>
      'Hier liegt kein Foto. Die Liste folgt der Karte, sobald sie stillsteht.';

  @override
  String get karteAufKarteZeigen => 'Auf der Karte zeigen';

  @override
  String karteFilterSuche(String text) {
    return 'Suche „$text“';
  }

  @override
  String get karteFilterSuchergebnis => 'Suchergebnis';

  @override
  String karteFilterAlbum(String name) {
    return 'Album „$name“';
  }

  @override
  String karteFilterPerson(String name) {
    return 'Fotos von $name';
  }

  @override
  String get karteZeitraum => 'Zeitraum wählen';

  @override
  String karteZeitraumVonBis(String von, String bis) {
    return '$von – $bis';
  }

  @override
  String karteGefiltert(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Gefiltert: $anzahl Fotos',
      one: 'Gefiltert: 1 Foto',
      zero: 'Gefiltert: kein Foto',
    );
    return '$_temp0';
  }

  @override
  String get karteFilterAufheben => 'Alle Fotos zeigen';

  @override
  String get karteFilterLeer => 'In dieser Auswahl hat kein Foto einen Ort.';

  @override
  String get bearbKratzerSuchen => 'Kratzer und Staub suchen';

  @override
  String get bearbRadieren => 'Radierer: aus dem Vorschlag herausnehmen';

  @override
  String get bearbKratzerKeine => 'Keine Kratzer und kein Staub gefunden.';

  @override
  String bearbKratzerGefunden(int kratzer, int staub) {
    String _temp0 = intl.Intl.pluralLogic(
      kratzer,
      locale: localeName,
      other: '$kratzer Kratzer',
      one: '1 Kratzer',
      zero: 'keine Kratzer',
    );
    String _temp1 = intl.Intl.pluralLogic(
      staub,
      locale: localeName,
      other: '$staub Staubkörner',
      one: '1 Staubkorn',
      zero: 'kein Staub',
    );
    return 'Vorschlag: $_temp0, $_temp1. Prüfen, Falsches radieren, dann anwenden.';
  }

  @override
  String get sucheHerkunft => 'Herkunft';

  @override
  String get sucheHerkunftAlle => 'Alle';

  @override
  String get sucheHerkunftKamera => 'Aus einer Kamera';

  @override
  String get sucheHerkunftEmpfangen => 'Empfangen';

  @override
  String get viewerDrittelRaster => 'Drittel-Raster (R)';

  @override
  String get modellKratzerTitel => 'Kratzer finden (Old Photos)';

  @override
  String get modellKratzerText =>
      'Findet Kratzer, Knicke und Risse in eingescannten Fotos – im Bildeditor unter „Objekt entfernen“, gefüllt wird mit LaMa. Ohne dieses Modell sucht die App nur nach langen geraden Linien und Staub. 75 MB.';

  @override
  String get modellKratzerLizenz =>
      'MIT (Bringing Old Photos Back to Life, Microsoft), nach ONNX umgewandelt';

  @override
  String bearbKratzerModellGefunden(int stellen) {
    String _temp0 = intl.Intl.pluralLogic(
      stellen,
      locale: localeName,
      other: '$stellen Stellen',
      one: '1 Stelle',
    );
    return 'Vorschlag des Kratzer-Modells: $_temp0. Prüfen, Falsches radieren, dann anwenden.';
  }

  @override
  String aufgNeuSeitLauf(int anzahl) {
    return 'Neu seit dem letzten Lauf: $anzahl';
  }

  @override
  String get aufgAmServer =>
      'Diese Bibliothek ist mit einem Server verbunden – dort läuft diese Arbeit.';

  @override
  String get nurOhneServer =>
      'Geht in einer mit dem Server verbundenen Bibliothek noch nicht: Es ändert Dateien, und die liegen beim Server.';

  @override
  String get serverTitel => 'Server';

  @override
  String get einstBeschrServer =>
      'Mit einem eigenen Photo-Vault-Server verbinden, die Bibliothek dorthin umziehen';

  @override
  String get serverErklaerung =>
      'Mit einem eigenen Photo-Vault-Server liegt die Bibliothek dort, und dieser Rechner arbeitet mit einer Kopie: Änderungen gehen zum Server, auch nach einer Zeit ohne Verbindung. Auswerten erledigt der Server, Originale kommen, wenn sie gebraucht werden.';

  @override
  String get serverVerbinden => 'Mit einem Server verbinden …';

  @override
  String serverVerbundenMit(String ort) {
    return 'Verbunden mit $ort';
  }

  @override
  String serverKontoGeraet(String konto, String geraet) {
    return 'Konto $konto · Gerät $geraet';
  }

  @override
  String get serverImHeimnetz => 'Über das Heimnetz verbunden';

  @override
  String get serverVonAussen => 'Von außen verbunden';

  @override
  String get serverAbgeglichen => 'Abgeglichen';

  @override
  String get serverVerbindet => 'Verbindet …';

  @override
  String serverOffline(int n) {
    return 'Server nicht erreichbar – $n Änderungen warten';
  }

  @override
  String serverSendet(int n) {
    return '$n Änderungen gehen zum Server';
  }

  @override
  String serverAbgelehnt(int n) {
    return '$n Änderungen hat der Server abgelehnt; sie sind zurückgenommen.';
  }

  @override
  String get serverAbgemeldet =>
      'Dieses Gerät ist beim Server abgemeldet. Neu verbinden, um weiterzuarbeiten.';

  @override
  String get serverTrennen => 'Vom Server trennen …';

  @override
  String get serverTrennenTitel => 'Vom Server trennen?';

  @override
  String get serverTrennenText =>
      'Dieses Gerät meldet sich beim Server ab. Die Kopie auf diesem Rechner bleibt als eigene Bibliothek – mit allem, was schon heruntergeladen ist; Originale, die nie geöffnet wurden, fehlen darin. Änderungen, die noch warten, gehen verloren.';

  @override
  String get serverTrennenAktion => 'Trennen';

  @override
  String get serverGetrennt => 'Getrennt. Photo Vault muss neu starten.';

  @override
  String get serverTrennt => 'Trenne …';

  @override
  String get serverVerbindenTitel => 'Mit Server verbinden';

  @override
  String get serverAdresse => 'Adresse des Servers';

  @override
  String get serverAdresseHinweis => 'z. B. https://fotos.example.de';

  @override
  String get serverName => 'Name';

  @override
  String get serverPasswort => 'Passwort';

  @override
  String get serverGeraet => 'Name dieses Geräts';

  @override
  String get serverAnmelden => 'Anmelden';

  @override
  String get serverPasskey => 'Mit Passkey anmelden';

  @override
  String get serverPasskeyUnbekannt =>
      'Dieser Server kennt noch keine Passkeys.';

  @override
  String get serverPasskeySeite =>
      'Angemeldet. Zurück zu Photo Vault – dieses Fenster lässt sich schliessen.';

  @override
  String get serverPasskeyAbgebrochen =>
      'Die Anmeldung mit Passkey wurde nicht abgeschlossen.';

  @override
  String get serverNichtErreichbar =>
      'Unter dieser Adresse antwortet kein Server.';

  @override
  String get serverGeradeNichtErreichbar =>
      'Der Server ist gerade nicht erreichbar.';

  @override
  String get serverAbzugOhnePlatz =>
      'Auf dem Server ist zu wenig Platz frei, um die Bibliothek für dieses Gerät zu kopieren. Bitte dort Platz schaffen und es erneut versuchen.';

  @override
  String get serverKeinPhotoVault =>
      'Dort antwortet ein Server, aber kein Photo-Vault-Server in passender Fassung.';

  @override
  String get serverNurHttps =>
      'Ohne Verschlüsselung (http://) nur im eigenen Netz – für eine Adresse im Internet bitte https:// verwenden.';

  @override
  String get serverAppZuAlt =>
      'Der Server ist neuer als diese App – bitte Photo Vault aktualisieren. Bis dahin gleicht nichts ab.';

  @override
  String get serverZuAlt =>
      'Der Server ist älter als diese App – bitte den Server aktualisieren. Bis dahin gleicht nichts ab.';

  @override
  String get serverSicherungTitel => 'Sicherung des Servers';

  @override
  String get serverSicherungAus =>
      'Auf dem Server ist kein Sicherungsziel eingestellt (PV_SICHERUNG).';

  @override
  String serverSicherungNichtEingerichtet(String ziel) {
    return 'Das Sicherungsziel $ziel ist eingestellt, die Sicherung aber noch nicht eingerichtet.';
  }

  @override
  String get serverSicherungEinrichten => 'Sicherung einrichten …';

  @override
  String get serverSicherungEinrichtenText =>
      'Die Sicherung wird mit dieser Passphrase verschlüsselt. Ohne sie lässt sie sich nicht wiederherstellen – bitte sicher aufbewahren, nicht auf dem Server. Sie lässt sich später nicht ändern.';

  @override
  String get serverSicherungPassphrase => 'Passphrase';

  @override
  String serverSicherungOk(String wann, int neu, String naechste) {
    String _temp0 = intl.Intl.pluralLogic(
      neu,
      locale: localeName,
      other: '$neu neue Dateien',
      one: '1 neue Datei',
      zero: 'nichts Neues',
    );
    return 'Letzte Sicherung: $wann, $_temp0. Nächste: $naechste.';
  }

  @override
  String serverSicherungNochNie(String naechste) {
    return 'Noch nicht gelaufen. Nächste: $naechste.';
  }

  @override
  String get serverSicherungLaeuft => 'Die Sicherung läuft gerade …';

  @override
  String serverSicherungFehler(String grund) {
    return 'Die letzte Sicherung ist gescheitert: $grund';
  }

  @override
  String get serverSicherungProbeGescheitert =>
      'Die Wiederherstellungsprobe war nicht erfolgreich – ein Teil der Sicherung ließ sich nicht probeweise zurückholen.';

  @override
  String serverSicherungVeraltet(String wann) {
    return 'Seit $wann keine gelungene Sicherung.';
  }

  @override
  String get serverSicherungVeraltetNie =>
      'Seit dem Einrichten keine gelungene Sicherung.';

  @override
  String get serverSicherungZielFehlt =>
      'Am Sicherungsziel fehlt die Kennmarke – ist das NAS eingehängt?';

  @override
  String get serverSicherungZielNeu => 'Ziel neu einrichten …';

  @override
  String get serverSicherungZielNeuText =>
      'Nur, wenn das Sicherungsziel neu oder leer ist. Ist das NAS bloß nicht eingehängt, bitte zuerst das prüfen. Was am Ziel fehlt, kommt beim nächsten Lauf von selbst hinzu.';

  @override
  String get serverSicherungJetzt => 'Jetzt sichern';

  @override
  String get serverSicherungGestartet => 'Die Sicherung läuft.';

  @override
  String get serverSicherungWarnung =>
      'Die Sicherung des Servers braucht Aufmerksamkeit (Einstellungen → Server).';

  @override
  String serverSpeicherStand(String frei, String gesamt) {
    return 'Speicher auf dem Server: $frei frei von $gesamt';
  }

  @override
  String serverSpeicherKnapp(String frei) {
    return 'Der Speicher des Servers wird knapp: noch $frei frei.';
  }

  @override
  String get serverSpeicherVoll =>
      'Der Speicher des Servers ist voll. Neue Fotos nimmt er erst wieder an, wenn Platz frei ist.';

  @override
  String serverKontingentStand(String belegt, String grenze) {
    return 'Dein Konto: $belegt von $grenze belegt';
  }

  @override
  String serverKontingentVoll(String grenze) {
    return 'Dein Konto hat seine Speichergrenze erreicht ($grenze). Neue Fotos nimmt der Server erst wieder an, wenn Platz frei ist.';
  }

  @override
  String get serverErstesTitel => 'Erstes Konto anlegen';

  @override
  String serverErstesText(String name) {
    return 'Dieser Server hat noch kein Konto. Mit dem Namen „$name“ und dem Passwort von eben wird das erste angelegt. Es wird Verwalter und kann später weitere Konten anlegen.';
  }

  @override
  String serverErstesTextOffen(String name) {
    return 'Hat der Server noch kein Konto, wird mit dem Namen „$name“ und dem Passwort von eben das erste angelegt. Es wird Verwalter und kann später weitere Konten anlegen. Das erste Konto lässt sich nur aus dem Heimnetz anlegen.';
  }

  @override
  String get serverNeuerServer => 'Neuer Server? Erstes Konto anlegen';

  @override
  String get serverPasswortWiederholen => 'Passwort wiederholen';

  @override
  String get serverErstesAnlegen => 'Konto anlegen und anmelden';

  @override
  String get serverPasswortUngleich =>
      'Die beiden Passwörter stimmen nicht überein.';

  @override
  String serverPasswortZuKurz(int n) {
    return 'Das Passwort braucht mindestens $n Zeichen.';
  }

  @override
  String get serverNameUngueltig =>
      'Der Name braucht 2 bis 40 Buchstaben, Ziffern, Punkt, Strich oder Unterstrich.';

  @override
  String get serverErstesNurHeimnetz =>
      'Das erste Konto lässt sich nur aus dem Heimnetz anlegen, nicht über den Zugang von außen.';

  @override
  String get serverSchonEingerichtet =>
      'Der Server hat inzwischen ein Konto. Bitte damit anmelden.';

  @override
  String get serverKontenVerwalten => 'Konten verwalten …';

  @override
  String get serverKontenTitel => 'Konten auf dem Server';

  @override
  String get serverKontoAnlegen => 'Konto anlegen …';

  @override
  String get serverKontoVerwalter => 'Verwalter';

  @override
  String get serverKontoAlsVerwalter => 'Darf ebenfalls Konten verwalten';

  @override
  String serverKontoGeraete(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Geräte',
      one: '1 Gerät',
      zero: 'kein Gerät',
    );
    return '$_temp0';
  }

  @override
  String serverKontoBelegt(String groesse) {
    return '$groesse belegt';
  }

  @override
  String serverKontoBelegtVon(String belegt, String grenze) {
    return '$belegt von $grenze belegt';
  }

  @override
  String get serverKontoMitTotp => 'mit TOTP';

  @override
  String get serverKontoOhneTotp => 'ohne TOTP';

  @override
  String get serverKontoGesperrt => 'gesperrt nach Fehlversuchen';

  @override
  String get serverKontoDu => 'dein Konto';

  @override
  String get serverKontoPasswortSetzen => 'Passwort neu setzen …';

  @override
  String serverKontoPasswortSetzenText(String name) {
    return 'Alle Geräte von „$name“ werden dabei abgemeldet.';
  }

  @override
  String get serverKontoTotpZuruecksetzen => 'TOTP zurücksetzen';

  @override
  String serverKontoTotpZurueckgesetzt(String name) {
    return '„$name“ richtet TOTP bei der nächsten Anmeldung neu ein.';
  }

  @override
  String get serverKontoEntsperren => 'Entsperren';

  @override
  String get serverKontoEntfernen => 'Entfernen …';

  @override
  String serverKontoEntfernenTitel(String name) {
    return '„$name“ entfernen?';
  }

  @override
  String get serverKontoEntfernenText =>
      'Das Konto und seine Geräte werden entfernt. Die Bibliothek mit allen Fotos bleibt auf dem Server liegen: Sie wird beiseitegelegt, nicht gelöscht, und lässt sich nur dort von Hand löschen.';

  @override
  String get serverKontoErledigt => 'Erledigt.';

  @override
  String get serverRechenhilfe => 'Für den Server mitrechnen';

  @override
  String get serverRechenhilfeText =>
      'Solange Photo Vault hier offen ist, übernimmt dieser Rechner Bildanalyse, Texterkennung und Bildbeschreibung für den Server – mit den Modellen, die hier installiert sind. Eingetragen wird auf dem Server.';

  @override
  String serverRechenhilfeRechnet(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Ergebnisse',
      one: '1 Ergebnis',
    );
    return 'Rechnet – $_temp0 geliefert';
  }

  @override
  String serverRechenhilfeWartet(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Ergebnisse',
      one: '1 Ergebnis',
    );
    return 'Wartet auf Arbeit – $_temp0 geliefert';
  }

  @override
  String get serverRechenhilfeKeinModell =>
      'Hier ist kein Modell installiert, mit dem dieser Rechner dem Server helfen könnte.';

  @override
  String get serverRechenhilfeOffline => 'Der Server ist nicht erreichbar.';

  @override
  String get serverRechenhilfeServerZuAlt =>
      'Der Server kann das noch nicht – bitte den Server aktualisieren.';

  @override
  String serverRechenhilfeAusgelassen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen ließen',
      one: 'Eine Aufnahme ließ',
    );
    return '$_temp0 sich hier nicht rechnen; die übernimmt der Server.';
  }

  @override
  String get serverFalsch => 'Name, Passwort oder Code stimmt nicht.';

  @override
  String serverGebremst(int sekunden) {
    return 'Zu viele Fehlversuche – bitte in $sekunden Sekunden erneut versuchen.';
  }

  @override
  String get serverCodeTitel => 'Code aus der Authenticator-App';

  @override
  String get serverCodeHinweis =>
      'Sechs Ziffern – oder einer der Wiederherstellungscodes.';

  @override
  String get serverBestaetigen => 'Bestätigen';

  @override
  String get serverTotpTitel => 'Zwei-Faktor-Anmeldung einrichten';

  @override
  String get serverTotpText =>
      'Diesen Code mit einer Authenticator-App einlesen – oder das Geheimnis abtippen – und dann den ersten Code eingeben.';

  @override
  String get serverCodesTitel => 'Wiederherstellungscodes';

  @override
  String get serverCodesText =>
      'Jeder Code gilt einmal, wenn das Telefon fehlt. Jetzt sicher aufbewahren – sie werden nicht noch einmal gezeigt.';

  @override
  String get serverKopieren => 'Kopieren';

  @override
  String get serverKopiert => 'In die Zwischenablage kopiert.';

  @override
  String get serverWeiter => 'Weiter';

  @override
  String get serverWahlTitel => 'Welche Bibliothek soll es sein?';

  @override
  String get serverServerBib => 'Die Bibliothek des Servers hier öffnen';

  @override
  String serverServerBibText(int n) {
    return '$n Aufnahmen. Auf diesem Rechner entsteht eine Kopie; Originale kommen, wenn sie gebraucht werden.';
  }

  @override
  String get serverUmziehen => 'Diese Bibliothek auf den Server umziehen';

  @override
  String serverUmziehenText(int n) {
    return '$n Aufnahmen samt allen Dateien. Danach ist diese Bibliothek die Kopie der Bibliothek auf dem Server. Währenddessen bitte nichts ändern.';
  }

  @override
  String get serverUmziehenNichtLeer =>
      'Geht nur, solange die Bibliothek auf dem Server leer ist.';

  @override
  String get serverUmziehenSchonVerbunden =>
      'Diese Bibliothek ist schon mit einem Server verbunden.';

  @override
  String get serverLaedt => 'Die Bibliothek kommt vom Server …';

  @override
  String get serverZiehtUm => 'Die Bibliothek zieht auf den Server …';

  @override
  String get serverFertigNeustart =>
      'Fertig. Photo Vault muss neu starten und öffnet dann die verbundene Bibliothek.';

  @override
  String get serverFehler => 'Hat nicht geklappt';

  @override
  String get stufeVideobilder => 'Videobilder';

  @override
  String get werkzAutoVorschlaege =>
      'Sichere Vorschläge automatisch übernehmen';

  @override
  String get werkzAutoVorschlaegeText =>
      'Wiedererkannte Gesichter ab dieser Sicherheit werden ohne Rückfrage zugeordnet und dabei gekennzeichnet, ebenso ganze Gruppen, in denen jedes Gesicht auf dieselbe Person zeigt; unsichere bleiben Vorschläge.';

  @override
  String werkzAutoVorschlaegeAb(String wert) {
    return 'ab $wert';
  }

  @override
  String get serverEigenesKonto => 'Mein Konto …';

  @override
  String get serverEigenesKontoTitel => 'Mein Konto auf dem Server';

  @override
  String get serverGeraeteTitel => 'Geräte';

  @override
  String get serverDiesesGeraet => 'dieser Rechner';

  @override
  String serverGeraetZuletzt(String zeit) {
    return 'zuletzt $zeit';
  }

  @override
  String get serverGeraetAbmelden => 'Abmelden';

  @override
  String serverGeraetAbmeldenFrage(String name) {
    return '„$name“ abmelden? Das Gerät muss sich danach neu anmelden.';
  }

  @override
  String get serverPasswortAendern => 'Passwort ändern';

  @override
  String get serverKontoLoeschen => 'Konto löschen …';

  @override
  String get serverKontoLoeschenTitel => 'Konto löschen';

  @override
  String get serverKontoLoeschenHinweis =>
      'Löscht dein Konto auf dem Server; deine Bibliothek dort folgt nach 30 Tagen.';

  @override
  String serverKontoLoeschenText(String name, int tage) {
    return 'Dein Konto „$name“ wird sofort gelöscht, und alle seine Geräte werden abgemeldet. Deine Fotos, Videos und Angaben auf dem Server legt Photo Vault noch $tage Tage beiseite – so lange kann der Verwalter des Servers sie sichern – und löscht sie danach endgültig. Die Kopie auf diesem Rechner bleibt wie beim Trennen als eigene Bibliothek; Originale, die nie geöffnet wurden, fehlen darin.';
  }

  @override
  String get serverKontoLoeschenName =>
      'Zur Bestätigung den Kontonamen eingeben';

  @override
  String get serverKontoLoeschenKnopf => 'Konto endgültig löschen';

  @override
  String get serverKontoLoeschenFalsch => 'Passwort oder Code stimmt nicht.';

  @override
  String get serverKontoLoeschenLetzterVerwalter =>
      'Das ist der letzte Verwalter dieses Servers. Lege zuerst ein anderes Verwalterkonto an.';

  @override
  String get serverKontoGeloescht =>
      'Konto gelöscht. Photo Vault muss neu starten.';

  @override
  String get serverPasswortAlt => 'Bisheriges Passwort';

  @override
  String get serverPasswortNeu => 'Neues Passwort';

  @override
  String get serverTotpCode => 'Code aus der Authenticator-App';

  @override
  String get serverAndereAbmelden => 'Alle anderen Geräte abmelden';

  @override
  String get serverPasswortGeaendert => 'Das Passwort ist geändert.';

  @override
  String get serverAendern => 'Ändern';

  @override
  String get serverOidcTitel => 'Anmeldung über den Anbieter';

  @override
  String serverOidcVerknuepft(String anbieter) {
    return 'Verknüpft mit $anbieter';
  }

  @override
  String get serverOidcNicht =>
      'Nicht verknüpft – die Anmeldung geht dann nur mit Passwort.';

  @override
  String get serverOidcVerknuepfen => 'Verknüpfen …';

  @override
  String get serverOidcLaeuft =>
      'Im Browser beim Anbieter anmelden – Photo Vault wartet …';

  @override
  String get serverOidcFertig =>
      'Verknüpft. Künftig geht die Anmeldung auch über den Anbieter.';

  @override
  String get serverOidcAbgelehnt =>
      'Nicht verknüpft – im Browser abgebrochen oder abgelehnt.';

  @override
  String get serverOidcZeitUm =>
      'Nicht verknüpft – aus dem Browser kam keine Antwort.';

  @override
  String get serverOidcVergeben =>
      'Dieses Konto beim Anbieter gehört schon zu einem anderen Konto.';

  @override
  String get serverOidcSeite =>
      'Fertig – du kannst dieses Fenster schliessen und zu Photo Vault zurückkehren.';

  @override
  String get aufnahmedatenTitel => 'Aufnahmedaten aus dem Dateinamen';

  @override
  String get werkzAufnahmedatenText =>
      'Findet Fotos, deren Dateiname ein anderes Datum nennt als die Bibliothek – etwa „24-11-13 10-48-28.jpg“ mit dem Datum des Kopierens.';

  @override
  String get aufnahmedatenEinleitung =>
      'Bei diesen Aufnahmen nennt der Dateiname ein anderes Datum. Die Datei geht dem Namen vor: Trägt sie selbst ein Datum, gibt es nur dann einen Vorschlag, wenn sie dasselbe nennt. Übernommen wird nur das Datum in der Bibliothek; die Dateien bleiben unverändert.';

  @override
  String get aufnahmedatenKeine =>
      'Alle Aufnahmedaten passen zu ihren Dateinamen.';

  @override
  String aufnahmedatenUebernehmen(int n) {
    return '$n übernehmen';
  }

  @override
  String aufnahmedatenUebernommen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmedaten übernommen',
      one: 'Ein Aufnahmedatum übernommen',
    );
    return '$_temp0';
  }

  @override
  String get aufnahmedatenLautName => 'laut Dateiname';

  @override
  String get aufnahmedatenLautDatei => 'laut Datei und Dateiname';

  @override
  String get aufnahmedatenNurTag => 'nur der Tag, bleibt geschätzt';

  @override
  String get aufnahmedatenGeschaetzt => 'geschätzt';

  @override
  String infoNameNennt(String datum) {
    return 'Der Dateiname nennt $datum';
  }

  @override
  String infoDateiNennt(String datum) {
    return 'Datei und Dateiname nennen $datum';
  }

  @override
  String get infoDatumUebernehmen => 'Übernehmen';

  @override
  String backupWartetPassphrase(int tage) {
    String _temp0 = intl.Intl.pluralLogic(
      tage,
      locale: localeName,
      other:
          'Das automatische Backup wartet auf die Passphrase – das letzte ist $tage Tage alt.',
      one:
          'Das automatische Backup wartet auf die Passphrase – das letzte ist einen Tag alt.',
      zero: 'Das automatische Backup ist fällig und wartet auf die Passphrase.',
    );
    return '$_temp0';
  }

  @override
  String get backupWartetPassphraseNie =>
      'Das automatische Backup wartet auf die Passphrase und ist noch nie gelaufen.';

  @override
  String get backupPassphraseEingeben => 'Passphrase eingeben';

  @override
  String backupFehlgeschlagenMeldung(String fehler) {
    return 'Das automatische Backup ist fehlgeschlagen: $fehler';
  }

  @override
  String get backupErledigt => 'Automatisches Backup erledigt.';

  @override
  String backupDateienFehlen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          'Das automatische Backup ist gelaufen, aber $n Dateien ließen sich nicht sichern; sie kommen beim nächsten Lauf wieder dran.',
      one:
          'Das automatische Backup ist gelaufen, aber 1 Datei ließ sich nicht sichern; sie kommt beim nächsten Lauf wieder dran.',
    );
    return '$_temp0';
  }

  @override
  String get duplBehalten => 'Behalten';

  @override
  String duplBehaltenEine(String name) {
    return '„$name“ behalten und die andere Aufnahme in den Papierkorb legen?';
  }

  @override
  String duplBehaltenMehrere(String name, int n) {
    return '„$name“ behalten und die $n anderen in den Papierkorb legen?';
  }

  @override
  String duplAufnahmen(int n) {
    return '$n Aufnahmen';
  }

  @override
  String duplNurVonHand(int n) {
    return '$n Aufnahmen · mehrere ausgezeichnet, nur von Hand';
  }

  @override
  String get duplRegelHinweis =>
      'Umrandet ist, was behalten wird. „Behalten“ wählt weitere Fotos dazu oder ab, der Knopf der Gruppe räumt sie auf. Gruppen mit mehreren Favoriten oder Bewertungen lässt „Kopien in den Papierkorb“ aus. Schlagwörter, Alben und Sterne der Kopien gehen auf das beste behaltene über.';

  @override
  String duplAuswahlInPapierkorb(int n) {
    return '$n in den Papierkorb';
  }

  @override
  String get duplAlleBehalten => 'Alle behalten';

  @override
  String duplAuswahlBehalten(int behalten, int weg) {
    return '$behalten Fotos behalten und $weg in den Papierkorb legen? Die behaltenen gelten danach nicht mehr als Duplikate voneinander.';
  }

  @override
  String duplKopienInPapierkorb(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Kopien in den Papierkorb',
      one: '1 Kopie in den Papierkorb',
    );
    return '$_temp0';
  }

  @override
  String get backupZielGesperrt =>
      'macOS lässt das automatische Backup nicht in den Zielordner schreiben. Bitte den Zielordner in den Einstellungen einmal neu wählen – danach bleibt der Zugriff auch nach einem Neustart erhalten.';

  @override
  String get backupZurEinstellung => 'Zu den Einstellungen';

  @override
  String get serverTokenSpeichernFehler =>
      'Das Server-Token konnte nicht geschützt gespeichert werden. Die Verbindung wurde nicht geändert.';

  @override
  String get scanTitel => 'Scan-Arbeitsbereich';

  @override
  String get scanWerkzeugText =>
      'Mehrere Papierfotos in Scans erkennen, prüfen, drehen und als einzelne Aufnahmen importieren – aus PNG und TIFF verlustfrei.';

  @override
  String get scanText =>
      'Wähle Flachbettscans aus. Erkannte Einzelfotos werden erst nach deiner Sichtprüfung importiert; die Quelldateien bleiben unverändert. Aus PNG, TIFF und BMP entsteht je Foto ein verlustfreies PNG, aus JPEG ein JPEG in hoher Qualität.';

  @override
  String get scanDateienWaehlen => 'Scans auswählen';

  @override
  String get scanNochKeine => 'Noch keine Scans ausgewählt.';

  @override
  String get scanGanzesBild => 'Ganzen Scan verwenden';

  @override
  String scanErkannt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos erkannt',
      one: '1 Foto erkannt',
    );
    return '$_temp0';
  }

  @override
  String scanFotoNummer(int nummer) {
    return 'Foto $nummer';
  }

  @override
  String get scanLinksDrehen => 'Nach links drehen';

  @override
  String get scanRechtsDrehen => 'Nach rechts drehen';

  @override
  String get scanBeschreibung => 'Gemeinsame Beschreibung (optional)';

  @override
  String get scanDatumKeins => 'Aufnahmedatum festlegen (optional)';

  @override
  String get scanPaarweise => 'Vorder- und Rückseiten paarweise stapeln';

  @override
  String get scanPaarweiseText =>
      'Je zwei ausgewählte Ausschnitte werden als Varianten zusammengehalten; die Vorderseite bleibt sichtbar.';

  @override
  String get scanRestaurieren => 'Nach dem Import restaurieren';

  @override
  String get scanRestaurierenText =>
      'Reiht die neuen Fotos in die vorhandene lokale Restaurierungs-Warteschlange ein.';

  @override
  String scanImportieren(int anzahl) {
    return '$anzahl Ausschnitte importieren';
  }

  @override
  String get scanKeineAuswahl =>
      'Wähle mindestens einen erkannten Ausschnitt aus.';

  @override
  String get scanUngerade =>
      'Für Vorder- und Rückseiten muss eine gerade Anzahl ausgewählt sein.';

  @override
  String scanPaarNichtGestapelt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          'Bei $anzahl Paaren fehlte eine Seite (Duplikat oder Fehler); die übrigen Fotos wurden importiert, aber nicht gestapelt.',
      one:
          'Bei einem Paar fehlte eine Seite (Duplikat oder Fehler); das andere Foto wurde importiert, aber nicht gestapelt.',
    );
    return '$_temp0';
  }

  @override
  String scanFertig(int neu, int duplikate, int fehler) {
    return 'Scan-Import: $neu neu, $duplikate Duplikate, $fehler Fehler.';
  }

  @override
  String scanFehler(String fehler) {
    return 'Der Scan-Arbeitsbereich konnte den Vorgang nicht abschließen: $fehler';
  }

  @override
  String get videobandTitel => 'Videobänder zerlegen';

  @override
  String get videobandWerkzeugText =>
      'Digitalisierte Bänder (MiniDV, VHS, Hi8) in ihre Aufnahmen zerlegen und jede Szene datieren – DV verlustfrei und mit der Aufnahmezeit aus dem Band.';

  @override
  String get videobandText =>
      'Wähle ein digitalisiertes Band. MiniDV und Digital8 tragen die Aufnahmezeit in jedem Bild: Wo sie springt, beginnt eine neue Aufnahme, und jede bekommt ihr Datum. Bei VHS, Hi8 und Video8 wird nach Schwarzbildern und harten Schnitten gesucht; das Datum kommt aus der Einblendung der Kamera oder von dir. Die Datei des Bandes bleibt unverändert.';

  @override
  String get videobandWaehlen => 'Band auswählen';

  @override
  String get videobandNochKeins => 'Noch kein Band ausgewählt.';

  @override
  String get videobandLesen => 'Band wird untersucht …';

  @override
  String get videobandEinblendungLaeuft =>
      'Datumseinblendungen werden gelesen …';

  @override
  String videobandSzenen(int anzahl, String dauer) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Szenen',
      one: '1 Szene',
    );
    return '$_temp0 · $dauer';
  }

  @override
  String get videobandQuelleBandzeit =>
      'Grenzen aus der Aufnahmezeit im Band (DV).';

  @override
  String get videobandQuelleBild =>
      'Grenzen aus Schwarzbildern und Schnitten im Bild – bitte prüfen.';

  @override
  String get videobandVerlustfrei =>
      'Die Szenen werden verlustfrei geschnitten, ohne neu zu kodieren.';

  @override
  String get videobandNeuKodiert =>
      'Die Szenen werden neu kodiert (H.264): Dieses Format lässt sich nur an Schlüsselbildern verlustfrei schneiden.';

  @override
  String get videobandBildSuchen => 'Stattdessen im Bild suchen';

  @override
  String get videobandEmpfindlichkeit => 'Empfindlichkeit';

  @override
  String get videobandEmpfindlichkeitGering => 'Gering';

  @override
  String get videobandEmpfindlichkeitMittel => 'Mittel';

  @override
  String get videobandEmpfindlichkeitHoch => 'Hoch';

  @override
  String get videobandNeuSuchen => 'Neu suchen';

  @override
  String get videobandNeuSuchenText =>
      'Von Hand geteilte und zusammengelegte Szenen gehen dabei verloren.';

  @override
  String videobandSzene(int nummer) {
    return 'Szene $nummer';
  }

  @override
  String get videobandOhneDatum => 'Ohne Datum';

  @override
  String get videobandAusBand => 'Aufnahmezeit aus dem Band';

  @override
  String get videobandAusEinblendung => 'Aus der Einblendung gelesen';

  @override
  String get videobandVorgabeGilt => 'Datum des Bandes';

  @override
  String get videobandDatumSetzen => 'Datum setzen';

  @override
  String get videobandDatumEntfernen => 'Datum entfernen';

  @override
  String get videobandTeilen => 'Teilen …';

  @override
  String get videobandTeilenTitel => 'Szene teilen';

  @override
  String get videobandTeilenText => 'Wähle das erste Bild der neuen Szene.';

  @override
  String get videobandTeilenKnopf => 'Teilen';

  @override
  String get videobandZusammenlegen => 'Mit der nächsten Szene zusammenlegen';

  @override
  String get videobandUebernehmen => 'Als Aufnahme anlegen';

  @override
  String get videobandEinblendung => 'Datum aus der Einblendung lesen';

  @override
  String get videobandEinblendungText =>
      'Liest bei Szenen ohne Aufnahmezeit das Datum, das der Camcorder ins Bild geschrieben hat.';

  @override
  String get videobandVorgabe => 'Datum für Szenen ohne eigenes';

  @override
  String get videobandVorgabeKeine =>
      'Keins gesetzt – sie bekommen das Datum des Bandes, als geschätzt.';

  @override
  String get videobandAblage => 'Das Band danach';

  @override
  String get videobandAblageArchiv =>
      'Ins Archiv, mit den Szenen in einem Album';

  @override
  String get videobandAblageArchivText =>
      'Die Szenen stehen einzeln an ihrem Tag in Zeitleiste und Rückblicken.';

  @override
  String get videobandAblageStapel => 'Mit den Szenen stapeln';

  @override
  String get videobandAblageStapelText =>
      'Das Band ist das Titelbild; die Szenen liegen im Stapel und erscheinen nicht einzeln in der Zeitleiste.';

  @override
  String videobandAnlegen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Szenen anlegen',
      one: '1 Szene anlegen',
    );
    return '$_temp0';
  }

  @override
  String get videobandOffenLassen =>
      'Bitte diese Seite offen lassen, bis alle Szenen angelegt sind.';

  @override
  String get videobandKeineSzene => 'Wähle mindestens eine Szene aus.';

  @override
  String videobandFertig(int neu, int duplikate, int fehler) {
    return 'Band abgelegt: $neu Szenen neu, $duplikate schon vorhanden, $fehler Fehler.';
  }

  @override
  String videobandFehler(String fehler) {
    return 'Das Band ließ sich nicht zerlegen: $fehler';
  }

  @override
  String get videobandUnlesbar => 'Das Video ließ sich nicht lesen.';

  @override
  String get videobandPapierkorb =>
      'Das Band liegt im Papierkorb. Hole es zuerst zurück.';

  @override
  String get serverRechenzeit => 'Wann rechnen';

  @override
  String get serverRechenzeitImmer => 'Immer';

  @override
  String get serverRechenzeitAmNetz => 'Am Netzteil';

  @override
  String get serverRechenzeitUnbenutzt => 'Unbenutzt';

  @override
  String get serverRechenzeitImmerText => 'Auch auf Akku.';

  @override
  String get serverRechenzeitAmNetzText =>
      'Nicht auf Akku – ein Rechner ohne Akku rechnet immer.';

  @override
  String get serverRechenzeitUnbenutztText =>
      'Am Netzteil und erst, wenn 5 Minuten niemand Maus oder Tastatur benutzt hat.';

  @override
  String get serverRechenhilfePausiertAkku =>
      'Pausiert – der Rechner läuft auf Akku.';

  @override
  String get serverRechenhilfePausiertBenutzt =>
      'Pausiert – der Rechner wird gerade benutzt.';

  @override
  String get backupProbeTitel => 'Wiederherstellungsprobe';

  @override
  String get backupProbeNochNie =>
      'Noch keine Wiederherstellungsprobe. Nach vollständigen Sicherungen wird automatisch eine Stichprobe wiederhergestellt.';

  @override
  String get backupProbeStarten => 'Wiederherstellung erproben';

  @override
  String get backupProbeMitDatenbank => 'Datenbank geprüft';

  @override
  String get backupProbeMitMetadaten => 'Metadaten geprüft';

  @override
  String backupProbeErfolg(
    String wann,
    int originale,
    int gesamt,
    String datenbank,
  ) {
    return '$wann: $originale von $gesamt Originalen probeweise wiederhergestellt; $datenbank. Die aktive Bibliothek wurde nicht verändert.';
  }

  @override
  String backupProbeBeschaedigt(String namen) {
    return 'Beschädigt im Sicherungsziel: $namen. Die nächste Sicherung schreibt sie aus der Bibliothek neu.';
  }

  @override
  String backupProbeFehler(String wann) {
    return '$wann: Die Wiederherstellungsprobe war nicht erfolgreich. Sicherungsdateien, Passphrase und verfügbaren Platz prüfen. Ein früherer Erfolg gilt nur für den damaligen Stand.';
  }

  @override
  String backupProbeZuGross(String wann) {
    return '$wann: Stichprobe übersprungen – kein Original passt in das Prüfbudget von 128 MB. Die vollständige Dateiprüfung kann unabhängig davon gestartet werden.';
  }

  @override
  String get importOrdnerTitel => 'Aus den Ordnernamen';

  @override
  String importOrdnerZeile(String ordner, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return '$ordner · $_temp0';
  }

  @override
  String importOrdnerAlbum(String name) {
    return 'Album „$name“';
  }

  @override
  String importOrdnerSchlagwort(String name) {
    return 'Schlagwort „$name“';
  }

  @override
  String importOrdnerDatum(String spanne) {
    return '$spanne für Fotos ohne Datum';
  }

  @override
  String get importPlanTitel => 'Import prüfen';

  @override
  String get importPlanRegeln => 'Regeln bearbeiten';

  @override
  String get importPlanHinweis =>
      'Prüfe die Auswahl vor dem Import. Der angezeigte Platzbedarf umfasst die Originale; Vorschauen und Datenbank benötigen zusätzlichen Platz. Regelaktionen sind eine Momentaufnahme.';

  @override
  String importPlanBilanz(int neu, String bytes, int duplikate, int fehler) {
    return '$neu ausgewählt · $bytes Originale · $duplikate Dubletten · $fehler nicht übernehmbar';
  }

  @override
  String importPlanSpaeter(int anzahl) {
    return '$anzahl Regeln für erkannte Bildinhalte werden erst nach der Bildanalyse ausgewertet.';
  }

  @override
  String get importPlanServerAlt =>
      'Der verbundene Server unterstützt die geprüfte Übernahme noch nicht. Bitte zuerst den Server aktualisieren.';

  @override
  String get importPlanGeaendert =>
      'Dateien oder Regeln konnten nicht zuverlässig geprüft werden oder haben sich geändert. Bitte erneut prüfen.';

  @override
  String get importPlanErneut => 'Erneut prüfen';

  @override
  String importPlanFortschritt(int fertig, int gesamt) {
    return '$fertig von $gesamt Dateien geprüft';
  }

  @override
  String get importPlanNeu => 'Neu';

  @override
  String get importPlanVorhanden => 'Bereits in der Bibliothek';

  @override
  String get importPlanDoppelt =>
      'Identischer Inhalt bereits in dieser Auswahl';

  @override
  String get importPlanFormat => 'Format wird nicht unterstützt';

  @override
  String importPlanBeilage(String foto) {
    return 'Beilage zu $foto – wird mit dem Foto übernommen';
  }

  @override
  String get importPlanFehler =>
      'Datei fehlt, ist nicht lesbar oder wurde während der Prüfung geändert';

  @override
  String get importPlanDatumGeschaetzt => 'Datum geschätzt';

  @override
  String importPlanAlben(String namen) {
    return 'Alben: $namen';
  }

  @override
  String importPlanTags(String namen) {
    return 'Schlagwörter: $namen';
  }

  @override
  String importPlanTreffer(String namen) {
    return 'Passende Regeln: $namen';
  }

  @override
  String get importPlanFavorit => 'Als Favorit markieren';

  @override
  String get importPlanArchiv => 'Ins Archiv legen';

  @override
  String importPlanZielGeloescht(String namen) {
    return 'Zielalbum gelöscht ($namen) – das Foto kommt ohne dieses Album herein.';
  }

  @override
  String get regelZielalbumGeloescht => 'Zielalbum gelöscht – Regel bearbeiten';

  @override
  String get presetZielalbumGeloescht =>
      'Zielalbum gelöscht – Preset bearbeiten';

  @override
  String importPlanStarten(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Dateien importieren',
      one: '1 Datei importieren',
    );
    return '$_temp0';
  }

  @override
  String get regelAusloeserDateiname => 'Dateiname enthält';

  @override
  String get regelAusloeserDateiendung => 'Dateiendung';

  @override
  String get regelAusloeserHerkunft => 'Herkunft: Bildschirmfoto/Messenger';

  @override
  String get regelDateinameWert => 'Text im Dateinamen';

  @override
  String get regelDateiendungWert => 'Endungen, z. B. jpg, heic';

  @override
  String get regelDateiUngueltig =>
      'Suchtext angeben oder gültige Dateiendungen durch Kommas trennen.';

  @override
  String get regelHerkunftWert =>
      'Bildschirmfotos, Bilder aus Messengern und Fotos ohne Kameradaten';

  @override
  String get regelHerkunftHinweis =>
      'Dieselbe Erkennung wie der Suchfilter „Empfangen“: ein Foto ohne Kamerahersteller in den Angaben oder ein Name, wie ihn WhatsApp, Signal, Telegram oder ein Bildschirmfoto vergibt. Videos zählen nur nach dem Namen, denn bei vielen Kameravideos fehlt der Hersteller. Auch Scans ohne Kameradaten zählen dazu – vor dem Speichern zeigt die Vorschau, welche vorhandenen Fotos passen.';

  @override
  String get regelArchivieren => 'Ins Archiv legen';

  @override
  String get regelArchivierenText =>
      'Nicht mehr in Zeitleiste und Rückblicken, weiter in Alben und Suche';

  @override
  String get regelArchivTeil => 'Archiv';

  @override
  String get regelVorschauTitel => 'Vorhandene Fotos';

  @override
  String regelVorschauText(int anzahl, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl vorhandene Fotos passen',
      one: '1 vorhandenes Foto passt',
    );
    return '$_temp0 zu „$name“. Neue Fotos bekommen die Regel beim Import; auf diese hier wirkt sie nur, wenn du es willst.';
  }

  @override
  String regelVorschauMehr(int anzahl) {
    return '… und $anzahl weitere';
  }

  @override
  String get regelNurNeue => 'Nur für neue Fotos';

  @override
  String regelAuchVorhandene(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Auch auf $anzahl vorhandene anwenden',
      one: 'Auch auf 1 vorhandenes anwenden',
    );
    return '$_temp0';
  }

  @override
  String regelAngewendet(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return 'Regel auf $_temp0 angewendet';
  }

  @override
  String get syncUebersicht => 'Änderungen und Konflikte';

  @override
  String get darktableAmServerLaeuft =>
      'Der Server rendert die darktable-Bearbeitung.';

  @override
  String get darktableAmServerFertig =>
      'Die darktable-Bearbeitung ist gerendert.';

  @override
  String get darktableAmServerFehler =>
      'Der Server konnte die Bearbeitung nicht rendern. Exportiere sie in darktable als JPEG.';

  @override
  String get kammerVergleichen => 'Vergleichen (2 bis 4 auswählen)';

  @override
  String get kammerAusduennen => 'Serien ausdünnen';

  @override
  String get kammerAusduennenNichts =>
      'In den Serien gibt es nichts mehr abzulehnen.';

  @override
  String get kammerSchaerfstes => 'Schärfstes der Serie';

  @override
  String kammerAusduennenText(int fotos, int serien) {
    String _temp0 = intl.Intl.pluralLogic(
      fotos,
      locale: localeName,
      other: '$fotos Fotos werden',
      one: '1 Foto wird',
    );
    String _temp1 = intl.Intl.pluralLogic(
      serien,
      locale: localeName,
      other: '$serien Serien',
      one: '1 Serie',
    );
    return '$_temp0 in $_temp1 als abgelehnt markiert. Das schärfste jeder Serie bleibt, Fotos mit Sternen auch. Weg ist noch nichts.';
  }

  @override
  String kammerSerie(int anzahl) {
    return 'Serie mit $anzahl Fotos';
  }

  @override
  String kammerVergleichTitel(int anzahl) {
    return '$anzahl Fotos im Vergleich';
  }

  @override
  String kammerWartet(int anzahl, int tage) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos warten',
      one: '1 Foto wartet',
    );
    String _temp1 = intl.Intl.pluralLogic(
      tage,
      locale: localeName,
      other: '$tage Tagen',
      one: 'einem Tag',
    );
    return '$_temp0 seit $_temp1 in der Fotokammer.';
  }

  @override
  String get syncAnsehen => 'Ansehen';

  @override
  String syncNichtUebernommen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl Änderungen wurden nicht übernommen, weil sich die Fotos am Server inzwischen geändert haben.',
      one:
          'Eine Änderung wurde nicht übernommen, weil sich das Foto am Server inzwischen geändert hat.',
    );
    return '$_temp0';
  }

  @override
  String backupProbeLetzterErfolg(String wann) {
    return 'Letzte erfolgreiche Probe: $wann (damaliger Stand).';
  }

  @override
  String get backupProbePassphraseOffen =>
      'Diese Probe nutzt den bereits verfügbaren Schlüssel. Die Passphrase wird bei der manuellen Wiederherstellungsprobe geprüft.';

  @override
  String get syncAuswahlZuGross =>
      'Die Änderung ist zu groß für einen einzelnen Abgleich. Bitte verkleinere die Auswahl oder den Inhalt und versuche es erneut.';

  @override
  String get startFehlerNeuerTitel =>
      'Diese Bibliothek ist neuer als diese Fassung';

  @override
  String get startFehlerNeuerText =>
      'Eine neuere Fassung von Photo Vault hat die Bibliothek zuletzt aufgestuft. Diese Fassung öffnet sie nicht, damit nichts zurückgestuft wird und keine Daten verloren gehen. Bitte die aktuelle Fassung von Photo Vault installieren.';

  @override
  String get startKopieVorUmstufung =>
      'Photo Vault stellt die Bibliothek auf ein neues Format um und legt vorher eine Kopie der Datenbank an. Bei einer großen Bibliothek dauert das etwas.';

  @override
  String get startFehlerOhneKopieTitel =>
      'Vor dem Umstellen ließ sich keine Kopie anlegen';

  @override
  String get startFehlerOhneKopieText =>
      'Diese Fassung stellt die Bibliothek auf ein neues Format um und legt vorher eine geprüfte Kopie der Datenbank neben sie. Die Kopie ließ sich nicht anlegen oder nicht prüfen, meist weil auf dem Laufwerk der Bibliothek Platz fehlt: Gebraucht wird etwa so viel, wie die Datei library.sqlite groß ist. Die Bibliothek ist unverändert. Nach dem Freigeben von Platz „Erneut versuchen“ wählen. „Ohne Kopie umstellen“ stellt sie trotzdem um; geht dabei etwas schief, hilft dann nur eine Sicherung.';

  @override
  String get startFehlerOhneKopieFortfahren => 'Ohne Kopie umstellen';

  @override
  String startFehlerAbgebrochenText(String datum) {
    return 'Die Umstellung auf das neue Format kam beim letzten Versuch nicht zu Ende. Vorher entstand eine geprüfte Kopie der Bibliothek ($datum). Photo Vault kann sie zurückholen und die Umstellung neu beginnen. Da sich die Bibliothek seitdem nicht öffnen ließ, fehlt danach nichts. Der jetzige Stand bleibt als library.vor-wiederherstellung.sqlite daneben liegen.';
  }

  @override
  String get startFehlerAbgebrochenAktion =>
      'Kopie zurückholen und neu umstellen';

  @override
  String backupRestoreZusammenfassung(int importiert, int vorhanden) {
    return 'Wiederhergestellt: $importiert importiert, $vorhanden bereits vorhanden.';
  }

  @override
  String backupRestoreUnvollstaendig(
    int importiert,
    int vorhanden,
    int fehlend,
    int fehler,
  ) {
    return 'Wiederherstellung unvollständig: $importiert importiert, $vorhanden bereits vorhanden, $fehlend Dateien fehlen, $fehler weitere Fehler.';
  }

  @override
  String get backupLaeuftBereits =>
      'Eine automatische Sicherung läuft bereits.';

  @override
  String get entwMaskeNichtAbgelegt =>
      'Der Server hat die Maske nicht angenommen – sie ist nicht gespeichert.';

  @override
  String get backupStandTitel => 'Stand im Zielordner';

  @override
  String backupStandGesichert(
    int anzahl,
    int gesamt,
    String menge,
    String mengeGesamt,
  ) {
    final intl.NumberFormat anzahlNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String anzahlString = anzahlNumberFormat.format(anzahl);
    final intl.NumberFormat gesamtNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String gesamtString = gesamtNumberFormat.format(gesamt);

    return 'Gesichert: $anzahlString von $gesamtString Dateien ($menge von $mengeGesamt)';
  }

  @override
  String backupStandOffen(int anzahl, String menge) {
    final intl.NumberFormat anzahlNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Ausstehend: $anzahlString Dateien ($menge)',
      one: 'Ausstehend: 1 Datei ($menge)',
    );
    return '$_temp0';
  }

  @override
  String backupStandAlles(int anzahl, String menge) {
    final intl.NumberFormat anzahlNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    return 'Alles gesichert: $anzahlString Dateien ($menge)';
  }

  @override
  String get backupStandLeer => 'Noch nichts zu sichern.';

  @override
  String get backupStandZaehlt => 'Wird gezählt …';

  @override
  String get backupStandNichtErreichbar =>
      'Der Zielordner ist gerade nicht erreichbar.';

  @override
  String backupStandVom(String datum) {
    return 'Stand vom $datum. Für den aktuellen Stand die Passphrase entsperren.';
  }

  @override
  String get backupStandGesperrt =>
      'Zum Zählen die Passphrase entsperren – die Dateien im Zielordner tragen verschlüsselte Namen.';

  @override
  String get backupStandHinweis =>
      'Originale im Zielordner, ohne Gesperrtes und Papierkorb.';

  @override
  String get backupStandNeuZaehlen => 'Neu zählen';

  @override
  String backupLaufMenge(String gesichert, String gesamt, String offen) {
    return '$gesichert von $gesamt gesichert, $offen ausstehend';
  }

  @override
  String get backupLaufTitel => 'Läuft gerade';

  @override
  String get backupSchrittDatenbank =>
      'Sichert die Datenbank und die Variantendateien …';

  @override
  String get backupSchrittAbgleichen =>
      'Prüft, was schon im Zielordner liegt …';

  @override
  String backupSchrittHolen(String datei, String groesse) {
    return 'Holt $datei vom Server ($groesse) …';
  }

  @override
  String backupSchrittSpeichern(String datei, String groesse) {
    return 'Verschlüsselt und speichert $datei ($groesse) …';
  }

  @override
  String get backupSchrittDateiliste =>
      'Schreibt den Stand und die verschlüsselte Dateiliste …';

  @override
  String get backupSchrittProbe =>
      'Prüft an einer Stichprobe, ob sich die Sicherung wiederherstellen lässt …';

  @override
  String get einstSpeicherortInBibliothek =>
      'Dieser Ordner liegt in der Bibliothek selbst. Wähle einen Ordner ausserhalb.';

  @override
  String get einstSpeicherortBelegt =>
      'In diesem Ordner liegt schon eine Bibliothek. Wähle einen leeren Ordner.';

  @override
  String get viewerImPapierkorb => 'In den Papierkorb gelegt.';

  @override
  String get entwOriginalNichtDa =>
      'Das Original liegt nicht hier, und der Server ist nicht erreichbar.';

  @override
  String get entwZuruecksetzenTitel => 'Entwicklung entfernen?';

  @override
  String get entwZuruecksetzenText =>
      'Die gespeicherte Entwicklung wird entfernt, und das Original erscheint wieder.';

  @override
  String get videoVorschauAbspielen => 'Ausschnitt abspielen';

  @override
  String get videoVorschauAnhalten => 'Anhalten';

  @override
  String videoSchnittLaenge(String dauer) {
    return 'Länge $dauer';
  }

  @override
  String get videoDrehenLinks => 'Nach links drehen';

  @override
  String get videoDrehenRechts => 'Nach rechts drehen';

  @override
  String get videoAusschnitt => 'Ausschnitt';

  @override
  String get videoAusschnittGanz => 'Ganzes Bild';

  @override
  String get videoAusschnittFrei => 'Frei';

  @override
  String get videoTonAus => 'Ton aus';

  @override
  String get videoTonAn => 'Ton an';

  @override
  String get videoTempo => 'Tempo';

  @override
  String get videoBeruhigen => 'Beruhigen';

  @override
  String get videoBeruhigenHinweis =>
      'Gleicht Verwackeln aus. Am Rand geht dabei etwas Bild verloren; zu sehen ist es erst nach dem Speichern.';

  @override
  String get videoTempoOhneTon =>
      'Mit geändertem Tempo entfällt hier der Ton: Das ffmpeg dieses Rechners kann ihn nicht mitziehen.';

  @override
  String get videoAlsNeuesSichern => 'Als neues Video sichern';

  @override
  String get videoNeuGesichert =>
      'Das bearbeitete Video liegt als neue Aufnahme im Stapel des Originals.';

  @override
  String get videoNeuZusatz => 'bearbeitet';

  @override
  String get videoZeitlupe => 'Zeitlupe';

  @override
  String get videoZeitlupeEntfernen => 'Zeitlupe entfernen';

  @override
  String get videoZeitlupeFaktor => 'Wie langsam';

  @override
  String videoZeitlupeAbschnitt(String von, String bis) {
    return 'Zeitlupe $von – $bis';
  }

  @override
  String videoZeitlupeRuckelt(int bilder) {
    return 'Das Video hat nur $bilder Bilder je Sekunde: So verlangsamt wiederholen sich Bilder, und es ruckelt.';
  }

  @override
  String get videoZeitlupeOhneTon =>
      'Mit Zeitlupe entfällt hier der Ton: Das ffmpeg dieses Rechners kann ihn nicht abschnittsweise verlangsamen.';

  @override
  String get videoZeitlupeNichtHier =>
      'Die Zeitlupe lässt sich auf diesem Rechner nicht rechnen und entfällt beim Speichern.';

  @override
  String get videoZeitlupeAusClip =>
      'Bearbeitet wird der Originalclip mit hoher Bildrate. Ohne eigene Bearbeitung gilt die Zeitlupe vom Telefon.';

  @override
  String get navFotokammer => 'Fotokammer';

  @override
  String get importKammerSchalter => 'Erst in die Fotokammer';

  @override
  String get importKammerHinweis =>
      'Die Fotos liegen dann schon auf dem Server, erscheinen aber nirgends, bis du sie unter „Fotokammer“ freigibst. Regeln und Alben greifen beim Freigeben. Die nächtliche Sicherung nimmt sie schon vorher mit.';

  @override
  String importPlanStartenKammer(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos in die Fotokammer',
      one: '1 Foto in die Fotokammer',
    );
    return '$_temp0';
  }

  @override
  String importBilanzKammer(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl liegen in der Fotokammer',
      one: '1 liegt in der Fotokammer',
    );
    return '$_temp0';
  }

  @override
  String get importZurKammer => 'Zur Fotokammer';

  @override
  String get kammerTitel => 'Fotokammer';

  @override
  String kammerAusgewaehlt(int anzahl) {
    return '$anzahl ausgewählt';
  }

  @override
  String kammerUmfang(int anzahl, String groesse) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return '$_temp0 · $groesse';
  }

  @override
  String get kammerAlle => 'Alle auswählen';

  @override
  String get kammerKeine => 'Keine auswählen';

  @override
  String get kammerUmkehren => 'Auswahl umkehren';

  @override
  String get kammerFreigeben => 'Freigeben';

  @override
  String get kammerVerwerfen => 'Verwerfen';

  @override
  String get kammerNeuLaden => 'Neu laden';

  @override
  String kammerFreigegeben(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos in die Bibliothek übernommen',
      one: '1 Foto in die Bibliothek übernommen',
    );
    return '$_temp0';
  }

  @override
  String kammerNichtFreigegeben(int anzahl, String grund) {
    return '$anzahl nicht übernommen: $grund';
  }

  @override
  String kammerFehler(String fehler) {
    return 'Fotokammer: $fehler';
  }

  @override
  String kammerVerwerfenTitel(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos endgültig verwerfen?',
      one: '1 Foto endgültig verwerfen?',
    );
    return '$_temp0';
  }

  @override
  String get kammerVerwerfenText =>
      'Die Fotokammer hat keinen Papierkorb. Verworfene Fotos liegen danach nur noch dort, woher sie kamen – etwa auf der Speicherkarte. Fotos aus der Zeitleiste bleiben bis zum Ablauf im Papierkorb.';

  @override
  String get kammerOhneServer =>
      'Die Fotokammer gibt es mit einem Photo Vault Server: Dort warten neue Fotos, bis du sie in die Bibliothek übernimmst.';

  @override
  String get kammerServerAlt =>
      'Der Server kennt die Fotokammer noch nicht. Aktualisiere ihn auf die neue Fassung.';

  @override
  String get kammerLeer =>
      'Die Fotokammer ist leer. Beim Import kannst du „Erst in die Fotokammer“ wählen – dann landen neue Fotos zuerst hier.';

  @override
  String get kammerKeineVorschau => 'Keine Vorschau';

  @override
  String get kammerAuswaehlenTaste => 'Auswählen (Leertaste)';

  @override
  String get kammerZiel => 'Ziel beim Freigeben';

  @override
  String get kammerZielAlbum => 'Album (vorhanden oder neu)';

  @override
  String get kammerZielSchlagwoerter => 'Schlagwörter, durch Komma getrennt';

  @override
  String get kammerZielOrt => 'Ort für Fotos ohne eigenen';

  @override
  String get kammerZielOrtKurz => 'Ort';

  @override
  String get kammerZielLeeren => 'Leeren';

  @override
  String kammerZielAnzeige(String text) {
    return 'Ziel: $text';
  }

  @override
  String get kammerAbschliessen => 'Sichtung abschliessen';

  @override
  String get kammerAblehnen => 'Ablehnen (X)';

  @override
  String get kammerSichtenTasten =>
      '1 bis 5: Sterne · 0: keine Sterne · X: ablehnen und weiter · Umschalt + Ziffer oder X: bewerten und weiter · U: Ablehnung zurücknehmen · V: Serie vergleichen';

  @override
  String kammerAbschliessenText(int weg, int rest) {
    String _temp0 = intl.Intl.pluralLogic(
      weg,
      locale: localeName,
      other: '$weg abgelehnte Fotos werden',
      one: '1 abgelehntes Foto wird',
    );
    String _temp1 = intl.Intl.pluralLogic(
      rest,
      locale: localeName,
      other: '$rest Fotos kommen',
      one: '1 Foto kommt',
    );
    return '$_temp0 endgültig verworfen. $_temp1 in die Bibliothek.';
  }

  @override
  String get auswInDieKammer => 'In die Fotokammer';

  @override
  String kammerAufnehmenTitel(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos in die Fotokammer legen?',
      one: '1 Foto in die Fotokammer legen?',
    );
    return '$_temp0';
  }

  @override
  String get kammerAufnehmenText =>
      'Die Fotos verschwinden aus der Zeitleiste und warten in der Fotokammer, bis du sie freigibst oder verwirfst. Bis dahin liegen sie im Papierkorb. Freigeben holt sie mit Alben, Bewertungen und Bearbeitungen zurück; leert sich der Papierkorb vorher, bleibt nur die Datei in der Kammer.';

  @override
  String kammerAufgenommen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos liegen jetzt in der Fotokammer',
      one: '1 Foto liegt jetzt in der Fotokammer',
      zero: 'Nichts in die Fotokammer gelegt',
    );
    return '$_temp0';
  }

  @override
  String kammerNichtAufgenommen(int anzahl, String grund) {
    return '$anzahl nicht: $grund';
  }

  @override
  String get kammerUnbekannt =>
      'nicht in deiner Bibliothek oder schon im Papierkorb';

  @override
  String get kammerGesperrt => 'im gesperrten Ordner';

  @override
  String get backupAuswahlTitel => 'Sicherung durchsuchen';

  @override
  String get backupAuswahlSuche => 'Dateiname, Datum oder Album suchen';

  @override
  String get backupAuswahlDatum =>
      'Datum als Jahr, JJJJ-MM oder JJJJ-MM-TT eingeben.';

  @override
  String get backupAuswahlLeer =>
      'Keine passenden Aufnahmen mit Sicherungsangaben.';

  @override
  String get backupAuswahlDateiFehlt => 'Datei fehlt im Sicherungsstand';

  @override
  String get backupAuswahlTreffer => 'Treffer auswählen';

  @override
  String get backupAuswahlLeeren => 'Auswahl leeren';

  @override
  String backupAuswahlExportieren(int anzahl) {
    return 'Auswahl exportieren ($anzahl)';
  }

  @override
  String backupAuswahlExportFertig(int neu, int fehler, String ordner) {
    return '$neu Dateien exportiert, $fehler fehlgeschlagen.\n$ordner';
  }

  @override
  String get backupAuswahlExportNull =>
      'Keine Datei konnte geprüft und exportiert werden.';

  @override
  String get backupAuswahlExportFehler =>
      'Der Export konnte nicht ausgeführt werden. Wähle einen erreichbaren Ordner außerhalb der Bibliothek und der Sicherung.';

  @override
  String get backupAuswahlLesefehler =>
      'Die Sicherung konnte nicht gelesen werden. Prüfe den Ordner und bei verschlüsselten Sicherungen die Passphrase.';

  @override
  String get importQuittungenTitel => 'Importquittungen';

  @override
  String get quittungTitel => 'Importquittung';

  @override
  String get quittungSpeichern => 'Importquittung speichern';

  @override
  String get quittungLesefehler =>
      'Die Importquittung konnte nicht gelesen werden.';

  @override
  String get quittungSchreibfehler =>
      'Die Importquittung konnte nicht vollständig gespeichert werden.';

  @override
  String get quittungLeer =>
      'Auf diesem Rechner gibt es noch keine Importquittungen.';

  @override
  String quittungDateien(int anzahl) {
    return '$anzahl Dateien';
  }

  @override
  String get quittungUnvollstaendig =>
      'Der Lauf blieb offen. Für offene Dateien gibt es kein bestätigtes Ergebnis.';

  @override
  String quittungPruefdatum(String datum, String ziel) {
    return 'Sicherungskopien geprüft am $datum · $ziel';
  }

  @override
  String get quittungPrueffehler =>
      'Die Kopien konnten nicht geprüft werden. Prüfe den Sicherungsordner und bei Bedarf die Passphrase.';

  @override
  String get quittungImportiert => 'Importiert';

  @override
  String get quittungKammer => 'In die Fotokammer geladen';

  @override
  String get quittungDuplikat => 'Als Dublette übersprungen';

  @override
  String get quittungAusgelassen => 'Ausgelassen';

  @override
  String get quittungDateifehler => 'Fehlgeschlagen';

  @override
  String get quittungOffen => 'Ergebnis offen';

  @override
  String get quittungKopieGeprueft => 'Sicherungskopie geprüft';

  @override
  String get quittungKopieFehlt => 'Sicherungskopie fehlt';

  @override
  String get quittungKopieDefekt =>
      'Sicherungskopie nicht lesbar oder beschädigt';

  @override
  String get quittungKopieUngeprueft => 'Sicherungskopie ungeprüft';

  @override
  String get quittungZielWaehlen => 'Anderen Sicherungsordner prüfen';

  @override
  String get quittungKopienPruefen => 'Sicherungskopien prüfen';

  @override
  String get umzugTitel => 'Fotosammlung übernehmen';

  @override
  String get umzugQuellenHinweis =>
      'Takeout-ZIP-Archive, einen exportierten Ordner mit Fotos und JSON-/XMP-Beilagen oder einen Katalog von Lightroom Classic wählen. Aus dem Katalog kommen auch Sammlungen und Ablehnungen; beende Lightroom vorher.';

  @override
  String get umzugOrdner => 'Exportordner wählen';

  @override
  String get umzugArchive => 'ZIP-Archive wählen';

  @override
  String get umzugQuellenFehler =>
      'Der Export konnte nicht sicher gelesen werden. Prüfe die Archive oder wähle einen entpackten Exportordner.';

  @override
  String get umzugPlanHinweis =>
      'Prüfe Dateidatum und vorgeschlagene Beilagenangaben. Je Aufnahme kannst du die Beilagen ausschalten. Bereits vorhandene Aufnahmen werden als Dubletten quittiert.';

  @override
  String umzugDatum(String wert) {
    return 'Datum aus Beilage $wert';
  }

  @override
  String umzugSterne(int anzahl) {
    return 'Sterne aus Beilage $anzahl';
  }

  @override
  String umzugOrt(String wert) {
    return 'Ort aus Beilage $wert';
  }

  @override
  String get umzugBeilageFehler =>
      'Beilage beschädigt, zu groß oder mehrdeutig. Prüfe den Export vor dem Import.';

  @override
  String get umzugAngabenUebernehmen => 'Diese Beilagenangaben übernehmen';

  @override
  String umzugQuelleDateien(int n) {
    return '$n Dateien gefunden …';
  }

  @override
  String get umzugLightroom => 'Lightroom-Katalog wählen';

  @override
  String get umzugLightroomLesen =>
      'Lightroom-Katalog wird kopiert und gelesen …';

  @override
  String umzugLightroomFotosGelesen(int n) {
    return '$n Fotos gelesen …';
  }

  @override
  String get umzugLightroomGeoeffnet =>
      'Lightroom hat den Katalog gerade geöffnet. Beende Lightroom Classic und versuche es erneut.';

  @override
  String get umzugLightroomKeinZugriff =>
      'Photo Vault darf die Dateien neben dem Katalog nicht lesen. Ohne sie wäre der Katalog womöglich unvollständig. Prüfe die Zugriffsrechte im Ordner des Katalogs und versuche es erneut.';

  @override
  String get umzugLightroomFreigabeTitel => 'Ordner des Katalogs freigeben';

  @override
  String umzugLightroomFreigabeText(String ordner) {
    return 'Lightroom legt neben dem Katalog Dateien ab, die dazugehören, etwa Änderungen, die noch nicht im Katalog stehen. Damit Photo Vault sie mitlesen kann, gib den Ordner $ordner frei.\n\nDer folgende Dialog zeigt den Ordner schon. Bestätige ihn direkt mit „Öffnen“.';
  }

  @override
  String get umzugLightroomFreigeben => 'Ordner freigeben …';

  @override
  String get umzugLightroomKeinKatalog =>
      'Die Datei ist kein lesbarer Katalog von Lightroom Classic.';

  @override
  String get umzugLightroomLeer =>
      'Zu keinem Foto des Katalogs wurde eine Datei gefunden.';

  @override
  String umzugLightroomOrdnerFehlt(String name) {
    return 'Ordner „$name“ nicht gefunden';
  }

  @override
  String umzugLightroomOrdnerFrage(int anzahl, String pfad) {
    return 'Im Katalog liegen $anzahl Fotos unter $pfad. Dort ist der Ordner nicht zu lesen. Wähle, wo er jetzt liegt, oder überspringe seine Fotos.';
  }

  @override
  String get umzugLightroomOrdnerWaehlen => 'Ordner wählen';

  @override
  String get umzugLightroomUeberspringen => 'Überspringen';

  @override
  String get umzugLightroomPlanHinweis =>
      'Aus dem Katalog kommen Sterne, Farbmarken, Schlagwörter, Beschreibung, Ort und die Sammlungen als Alben, Sammlungssätze als Albenordner; Stapel bleiben Stapel. In Lightroom abgelehnte Fotos sind nicht vorgewählt. Bereits vorhandene Aufnahmen werden als Dubletten quittiert.';

  @override
  String umzugLightroomBilanz(int fotos, int gefunden, int fehlen) {
    return 'Katalog: $fotos Fotos, $gefunden Dateien gefunden, $fehlen fehlen.';
  }

  @override
  String umzugLightroomNichtUnterstuetzt(int n) {
    return '$n Dateien in einem Format, das die Bibliothek nicht aufnimmt.';
  }

  @override
  String umzugLightroomOhneDatei(int n) {
    return '$n Katalogeinträge ohne Datei übersprungen.';
  }

  @override
  String umzugLightroomBegleiter(int n) {
    return '$n JPEG-Dateien führt Lightroom mit ihrer Rohdatei als ein Foto. Sie kommen als eigene Dateien mit denselben Angaben mit und werden wie sonst mit ihrer Rohdatei gestapelt, wenn das eingestellt ist.';
  }

  @override
  String umzugLightroomKopien(int n) {
    return '$n virtuelle Kopien: Ihre Sammlungen kommen ans Foto, ihre eigene Bewertung und Entwicklung nicht.';
  }

  @override
  String umzugLightroomStapel(int n) {
    return '$n Stapel werden wieder gestapelt, oben liegt das oberste Foto aus Lightroom.';
  }

  @override
  String umzugLightroomNichtUebernommen(int intelligente, int sonstige) {
    return 'Nicht übernommen: $intelligente intelligente Sammlungen sowie $sonstige Bücher, Diashows, Drucke und Webgalerien.';
  }

  @override
  String umzugLightroomFarben(String liste) {
    return 'Farbmarken ohne Gegenstück, nicht übernommen: $liste';
  }

  @override
  String umzugLightroomUebersprungen(String liste) {
    return 'Übersprungene Ordner: $liste';
  }

  @override
  String umzugLightroomSammlungen(int n) {
    return '$n Sammlungen und Einzelheiten';
  }

  @override
  String umzugLightroomSammlung(String name, int gefunden, int imKatalog) {
    return '$name: $gefunden von $imKatalog Fotos';
  }

  @override
  String get umzugLightroomMarkiertSchalter =>
      'Markierte Fotos als Favoriten übernehmen';

  @override
  String umzugLightroomMarkiertHinweis(int n) {
    return '$n Fotos tragen in Lightroom die Flagge „Markiert“.';
  }

  @override
  String get umzugLightroomAbgelehnt =>
      'In Lightroom abgelehnt – nicht vorgewählt';

  @override
  String get umzugLightroomMarkiert => 'In Lightroom markiert';

  @override
  String get katalogTitel => 'Vorhandene Fotoordner';

  @override
  String get katalogText =>
      'Originale bleiben an ihrem bisherigen Ort. Photo Vault verwaltet den Katalog und Vorschauen.';

  @override
  String get katalogOrdnerHinzufuegen => 'Ordner katalogisieren';

  @override
  String get katalogAusschluesse =>
      'Ausschlüsse, ein Muster je Zeile (z. B. privat/**)';

  @override
  String get katalogNeuZuordnen => 'Ordner wiederfinden';

  @override
  String get katalogOriginalZuordnen => 'Original wiederfinden';

  @override
  String get katalogVerwaltet => 'Original in Bibliothek übernehmen';

  @override
  String get katalogOrdnerWaehlen => 'Ordner mit den Originalen auswählen';

  @override
  String get katalogNurLokal =>
      'Direkte Ordnerverwaltung ist in einer lokalen Bibliothek möglich. Vor einem Umzug zum Server müssen die Originale in die Bibliothek übernommen werden.';

  @override
  String get katalogNichtLesbar =>
      'Die lokale Zuordnung ist nicht lesbar. Die Originale bleiben unverändert.';

  @override
  String get katalogFehler =>
      'Der Vorgang konnte nicht abgeschlossen werden. Prüfe den Zugriff und ob die Originale unverändert sind.';

  @override
  String get katalogDateien => 'Zugeordnete Originale';

  @override
  String get katalogGelesen => 'Gelesen';

  @override
  String get katalogNeu => 'Neu';

  @override
  String get katalogDoppelt => 'Bereits vorhanden';

  @override
  String get katalogFehlerzahl => 'Fehler';

  @override
  String get katalogAbgebrochen =>
      'Scan abgebrochen; abgeschlossene Einträge bleiben erhalten.';

  @override
  String get katalogGeprueft => 'Zuordnung nach Inhaltsprüfung übernommen.';

  @override
  String get katalogLeer => 'Noch keine externen Originalordner katalogisiert.';

  @override
  String get ausbauAbbrechen => 'Abbrechen';

  @override
  String get ausbauSchliessen => 'Schließen';

  @override
  String get ausbauSpeichern => 'Speichern';

  @override
  String get ausbauZurueck => 'Zurück';

  @override
  String get ausbauName => 'Name';

  @override
  String get ausbauUmbenennen => 'Umbenennen';

  @override
  String get ausbauLoeschen => 'Löschen';

  @override
  String get ausbauNeuLaden => 'Neu prüfen';

  @override
  String get variantenTitel => 'Bearbeitungsvarianten';

  @override
  String get variantenText =>
      'Mehrere Entwicklungen desselben Originals mit eigenen Masken und Zuschnitten.';

  @override
  String get variantenSichern => 'Als Variante speichern';

  @override
  String get variantenAktivieren => 'Variante aktivieren';

  @override
  String get variantenVergleichen => 'Varianten vergleichen';

  @override
  String get variantenLeer => 'Noch keine Bearbeitungsvariante gespeichert.';

  @override
  String get variantenFehler =>
      'Die Variante konnte nicht übernommen werden. Der bisherige Stand bleibt erhalten.';

  @override
  String get variantenLoeschenFrage =>
      'Nur diese Bearbeitungsvariante löschen? Das Original bleibt erhalten.';

  @override
  String get zuschnittTitel => 'Zuschnitt';

  @override
  String get zuschnittFrei => 'Frei';

  @override
  String get zuschnittOriginal => 'Original';

  @override
  String get zuschnittTauschen => 'Hoch- und Querformat tauschen';

  @override
  String get zuschnittLinks => 'Links (%)';

  @override
  String get zuschnittOben => 'Oben (%)';

  @override
  String get zuschnittBreite => 'Breite (%)';

  @override
  String get zuschnittHoehe => 'Höhe (%)';

  @override
  String get zuschnittDrehen => 'Um 90° drehen';

  @override
  String get arbeitskopienTitel => 'Offline-Arbeitsvorschauen';

  @override
  String get arbeitskopienVorbereiten => 'Für Offline-Bearbeitung vorbereiten';

  @override
  String get arbeitskopienText =>
      'Eine kleine neutrale Vorschau speichert Bearbeitungsschritte. Das Original wird später für die endgültige Ausgabe benötigt. Arbeitsvorschauen und noch nicht übernommene Entwürfe liegen nur auf diesem Gerät.';

  @override
  String get arbeitskopienEntwurf => 'Offline-Entwurf speichern';

  @override
  String get arbeitskopienAnwenden => 'Am Original ausführen';

  @override
  String get arbeitskopienKonflikt =>
      'Original oder Bearbeitung wurde seit dem Vorbereiten geändert. Der Entwurf bleibt erhalten.';

  @override
  String get arbeitskopienAlsVariante => 'Entwurf als neue Variante übernehmen';

  @override
  String get arbeitskopienLeer => 'Noch keine Arbeitsvorschauen vorbereitet.';

  @override
  String get arbeitskopienFehler =>
      'Die Arbeitsvorschau ist nicht verfügbar oder kann nicht geprüft werden.';

  @override
  String get arbeitskopienStatus =>
      'Bearbeitung mit Arbeitsvorschau · endgültige Ausgabe ausstehend';

  @override
  String get farbraumTitel => 'Farbmanagement und Druckvorschau';

  @override
  String get farbraumBildschirm => 'Bildschirmprofil';

  @override
  String get farbraumDruck => 'Drucker- und Papierprofil';

  @override
  String get farbraumAusgabe => 'Ausgabeprofil';

  @override
  String get farbraumProfilWaehlen => 'ICC-Profil auswählen';

  @override
  String get farbraumStandard => 'sRGB';

  @override
  String get farbraumVorschau => 'Druckvorschau';

  @override
  String get farbraumWarnung => 'Farben außerhalb des Druckfarbraums markieren';

  @override
  String get farbraumFehler =>
      'Das Profil oder die Farbtransformation ist nicht verfügbar. Es wird keine bestätigte Druckvorschau angezeigt.';

  @override
  String get farbraumHinweis =>
      'Die Vorschau verwendet das gewählte Druckprofil. Verlässliche Farben setzen ein passendes, kalibriertes Bildschirmprofil voraus.';

  @override
  String get speicherkarteTitel => 'Speicherorte und Sicherungen';

  @override
  String get speicherkarteText =>
      'Wo Originale und Kopien liegen und was zuletzt tatsächlich geprüft wurde.';

  @override
  String get speicherkarteLokal => 'In dieser Bibliothek';

  @override
  String get speicherkarteExtern => 'In eigenen Fotoordnern';

  @override
  String get speicherkarteServer => 'Auf dem verbundenen Server';

  @override
  String get speicherkarteKopie => 'Auf diesem Gerät verfügbar';

  @override
  String get speicherkarteSicherung => 'Geprüfte Sicherungskopie';

  @override
  String get speicherkarteUngeprueft => 'Sicherungsstand unbekannt';

  @override
  String get speicherkarteFehlt => 'Nicht verfügbar oder verändert';

  @override
  String get speicherkartePruefen => 'Sicherungsziel prüfen';

  @override
  String get speicherkarteHistorisch =>
      'Die Bestätigung gilt für den Zeitpunkt der Inhaltsprüfung. Abgezogene oder später veränderte Ziele sind damit nicht erneut geprüft.';

  @override
  String get speicherkartePruefungLaeuft => 'Dateiinhalte werden geprüft …';

  @override
  String get speicherkarteKeinZiel => 'Noch kein Sicherungsziel geprüft.';

  @override
  String get speicherkarteDateien => 'Aufnahmen anzeigen';

  @override
  String get speicherkarteGesperrt =>
      'Gesperrte Aufnahmen werden nur als Anzahl angezeigt.';

  @override
  String get speicherkarteSicherungFehlt => 'Keine bestätigte Kopie gefunden';

  @override
  String get backupVariantenOffen => 'Noch zu sichernde Variantendateien';

  @override
  String get entwWerkzeugeTitel => 'Bearbeitungswerkzeuge';

  @override
  String get arbeitskopienBereit => 'Arbeitsvorschau ist vorbereitet.';

  @override
  String get arbeitskopienBearbeiten => 'Offline bearbeiten';

  @override
  String get arbeitskopienLoeschenFrage =>
      'Arbeitsvorschau und ihren lokalen Entwurf löschen? Das Original und übernommene Varianten bleiben erhalten.';

  @override
  String get speicherkartePapierkorb => 'Im Papierkorb';

  @override
  String get speicherkarteBestand => 'Fotos und Videos';

  @override
  String get speicherkarteOrte => 'Aktuelle Originalorte';

  @override
  String get speicherkarteNachweise => 'Sicherungsnachweise';

  @override
  String get speicherkarteLetztePruefung => 'Inhalt geprüft am';

  @override
  String get speicherkarteNichtVerbunden => 'Ziel derzeit nicht erreichbar';

  @override
  String get speicherkarteTeilpruefung => 'Teilprüfung';

  @override
  String get speicherkartePruefziel =>
      'Sicherungsordner direkt auswählen: PhotoVault-Backup oder PhotoVault-AutoBackup';

  @override
  String get speicherkarteKeineAktuellenOriginale =>
      'Es gibt keine ungesperrten Originale für diese Prüfung.';

  @override
  String get speicherkarteStandNurDateien =>
      'Lokale Verfügbarkeit wird ohne Inhaltsprüfung angezeigt. Für Sicherungskopien gilt der jeweils angegebene Prüfzeitpunkt. Arbeitsvorschauen ersetzen keine Originale. Mehrere Orte können dieselbe Aufnahme enthalten.';

  @override
  String get speicherkarteNachweisUnlesbar =>
      'Gespeicherte Sicherungsnachweise sind nicht lesbar. Der Sicherungsstand wird deshalb als unbekannt angezeigt.';

  @override
  String get speicherkarteAbbruchNachDatei => 'Abbruch nach aktueller Datei';

  @override
  String get speicherkarteFehler =>
      'Die Übersicht oder Prüfung konnte nicht vollständig geladen werden. Prüfe den gewählten Sicherungsordner und den Zugriff auf die Speicherorte.';

  @override
  String get farbraumSystem => 'Automatisch über das Betriebssystem';

  @override
  String get farbraumBeibehalten => 'Eingebetteten Farbraum beibehalten';

  @override
  String get farbraumKeinProfil => 'Kein Druckprofil gewählt';

  @override
  String get farbraumEigenesProfil => 'Eigenes ICC-Profil';

  @override
  String get farbraumVerwendung =>
      'Profile gelten auf diesem Gerät für diese Bibliothek. Das Ausgabeprofil gilt für gerenderte JPEG-Exporte. Originaldateien bleiben unverändert; Datenschutzexporte erhalten sRGB.';

  @override
  String get farbraumPapier => 'Papierfarbe simulieren';

  @override
  String get farbraumIntentWahrnehmung => 'Wahrnehmungsgetreu';

  @override
  String get farbraumIntentRelativ => 'Relativ farbmetrisch';

  @override
  String get farbraumIntentSaettigung => 'Sättigungserhaltend';

  @override
  String get farbraumIntentAbsolut => 'Absolut farbmetrisch';

  @override
  String get zuschnittZiehen =>
      'Im Bild ziehen, um einen Ausschnitt zu wählen. Ein Tippen setzt ihn zurück.';

  @override
  String get katalogGrenzen =>
      'Externe Originale und ihre Beilagen bleiben unverändert. Für Retusche oder den gesperrten Ordner zuerst eine Kopie in die Bibliothek übernehmen. Die externe Quelldatei bleibt dabei außerhalb des Schutzes.';

  @override
  String get farbraumP3 => 'Display P3';

  @override
  String get integVarianteFehlt =>
      'Variantendatei fehlt oder wurde verändert. Stelle die Variante aus einer Sicherung wieder her oder entferne sie in der Variantenübersicht.';

  @override
  String get speicherinventarTitel => 'Bibliotheken und Datenträger';

  @override
  String get speicherinventarText =>
      'Alle hier bekannten Bibliotheken und ihre gespeicherten Sicherungsziele. Weitere Bibliotheken kannst du hinzufügen.';

  @override
  String get speicherinventarGeraet => 'Dieses Gerät';

  @override
  String get speicherinventarLaufwerkUnbekannt =>
      'Datenträger nicht ermittelbar';

  @override
  String get speicherinventarHistorisch =>
      'Zuletzt diesem Datenträger zugeordnet';

  @override
  String get speicherinventarAktiv => 'Geöffnete Bibliothek';

  @override
  String get speicherinventarErreichbar => 'Ordner erreichbar';

  @override
  String get speicherinventarNichtErreichbar =>
      'Nicht erreichbar oder Zugriff fehlt';

  @override
  String get speicherinventarKeineNachweise =>
      'Sicherungsstand nicht ermittelt';

  @override
  String get speicherinventarListeFehler =>
      'Einige gespeicherte Ortsangaben konnten nicht geladen oder aktualisiert werden. Die geöffnete Bibliothek bleibt sichtbar.';

  @override
  String get speicherinventarDetailHinweis =>
      'Die Fotozahlen und Sicherungsdetails weiter unten beziehen sich auf die geöffnete Bibliothek. Die anderen Bibliotheken werden für diese Übersicht nicht geöffnet.';

  @override
  String get speicherinventarLaufwerkHinweis =>
      'Die Gruppierung nach Datenträgern bestätigt noch keine voneinander unabhängigen Sicherungskopien.';

  @override
  String get speicherinventarAktuelleFotos => 'Fotos der geöffneten Bibliothek';

  @override
  String speicherinventarBibliothek(String name) {
    return 'Bibliothek: $name';
  }

  @override
  String speicherinventarSicherung(String name) {
    return 'Sicherungsziel für $name';
  }

  @override
  String speicherinventarNachweis(String datum, int anzahl) {
    final intl.NumberFormat anzahlNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    return 'Prüfung vom $datum: $anzahlString bestätigte Originale';
  }

  @override
  String get speicherinventarJetztUnter => 'Jetzt unter';

  @override
  String get speicherinventarWeiterePfade => 'Weitere bekannte Pfade';

  @override
  String get speicherinventarKeinKatalog => 'Katalogdatei nicht gefunden';

  @override
  String get speicherinventarHinzufuegen => 'Vorhandene Bibliothek hinzufügen';

  @override
  String get speicherinventarOrdnerWaehlen =>
      'Vorhandenen Bibliotheksordner wählen. Er enthält die Datei library.sqlite und den Unterordner library. Fotos werden nicht verschoben.';

  @override
  String get speicherinventarFalscherOrdner =>
      'Hier wurde keine Bibliothek gefunden. Wähle den übergeordneten Ordner mit library.sqlite, nicht den Unterordner mit den Originalen.';

  @override
  String get speicherinventarHinzufuegenFehler =>
      'Die Bibliothek konnte nicht zur Übersicht hinzugefügt werden. Prüfe den Ordner und die Zugriffsrechte.';

  @override
  String get speicherinventarDetails => 'Ortsangaben anzeigen';

  @override
  String speicherinventarDateien(String name) {
    return 'Bibliotheksdateien von $name';
  }

  @override
  String get restaurGrundSpeicherbudget =>
      'Das vergrößerte Bild benötigt mehr Arbeitsspeicher als für diesen Auftrag vorgesehen. Wähle eine kleinere Ausgabe.';

  @override
  String get katalogAbgleichText =>
      'Geplante Prüfungen erstellen eine Vorschau, solange die App geöffnet ist. Neue Dateien werden erst nach Bestätigung katalogisiert. Externe Originale werden nicht verändert.';

  @override
  String get katalogAbgleichPruefen => 'Änderungen prüfen';

  @override
  String get katalogAbgleichPlanen => 'Prüfung planen';

  @override
  String get katalogAbgleichAus => 'Keine geplante Prüfung';

  @override
  String katalogAbgleichIntervall(int stunden) {
    return 'Prüfung alle $stunden Stunden';
  }

  @override
  String katalogAbgleichStand(String datum) {
    return 'Vorschau vom $datum';
  }

  @override
  String get katalogAbgleichUnvollstaendig =>
      'Prüfung unvollständig. Fehlende Dateien wurden nicht bewertet.';

  @override
  String katalogAbgleichZahlen(int neu, int geaendert, int fehlt) {
    return '$neu neu · $geaendert verändert · $fehlt nicht gefunden';
  }

  @override
  String get katalogAbgleichKonflikte =>
      'Veränderte und nicht gefundene Originale bleiben als Konflikte erhalten. Metadaten und vorhandene Aufnahmen werden nicht überschrieben oder gelöscht.';

  @override
  String get katalogAbgleichVorschau => 'Änderungsvorschau';

  @override
  String get katalogAbgleichMehr =>
      'Die Vorschau zeigt die ersten 100 Einträge.';

  @override
  String get katalogAbgleichGeaendert => 'Inhalt verändert – Zuordnung prüfen';

  @override
  String get katalogAbgleichUebernehmen => 'Neue Dateien katalogisieren';

  @override
  String katalogAbgleichFrage(int anzahl) {
    return '$anzahl neue Dateien werden ohne Kopie in den Katalog aufgenommen. Veränderte und fehlende Aufnahmen bleiben unverändert.';
  }

  @override
  String get schutzTitel => 'Sicherung und Speicherfreigabe planen';

  @override
  String get schutzText =>
      'Lege zuerst einen weiteren Originalort und eine zusätzliche Sicherung auf getrennten physischen Datenträgern an. Nach aktueller Prüfung kannst du lokale Originaldateien freigeben. Fotos und Metadaten bleiben im Katalog.';

  @override
  String get schutzNurLokal =>
      'Dieser Assistent arbeitet mit einer lokalen Bibliothek und ihren externen Originalverweisen.';

  @override
  String get schutzOriginalort => 'Externen Originalordner wählen';

  @override
  String get schutzSicherungsort => 'Vorhandene Sicherung wählen';

  @override
  String get schutzSchrittOriginal => '1. Weiteren Originalort anlegen';

  @override
  String get schutzSchrittSicherung => '2. Zusätzliche Sicherung anlegen';

  @override
  String get schutzSchrittPruefen => '3. Kopien prüfen und Freigabe planen';

  @override
  String get schutzKopienAnlegen => 'Originalkopien anlegen';

  @override
  String get schutzSicherungErstellen => 'Bibliothek sichern';

  @override
  String get schutzVerschluesselt =>
      'Neue Sicherung mit Passphrase verschlüsseln';

  @override
  String get schutzUnabhaengig =>
      'Ich bestätige: Der externe Originalort und die zusätzliche Sicherung liegen auf getrennten physischen Datenträgern, unabhängig von der bisherigen Bibliothek.';

  @override
  String get schutzPruefen => 'Inhalte prüfen und Plan erstellen';

  @override
  String schutzPlan(int anzahl, int gesamt, String bytes) {
    return '$anzahl von $gesamt geprüften lokalen Originalen können freigegeben werden: $bytes.';
  }

  @override
  String get schutzNachFreigabe =>
      'Nach der Freigabe bleibt der externe Originalort mit dem Katalog verknüpft. Er muss zum Öffnen der Originale verbunden sein. Die zusätzliche Sicherung bleibt als Rückfallkopie erhalten. Gesperrte Fotos und Papierkorb sind ausgenommen.';

  @override
  String get schutzFreigeben => 'Lokalen Speicher freigeben';

  @override
  String schutzFreigebenFrage(int anzahl, String bytes) {
    return '$anzahl lokale Originaldateien mit $bytes entfernen? Der Katalog verweist danach auf den externen Originalort. Beide verbleibenden Kopien werden vor jedem Entfernen erneut geprüft.';
  }

  @override
  String schutzFreigegeben(int anzahl, String bytes) {
    return '$anzahl lokale Dateien entfernt, $bytes freigegeben.';
  }

  @override
  String schutzKopiert(int anzahl) {
    return '$anzahl Originalkopien angelegt oder inhaltlich bestätigt.';
  }

  @override
  String get schutzSicherungAngelegt =>
      'Sicherungslauf beendet. Die Inhaltsprüfung zeigt, welche Originale vollständig geschützt sind.';

  @override
  String get schutzAbgebrochen =>
      'Vorgang abgebrochen. Bereits fertiggestellte Kopien bleiben erhalten.';

  @override
  String get schutzDatentraeger =>
      'Die Datenträger konnten nicht eindeutig unterschieden werden. Wähle getrennte Laufwerke; zwei Ordner auf demselben Laufwerk genügen nicht.';

  @override
  String get schutzBestaetigungFehlt =>
      'Bestätige zuerst die physische Unabhängigkeit der Datenträger.';

  @override
  String get schutzKonflikt =>
      'Datei oder Zuordnung hat sich geändert. Prüfe die Kopien erneut, bevor du Speicher freigibst.';

  @override
  String get schutzKopieFehlt =>
      'Eine benötigte Rückfallkopie fehlt oder stimmt inhaltlich nicht mehr. Die lokale Datei bleibt erhalten.';

  @override
  String get schutzZielFehler =>
      'Der Zielordner ist nicht erreichbar oder nicht geeignet. Wähle einen Ordner außerhalb der Bibliothek.';

  @override
  String get schutzFehler =>
      'Der Vorgang konnte nicht abgeschlossen werden. Prüfe Zielordner, Passphrase und freien Speicher.';

  @override
  String get datierungErklaerung =>
      'Ein bekannter Kalenderbereich erhält keine erfundene Uhrzeit. Originaldatei und ursprünglicher Zeitstempel bleiben erhalten. Zeiträume stehen in der Zeitleiste beim Beginn; die Suche berücksichtigt den gesamten Bereich.';

  @override
  String get datierungTag => 'Tag';

  @override
  String get datierungMonat => 'Monat';

  @override
  String get datierungJahr => 'Jahr';

  @override
  String get datierungZeitraum => 'Zeitraum';

  @override
  String get datierungManuell => 'Eigene Angabe';

  @override
  String get datierungBeschriftung => 'Beschriftung des Fotos';

  @override
  String get datierungUeberlieferung => 'Überlieferung';

  @override
  String get datierungDatei => 'Dateiangaben';

  @override
  String get datierungDateiname => 'Dateiname';

  @override
  String get datierungUnbekannt => 'Unbekannt';

  @override
  String get datierungQuelle => 'Quelle';

  @override
  String get datierungHinweis => 'Hinweis zur Herkunft';

  @override
  String get datierungVon => 'Jahr, Monat oder Beginn';

  @override
  String get datierungBis => 'Ende einschließlich';

  @override
  String get datierungUngueltig =>
      'Bitte einen gültigen Kalenderbereich eingeben.';

  @override
  String get exportRaw16 => '16-Bit-TIFF aus RAW-Original (neutral, linear)';

  @override
  String get exportRaw16Text =>
      'Neue Datei nur aus RAW: Sensordaten neutral und linear, ohne Entwicklung';

  @override
  String get exportTiff16 => '16-Bit-TIFF mit Entwicklung';

  @override
  String get exportTiff16Text =>
      'Volle Auflösung mit Entwicklung, Zuschnitt und Masken, 16 Bit je Kanal – für Druck und Weiterbearbeitung';

  @override
  String get exportTiff16NurMac =>
      'Gibt es bisher nur unter macOS: Unter Linux und Windows rechnet die Entwicklung mit 8 Bit.';

  @override
  String get exportVorgabeFormatJpeg => 'JPEG';

  @override
  String get exportVorgabeFormatTiff16 => '16-Bit-TIFF';

  @override
  String get exportVorgabeFormatTiff16Hinweis =>
      'Unkomprimiert mit 16 Bit je Kanal, mit Entwicklung, Zuschnitt und Masken, im Ausgabeprofil der Farbverwaltung. Wasserzeichen, Ort und Aufnahmeangaben wie beim JPEG. Etwa 6 Byte je Bildpunkt, bei 45 Megapixeln rund 270 MB.';

  @override
  String get exportVorgabeTiff16Voll => '16-Bit-TIFF, volle Auflösung';

  @override
  String exportVorgabeTiff16Kante(int kante) {
    return '16-Bit-TIFF, lange Kante $kante px';
  }

  @override
  String get exportMehrfach => 'In mehreren Voreinstellungen …';

  @override
  String get exportMehrfachText =>
      'Dieselben Fotos auf einmal in mehreren Grössen oder Formaten, jede Voreinstellung in einem eigenen Unterordner';

  @override
  String get exportMehrfachTitel => 'In mehreren Voreinstellungen exportieren';

  @override
  String get exportMehrfachHinweis =>
      'Jede gewählte Voreinstellung bekommt im Zielordner einen Unterordner mit ihrem Namen.';

  @override
  String exportMehrfachFertig(
    int erledigt,
    int gesamt,
    int teile,
    String ziel,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      teile,
      locale: localeName,
      other: '$teile Unterordner',
      one: 'einen Unterordner',
    );
    return '$erledigt von $gesamt Dateien in $_temp0 von $ziel exportiert';
  }

  @override
  String exportMehrfachAbgebrochen(int erledigt, int gesamt, String ziel) {
    return 'Export abgebrochen: $erledigt von $gesamt Dateien liegen vollständig in den Unterordnern von $ziel';
  }

  @override
  String get sucheExakterIndex =>
      'Optionaler exakter Suchindex: Aufbau benötigt Zeit und Speicher; je nach Bildbestand schneller oder langsamer.';

  @override
  String get datierungBeispielJahr => '1985';

  @override
  String get datierungBeispielMonat => '1985-06';

  @override
  String get datierungBeispielTag => '1985-06-15';

  @override
  String get zusfMenue => 'Zusammenfügen';

  @override
  String get zusfHdr => 'Zu HDR zusammenfügen …';

  @override
  String get zusfPanorama => 'Zu Panorama zusammenfügen …';

  @override
  String get zusfHdrTitel => 'Zu HDR zusammenfügen';

  @override
  String get zusfPanoramaTitel => 'Zu Panorama zusammenfügen';

  @override
  String zusfHdrText(int anzahl) {
    return '$anzahl Aufnahmen einer Belichtungsreihe werden zu einem Bild verschmolzen, das in Lichtern und Schatten mehr Zeichnung hat. Das Ergebnis wird ein neues Foto; die Quellen liegen danach als Varianten dahinter.';
  }

  @override
  String zusfPanoramaText(int anzahl) {
    return '$anzahl Aufnahmen eines Schwenks werden zu einem breiten Bild zusammengesetzt. Die Reihenfolge spielt keine Rolle; benachbarte Aufnahmen sollten sich um etwa ein Drittel überlappen. Das Ergebnis wird ein neues Foto; die Quellen liegen danach als Varianten dahinter.';
  }

  @override
  String zusfAusgelassen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl ausgewählte Aufnahmen bleiben außen vor (Videos, gesperrte oder im Papierkorb).',
      one:
          'Eine ausgewählte Aufnahme bleibt außen vor (Video, gesperrt oder im Papierkorb).',
    );
    return '$_temp0';
  }

  @override
  String get zusfAusrichten =>
      'Aus der Hand aufgenommen – Aufnahmen aneinander ausrichten';

  @override
  String get zusfDrehung => 'Auch eine leichte Drehung ausgleichen';

  @override
  String get zusfZuschneiden => 'Auf das größte volle Rechteck zuschneiden';

  @override
  String get zusfZuschneidenHinweis =>
      'Ohne Zuschnitt bleiben die Ränder schwarz.';

  @override
  String get zusfGeisterHinweis =>
      'Was sich zwischen den Aufnahmen bewegt, kann doppelt oder halb durchsichtig erscheinen.';

  @override
  String get zusfStarten => 'Zusammenfügen';

  @override
  String get zusfLaufHdr => 'HDR wird zusammengefügt';

  @override
  String get zusfLaufPanorama => 'Panorama wird zusammengefügt';

  @override
  String get zusfFertigHdr =>
      'Das HDR-Bild ist fertig und liegt vorn im Stapel seiner Quellen.';

  @override
  String get zusfFertigPanorama =>
      'Das Panorama ist fertig und liegt vorn im Stapel seiner Quellen.';

  @override
  String get zusfFokus => 'Fokus-Stapeln …';

  @override
  String get zusfMittelwert => 'Zum Mittelwert stapeln …';

  @override
  String get zusfFokusTitel => 'Fokus-Stapeln';

  @override
  String get zusfMittelwertTitel => 'Zum Mittelwert stapeln';

  @override
  String zusfFokusText(int anzahl) {
    return '$anzahl Aufnahmen mit verschiedenem Fokus werden zu einem Bild verschmolzen, in dem jede Stelle aus der Aufnahme kommt, die dort am schärfsten ist. Das Ergebnis wird ein neues Foto; die Quellen liegen danach als Varianten dahinter.';
  }

  @override
  String zusfMittelwertText(int anzahl) {
    return '$anzahl Aufnahmen desselben Motivs werden gemittelt. Das mindert das Rauschen; was sich bewegt, verwischt wie bei einer langen Belichtung. Das Ergebnis wird ein neues Foto; die Quellen liegen danach als Varianten dahinter.';
  }

  @override
  String get zusfFokusHinweis =>
      'Ändert das Objektiv beim Fokussieren den Bildausschnitt merklich, können am Rand Doppelkanten bleiben.';

  @override
  String get zusfMittelwertHinweis =>
      'Vom Stativ aufgenommen? Dann ohne „Aus der Hand aufgenommen“ – Bewegtes wie Wasser oder Wolken stört sonst das Ausrichten.';

  @override
  String get zusfLaufFokus => 'Fokus-Stapel wird berechnet';

  @override
  String get zusfLaufMittelwert => 'Mittelwert wird berechnet';

  @override
  String get zusfFertigFokus =>
      'Der Fokus-Stapel ist fertig und liegt vorn im Stapel seiner Quellen.';

  @override
  String get zusfFertigMittelwert =>
      'Das gemittelte Bild ist fertig und liegt vorn im Stapel seiner Quellen.';

  @override
  String zusfTeilweise(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl Aufnahmen überlappen mit keiner anderen und wurden nicht eingefügt.',
      one:
          'Eine Aufnahme überlappt mit keiner anderen und wurde nicht eingefügt.',
    );
    return '$_temp0';
  }

  @override
  String zusfAnzahl(int mindestens, int hoechstens) {
    return 'Dafür braucht es $mindestens bis $hoechstens Fotos (keine Videos, keine gesperrten).';
  }

  @override
  String get zusfFehlerUeberlappung =>
      'Die Aufnahmen überlappen zu wenig, um sie zusammenzusetzen. Benachbarte Aufnahmen eines Schwenks sollten sich um etwa ein Drittel überlappen.';

  @override
  String zusfFehlerGroesse(String name) {
    return 'Die Aufnahmen einer Belichtungsreihe brauchen dasselbe Seitenverhältnis – „$name“ passt nicht dazu.';
  }

  @override
  String get zusfFehlerAusrichtung =>
      'Die Aufnahmen ließen sich nicht schlüssig aneinander ausrichten.';

  @override
  String zusfFehlerUnlesbar(String name) {
    return '„$name“ ließ sich nicht lesen.';
  }

  @override
  String zusfFehlerAllgemein(String fehler) {
    return 'Zusammenfügen gescheitert: $fehler';
  }

  @override
  String zusfFehlerAusrichtungQuelle(String name) {
    return '„$name“ passt auch ausgerichtet nicht auf die übrigen Aufnahmen – sie ist stärker verschoben, als sich ausgleichen lässt, oder zeigt etwas anderes. Vom Stativ aufgenommen? Dann ohne „Aus der Hand aufgenommen“.';
  }

  @override
  String zusfFehlerZuGross(String name) {
    return '„$name“ ist zu groß, um es zusammenzufügen, und ließ sich vorher nicht verkleinern.';
  }

  @override
  String get zusfFehlerZuKlein =>
      'Die Aufnahmen sind zu klein, um sie verlässlich aneinander auszurichten. Ohne „Aus der Hand aufgenommen“ lassen sie sich trotzdem verschmelzen.';

  @override
  String get zusfFehlerKeinSchwenk =>
      'Die Aufnahmen zeigen fast denselben Ausschnitt. Für ein Panorama wird die Kamera zwischen den Aufnahmen geschwenkt; eine Belichtungsreihe wird mit „Zu HDR zusammenfügen“ verschmolzen.';

  @override
  String zusfFehlerQuelleGesperrt(String name) {
    return '„$name“ wurde während des Zusammenfügens gesperrt. Das Ergebnis wurde deshalb nicht abgelegt.';
  }

  @override
  String zusfFehlerQuelleWeg(String name) {
    return '„$name“ wurde während des Zusammenfügens gelöscht oder in den Papierkorb gelegt. Das Ergebnis wurde deshalb nicht abgelegt.';
  }

  @override
  String get zusfFehlerErgebnisGesperrt =>
      'Genau dieses Bild gibt es schon – es liegt im gesperrten Ordner.';

  @override
  String zusfFehlerEinlesen(String fehler) {
    return 'Das fertige Bild ließ sich nicht in die Bibliothek bringen: $fehler';
  }

  @override
  String get zusfFehlerNichtAngekommen =>
      'Der Server hat das Bild angenommen, hier ist es aber noch nicht angekommen. Ein zweiter Versuch ordnet es ein.';

  @override
  String get zusfFehlerNichtVerbunden =>
      'Keine Verbindung zum Server – das Bild wurde nicht hochgeladen.';

  @override
  String get zusfFehlerOhneErgebnis =>
      'Die Berechnung endete ohne Ergebnis, vermutlich reichte der Arbeitsspeicher nicht. Mit weniger oder kleineren Aufnahmen geht es eher.';

  @override
  String zusfFehlerRechnen(String fehler) {
    return 'Beim Rechnen ging etwas Unerwartetes schief: $fehler';
  }

  @override
  String get zusfZurueckgeholt =>
      'Genau dieses Bild lag im Papierkorb; es ist zurückgeholt.';

  @override
  String get zusfLaeuftSchon =>
      'Es wird schon zusammengefügt. Das nächste lässt sich starten, sobald dieses Bild fertig ist.';

  @override
  String get angabenMenue => 'Angaben übertragen';

  @override
  String get angabenKopieren => 'Angaben dieses Fotos kopieren';

  @override
  String get angabenEinfuegenMenue => 'Kopierte Angaben übertragen …';

  @override
  String angabenKopiert(String datei) {
    return 'Angaben von „$datei“ kopiert.';
  }

  @override
  String get angabenTitel => 'Angaben übertragen';

  @override
  String angabenUntertitel(String datei, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: 'ein Foto',
    );
    return 'Von „$datei“ auf $_temp0';
  }

  @override
  String get angabenBewertung => 'Bewertung';

  @override
  String get angabenFarbe => 'Farbmarkierung';

  @override
  String get angabenFavorit => 'Favorit';

  @override
  String get angabenSchlagwoerter => 'Schlagwörter (kommen hinzu)';

  @override
  String get angabenBeschreibung => 'Beschreibung';

  @override
  String get angabenDatum => 'Aufnahmezeit';

  @override
  String get angabenDatumHinweis => 'Alle bekommen genau diesen Zeitpunkt.';

  @override
  String get angabenOrt => 'Ort';

  @override
  String get angabenKeine => 'keine';

  @override
  String get angabenJa => 'ja';

  @override
  String get angabenNein => 'nein';

  @override
  String get angabenUebertragen => 'Übertragen';

  @override
  String angabenRueck(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: 'ein Foto',
    );
    return 'Angaben auf $_temp0 übertragen.';
  }

  @override
  String auswRueckMetadaten(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos',
      one: '1 Foto',
    );
    return 'Angaben für $_temp0 geändert';
  }

  @override
  String auswKiUebernommen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'KI-Beschreibung für $anzahl Fotos übernommen',
      one: 'KI-Beschreibung für 1 Foto übernommen',
      zero:
          'Keine KI-Beschreibung übernommen – die Fotos haben schon eine Beschreibung oder keine KI-Beschreibung',
    );
    return '$_temp0';
  }

  @override
  String get werkzStichwortImportTitel => 'Stichwortliste einlesen';

  @override
  String get werkzStichwortImportText =>
      'Schlagwörter aus einer Stichwortliste von Lightroom, digiKam oder Bridge übernehmen. Die Hierarchie wird aufgelöst: Jeder Begriff wird ein eigenes Schlagwort.';

  @override
  String get werkzStichwortExportTitel => 'Stichwortliste speichern';

  @override
  String get werkzStichwortExportText =>
      'Alle Schlagwörter als Textdatei, die Lightroom, digiKam und Bridge einlesen.';

  @override
  String stichwortFrage(int neu) {
    String _temp0 = intl.Intl.pluralLogic(
      neu,
      locale: localeName,
      other: '$neu neue Schlagwörter anlegen?',
      one: 'Ein neues Schlagwort anlegen?',
    );
    return '$_temp0';
  }

  @override
  String stichwortFrageText(int gesamt, int vorhanden) {
    return 'In der Liste stehen $gesamt Begriffe, $vorhanden davon gibt es schon.';
  }

  @override
  String stichwortOrdnung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl Ordnungsbegriffe in eckigen Klammern werden übersprungen; Lightroom schreibt solche nicht in die Fotos.',
      one:
          'Ein Ordnungsbegriff in eckigen Klammern wird übersprungen; Lightroom schreibt solche nicht in die Fotos.',
    );
    return '$_temp0';
  }

  @override
  String stichwortSynonyme(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl Synonyme werden nicht übernommen, weil Photo Vault keine Synonyme kennt.',
      one:
          'Ein Synonym wird nicht übernommen, weil Photo Vault keine Synonyme kennt.',
    );
    return '$_temp0';
  }

  @override
  String get stichwortAnlegen => 'Anlegen';

  @override
  String stichwortAngelegt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Schlagwörter angelegt.',
      one: 'Ein Schlagwort angelegt.',
    );
    return '$_temp0';
  }

  @override
  String get stichwortNichtsNeues =>
      'Alle Begriffe der Liste gibt es schon als Schlagwort.';

  @override
  String get stichwortLeer => 'In der Datei steht keine Stichwortliste.';

  @override
  String stichwortGespeichert(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Schlagwörter',
      one: 'Ein Schlagwort',
    );
    return '$_temp0 gespeichert.';
  }

  @override
  String get stichwortKeine => 'Es gibt noch keine Schlagwörter.';

  @override
  String stichwortFehler(String fehler) {
    return 'Das ging nicht: $fehler';
  }

  @override
  String get viewerFokusZeigen => 'Fokuspunkt zeigen';

  @override
  String get viewerFokusVerbergen => 'Fokuspunkt verbergen';

  @override
  String viewerFokusQuelle(String quelle) {
    return 'Fokuspunkt laut $quelle';
  }

  @override
  String get viewerKeinFokus => 'Die Datei enthält keinen Fokuspunkt';

  @override
  String get viewerFokusNurOriginal =>
      'Den Fokuspunkt gibt es nur für das Original, nicht für eine bearbeitete Fassung';

  @override
  String get werkzAusrichtungTitel => 'Gedrehte Fotos finden';

  @override
  String get werkzAusrichtungText =>
      'Findet Fotos, deren Inhalt quer oder auf dem Kopf steht, etwa eingescannte Papierbilder, und dreht die bestätigten.';

  @override
  String get ausrTitel => 'Gedrehte Fotos finden';

  @override
  String get ausrText =>
      'Photo Vault erkennt die Lage an den Gesichtern: In einem aufrechten Foto liegen die Augen über dem Mund. Fotos ohne Gesicht bekommen deshalb keinen Vorschlag. Gedreht wird erst, wenn du bestätigst, und zwar wie in Entwickeln: Das Original bleibt unverändert.';

  @override
  String get ausrNurOhneGesichter => 'Nur Fotos ohne erkannte Gesichter';

  @override
  String get ausrNurOhneGesichterText =>
      'Ein gedrehtes Foto fällt beim Import durch die Gesichtserkennung. Das sind weit weniger Fotos, die Suche geht schneller.';

  @override
  String get ausrSuchen => 'Suchen';

  @override
  String ausrFortschritt(int erledigt, int gesamt) {
    return '$erledigt von $gesamt';
  }

  @override
  String get ausrKeine => 'Keine gedrehten Fotos gefunden.';

  @override
  String ausrGefunden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos stehen vermutlich verkehrt',
      one: 'Ein Foto steht vermutlich verkehrt',
    );
    return '$_temp0';
  }

  @override
  String ausrUmGrad(int grad) {
    return 'um $grad° im Uhrzeigersinn drehen';
  }

  @override
  String ausrDrehen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos drehen',
      one: 'Ein Foto drehen',
    );
    return '$_temp0';
  }

  @override
  String get ausrDrehenHinweis =>
      'Fotos, die schon in Entwickeln bearbeitet wurden, sind nicht dabei; sie drehst du dort.';

  @override
  String ausrGedreht(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Fotos gedreht.',
      one: 'Ein Foto gedreht.',
    );
    return '$_temp0';
  }

  @override
  String ausrGedrehtMitFehlern(int gedreht, int fehler) {
    String _temp0 = intl.Intl.pluralLogic(
      gedreht,
      locale: localeName,
      other: '$gedreht Fotos gedreht',
      one: 'Ein Foto gedreht',
    );
    String _temp1 = intl.Intl.pluralLogic(
      fehler,
      locale: localeName,
      other: '$fehler gingen nicht',
      one: 'eins ging nicht',
    );
    return '$_temp0, $_temp1.';
  }

  @override
  String get ausrKeinModell =>
      'Dafür braucht es die Gesichtserkennung. Lade sie unter Einstellungen → Modelle.';

  @override
  String get entwMaskeSchaerfe => 'Weichzeichnen ← → Schärfe';

  @override
  String get zweitLeer => 'Wähle im Hauptfenster ein Foto aus.';

  @override
  String get zweitfensterTitel => 'Photo Vault – Sichtung';

  @override
  String get viewerZweitfensterOeffnen => 'Auf zweitem Bildschirm zeigen (Z)';

  @override
  String get viewerZweitfensterSchliessen =>
      'Zweiten Bildschirm schliessen (Z)';

  @override
  String get kuerzelZweitfenster =>
      'Zweites Fenster bzw. zweiten Bildschirm öffnen oder schliessen';

  @override
  String get wanderartGipfel => 'Gipfel';

  @override
  String get wanderartSattel => 'Sattel';

  @override
  String get wanderartAussicht => 'Aussichtspunkt';

  @override
  String get wanderartHuette => 'Hütte';

  @override
  String get wanderartSchutzhuette => 'Schutzhütte';

  @override
  String get wanderartQuelle => 'Quelle';

  @override
  String get wanderartWasserfall => 'Wasserfall';

  @override
  String get wanderartWegweiser => 'Wegweiser';

  @override
  String get wanderartRuine => 'Ruine';

  @override
  String get wanderpunktHier => 'hier aufgenommen';

  @override
  String wanderpunktEntfernt(String abstand) {
    return '$abstand entfernt';
  }

  @override
  String get feiertagSilvester => 'Silvester';

  @override
  String get feiertagOstern => 'Ostern';

  @override
  String get feiertagPfingsten => 'Pfingsten';

  @override
  String get feiertagWeihnachten => 'Weihnachten';

  @override
  String erinnerungenFeiertag(String fest) {
    return '$fest über die Jahre';
  }

  @override
  String erinnerungenFeiertagKopf(
    String fest,
    String von,
    String bis,
    int jahre,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      jahre,
      locale: localeName,
      other: '$jahre Jahre',
      one: '1 Jahr',
    );
    return '$fest $von–$bis · $_temp0';
  }

  @override
  String get infoTagVorschlaege => 'Vorschläge aus ähnlichen Fotos';

  @override
  String infoTagVorschlagHinweis(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Steht an $n ähnlichen Fotos',
      one: 'Steht an einem ähnlichen Foto',
    );
    return '$_temp0';
  }

  @override
  String personVorDerGeburt(int n, String jahr) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Fotos sind',
      one: '1 Foto ist',
    );
    return '$_temp0 vor dem Geburtsjahr $jahr datiert – Datum, Zuordnung oder Geburtsdatum prüfen.';
  }

  @override
  String get personVorDerGeburtZeigen => 'Zeigen';

  @override
  String get fremdesBildSuchen => 'Mit einem Bild suchen: Haben wir das schon?';

  @override
  String get fremdesBildTitel => 'Haben wir das schon?';

  @override
  String get fremdesBildUnlesbar => 'Das Bild lässt sich nicht lesen.';

  @override
  String get fremdesBildGleich =>
      'Ja – genau diese Datei liegt schon in der Bibliothek.';

  @override
  String get fremdesBildFastGleich =>
      'Wohl ja – dasselbe Bild liegt in anderer Größe oder Fassung in der Bibliothek.';

  @override
  String get fremdesBildNicht =>
      'Nein, dieses Bild ist nicht in der Bibliothek.';

  @override
  String get fremdesBildOhneBildsuche =>
      'Ohne Bildsuche lässt sich nur prüfen, ob genau diese Datei schon da ist.';

  @override
  String get fremdesBildNurPruefsumme =>
      'Das Bild ließ sich nicht lesen. Geprüft wurde nur, ob genau diese Datei schon da ist.';

  @override
  String get fremdesBildGleichKopf => 'Dieselbe Datei';

  @override
  String get fremdesBildFastGleichKopf => 'Wohl dasselbe Bild';

  @override
  String get fremdesBildAehnlichKopf => 'Ähnliche Fotos';

  @override
  String get albumVorschlaegeOeffnen => 'Passende Fotos vorschlagen';

  @override
  String albumVorschlaegeTitel(String album) {
    return 'Passt zu „$album“';
  }

  @override
  String get albumVorschlaegeKeine =>
      'Keine passenden Fotos gefunden. Vorschläge brauchen die Bildsuche und Fotos, die denen im Album ähnlich sehen.';

  @override
  String get albumVorschlaegeHinweis =>
      'Fotos, die denen im Album ähnlich sehen – zuerst die aus demselben Zeitraum oder mit denselben Personen. Angehakte kommen ins Album.';

  @override
  String get albumVorschlagZeitraum => 'Aus dem Zeitraum des Albums';

  @override
  String get albumVorschlagPersonen => 'Mit Personen aus dem Album';

  @override
  String get albumVorschlaegeAlleWaehlen => 'Alle wählen';

  @override
  String get albumVorschlaegeKeinesWaehlen => 'Keines wählen';

  @override
  String albumVorschlaegeHinzufuegen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Fotos hinzufügen',
      one: '1 Foto hinzufügen',
      zero: 'Hinzufügen',
    );
    return '$_temp0';
  }

  @override
  String get gesichterwahlTitel => 'Welche Gesichter verdecken?';

  @override
  String get gesichterwahlAlle => 'Alle Gesichter';

  @override
  String get gesichterwahlGezielt => 'Nur bestimmte';

  @override
  String get gesichterwahlKennzeichen => 'Kennzeichen werden immer verdeckt.';

  @override
  String get gesichterwahlUnbenannte =>
      'Gesichter ohne Namen (etwa Fremde im Hintergrund)';

  @override
  String get gesichterwahlKinderUnter => 'Kinder unter';

  @override
  String gesichterwahlJahre(int n) {
    return '$n Jahren';
  }

  @override
  String get gesichterwahlKinderHinweis =>
      'Nach dem Geburtsdatum der Person und dem Aufnahmedatum; ohne Geburtsdatum bleibt das Gesicht sichtbar.';

  @override
  String get gesichterwahlPersonen => 'Diese Personen:';

  @override
  String get gesichterwahlWeiter => 'Weiter';

  @override
  String get kalenderTitel => 'Fotokalender (PDF)';

  @override
  String get kalenderText =>
      'Zwölf Monate mit je einem Foto, im Kalendarium Geburtstage, Hochzeits- und Gedenktage';

  @override
  String kalenderDateiname(int jahr) {
    return 'Fotokalender $jahr';
  }

  @override
  String get kalenderWirdErstellt => 'Fotokalender wird erstellt …';

  @override
  String kalenderFertig(String datei) {
    return 'Fotokalender gespeichert: $datei';
  }

  @override
  String kalenderGeburtstag(String name, int jahre) {
    return '$name ($jahre)';
  }

  @override
  String kalenderGeburtstagVerstorben(String name, int jahre) {
    return '$name † ($jahre)';
  }

  @override
  String kalenderTodestag(String name, int jahre) {
    return '† $name – $jahre J.';
  }

  @override
  String kalenderHochzeitstag(String name, int jahre) {
    return '∞ $name ($jahre)';
  }

  @override
  String kalenderErklaerung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl Fotos; jedes kommt möglichst in den Monat, in dem es aufgenommen ist.',
      one: 'Ein Foto für alle Monate.',
    );
    return '$_temp0';
  }

  @override
  String get kalenderJahr => 'Jahr';

  @override
  String get kalenderDeckblatt => 'Titel des Deckblatts (leer: ohne Deckblatt)';

  @override
  String get kalenderErstellen => 'Erstellen';

  @override
  String get damalsTitel => 'Damals und heute';

  @override
  String damalsAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Fotos von hier aus anderen Jahren',
      one: 'Ein Foto von hier aus einem anderen Jahr',
    );
    return '$_temp0';
  }

  @override
  String get damalsHinweis =>
      'Fotos vom selben Ort, mindestens fünf Jahre auseinander – die mit dem ähnlichsten Blick zuerst. Wähle eins, um beide nebeneinander zu sehen.';

  @override
  String damalsFrueher(int jahr, int jahre) {
    return '$jahr · $jahre Jahre früher';
  }

  @override
  String damalsSpaeter(int jahr, int jahre) {
    return '$jahr · $jahre Jahre später';
  }

  @override
  String get lebenslaufTaufe => 'Taufe';

  @override
  String get lebenslaufEinschulung => 'Einschulung';

  @override
  String get lebenslaufVorschlaege => 'Vorschläge aus den Fotos';

  @override
  String get lebenslaufVorschlaegeHinweis =>
      'Erkannt am Bildinhalt, am Alter und daran, wer auf den Fotos ist. Nichts wird ohne dich eingetragen.';

  @override
  String lebenslaufVorschlag(String ereignis, String datum) {
    return '$ereignis am $datum?';
  }

  @override
  String get lebenslaufVorschlagEintragen => 'Eintragen';

  @override
  String get lebenslaufVorschlagVerwerfen => 'Nein';

  @override
  String get sprachnotizAnhaengen => 'Sprachnotiz anhängen …';

  @override
  String get sprachnotizWaehlen =>
      'Aufnahme wählen (etwa ein Diktat vom Telefon)';

  @override
  String get sprachnotizLaeuft => 'Wird abgeschrieben …';

  @override
  String get sprachnotizEntfernen => 'Gesprochenes entfernen';

  @override
  String get sprachnotizModellFehlt =>
      'Für Sprachnotizen fehlt das Modell zur Spracherkennung. Es lässt sich unter Einstellungen → KI-Modelle laden.';

  @override
  String get sprachnotizNichtsGehoert =>
      'In der Aufnahme war keine Sprache zu hören.';

  @override
  String get sprachnotizFertig =>
      'Sprachnotiz angehängt – sie ist jetzt durchsuchbar.';

  @override
  String sprachnotizGekuerzt(int minuten) {
    return 'Sprachnotiz angehängt. Abgeschrieben sind nur die ersten $minuten Minuten der Aufnahme.';
  }

  @override
  String sprachnotizFehler(String fehler) {
    return 'Sprachnotiz fehlgeschlagen: $fehler';
  }

  @override
  String get gpxAusBibliothek => 'Aufgezeichnete Spur wählen …';

  @override
  String get gpxKeineSpuren =>
      'In der Bibliothek liegt noch keine Spur mit Zeitstempeln. Zeichne in der Handy-App unter „Strecke aufzeichnen“ eine auf, oder lies eine GPX-Datei ein.';

  @override
  String get unpassendOeffnen => 'Gesichter prüfen – unpassende zuerst';

  @override
  String unpassendTitel(String name) {
    return 'Gesichter von $name prüfen';
  }

  @override
  String unpassendHinweis(String name) {
    return 'Vorn stehen die Gesichter, die am wenigsten zu den übrigen von $name passen; die Zahl ist ihre Ähnlichkeit. Wähle aus, was nicht $name ist, und löse es. Ein Doppelklick zeigt das Foto, der Stern eine automatische Zuordnung.';
  }

  @override
  String unpassendLoesen(int anzahl, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Gesichter von $name lösen',
      one: 'Ein Gesicht von $name lösen',
      zero: 'Nichts ausgewählt',
    );
    return '$_temp0';
  }

  @override
  String unpassendGeloest(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Gesichter sind wieder unbenannt.',
      one: 'Ein Gesicht ist wieder unbenannt.',
    );
    return '$_temp0';
  }

  @override
  String unpassendKeine(String name) {
    return '$name hat noch keine Gesichter mit Erkennungsdaten.';
  }
}
