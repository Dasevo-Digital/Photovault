// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppTexteDe extends AppTexte {
  AppTexteDe([String locale = 'de']) : super(locale);

  @override
  String get appTitel => 'Photo Vault';

  @override
  String get abbrechen => 'Abbrechen';

  @override
  String get weiter => 'Weiter';

  @override
  String get kopieren => 'Kopieren';

  @override
  String get navZeitleiste => 'Fotos';

  @override
  String get navSuche => 'Suche';

  @override
  String get navAlben => 'Alben';

  @override
  String get navPersonen => 'Personen';

  @override
  String get navKarte => 'Karte';

  @override
  String get navBibliothek => 'Bibliothek';

  @override
  String get bibFavoriten => 'Favoriten';

  @override
  String get bibPapierkorb => 'Papierkorb';

  @override
  String get bibAlle => 'Alle';

  @override
  String get bibArchiv => 'Archiv';

  @override
  String get bibArchivLeer => 'Im Archiv liegt nichts.';

  @override
  String get bibFavoritenLeer => 'Noch keine Favoriten.';

  @override
  String get bibPapierkorbLeer => 'Der Papierkorb ist leer.';

  @override
  String get bibPapierkorbLeeren => 'Papierkorb leeren';

  @override
  String get bibEndgueltig => 'Endgültig löschen';

  @override
  String bibEndgueltigTitel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen endgültig löschen?',
      one: 'Die Aufnahme endgültig löschen?',
    );
    return '$_temp0';
  }

  @override
  String get bibEndgueltigText =>
      'Das lässt sich nicht rückgängig machen und gilt auf allen Geräten.';

  @override
  String get bibEndgueltigServerZuAlt =>
      'Der Server kann noch nicht endgültig löschen. Bitte erst den Server aktualisieren.';

  @override
  String get bibEndgueltigFehler => 'Endgültig löschen hat nicht geklappt.';

  @override
  String get bibPapierkorbHinweis =>
      'Lange drücken wählt aus – dann zurückholen oder endgültig löschen.';

  @override
  String get zeitleisteLeer =>
      'Noch keine Aufnahmen. Was auf den Server kommt, erscheint hier.';

  @override
  String get albenLeer => 'Noch keine Alben.';

  @override
  String get personenLeer =>
      'Noch keine benannten Personen. Ein Gesicht benennst du unter „Ohne Namen“ oder im Betrachter mit „Gesichter zeigen“.';

  @override
  String get karteLeer => 'Noch keine Aufnahmen mit Ort.';

  @override
  String get karteNurUeberServer =>
      'Die Karte kommt über den Server. Er liefert gerade keine Kacheln.';

  @override
  String karteFotos(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen',
      one: '1 Aufnahme',
    );
    return '$_temp0';
  }

  @override
  String get abgemeldetHinweis =>
      'Dieses Gerät ist beim Server abgemeldet. Unter „Konto“ abmelden und neu verbinden.';

  @override
  String offline(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Server nicht erreichbar – $n Änderungen warten',
      one: 'Server nicht erreichbar – 1 Änderung wartet',
    );
    return '$_temp0';
  }

  @override
  String get sucheInhalt => 'Bildinhalt';

  @override
  String get sucheText => 'Text';

  @override
  String get sucheHinweisInhalt =>
      'z. B. Strand bei Sonnenuntergang, Sommer 2019, 4 Sterne';

  @override
  String get sucheHinweisText =>
      'Schlagwort, Ort, Person, Beschreibung, Dateiname …';

  @override
  String get angabenSchlagwortUmbenennen => 'Schlagwort umbenennen';

  @override
  String get angabenSchlagwortUmbenennenFeld =>
      'Neuer Name – gilt für alle Fotos mit diesem Schlagwort';

  @override
  String angabenSchlagwortVorhanden(String name) {
    return 'Ein Schlagwort „$name“ gibt es schon.';
  }

  @override
  String get schlagwortHinzufuegen => 'Schlagwort hinzufügen';

  @override
  String get schlagwortFeld => 'Schlagwort';

  @override
  String get schlagwortAnheften => 'Hinzufügen';

  @override
  String schlagwortEntfernen(String name) {
    return '„$name“ entfernen';
  }

  @override
  String schlagwoerterTitel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Schlagwörter von $n Aufnahmen',
      one: 'Schlagwörter von 1 Aufnahme',
    );
    return '$_temp0';
  }

  @override
  String get schlagwoerterKeine => 'Noch keine Schlagwörter.';

  @override
  String farbeTitel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Farbmarke für $n Aufnahmen',
      one: 'Farbmarke für 1 Aufnahme',
    );
    return '$_temp0';
  }

  @override
  String get farbeKeine => 'Keine Farbe';

  @override
  String get farbeRot => 'Rot';

  @override
  String get farbeGelb => 'Gelb';

  @override
  String get farbeGruen => 'Grün';

  @override
  String get farbeBlau => 'Blau';

  @override
  String get farbeViolett => 'Violett';

  @override
  String get angabenUmbenennen => 'Umbenennen';

  @override
  String get sucheKeinModell =>
      'Der Server kann nicht nach Bildinhalt suchen (kein Modell). Gezeigt wird die Suche im Text.';

  @override
  String get sucheInhaltOhneServer =>
      'Die Suche nach Bildinhalt braucht den Server, und der ist gerade nicht zu erreichen. Gezeigt wird die Suche im Text.';

  @override
  String get sucheFehler => 'Die Suche hat nicht geklappt.';

  @override
  String get sucheNichts => 'Nichts gefunden.';

  @override
  String get sucheSatzGelesen => 'Als Filter gelesen:';

  @override
  String get sucheSatzWoertlich => 'Wörtlich suchen';

  @override
  String get betrachterFavorit => 'Favorit';

  @override
  String get betrachterTeilen => 'Teilen';

  @override
  String get betrachterAngaben => 'Angaben';

  @override
  String get betrachterPapierkorb => 'In den Papierkorb';

  @override
  String get betrachterPapierkorbTitel => 'In den Papierkorb legen?';

  @override
  String get betrachterPapierkorbText =>
      'Die Aufnahme verschwindet überall – auch am Rechner. Aus dem Papierkorb lässt sie sich am Rechner zurückholen.';

  @override
  String get betrachterLaedtOriginal => 'Das Original wird geladen …';

  @override
  String get betrachterNichtGeladen =>
      'Konnte nicht geladen werden – ist der Server erreichbar?';

  @override
  String get betrachterWirdUmgewandelt =>
      'Das Video wird für dieses Gerät umgewandelt …';

  @override
  String get betrachterLiveAbspielen => 'Live Photo abspielen';

  @override
  String get betrachterBeschreibungKi => 'Beschreibung der Bilderkennung';

  @override
  String get kontoTitel => 'Konto';

  @override
  String kontoKontoGeraet(String konto, String geraet) {
    return 'Konto $konto · Gerät $geraet';
  }

  @override
  String get kontoVerbindet => 'Verbindet …';

  @override
  String get kontoAbgeglichen => 'Abgeglichen';

  @override
  String get kontoImHeimnetz => 'Über das Heimnetz verbunden';

  @override
  String get kontoVonAussen => 'Von außen verbunden';

  @override
  String serverSicherungStand(String wann) {
    return 'Sicherung des Servers: zuletzt $wann';
  }

  @override
  String get serverSicherungWarnung =>
      'Die Sicherung des Servers braucht Aufmerksamkeit – am Rechner unter Einstellungen → Server.';

  @override
  String get serverSicherungOffen =>
      'Die Sicherung des Servers ist noch nicht eingerichtet – am Rechner unter Einstellungen → Server.';

  @override
  String speicherStand(String frei, String gesamt) {
    return 'Speicher auf dem Server: $frei frei von $gesamt';
  }

  @override
  String speicherKnapp(String frei) {
    return 'Der Speicher des Servers wird knapp: noch $frei frei.';
  }

  @override
  String get speicherVoll =>
      'Der Speicher des Servers ist voll. Neue Fotos nimmt er erst wieder an, wenn Platz frei ist.';

  @override
  String kontingentStand(String belegt, String grenze) {
    return 'Dein Konto: $belegt von $grenze belegt';
  }

  @override
  String kontingentKnapp(String belegt, String grenze) {
    return 'Dein Konto ist fast voll: $belegt von $grenze belegt.';
  }

  @override
  String kontingentVoll(String grenze) {
    return 'Dein Konto hat seine Speichergrenze erreicht ($grenze). Neue Fotos nimmt der Server erst wieder an, wenn Platz frei ist.';
  }

  @override
  String kontoSendet(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Änderungen gehen zum Server',
      one: '1 Änderung geht zum Server',
    );
    return '$_temp0';
  }

  @override
  String get kontoAbmelden => 'Abmelden';

  @override
  String get kontoAbmeldenHinweis =>
      'Löscht die Kopie auf diesem Gerät; auf dem Server bleibt alles.';

  @override
  String get kontoAbmeldenTitel => 'Abmelden?';

  @override
  String get kontoAbmeldenText =>
      'Das Gerät meldet sich beim Server ab und löscht seine Kopie der Bibliothek samt aller geladenen Bilder. Noch wartende Änderungen und gespeicherte Konflikte gehen verloren. Was die Sicherung schon erledigt hat und wie sie eingestellt ist, merkt sich das Gerät für eine neue Anmeldung bei demselben Konto.';

  @override
  String get geraetVorgabe => 'Telefon';

  @override
  String get geraetVorgabeTablet => 'Tablet';

  @override
  String get anmeldenTitel => 'Mit Server verbinden';

  @override
  String get anmeldenErklaerung =>
      'Die App zeigt die Bibliothek deines Photo-Vault-Servers – mit Zeitleiste, Suche, Alben, Personen und Karte, auch ohne Verbindung.';

  @override
  String get anmeldenAdresse => 'Adresse des Servers';

  @override
  String get anmeldenAdresseHinweis => 'z. B. fotos.example.de';

  @override
  String get anmeldenName => 'Name';

  @override
  String get anmeldenPasswort => 'Passwort';

  @override
  String get anmeldenGeraet => 'Name dieses Geräts';

  @override
  String get anmeldenAnmelden => 'Anmelden';

  @override
  String get anmeldenNichtErreichbar =>
      'Unter dieser Adresse antwortet kein Server.';

  @override
  String get anmeldenKeinServer =>
      'Dort antwortet kein Photo-Vault-Server in passender Fassung.';

  @override
  String get anmeldenNurHttps =>
      'Ohne Verschlüsselung (http://) nur im eigenen Netz – für eine Adresse im Internet bitte https:// verwenden.';

  @override
  String get anmeldenFalsch => 'Name, Passwort oder Code stimmt nicht.';

  @override
  String anmeldenGebremst(int sekunden) {
    return 'Zu viele Fehlversuche – bitte in $sekunden Sekunden erneut versuchen.';
  }

  @override
  String get anmeldenCodeTitel => 'Code aus der Authenticator-App';

  @override
  String get anmeldenCodeHinweis =>
      'Sechs Ziffern – oder einer der Wiederherstellungscodes.';

  @override
  String get anmeldenBestaetigen => 'Bestätigen';

  @override
  String get anmeldenTotpTitel => 'Zwei-Faktor-Anmeldung einrichten';

  @override
  String get anmeldenTotpText =>
      'Das Geheimnis in die Authenticator-App übernehmen – mit dem Knopf oder abgetippt – und dann den ersten Code eingeben.';

  @override
  String get anmeldenTotpOeffnen => 'In der Authenticator-App öffnen';

  @override
  String get anmeldenCodesTitel => 'Wiederherstellungscodes';

  @override
  String get anmeldenCodesText =>
      'Jeder Code gilt einmal, wenn das Gerät mit der Authenticator-App fehlt. Jetzt sicher aufbewahren – sie werden nicht noch einmal gezeigt.';

  @override
  String get anmeldenLaedt => 'Die Bibliothek kommt vom Server …';

  @override
  String anmeldenLaedtMb(int mb) {
    return '$mb MB empfangen';
  }

  @override
  String anmeldenLaedtMbVon(int mb, int gesamt) {
    return '$mb von $gesamt MB';
  }

  @override
  String anmeldenNeuerVersuch(int versuch, int von) {
    return 'Verbindung abgerissen – neuer Versuch ($versuch von $von)';
  }

  @override
  String fehlerTechnisch(String grund) {
    return 'Technischer Grund: $grund';
  }

  @override
  String get anmeldenErstesTitel => 'Erstes Konto anlegen';

  @override
  String anmeldenErstesText(String name) {
    return 'Dieser Server hat noch kein Konto. Mit dem Namen „$name“ und dem Passwort von eben wird das erste angelegt. Es wird Verwalter und kann später weitere Konten anlegen.';
  }

  @override
  String anmeldenErstesTextOffen(String name) {
    return 'Hat der Server noch kein Konto, wird mit dem Namen „$name“ und dem Passwort von eben das erste angelegt. Es wird Verwalter und kann später weitere Konten anlegen. Das erste Konto lässt sich nur aus dem Heimnetz anlegen.';
  }

  @override
  String get anmeldenNeuerServer => 'Neuer Server? Erstes Konto anlegen';

  @override
  String get anmeldenPasswortWiederholen => 'Passwort wiederholen';

  @override
  String get anmeldenErstesAnlegen => 'Konto anlegen und anmelden';

  @override
  String get anmeldenPasswortUngleich =>
      'Die beiden Passwörter stimmen nicht überein.';

  @override
  String anmeldenPasswortZuKurz(int n) {
    return 'Das Passwort braucht mindestens $n Zeichen.';
  }

  @override
  String get anmeldenNameUngueltig =>
      'Der Name braucht 2 bis 40 Buchstaben, Ziffern, Punkt, Strich oder Unterstrich.';

  @override
  String get anmeldenErstesNurHeimnetz =>
      'Das erste Konto lässt sich nur aus dem Heimnetz anlegen, nicht über den Zugang von außen.';

  @override
  String get anmeldenSchonEingerichtet =>
      'Der Server hat inzwischen ein Konto. Bitte damit anmelden.';

  @override
  String get anmeldenZurueck => 'Zurück zur Anmeldung';

  @override
  String get fehlerAllgemein => 'Hat nicht geklappt.';

  @override
  String get fehlerOhneServer => 'Der Server ist gerade nicht zu erreichen.';

  @override
  String get fehlerServerOhnePlatz =>
      'Auf dem Server ist zu wenig Platz frei, um die Bibliothek für dieses Gerät zu kopieren. Bitte dort Platz schaffen und es erneut versuchen.';

  @override
  String get speichern => 'Speichern';

  @override
  String get entfernen => 'Entfernen';

  @override
  String get kontenVerwalten => 'Konten verwalten';

  @override
  String get kontenVerwaltenHinweis =>
      'Konten für die Familie anlegen, Passwörter neu setzen';

  @override
  String get kontenTitel => 'Konten auf dem Server';

  @override
  String get kontoAnlegen => 'Konto anlegen';

  @override
  String get kontoVerwalter => 'Verwalter';

  @override
  String get kontoAlsVerwalter => 'Darf ebenfalls Konten verwalten';

  @override
  String kontoGeraete(int n) {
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
  String kontoBelegt(String groesse) {
    return '$groesse belegt';
  }

  @override
  String kontoBelegtVon(String belegt, String grenze) {
    return '$belegt von $grenze belegt';
  }

  @override
  String get kontoMitTotp => 'mit TOTP';

  @override
  String get kontoOhneTotp => 'ohne TOTP';

  @override
  String get kontoGesperrt => 'gesperrt nach Fehlversuchen';

  @override
  String get kontoDu => 'dein Konto';

  @override
  String get kontoPasswortSetzen => 'Passwort neu setzen';

  @override
  String kontoPasswortSetzenText(String name) {
    return 'Alle Geräte von „$name“ werden dabei abgemeldet.';
  }

  @override
  String get kontoTotpZuruecksetzen => 'TOTP zurücksetzen';

  @override
  String kontoTotpZurueckgesetzt(String name) {
    return '„$name“ richtet TOTP bei der nächsten Anmeldung neu ein.';
  }

  @override
  String get kontoEntsperren => 'Entsperren';

  @override
  String kontoEntfernenTitel(String name) {
    return '„$name“ entfernen?';
  }

  @override
  String get kontoEntfernenText =>
      'Das Konto und seine Geräte werden entfernt. Die Bibliothek mit allen Fotos bleibt auf dem Server liegen: Sie wird beiseitegelegt, nicht gelöscht, und lässt sich nur dort von Hand löschen.';

  @override
  String get kontoErledigt => 'Erledigt.';

  @override
  String get sicherungTitel => 'Kamerarolle sichern';

  @override
  String get sicherungAn => 'Fotos vom Gerät sichern';

  @override
  String get sicherungAnHinweis =>
      'Neue Fotos und Videos gehen von selbst zum Server – auch, wenn die App nicht offen ist.';

  @override
  String get sicherungAus => 'Aus';

  @override
  String get sicherungLaeuft => 'Sichert gerade …';

  @override
  String get sicherungVideos => 'Videos sichern';

  @override
  String get sicherungNurWlan => 'Nur im WLAN';

  @override
  String get sicherungNurBeimLaden => 'Im Hintergrund nur beim Laden';

  @override
  String get sicherungAusgeblendeteHinweis =>
      'Ausgeblendete Fotos gibt iOS dieser App nicht heraus. Wer sie sichern will, blendet sie in der Fotos-App vorher ein.';

  @override
  String get sicherungAlben => 'Alben';

  @override
  String get sicherungAlleFotos => 'Alle Fotos';

  @override
  String sicherungAlbenAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Alben',
      one: '1 Album',
    );
    return '$_temp0';
  }

  @override
  String get sicherungFavoritenUebernehmen => 'Favoriten übernehmen';

  @override
  String get sicherungFavoritenUebernehmenHinweis =>
      'Was auf dem Telefon Favorit ist, wird es nach dem Sichern auch in Photo Vault. Zurückgenommen wird nichts.';

  @override
  String get sicherungAlbenUebernehmen => 'Alben übernehmen';

  @override
  String get sicherungAlbenUebernehmenKeine => 'Keine';

  @override
  String sicherungAlbenUebernehmenAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Alben',
      one: '1 Album',
    );
    return '$_temp0 – neue Fotos kommen dazu, entfernt wird nichts';
  }

  @override
  String get sicherungAlbenUebernehmenHinweis =>
      'Jedes gewählte Album des Telefons wird ein Album in Photo Vault – oder das gleichnamige, das es dort schon gibt. Gesicherte Fotos kommen dazu; aus einem Album in Photo Vault entfernt die Sicherung nie etwas.';

  @override
  String get sicherungHinweisIos =>
      'Ist die App offen, sichert sie sofort. Im Hintergrund lässt iOS sie arbeiten, wann es das für richtig hält – meist nachts am Ladekabel.';

  @override
  String get sicherungHinweisAndroid =>
      'Ist die App offen, sichert sie sofort; im Hintergrund schaut sie alle 15 Minuten nach. Was beim Verlassen der App noch fehlt, lädt sie mit einer Benachrichtigung weiter.';

  @override
  String get sicherungKeinZugriff => 'Kein Zugriff auf die Fotos';

  @override
  String get sicherungKeinZugriffHinweis =>
      'In den Einstellungen des Geräts erlauben.';

  @override
  String get sicherungOhneBenachrichtigung => 'Benachrichtigungen sind aus';

  @override
  String get sicherungOhneBenachrichtigungHinweis =>
      'Was beim Verlassen der App noch fehlt, lädt sie trotzdem weiter – nur siehst du den Stand nicht. In den Einstellungen des Geräts erlauben.';

  @override
  String get sicherungEinstellungenOeffnen => 'Einstellungen';

  @override
  String get sicherungTeilweise => 'Nur ausgewählte Fotos freigegeben';

  @override
  String get sicherungTeilweiseHinweis =>
      'Gesichert wird nur, was die App sehen darf.';

  @override
  String get sicherungAuswahlAendern => 'Auswahl ändern';

  @override
  String get sicherungWartetWlan => 'Wartet auf WLAN';

  @override
  String get sicherungWartetNetz => 'Wartet auf eine Verbindung';

  @override
  String get sicherungImHintergrund =>
      'Die Sicherung läuft gerade im Hintergrund.';

  @override
  String get sicherungServerVoll =>
      'Der Server ist voll – die Sicherung macht weiter, sobald dort wieder Platz ist.';

  @override
  String get sicherungKontingentVoll =>
      'Dein Konto hat seine Speichergrenze auf dem Server erreicht – die Sicherung macht weiter, sobald Platz frei ist. Den Papierkorb leeren oder den Verwalter fragen.';

  @override
  String get sicherungServerWeg =>
      'Der Server ist gerade nicht zu erreichen – die Sicherung versucht es später wieder.';

  @override
  String get sicherungNochNicht => 'Noch nicht gesichert';

  @override
  String sicherungStand(int sicher, int gesamt) {
    return '$sicher von $gesamt gesichert';
  }

  @override
  String sicherungLaedt(String datei) {
    return 'Lädt $datei hoch';
  }

  @override
  String sicherungRest(String zeit) {
    return 'noch $zeit';
  }

  @override
  String sicherungDateiHochgeladen(String datei, String prozent) {
    return '$datei: $prozent hochgeladen';
  }

  @override
  String get sicherungDisplayAn =>
      'Solange diese Seite offen ist, bleibt das Display an.';

  @override
  String sicherungZuletzt(String zeit) {
    return 'Zuletzt: $zeit';
  }

  @override
  String get sicherungFehler =>
      'Der Server hat die Sicherung abgebrochen. Beim nächsten Lauf geht es weiter.';

  @override
  String sicherungProbleme(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen ließen sich nicht sichern',
      one: '1 Aufnahme ließ sich nicht sichern',
    );
    return '$_temp0';
  }

  @override
  String sicherungZeitlupenOhneFassung(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Zeitlupen laufen im Archiv ohne Verlangsamung',
      one: '1 Zeitlupe läuft im Archiv ohne Verlangsamung',
    );
    return '$_temp0';
  }

  @override
  String get sicherungZeitlupenHinweis =>
      'Das Telefon konnte die verlangsamte Fassung nicht erstellen. Die App versucht es nach einer Woche wieder.';

  @override
  String get sicherungErneut => 'Erneut versuchen';

  @override
  String get sicherungJetzt => 'Jetzt sichern';

  @override
  String get sicherungBenachrichtigungTitel => 'Photo Vault sichert Fotos';

  @override
  String get sicherungBenachrichtigungText =>
      'Fotos und Videos gehen zum Server.';

  @override
  String get sicherungKanal => 'Sicherung';

  @override
  String get appZuAlt =>
      'Der Server ist neuer als diese App – bitte die App aktualisieren. Bis dahin gleicht nichts ab.';

  @override
  String get serverZuAlt =>
      'Der Server ist älter als diese App – bitte den Server aktualisieren. Bis dahin gleicht nichts ab.';

  @override
  String auswahlAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ausgewählt',
      one: '1 ausgewählt',
    );
    return '$_temp0';
  }

  @override
  String get auswahlAufheben => 'Auswahl aufheben';

  @override
  String get auswahlZurueckholen => 'Zurückholen';

  @override
  String get auswahlTagWaehlen => 'Alle Aufnahmen dieses Tages auswählen';

  @override
  String get auswahlTagAbwaehlen => 'Auswahl dieses Tages aufheben';

  @override
  String get kachelWaehlen => 'Auswählen';

  @override
  String get kachelFoto => 'Foto';

  @override
  String get kachelVideo => 'Video';

  @override
  String get kachelLive => 'Live-Foto';

  @override
  String get kachelFavorit => 'Favorit';

  @override
  String kachelSterne(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Sterne',
      one: '1 Stern',
    );
    return '$_temp0';
  }

  @override
  String kachelFarbe(String farbe) {
    return 'Farbmarke $farbe';
  }

  @override
  String kachelSerie(int n) {
    return 'Serie mit $n Aufnahmen';
  }

  @override
  String get kachelOrt => 'mit Ort';

  @override
  String get kachelNurHier => 'nur auf diesem Gerät';

  @override
  String kachelVon(String name) {
    return 'von $name';
  }

  @override
  String get bildlaufleiste => 'Bildlaufleiste';

  @override
  String get auswahlArchiv => 'Archiv';

  @override
  String auswahlArchiviert(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen archiviert',
      one: '1 Aufnahme archiviert',
    );
    return '$_temp0';
  }

  @override
  String auswahlAusArchiv(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Aufnahmen aus dem Archiv geholt',
      one: '1 Aufnahme aus dem Archiv geholt',
    );
    return '$_temp0';
  }

  @override
  String get auswahlFavorit => 'Favorit';

  @override
  String get auswahlTeilen => 'Teilen';

  @override
  String get auswahlHerunterladen => 'Aufs Gerät';

  @override
  String get auswahlGast => 'Gastansicht';

  @override
  String get auswahlPapierkorb => 'Papierkorb';

  @override
  String auswahlPapierkorbTitel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen in den Papierkorb legen?',
      one: 'Die Aufnahme in den Papierkorb legen?',
    );
    return '$_temp0';
  }

  @override
  String get auswahlPapierkorbText =>
      'Sie verschwinden überall – auch am Rechner. Aus dem Papierkorb lassen sie sich am Rechner zurückholen.';

  @override
  String get auswahlAlbumTitel => 'Zum Album hinzufügen';

  @override
  String get auswahlAlbumNeu => 'Neues Album';

  @override
  String get auswahlAlbumName => 'Name des Albums';

  @override
  String get auswahlAlbumAnlegen => 'Anlegen';

  @override
  String auswahlImAlbum(int n, String album) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen im Album „$album“',
      one: '1 Aufnahme im Album „$album“',
    );
    return '$_temp0';
  }

  @override
  String auswahlGespeichert(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen auf dem Gerät gespeichert',
      one: '1 Aufnahme auf dem Gerät gespeichert',
    );
    return '$_temp0';
  }

  @override
  String auswahlSchonAufDemGeraet(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n lagen schon auf dem Gerät.',
      one: '1 lag schon auf dem Gerät.',
    );
    return '$_temp0';
  }

  @override
  String get originaleLaden => 'Originale laden';

  @override
  String originaleStand(int n, int gesamt) {
    return '$n von $gesamt';
  }

  @override
  String get originaleBisherigeTeilen => 'Bisherige teilen';

  @override
  String originaleNurTeils(int n, int gesamt) {
    return '$n von $gesamt geladen – nur diese werden geteilt.';
  }

  @override
  String originaleFehlgeschlagen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ließen sich nicht laden.',
      one: '1 ließ sich nicht laden.',
    );
    return '$_temp0';
  }

  @override
  String auswahlNichtAbgelegt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ließen sich nicht auf dem Gerät ablegen.',
      one: '1 ließ sich nicht auf dem Gerät ablegen.',
    );
    return '$_temp0';
  }

  @override
  String get auswahlKeinZugriff =>
      'Kein Zugriff auf die Fotomediathek – in den Einstellungen des Geräts erlauben.';

  @override
  String get kontoZwischenspeicher => 'Zwischenspeicher auf dem Gerät';

  @override
  String kontoZwischenspeicherStand(String belegt, String grenze) {
    return '$belegt von $grenze – Fotos und Videos, die du angesehen hast, in jeder Fassung. Antippen für die Grenze.';
  }

  @override
  String kontoZwischenspeicherOhneGrenzeStand(String belegt) {
    return '$belegt, ohne Grenze – Fotos und Videos, die du angesehen hast, in jeder Fassung. Antippen für die Grenze.';
  }

  @override
  String get kontoZwischenspeicherLeeren => 'Leeren';

  @override
  String get kontoZwischenspeicherGrenze => 'Höchstens belegen';

  @override
  String get kontoZwischenspeicherOhneGrenze => 'Ohne Grenze';

  @override
  String get kontoMiniaturen => 'Miniaturen ohne Netz';

  @override
  String kontoMiniaturenAn(String belegt) {
    return '$belegt – im WLAN lädt das Telefon alle Miniaturen, damit Zeitleiste, Alben und Personen auch ohne Netz Bilder zeigen.';
  }

  @override
  String kontoMiniaturenStand(String belegt, int vorhanden, int gesamt) {
    return '$belegt, $vorhanden von $gesamt geladen – im WLAN lädt das Telefon alle Miniaturen, damit Zeitleiste, Alben und Personen auch ohne Netz Bilder zeigen.';
  }

  @override
  String kontoMiniaturenAus(String belegt) {
    return '$belegt – Miniaturen kommen erst, wenn sie im Bild erscheinen.';
  }

  @override
  String get kontoMiniaturenEntfernen => 'Geladene Miniaturen entfernen';

  @override
  String get erinnerungenTitel => 'Erinnerungen';

  @override
  String erinnerungenVorJahren(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Vor $n Jahren',
      one: 'Vor 1 Jahr',
    );
    return '$_temp0';
  }

  @override
  String erinnerungenMonatVorJahren(String monat, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'vor $n Jahren',
      one: 'vor 1 Jahr',
    );
    return '$monat $_temp0';
  }

  @override
  String erinnerungenAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen',
      one: '1 Aufnahme',
    );
    return '$_temp0';
  }

  @override
  String get sicherungFreigeben => 'Speicher freigeben';

  @override
  String get sicherungFreigebenHinweis =>
      'Gesicherte Aufnahmen vom Gerät löschen – auf dem Server bleiben sie.';

  @override
  String get sicherungFreigebenHinweisIos =>
      'Gesicherte Aufnahmen vom Gerät löschen – auf dem Server bleiben sie. Mit iCloud-Fotos gehen sie auch dort und auf deinen anderen Geräten.';

  @override
  String get sicherungFreigebenGesperrt =>
      'Geht nur, solange der Abgleich mit dem Server läuft. Sonst lässt sich nicht prüfen, ob die Aufnahmen dort noch liegen.';

  @override
  String sicherungFreigebenUngeprueft(String grund) {
    return 'Nichts gelöscht: Der Server konnte nicht bestätigen, was er noch hat. $grund';
  }

  @override
  String get sicherungFreigebenSucht => 'Sucht gesicherte Aufnahmen …';

  @override
  String get sicherungFreigebenNichts =>
      'Nichts freizugeben: Was auf dem Server liegt, ist schon vom Gerät – oder noch nicht gesichert.';

  @override
  String sicherungFreigebenTitel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen vom Gerät löschen?',
      one: '1 Aufnahme vom Gerät löschen?',
    );
    return '$_temp0';
  }

  @override
  String get sicherungFreigebenText =>
      'Nur Aufnahmen, die unverändert und sicher auf dem Server liegen.';

  @override
  String get sicherungFreigebenLoeschen => 'Löschen';

  @override
  String get sicherungFreigebenAlter => 'Älter als';

  @override
  String get sicherungFreigebenAlter30Tage => '30 Tage';

  @override
  String get sicherungFreigebenAlter3Monate => '3 Monate';

  @override
  String get sicherungFreigebenAlter1Jahr => '1 Jahr';

  @override
  String get sicherungFreigebenAlterAlle => 'Alle';

  @override
  String get sicherungFreigebenArt => 'Aufnahmen';

  @override
  String get sicherungFreigebenFotos => 'Fotos';

  @override
  String get sicherungFreigebenVideos => 'Videos';

  @override
  String get sicherungFreigebenBeides => 'Beides';

  @override
  String get sicherungFreigebenFavoriten => 'Favoriten behalten';

  @override
  String get sicherungFreigebenFavoritenHinweis =>
      'Auf dem Gerät oder in Photo Vault als Favorit markiert';

  @override
  String get sicherungFreigebenAlben => 'Diese Alben behalten';

  @override
  String get sicherungFreigebenKeineAlben => 'Keine Alben auf dem Gerät';

  @override
  String sicherungFreigebenAlbenFehler(String grund) {
    return 'Die Alben ließen sich nicht lesen – so wird nichts gelöscht. $grund';
  }

  @override
  String sicherungFreigebenVorschau(int n, String groesse) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen, etwa $groesse',
      one: '1 Aufnahme, etwa $groesse',
      zero: 'Nichts ausgewählt',
    );
    return '$_temp0';
  }

  @override
  String sicherungFreigebenNurIcloud(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          'Von $n Aufnahmen liegt nur eine Vorschau auf dem Gerät, das Original in iCloud: Sie geben kaum Platz frei und zählen oben nicht mit.',
      one:
          'Von 1 Aufnahme liegt nur eine Vorschau auf dem Gerät, das Original in iCloud: Sie gibt kaum Platz frei und zählt oben nicht mit.',
    );
    return '$_temp0';
  }

  @override
  String sicherungFreigegeben(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen vom Gerät gelöscht',
      one: '1 Aufnahme vom Gerät gelöscht',
      zero: 'Nichts gelöscht',
    );
    return '$_temp0';
  }

  @override
  String get lokalNochNichtGesichert =>
      'Nur auf dem Gerät – noch nicht auf dem Server';

  @override
  String get lokalJetztSichern => 'Jetzt sichern';

  @override
  String lokalAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen nur auf dem Gerät',
      one: '1 Aufnahme nur auf dem Gerät',
    );
    return '$_temp0';
  }

  @override
  String get kontoFassung => 'Fassung';

  @override
  String get kontoUnterstuetzen => 'Photo Vault unterstützen';

  @override
  String get kontoUnterstuetzenText =>
      'Kostenlos und ohne Werbung – wer mag, spendiert auf Ko-fi einen Kaffee.';

  @override
  String kontoFassungText(String app, String server) {
    return 'App $app · Server $server';
  }

  @override
  String get bibReisen => 'Reisen';

  @override
  String get reisenLeer => 'Noch keine Reisen.';

  @override
  String get aktivitaetenTitel => 'Aktivitäten';

  @override
  String get aktivitaetenLeer => 'Noch keine Aktivitäten.';

  @override
  String anzahlAufnahmen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen',
      one: '1 Aufnahme',
    );
    return '$_temp0';
  }

  @override
  String gehoertZu(String reise) {
    return 'Gehört zu: $reise';
  }

  @override
  String ortWeitere(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n weitere Orte',
      one: 'ein weiterer Ort',
    );
    return '$_temp0';
  }

  @override
  String dauerMinuten(int m) {
    return '$m min';
  }

  @override
  String dauerStunden(int h, int m) {
    return '$h h $m min';
  }

  @override
  String streckeKm(String km) {
    return '$km km';
  }

  @override
  String get keineRoute => 'Zu wenige verortete Aufnahmen für eine Strecke.';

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
  String get angabenTitel => 'Angaben';

  @override
  String angabenHerkunftPartner(String name) {
    return 'Aus der Bibliothek von $name';
  }

  @override
  String angabenHerkunftAlbum(String album, String name) {
    return 'Aus dem Album „$album“ von $name';
  }

  @override
  String angabenHerkunftAm(String tag) {
    return 'Übernommen am $tag';
  }

  @override
  String get angabenDatumGeschaetzt => 'Datum geschätzt';

  @override
  String get angabenBearbeitet => 'bearbeitet';

  @override
  String get angabenStandortBekannt => 'Standort bekannt';

  @override
  String get angabenGeerbt => 'vom Nachbarfoto übernommen';

  @override
  String get angabenOhneKoordinaten => 'ohne Koordinaten';

  @override
  String get angabenBeschreibung => 'Beschreibung';

  @override
  String get angabenSpeichern => 'Speichern';

  @override
  String get angabenGespeichert => 'Gespeichert';

  @override
  String angabenAutomatisch(String text) {
    return 'Automatisch: $text';
  }

  @override
  String get angabenKiUebernehmen => 'Als Beschreibung übernehmen';

  @override
  String angabenSterne(int i) {
    return '$i von 5';
  }

  @override
  String angabenSerie(int n) {
    return 'Serie mit $n Aufnahmen';
  }

  @override
  String get angabenFormate => 'Formate – antippen, um eines zu teilen';

  @override
  String angabenFassungTeilen(String name) {
    return '$name teilen';
  }

  @override
  String get appSperreTitel => 'App-Sperre';

  @override
  String get appSperreText =>
      'Face ID, Touch ID oder der Gerätecode, bevor die App etwas zeigt. Gilt nur für dieses Gerät; die Sicherung im Hintergrund läuft weiter.';

  @override
  String get appSperreSofort => 'Sofort';

  @override
  String appSperreMinuten(int n) {
    return 'Nach $n Min.';
  }

  @override
  String get appSperreGrund => 'Photo Vault entsperren';

  @override
  String get appSperreGesperrt => 'Photo Vault ist gesperrt';

  @override
  String get gastTitel => 'Gastansicht starten?';

  @override
  String gastText(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Zu sehen sind nur diese $n Aufnahmen',
      one: 'Zu sehen ist nur diese Aufnahme',
    );
    return '$_temp0 – ohne Teilen, Löschen und Angaben. Zum Beenden fragt das Gerät nach Face ID, Fingerabdruck oder Code.';
  }

  @override
  String get gastTippIos =>
      'Damit niemand die App verlässt: „Geführter Zugriff“ in den Einstellungen unter Bedienungshilfen.';

  @override
  String get gastTippAndroid =>
      'Damit niemand die App verlässt: „App anpinnen“ in den Einstellungen unter Sicherheit.';

  @override
  String get gastStarten => 'Starten';

  @override
  String get gastBeenden => 'Gastansicht beenden';

  @override
  String get gastBeendenGrund => 'Gastansicht beenden';

  @override
  String get gastOhneSperre =>
      'Die Gastansicht braucht eine Gerätesperre (Code, Face ID oder Fingerabdruck) – sonst könnte jeder sie beenden.';

  @override
  String get appSperreEntsperren => 'Entsperren';

  @override
  String get appSperreNichtVerfuegbar =>
      'Auf diesem Gerät ist weder Face ID oder Touch ID noch ein Gerätecode eingerichtet.';

  @override
  String angabenVarianten(Object n) {
    return '$n Varianten dieser Aufnahme';
  }

  @override
  String get angabenText => 'Erkannter Text';

  @override
  String get angabenTranskript => 'Transkript';

  @override
  String angabenImportiert(String datum) {
    return 'Importiert $datum';
  }

  @override
  String angabenSerieTitel(int n) {
    return 'Serie · $n Aufnahmen';
  }

  @override
  String angabenVariantenTitel(Object n) {
    return 'Varianten · $n Fassungen';
  }

  @override
  String get bibStatistik => 'Statistik';

  @override
  String get statLeer => 'Noch keine Fotos oder Videos in der Bibliothek.';

  @override
  String get statInsgesamt => 'Medien insgesamt';

  @override
  String get statFotos => 'Fotos';

  @override
  String get statVideos => 'Videos';

  @override
  String get statFavoriten => 'Favoriten';

  @override
  String get statSpeicher => 'Speicherplatz';

  @override
  String get statPapierkorb => 'Im Papierkorb';

  @override
  String get statGesperrt => 'Gesperrter Ordner';

  @override
  String get statProJahr => 'Fotos & Videos pro Jahr';

  @override
  String get statProMonat => 'Saisonalität – Aufnahmen pro Monat';

  @override
  String get statKameras => 'Häufigste Kameras';

  @override
  String get bibDuplikate => 'Duplikate';

  @override
  String get bibAufraeumen => 'Aufräumen';

  @override
  String get aufrText =>
      'Listen zum Durchsehen: Bildschirmfotos, Empfangenes, Unscharfes, die größten Videos und Monat für Monat. Je Foto behalten, ins Archiv oder in den Papierkorb.';

  @override
  String get aufrListeBildschirmfotos => 'Bildschirmfotos';

  @override
  String get aufrListeEmpfangen => 'Empfangenes';

  @override
  String get aufrListeUnscharf => 'Unscharfes';

  @override
  String get aufrListeGrosseVideos => 'Größte Videos';

  @override
  String get aufrListeMonat => 'Monat für Monat';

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
  String get aufrBehalten => 'Behalten';

  @override
  String get aufrArchiv => 'Archiv';

  @override
  String get aufrPapierkorb => 'Papierkorb';

  @override
  String get aufrSpaeter => 'Später';

  @override
  String get aufrRueckgaengig => 'Rückgängig';

  @override
  String get aufrWischen =>
      'Wischen: nach rechts behalten, nach oben ins Archiv, nach links in den Papierkorb.';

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
  String get duplAehnlichkeit => 'Ähnlichkeit';

  @override
  String get duplSuchen => 'Suchen';

  @override
  String get duplSucht => 'Suche …';

  @override
  String duplAlle(int n) {
    return '$n Kopien in den Papierkorb';
  }

  @override
  String get duplKeineEinbettungen =>
      'Noch keine Bildeinbettungen – die Auswertung auf dem Server muss zuerst gelaufen sein.';

  @override
  String duplKeine(String p) {
    return 'Keine Duplikate bei $p Ähnlichkeit.';
  }

  @override
  String duplAusnahmen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Paare sind ausgenommen.',
      one: 'Ein Paar ist ausgenommen.',
    );
    return '$_temp0';
  }

  @override
  String duplGruppen(int n, String p) {
    return '$n Gruppen bei $p Ähnlichkeit. Das umrandete Foto würde beim Aufräumen behalten; Gruppen mit mehreren Favoriten oder Bewertungen bleiben unangetastet.';
  }

  @override
  String get duplKeineDuplikate => 'Keine Duplikate';

  @override
  String duplNurVonHand(int n) {
    return '$n Aufnahmen · mehrere ausgezeichnet, nur von Hand';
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
  String duplAlleFrage(int n, int g) {
    return '$n Kopien aus $g Gruppen in den Papierkorb legen? Je Gruppe bleibt das umrandete Foto.';
  }

  @override
  String get bibEinstellungen => 'Einstellungen';

  @override
  String get einstTitel => 'Einstellungen der Bibliothek';

  @override
  String get einstHinweis =>
      'Diese Einstellungen stehen in der Bibliothek und gelten für alle verbundenen Geräte.';

  @override
  String get einstSprache => 'Sprache dieser App';

  @override
  String get einstSpracheHinweis => 'Gilt nur auf diesem Gerät.';

  @override
  String get einstAutomatisch => 'Automatisch';

  @override
  String get einstHdrAnzeigen => 'HDR anzeigen';

  @override
  String get einstHdrAnzeigenHinweis =>
      'Fotos mit Gain Map – die HDR-Aufnahmen neuerer Telefone – zeigt der Betrachter so hell wie die Fotos-App, solange sie nicht vergrößert sind und keine Gesichtsrahmen darüber liegen. Dafür lädt er das Original. Gilt nur auf diesem Gerät.';

  @override
  String get einstVideosMobil => 'Videos über Mobilfunk';

  @override
  String get einstVideosMobilHinweis =>
      'Unterwegs spielt „Sparsam“ eine kleine Fassung vom Server (etwa 720p), „Normal“ das Original und nur sehr große Videos verkleinert, „Original“ immer die Originaldatei. Im WLAN wie „Normal“. Gilt nur auf diesem Gerät.';

  @override
  String get einstVideosSparsam => 'Sparsam';

  @override
  String get einstVideosNormal => 'Normal';

  @override
  String get einstVideosOriginal => 'Original';

  @override
  String get einstGespeichert => 'Gespeichert.';

  @override
  String get einstNach => 'nach';

  @override
  String get einstTagen => 'Tagen';

  @override
  String einstAb(String p) {
    return 'ab $p';
  }

  @override
  String get einstPapierkorb => 'Papierkorb automatisch leeren';

  @override
  String get einstPapierkorbText =>
      'Löscht Aufnahmen im Papierkorb nach Ablauf der Frist endgültig – unwiderruflich.';

  @override
  String get einstVorschlaege => 'Sichere Vorschläge automatisch übernehmen';

  @override
  String get einstVorschlaegeText =>
      'Wiedererkannte Gesichter ab dieser Sicherheit werden ohne Rückfrage zugeordnet und dabei gekennzeichnet, ebenso ganze Gruppen, in denen jedes Gesicht auf dieselbe Person zeigt; unsichere bleiben Vorschläge.';

  @override
  String get einstFormateStapeln =>
      'Gleiche Aufnahme in mehreren Formaten stapeln';

  @override
  String get einstFormateStapelnText =>
      'Liegt ein Foto zugleich als HEIC und JPG oder als RAW und JPG vor, zeigt die Zeitleiste nur eine Fassung. Die anderen bleiben dahinter erhalten. Ausschalten zeigt sie wieder einzeln.';

  @override
  String get einstAuswerten =>
      'KI-Auswertung nach dem Import automatisch nachholen';

  @override
  String get einstAuswertenText =>
      'Neue Aufnahmen werden gleich ausgewertet: Gesichter, Bildinhalt, Text, Schlagwörter.';

  @override
  String get einstUebersetzen => 'Suche und Schlagwörter übersetzen';

  @override
  String get einstUebersetzenText =>
      'Sucht auf Deutsch und Englisch gleichzeitig und führt Schlagwörter in beiden Sprachen.';

  @override
  String get einstBeschreibungenDeutsch => 'Bildbeschreibungen auf Deutsch';

  @override
  String get einstBeschreibungenDeutschText =>
      'Die automatische Bildbeschreibung entsteht auf Englisch. Eingeschaltet übersetzt der Server sie zusätzlich ins Deutsche, auch die schon vorhandenen. Die Suche findet beide.';

  @override
  String get einstSchuetzen => 'Private Metadaten schützen';

  @override
  String get einstSchuetzenText =>
      'Neu gesperrte Aufnahmen legen auch Ort, Beschreibung und Text verschlüsselt ab.';

  @override
  String get einstSchwelle => 'Schwelle der Gesichtserkennung';

  @override
  String get einstSchwelleText =>
      'Wie ähnlich ein Gesicht sein muss, um einer Person vorgeschlagen zu werden. Höher heisst vorsichtiger.';

  @override
  String get verwAuswertungRuht => 'Auswertung: nichts offen';

  @override
  String get verwAuswertungStartet => 'Auswertung läuft …';

  @override
  String verwAuswertungLaeuft(
    String stufe,
    int nr,
    int von,
    int erledigt,
    int gesamt,
  ) {
    return 'Auswertung läuft: $stufe ($nr/$von), $erledigt von $gesamt';
  }

  @override
  String get verwAnstossen => 'Auswertung anstossen';

  @override
  String get verwJetztSichern => 'Jetzt sichern';

  @override
  String get bibStammbaum => 'Stammbaum';

  @override
  String get bibEntdecken => 'Entdecken';

  @override
  String get bibVerwalten => 'Verwalten';

  @override
  String get baumPerson => 'Person';

  @override
  String get baumLebensbaum => 'Lebensbaum';

  @override
  String baumOhneVerwandtschaft(String name) {
    return '$name (ohne Verwandtschaft)';
  }

  @override
  String get baumKeinePersonen =>
      'Noch keine Personen. Lege sie am Rechner unter Personen und Stammbaum an.';

  @override
  String get baumKeineVerwandtschaft =>
      'Zu dieser Person ist noch keine Verwandtschaft eingetragen – das geht am Rechner im Stammbaum.';

  @override
  String baumVerschwiegen(int n) {
    return '$n Haushalte passen nicht mehr ins Bild.';
  }

  @override
  String get lbStil => 'Stil';

  @override
  String get lbPergament => 'Pergament';

  @override
  String get lbLandschaft => 'Landschaft';

  @override
  String get lbWappen => 'Wappen';

  @override
  String get lbGold => 'Gold';

  @override
  String get lbZeigt => 'Zeigt';

  @override
  String get lbVorfahren => 'Vorfahren';

  @override
  String get lbNachkommen => 'Nachkommen';

  @override
  String get lbPaar => 'Paar';

  @override
  String get lbFamilie => 'Familie';

  @override
  String get lbGenerationen => 'Generationen';

  @override
  String get lbNachOben => 'Nach oben';

  @override
  String get lbNachUnten => 'Nach unten';

  @override
  String get lbKreis => 'Kreis';

  @override
  String get lbDirekteLinie => 'Direkte Linie';

  @override
  String get lbMitGeschwistern => 'Mit Geschwistern';

  @override
  String get lbAlle => 'Alle';

  @override
  String get baumKreisAngeheiratet => 'Mit angeheirateten Familien';

  @override
  String get baumKreisCousins => 'Mit Cousins und Cousinen';

  @override
  String get baumKreisCousinsZweitenGrades => 'Mit Cousins 2. Grades';

  @override
  String get baumVergroessern => 'Vergrössern';

  @override
  String get baumVerkleinern => 'Verkleinern';

  @override
  String get baumGanzZeigen => 'Ganz zeigen';

  @override
  String get lbPortraits => 'Porträts';

  @override
  String get lbSpeichern => 'Als Bild speichern';

  @override
  String get lbStammbaum => 'Stammbaum';

  @override
  String get entwTitel => 'Entwickeln';

  @override
  String get entwBelichtung => 'Belichtung';

  @override
  String get entwKontrast => 'Kontrast';

  @override
  String get entwLichter => 'Lichter';

  @override
  String get entwSchatten => 'Schatten';

  @override
  String get entwTemperatur => 'Farbtemperatur';

  @override
  String get entwToenung => 'Tönung';

  @override
  String get entwKlarheit => 'Klarheit';

  @override
  String get entwSchaerfe => 'Schärfe';

  @override
  String get entwRauschen => 'Rauschminderung';

  @override
  String get entwVignette => 'Vignettierung';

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
  String get entwAutoWeiss => 'Automatischer Weissabgleich';

  @override
  String get entwVorher => 'Vorher';

  @override
  String get entwZuruecksetzen => 'Regler zurücksetzen';

  @override
  String get entwEntfernen => 'Entwicklung entfernen';

  @override
  String get entwVorschauQuelle =>
      'Rohformat oder HEIC: Das Gerät rechnet aus der Vorschau (höchstens 2048 Pixel). In voller Grösse entwickelt der Rechner.';

  @override
  String get entwVomRechner =>
      'Tonkurve, Farbmischer, Look und Zuschnitt vom Rechner wirken mit und bleiben erhalten. Den Zuschnitt zeigt erst das gespeicherte Bild.';

  @override
  String entwRechne(int b, int h) {
    return 'Rechne in voller Grösse ($b × $h) …';
  }

  @override
  String get entwLaedtHoch => 'Lade hoch …';

  @override
  String get entwGespeichert => 'Gespeichert.';

  @override
  String get entwVerwerfen => 'Änderungen verwerfen?';

  @override
  String get entwEntfernenFrage =>
      'Die Entwicklung entfernen und das Original zeigen?';

  @override
  String get entwNichtGeladen => 'Das Bild liess sich nicht laden.';

  @override
  String get entwSpeichern => 'Speichern';

  @override
  String get eigenGeraete => 'Geräte';

  @override
  String get eigenDiesesTelefon => '(dieses Gerät)';

  @override
  String eigenZuletzt(String datum) {
    return 'zuletzt $datum';
  }

  @override
  String get eigenGeraetAbmelden => 'Gerät abmelden';

  @override
  String eigenGeraetAbmeldenFrage(String name) {
    return '„$name“ abmelden?';
  }

  @override
  String get eigenPasswortAendern => 'Passwort ändern';

  @override
  String get eigenPasswortAlt => 'Aktuelles Passwort';

  @override
  String get eigenPasswortNeu => 'Neues Passwort';

  @override
  String get eigenPasswortNochmal => 'Noch einmal';

  @override
  String get eigenTotpCode => 'TOTP-Code';

  @override
  String get eigenAndereAbmelden => 'Andere Geräte abmelden';

  @override
  String get eigenAendern => 'Ändern';

  @override
  String get eigenPasswortUngleich =>
      'Die neuen Passwörter stimmen nicht überein.';

  @override
  String get eigenPasswortGeaendert => 'Passwort geändert.';

  @override
  String eigenZuVieleVersuche(int minuten) {
    String _temp0 = intl.Intl.pluralLogic(
      minuten,
      locale: localeName,
      other: 'Zu viele Fehlversuche. Bitte in $minuten Minuten noch einmal.',
      one: 'Zu viele Fehlversuche. Bitte in einer Minute noch einmal.',
      zero: 'Zu viele Fehlversuche. Bitte etwas später noch einmal.',
    );
    return '$_temp0';
  }

  @override
  String get eigenFehlversucheAbgemeldet =>
      'Zu viele Fehlversuche: Der Server hat dieses Gerät zur Sicherheit abgemeldet. Unter „Konto“ abmelden und neu verbinden.';

  @override
  String get eigenTotpEingerichtet => 'TOTP eingerichtet';

  @override
  String get gesichterOhneNamen => 'Ohne Namen';

  @override
  String gesichterAnzahl(int n) {
    return '$n Gesichter';
  }

  @override
  String gesichterVorschlagFrage(String name) {
    return '$name?';
  }

  @override
  String get gesichterWerIstDas => 'Wer ist das?';

  @override
  String get gesichtAutomatischBestaetigen =>
      'Automatisch zugeordnet – zum Bestätigen antippen';

  @override
  String get gesichtAutomatischBestaetigt => 'Zuordnung bestätigt.';

  @override
  String gesichterAehnliche(int n) {
    return '$n ähnliche Gesichter';
  }

  @override
  String gesichterDasIst(String name) {
    return 'Das ist $name';
  }

  @override
  String get gesichterHinweis =>
      'Antippen nimmt ein Gesicht heraus, das nicht dazugehört. Das Zeichen in der Ecke zeigt es im ganzen Foto.';

  @override
  String get gesichtImFoto => 'Im Foto zeigen';

  @override
  String get gesichtFotoFehlt => 'Das Foto ist gerade nicht zu laden.';

  @override
  String get gesichterName => 'Name';

  @override
  String get gesichterNamePlatzhalter => 'Neue oder vorhandene Person';

  @override
  String get gesichterNameFehlt => 'Bitte einen Namen eingeben.';

  @override
  String get gesichterBenennen => 'Benennen';

  @override
  String get gesichterBeiseite => 'Beiseitelegen';

  @override
  String get gesichterLoesen => 'Zuordnung lösen';

  @override
  String get gesichterKeinGesicht => 'Kein Gesicht gewählt.';

  @override
  String get gesichterAntippen => 'Antippen, um zu benennen oder zu ändern';

  @override
  String get gesichterWeitereFinden => 'Weitere Fotos finden';

  @override
  String gesichterVorschlaegeFuer(String name) {
    return 'Vorschläge für $name';
  }

  @override
  String get gesichterVorschlagHinweis =>
      'Alles ist ausgewählt. Nimm heraus, was nicht stimmt – auch das lernt die Erkennung: Eine Ablehnung schiebt die Schwelle für diese Person nach oben.';

  @override
  String get gesichterAlleWaehlen => 'Alle wählen';

  @override
  String get gesichterKeineWaehlen => 'Keine wählen';

  @override
  String gesichterZuordnenAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Gesichter zuordnen',
      one: 'Ein Gesicht zuordnen',
      zero: 'Nichts ausgewählt',
    );
    return '$_temp0';
  }

  @override
  String gesichterNichtsGefunden(String schwelle) {
    return 'Kein unbenanntes Gesicht liegt über der Schwelle $schwelle dieser Person.';
  }

  @override
  String gesichterUebernommen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Fotos hinzugefügt.',
      one: 'Ein Foto hinzugefügt.',
      zero: 'Nichts übernommen – die Rückmeldung ist trotzdem gespeichert.',
    );
    return '$_temp0';
  }

  @override
  String get linkGaesteHochladen => 'Gäste dürfen Fotos und Videos hinzufügen';

  @override
  String get linkGaesteHinweis =>
      'Jede Datei wird abgeschottet geprüft und neu geschrieben. Ins Album kommt sie erst, wenn du sie annimmst.';

  @override
  String get linkGaesteDuerfen => 'Gäste dürfen hinzufügen';

  @override
  String linkBeitraegeOffen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Beiträge offen',
      one: '1 Beitrag offen',
    );
    return '$_temp0';
  }

  @override
  String get beitraegeTitel => 'Beiträge von Gästen';

  @override
  String get beitraegeAlleAnnehmen => 'Alle annehmen';

  @override
  String get beitraegeAbgeschottet =>
      'Jede Datei wurde in einem eigenen Prozess ohne Netz geprüft und neu geschrieben – mit Aufnahmezeit, Ort und Kamera, sonst nichts.';

  @override
  String get beitraegeMitNetz =>
      'Jede Datei wurde in einem eigenen Prozess geprüft und neu geschrieben. Eine Netzsperre erlaubt dieses System nicht.';

  @override
  String beitraegeVon(String name) {
    return 'von $name';
  }

  @override
  String get beitraegeInPruefung => 'wird geprüft …';

  @override
  String get beitraegeAnnehmen => 'Annehmen';

  @override
  String get beitraegeAblehnen => 'Ablehnen';

  @override
  String get beitraegeEntfernen => 'Entfernen';

  @override
  String beitraegeAngenommen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Beiträge angenommen',
      one: 'Beitrag angenommen',
    );
    return '$_temp0';
  }

  @override
  String get diashow => 'Diashow';

  @override
  String get diashowAbHier => 'Diashow ab hier';

  @override
  String get diashowKeineFotos =>
      'Hier sind keine Fotos für eine Diashow – Videos bleiben draussen.';

  @override
  String get diashowVorige => 'Vorige';

  @override
  String get diashowNaechste => 'Nächste';

  @override
  String get diashowAnhalten => 'Anhalten';

  @override
  String get diashowWeiter => 'Weiter';

  @override
  String get diashowBeenden => 'Diashow beenden';

  @override
  String get diashowAlsVideo => 'Als Video speichern';

  @override
  String get diashowVideoTitel => 'Diashow als Video speichern';

  @override
  String diashowVideoUmfang(int n, int s) {
    return '$n Fotos, gut $s Sekunden.';
  }

  @override
  String diashowVideoErste(int n, int m, int s) {
    return 'Die ersten $n von $m Fotos, gut $s Sekunden.';
  }

  @override
  String get diashowVideoTitelfeld => 'Titel';

  @override
  String get diashowVideoUntertitel => 'Untertitel';

  @override
  String get diashowVideoErstellen => 'Erstellen';

  @override
  String get diashowVideoWirdErstellt => 'Video wird erstellt …';

  @override
  String diashowVideoFehler(String grund) {
    return 'Das Video ließ sich nicht schreiben. $grund';
  }

  @override
  String get betrachterMehr => 'Mehr';

  @override
  String get bibOrte => 'Orte';

  @override
  String get orteLeer =>
      'Noch keine Orte. Sie entstehen, sobald Aufnahmen einen Ort tragen und die Ortsdaten eingerichtet sind.';

  @override
  String orteAnzahlOrte(int n) {
    return '$n Orte';
  }

  @override
  String orteAufnahmen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen',
      one: '1 Aufnahme',
    );
    return '$_temp0';
  }

  @override
  String get personZusammenfuehren => 'Zusammenführen';

  @override
  String personZusammenfuehrenTitel(String name) {
    return 'In „$name“ aufnehmen';
  }

  @override
  String get personZusammenfuehrenText =>
      'Die gewählte Person geht in dieser auf: ihre Gesichter, Fotos und Verwandtschaft kommen hierher, ihr Name verschwindet.';

  @override
  String personZusammenfuehrenFrage(String andere, String name) {
    return '„$andere“ in „$name“ aufnehmen? Das lässt sich nicht rückgängig machen.';
  }

  @override
  String get sucheFilter => 'Filter';

  @override
  String get sucheFilterPersonen => 'Personen';

  @override
  String get sucheFilterOrt => 'Ort';

  @override
  String get sucheFilterAlleLaender => 'Alle Länder';

  @override
  String get sucheFilterAlleStaedte => 'Alle Städte';

  @override
  String get sucheFilterZeitraum => 'Zeitraum';

  @override
  String get sucheFilterVon => 'Von';

  @override
  String get sucheFilterBis => 'Bis';

  @override
  String get sucheFilterArt => 'Art';

  @override
  String get sucheFilterAlles => 'Alles';

  @override
  String get sucheFilterFotos => 'Fotos';

  @override
  String get sucheFilterVideos => 'Videos';

  @override
  String get sucheFilterKamera => 'Kamera';

  @override
  String get sucheFilterAlleKameras => 'Alle Kameras';

  @override
  String get sucheFilterFavoriten => 'Nur Favoriten';

  @override
  String get sucheFilterZuruecksetzen => 'Zurücksetzen';

  @override
  String get sucheFilterAnwenden => 'Anwenden';

  @override
  String sucheFilterZeile(String text) {
    return 'Filter: $text';
  }

  @override
  String get sucheTextOderFilter =>
      'Suchtext eingeben oder einen Filter wählen.';

  @override
  String get linkTitel => 'Als Link teilen';

  @override
  String get linkFeldTitel => 'Titel';

  @override
  String get linkGueltig => 'Gültig';

  @override
  String get linkTag1 => '1 Tag';

  @override
  String linkTage(int n) {
    return '$n Tage';
  }

  @override
  String get linkJahr1 => '1 Jahr';

  @override
  String get linkUnbegrenzt => 'Unbegrenzt';

  @override
  String get linkPasswort => 'Passwort (frei lassen für keins)';

  @override
  String get linkHerunterladen => 'Originale herunterladen erlauben';

  @override
  String get linkOhneMetadaten =>
      'Gezeigt werden Bilder ohne Orts- und Kameraangaben. Originale enthalten sie.';

  @override
  String get linkErstellen => 'Link erstellen';

  @override
  String get linkWerHatSieht => 'Wer diesen Link hat, sieht die Aufnahmen:';

  @override
  String get linkNurHeimnetz =>
      'Diese Adresse ist nur im Heimnetz erreichbar. Von aussen geht der Link über die öffentliche Adresse des Servers.';

  @override
  String get linkKopieren => 'Kopieren';

  @override
  String get linkTeilen => 'Teilen';

  @override
  String get linkKopiert => 'Link kopiert';

  @override
  String get linkTitelFehlt => 'Bitte einen Titel eingeben.';

  @override
  String get linkPasswortKurz => 'Das Passwort braucht mindestens 4 Zeichen.';

  @override
  String get linkOhneServer =>
      'Ohne Verbindung zum Server gibt es keinen Link.';

  @override
  String get linkGeteilte => 'Geteilte Links';

  @override
  String get linkNochNichts => 'Noch nichts geteilt.';

  @override
  String get linkNichtLesbar => 'Link nicht mehr lesbar – neu anlegen';

  @override
  String linkHeikel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Fotos möglicherweise heikel',
      one: '1 Foto möglicherweise heikel',
    );
    return '$_temp0';
  }

  @override
  String get linkHeikelAnsehen => 'Fotos ansehen';

  @override
  String get heikelTitel => 'Vor dem Teilen ansehen';

  @override
  String heikelText(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n Fotos könnten heikel sein – etwa ohne Kleidung oder Kinder in Badekleidung. Wer den Link hat, sieht sie.',
      one:
          '1 Foto könnte heikel sein – etwa ohne Kleidung oder ein Kind in Badekleidung. Wer den Link hat, sieht es.',
    );
    return '$_temp0';
  }

  @override
  String get heikelHinweis =>
      'Die Prüfung ist nur ein Hinweis und kann sich irren. Gemerkt wird nur „Trotzdem teilen“ – bei diesen Fotos wird danach nicht mehr gefragt.';

  @override
  String get heikelTrotzdem => 'Trotzdem teilen';

  @override
  String get heikelWeglassen => 'Weglassen';

  @override
  String get linksNichtLesbarHinweis =>
      'Einige Links lassen sich mit dem jetzigen Schlüssel des Servers (server.schluessel) nicht mehr lesen – die Datei ist verloren gegangen oder ersetzt worden. Die alte zurücklegen, sonst diese Freigaben löschen und neu anlegen.';

  @override
  String linkAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen',
      one: '1 Aufnahme',
    );
    return '$_temp0';
  }

  @override
  String get linkAbgelaufen => 'abgelaufen';

  @override
  String linkBis(String datum) {
    return 'bis $datum';
  }

  @override
  String get linkMitPasswort => 'mit Passwort';

  @override
  String linkAufrufe(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufrufe',
      one: '1 Aufruf',
    );
    return '$_temp0';
  }

  @override
  String get linkWasserzeichen => 'Wasserzeichen in die Bilder rechnen';

  @override
  String get linkWasserzeichenText => 'Text des Wasserzeichens';

  @override
  String get linkWasserzeichenPosition => 'Position';

  @override
  String linkWasserzeichenGroesse(int prozent) {
    return 'Größe: $prozent % der Bildbreite';
  }

  @override
  String linkWasserzeichenDeckkraft(int prozent) {
    return 'Deckkraft: $prozent %';
  }

  @override
  String linkWasserzeichenRand(int prozent) {
    return 'Randabstand: $prozent % der Bildbreite';
  }

  @override
  String get linkWasserzeichenHinweis =>
      'Das Wasserzeichen steckt in den Vorschauen und Ansichten der Gäste. Videos bleiben ohne.';

  @override
  String get linkWasserzeichenOriginal =>
      'Erlaubte Originale gehen unverändert hinaus – ohne Wasserzeichen.';

  @override
  String get linkWasserzeichenTextFehlt =>
      'Bitte einen Text für das Wasserzeichen eingeben.';

  @override
  String get linkWasserzeichenServerZuAlt =>
      'Der Server kennt noch keine Wasserzeichen. Der Link wurde nicht angelegt – bitte zuerst den Server aktualisieren.';

  @override
  String get linkWasserzeichenNichtWiderrufen =>
      'Der Server kennt noch keine Wasserzeichen und hat den Link ohne angelegt. Bitte unter „Geteilte Links“ löschen und den Server aktualisieren.';

  @override
  String get linkMitWasserzeichen => 'mit Wasserzeichen';

  @override
  String get linkWasserzeichenUnlesbar =>
      'Wasserzeichen nicht lesbar – Bilder gesperrt, neu anlegen';

  @override
  String get lageObenLinks => 'Oben links';

  @override
  String get lageOben => 'Oben Mitte';

  @override
  String get lageObenRechts => 'Oben rechts';

  @override
  String get lageLinks => 'Mitte links';

  @override
  String get lageMitte => 'Mitte';

  @override
  String get lageRechts => 'Mitte rechts';

  @override
  String get lageUntenLinks => 'Unten links';

  @override
  String get lageUnten => 'Unten Mitte';

  @override
  String get lageUntenRechts => 'Unten rechts';

  @override
  String get linkLoeschen => 'Löschen';

  @override
  String linkLoeschenFrage(String titel) {
    return 'Den Link „$titel“ löschen? Wer ihn hat, sieht danach nichts mehr.';
  }

  @override
  String get auswahlLink => 'Link';

  @override
  String get albumAlsLink => 'Als Link teilen';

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
  String get albenOrdnerLeer =>
      'Noch leer – ein Album lange drücken und „In Ordner verschieben“ wählen.';

  @override
  String albenOrdnerMenue(String name) {
    return 'Ordner „$name“';
  }

  @override
  String get albumInOrdner => 'In Ordner verschieben';

  @override
  String get albumOhneOrdner => 'Ohne Ordner';

  @override
  String albumVerschoben(String album) {
    return '„$album“ verschoben';
  }

  @override
  String get albumNachVorn => 'Nach vorn';

  @override
  String get albumNachHinten => 'Nach hinten';

  @override
  String get albumBeschreibung => 'Beschreibung';

  @override
  String get albumBeschreibungBearbeiten => 'Beschreibung bearbeiten';

  @override
  String get albumBeschreibungGeaendert => 'Beschreibung geändert';

  @override
  String get albumSortierung => 'Sortierung';

  @override
  String get albumEigeneReihenfolge => 'Eigene Reihenfolge';

  @override
  String get albumReihenfolgeEigeneHinweis =>
      'Unter „Anordnen“ lassen sich die Fotos an ihren Platz ziehen.';

  @override
  String get albumAnordnen => 'Anordnen';

  @override
  String get albumAnordnenFertig => 'Fertig';

  @override
  String get albumAnordnenHinweis =>
      'Ein Foto lange drücken oder am Griff ziehen. Die Reihenfolge gilt für dieses Album auf allen Geräten und im Browser.';

  @override
  String get albumAnordnenGriff => 'Ziehen zum Verschieben';

  @override
  String get albumReihenfolgeGeaendert => 'Reihenfolge geändert';

  @override
  String get spurTitel => 'Aufgezeichnete Spur';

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
  String get gelaendeOeffnen => 'Gelände ansehen';

  @override
  String get gelaendeVideoErstellen => 'Video erstellen';

  @override
  String get erstelltesVideoNichtAbspielbar =>
      'Das Video lässt sich hier nicht abspielen. Teilen geht trotzdem.';

  @override
  String get gelaendeNurUeberServer =>
      'Auf diesem Gerät kommen Karten nur über den Server. Höhendaten, Luftbild und manche Kartenarten liefert er nicht – davon ist nur zu sehen, was schon auf dem Gerät liegt.';

  @override
  String get bibRueckblick => 'Rückblick';

  @override
  String get bibKalender => 'Kalender';

  @override
  String get bibZuletzt => 'Zuletzt';

  @override
  String get zuletztAngesehen => 'Angesehen';

  @override
  String get zuletztBearbeitet => 'Bearbeitet';

  @override
  String get zuletztGeteilt => 'Geteilt';

  @override
  String get zuletztLeerAngesehen =>
      'Noch nichts angesehen. Ein Foto zählt, sobald es zwei Sekunden im Betrachter stand.';

  @override
  String get zuletztLeerBearbeitet => 'Noch nichts bearbeitet.';

  @override
  String get zuletztLeerGeteilt => 'Noch nichts geteilt.';

  @override
  String get zuletztAus => 'Der Verlauf ist ausgeschaltet.';

  @override
  String get zuletztVerlaufFuehren => 'Verlauf führen';

  @override
  String get zuletztVerlaufHinweis =>
      'Was du ansiehst und teilst, merkt sich nur dieses Telefon. Gesperrte Fotos und die Gastansicht kommen nicht hinein.';

  @override
  String get zuletztVerlaufLeeren => 'Verlauf leeren';

  @override
  String get zuletztVerlaufLeerenFrage => 'Verlauf leeren?';

  @override
  String get zuletztVerlaufLeerenText =>
      '„Angesehen“ und „Geteilt“ werden auf diesem Telefon geleert. Die Fotos, Links und Albumteilungen bleiben.';

  @override
  String get bibRituale => 'Rituale';

  @override
  String get ritualeLeer =>
      'Noch kein Ritual. Ein Ritual erinnert dich zur gewählten Zeit an ein Foto – jeden Sonntag denselben Blick aus dem Fenster, zum Geburtstag die Kinder an derselben Wand – und sammelt die Fotos in einem Album.';

  @override
  String get ritualNeu => 'Neues Ritual';

  @override
  String get ritualBearbeiten => 'Ritual bearbeiten';

  @override
  String get ritualBeenden => 'Ritual beenden';

  @override
  String ritualBeendenFrage(String name) {
    return 'Das Ritual von „$name“ beenden? Das Album und seine Fotos bleiben.';
  }

  @override
  String get ritualBeendet => 'Ritual beendet';

  @override
  String get ritualGespeichert => 'Ritual gespeichert';

  @override
  String get ritualAlbumOeffnen => 'Album öffnen';

  @override
  String get ritualFotoAufnehmen => 'Foto aufnehmen';

  @override
  String get ritualAlbum => 'Album';

  @override
  String get ritualNeuesAlbum => 'Neues Album';

  @override
  String get ritualName => 'Name';

  @override
  String get ritualNameBeispiel => 'z. B. Blick aus dem Fenster';

  @override
  String get ritualNameFehlt => 'Gib dem Ritual einen Namen.';

  @override
  String get ritualRhythmus => 'Wie oft';

  @override
  String get ritualWoechentlich => 'Wöchentlich';

  @override
  String get ritualMonatlich => 'Monatlich';

  @override
  String get ritualJaehrlich => 'Jährlich';

  @override
  String get ritualTageFehlen => 'Wähle mindestens einen Wochentag.';

  @override
  String get ritualTag => 'Tag';

  @override
  String get ritualTagHinweis =>
      'In Monaten ohne diesen Tag erinnert das Ritual am letzten Tag des Monats.';

  @override
  String get ritualMonat => 'Monat';

  @override
  String get ritualUhrzeit => 'Uhrzeit';

  @override
  String get ritualErklaerung =>
      'Zur Uhrzeit kommt eine Mitteilung ohne Foto. Liegt vom Tag schon ein Foto im Album, entfällt sie. Fotos der Ritualkamera kommen über die Sicherung ins Album.';

  @override
  String ritualTaeglich(String uhrzeit) {
    return 'Jeden Tag um $uhrzeit';
  }

  @override
  String ritualBeschreibungWoche(String tage, String uhrzeit) {
    return '$tage um $uhrzeit';
  }

  @override
  String ritualBeschreibungMonat(int tag, String uhrzeit) {
    return 'Jeden Monat am $tag. um $uhrzeit';
  }

  @override
  String ritualBeschreibungJahr(String datum, String uhrzeit) {
    return 'Jedes Jahr am $datum um $uhrzeit';
  }

  @override
  String ritualSerie(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Termine in Folge',
      one: '1 Termin in Folge',
      zero: 'Noch keine Serie',
    );
    return '$_temp0';
  }

  @override
  String get ritualHeuteErledigt => 'Heute erledigt';

  @override
  String ritualNaechstes(String datum, String uhrzeit) {
    return 'Nächstes Mal: $datum, $uhrzeit';
  }

  @override
  String get ritualMitteilungText => 'Zeit für das Foto von heute.';

  @override
  String get ritualMitteilungTitel => 'Fotoritual';

  @override
  String get ritualMitteilungenAus =>
      'Mitteilungen sind aus – die Rituale erinnern nicht.';

  @override
  String get ritualMitteilungenErlauben => 'Erlauben';

  @override
  String get ritualSicherungAus =>
      'Die Sicherung ist aus. Fotos der Ritualkamera kommen erst ins Album, wenn sie läuft.';

  @override
  String get ritualSicherungAlben =>
      'Die Sicherung ist auf einzelne Alben des Telefons beschränkt. Liegt dort die Kamera nicht dabei, kommen Fotos der Ritualkamera nicht ins Album.';

  @override
  String get ritualKameraAusloesen => 'Auslösen';

  @override
  String get ritualKameraWechseln => 'Kamera wechseln';

  @override
  String get ritualKameraVorlage => 'Letztes Foto einblenden';

  @override
  String get ritualKeineKamera => 'Dieses Gerät hat keine Kamera.';

  @override
  String get ritualKeinKamerazugriff =>
      'Die App darf die Kamera nicht nutzen. Das lässt sich in den Einstellungen des Telefons ändern.';

  @override
  String get ritualFotoNichtGespeichert =>
      'Das Foto liess sich nicht in der Mediathek ablegen.';

  @override
  String ritualFotoGespeichert(String album) {
    return 'Gespeichert – nach der Sicherung liegt es in „$album“.';
  }

  @override
  String get ritualFotoOhneSicherung =>
      'Gespeichert. Ins Album kommt es, sobald die Sicherung läuft.';

  @override
  String get rbFamilientage => 'Familientage';

  @override
  String rbHeute(String satz) {
    return 'Heute: $satz';
  }

  @override
  String rbMorgen(String satz) {
    return 'Morgen: $satz';
  }

  @override
  String rbInTagen(int n, String satz) {
    return 'In $n Tagen: $satz';
  }

  @override
  String rbGeburtstag(String name, int jahre) {
    return '$name wird $jahre';
  }

  @override
  String rbGeburtstagVerstorben(String name, int jahre) {
    return '$name wäre $jahre geworden';
  }

  @override
  String rbTodestag(String name, int jahre) {
    String _temp0 = intl.Intl.pluralLogic(
      jahre,
      locale: localeName,
      other: '$name starb vor $jahre Jahren',
      one: '$name starb vor einem Jahr',
    );
    return '$_temp0';
  }

  @override
  String rbHochzeitstag(String name, int jahre) {
    return '$jahre. Hochzeitstag von $name';
  }

  @override
  String rbJahr(Object jahr) {
    return 'Dein Jahr $jahr';
  }

  @override
  String get rbJahrUntertitel =>
      'In Zahlen und Bildern – mit Personen, Reisen und den besten Fotos';

  @override
  String get rbGemerkt => 'Gemerkt';

  @override
  String get rbVergessen => 'Nicht mehr merken';

  @override
  String get rbMerken => 'Merken';

  @override
  String get rbSilvester => 'Silvester';

  @override
  String get rbOstern => 'Ostern';

  @override
  String get rbPfingsten => 'Pfingsten';

  @override
  String get rbWeihnachten => 'Weihnachten';

  @override
  String rbFeiertag(String fest) {
    return '$fest über die Jahre';
  }

  @override
  String rbFeiertagKopf(String fest, String von, String bis) {
    return '$fest $von–$bis';
  }

  @override
  String get rbLetzteTage => 'Die letzten zwei Wochen';

  @override
  String get rbKeine =>
      'An keinem der letzten vierzehn Tage gibt es Fotos aus früheren Jahren.';

  @override
  String rbTagVorJahren(String datum, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'vor $n Jahren',
      one: 'vor einem Jahr',
    );
    return '$datum · $_temp0';
  }

  @override
  String get rbSchoensteReisen => 'Die schönsten Reisen';

  @override
  String rbReise(Object jahr, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Lieblingsfotos',
      one: '1 Lieblingsfoto',
    );
    return '$jahr · $_temp0';
  }

  @override
  String get jrVorjahr => 'Vorjahr';

  @override
  String get jrFolgejahr => 'Folgejahr';

  @override
  String jrLeer(Object jahr) {
    return 'Aus $jahr gibt es keine Aufnahmen.';
  }

  @override
  String get jrFotos => 'Fotos';

  @override
  String get jrVideos => 'Videos';

  @override
  String get jrTage => 'Tage mit Fotos';

  @override
  String get jrLaender => 'Länder';

  @override
  String get jrOrte => 'Orte';

  @override
  String get jrStaerksterMonat => 'stärkster Monat';

  @override
  String get jrAuswahl => 'Die besten Fotos';

  @override
  String get jrPersonen => 'Am häufigsten dabei';

  @override
  String get jrReisen => 'Reisen';

  @override
  String jrFotosAnzahl(int n) {
    final intl.NumberFormat nNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String nString = nNumberFormat.format(n);

    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$nString Fotos',
      one: '1 Foto',
    );
    return '$_temp0';
  }

  @override
  String jrVideosAnzahl(int n) {
    final intl.NumberFormat nNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String nString = nNumberFormat.format(n);

    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$nString Videos',
      one: '1 Video',
    );
    return '$_temp0';
  }

  @override
  String jrTageAnzahl(int n) {
    final intl.NumberFormat nNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String nString = nNumberFormat.format(n);

    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$nString Tage',
      one: '1 Tag',
    );
    return '$_temp0';
  }

  @override
  String jrLaenderAnzahl(int n) {
    final intl.NumberFormat nNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String nString = nNumberFormat.format(n);

    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$nString Länder',
      one: '1 Land',
    );
    return '$_temp0';
  }

  @override
  String get jahresendeHinweis =>
      'Höhepunkte, die besten Fotos und dein Jahresfilm';

  @override
  String get jahresendeOeffnen => 'Jahresrückblick öffnen';

  @override
  String get jahresendeAusblenden => 'Karte ausblenden';

  @override
  String jahresendeAusgeblendet(String bibliothek, String rueckblick) {
    return 'Den Jahresrückblick findest du weiter unter $bibliothek › $rueckblick.';
  }

  @override
  String get jrHoehepunkte => 'Höhepunkte';

  @override
  String get jrStaerksterTag => 'Tag mit den meisten Aufnahmen';

  @override
  String get jrZumErstenMal => 'Zum ersten Mal in';

  @override
  String jrNeueOrte(String orte) {
    return 'Neue Orte: $orte';
  }

  @override
  String jrVergleich(Object jahr) {
    return 'Im Vergleich zu $jahr';
  }

  @override
  String get jrHaeufigsteImBild => 'Am häufigsten im Bild';

  @override
  String get jrLaengsteReise => 'Längste Reise';

  @override
  String get jrFilmErstellen => 'Jahresfilm erstellen';

  @override
  String jrFilmTitel(Object jahr) {
    return 'Jahresfilm $jahr';
  }

  @override
  String get jrFilmUntertitel => 'Ein Jahr in Bildern';

  @override
  String jrFilmUmfang(int n, String dauer) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Fotos',
      one: '1 Foto',
    );
    return 'Ein Kapitel je Monat mit den besten Fotos, am Ende die Zahlen des Jahres – $_temp0, Länge $dauer min.';
  }

  @override
  String get jrCollage => 'Collage „12 Monate“';

  @override
  String jrCollageGespeichert(String datum) {
    return 'Collage gespeichert – sie steht in der Zeitleiste am $datum.';
  }

  @override
  String get kalLeer => 'Noch keine Fotos oder Videos.';

  @override
  String get sucheAlsAlbum => 'Als intelligentes Album merken';

  @override
  String sucheAlsAlbumGemerkt(String name) {
    return '„$name“ steht jetzt unter Alben.';
  }

  @override
  String get albenIntelligent => 'Intelligente Alben';

  @override
  String get albenIntelligentHinweis =>
      'Das Album zeigt immer, was die Suche gerade findet – auch Fotos, die erst später dazukommen.';

  @override
  String get albenName => 'Name';

  @override
  String get albenMerken => 'Merken';

  @override
  String get albenLoeschen => 'Album löschen';

  @override
  String albenIntelligentLoeschen(String name) {
    return '„$name“ löschen? Die Fotos bleiben, nur die gemerkte Suche geht.';
  }

  @override
  String get betrachterGesichterZeigen => 'Gesichter zeigen';

  @override
  String get betrachterGesichterAus => 'Gesichter ausblenden';

  @override
  String get betrachterGesichtAufziehen => 'Gesicht aufziehen';

  @override
  String get betrachterAufziehenHinweis =>
      'Einen Rahmen um das Gesicht ziehen.';

  @override
  String get betrachterRahmenZuKlein =>
      'Der Rahmen ist zu klein – bitte um das ganze Gesicht ziehen.';

  @override
  String get betrachterGesichtFehler =>
      'Das Gesicht liess sich nicht anlegen – ist der Server erreichbar?';

  @override
  String get betrachterNichtMehrDurchsuchen =>
      'Nicht mehr nach Gesichtern durchsuchen';

  @override
  String get betrachterWiederDurchsuchen =>
      'Wieder nach Gesichtern durchsuchen';

  @override
  String get betrachterNichtMehrDurchsuchtHinweis =>
      'Dieses Foto wird beim erneuten Durchsuchen übersprungen. Erkannte Gesichter bleiben.';

  @override
  String get betrachterWiederDurchsuchtHinweis =>
      'Dieses Foto wird wieder mitdurchsucht.';

  @override
  String get gesichterRahmenLoeschen => 'Rahmen löschen';

  @override
  String get gesichterRahmenLoeschenFrage =>
      'Diesen Rahmen löschen? Die Erkennung verschwindet überall.';

  @override
  String get gesichterAlleIgnorieren => 'Alle unbenannten Gesichter ignorieren';

  @override
  String gesichterAlleIgnorierenHinweis(int anzahl) {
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
  String gesichterAlleIgnoriertMeldung(int anzahl) {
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
  String get gesichterAlleLoeschen => 'Alle unbenannten Erkennungen löschen';

  @override
  String get gesichterAlleLoeschenHinweis =>
      'Gibt Platz frei, kommt beim nächsten Scan aber wieder';

  @override
  String get gesichterAlleLoeschenTitel => 'Erkennungen wirklich löschen?';

  @override
  String get gesichterAlleLoeschenText =>
      'Alle unbenannten Erkennungen werden samt ihrer Ausschnitte gelöscht – auch die bereits ignorierten. Benannte Personen bleiben unberührt.\n\nDas ist nicht dauerhaft: Der nächste Gesichts-Scan findet dieselben Stellen wieder. Wenn du sie dauerhaft loswerden willst, nimm stattdessen „Alle unbenannten Gesichter ignorieren“ – das überlebt auch einen erneuten Scan.';

  @override
  String get gesichterLoeschen => 'Löschen';

  @override
  String gesichterGeloeschtMeldung(int anzahl) {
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
  String get gesichterIgnoriert => 'Ignoriert';

  @override
  String gesichterIgnoriertErste(int n, int gesamt) {
    return 'Die ersten $n von $gesamt ignorierten Gesichtern';
  }

  @override
  String get gesichterKeineIgnorierten => 'Keine ignorierten Gesichter.';

  @override
  String gesichterZurueckholen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl zurückholen',
      zero: 'Zurückholen',
    );
    return '$_temp0';
  }

  @override
  String gesichterZurueckgeholt(int anzahl) {
    return '$anzahl zurückgeholt';
  }

  @override
  String betrachterUnbenannteIgnorieren(int anzahl) {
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
  String betrachterUnbenannteLoeschen(int anzahl) {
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
  String betrachterUnbenannteLoeschenFrage(int anzahl) {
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
  String get ansichtReihenfolge => 'Reihenfolge';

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
  String get ansichtNurMonate => 'Nur nach Monaten gliedern';

  @override
  String get ansichtNachTagen => 'Nach Tagen gliedern';

  @override
  String get ansichtReihen => 'Bündige Reihen – jedes Foto in seinem Format';

  @override
  String get ansichtQuadrate => 'Quadratisches Raster';

  @override
  String get ansichtKleiner => 'Kleinere Kacheln – mehr Monate auf einmal';

  @override
  String get ansichtGroesser => 'Grössere Kacheln';

  @override
  String get ansichtRaster => 'Raster';

  @override
  String get ansichtListe => 'Liste';

  @override
  String get ansichtGliederung => 'Gliederung';

  @override
  String get gruppeMonat => 'Nach Monat';

  @override
  String get gruppeTag => 'Nach Tag';

  @override
  String get gruppeKamera => 'Nach Kamera';

  @override
  String get gruppeKeine => 'Ohne Gliederung';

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
  String get listeOhneKamera => 'Ohne Kameraangabe';

  @override
  String get listeGeschaetzt => 'geschätzt';

  @override
  String get listeFoto => 'Foto';

  @override
  String get listeVideo => 'Video';

  @override
  String get ansichtJahre => 'Jahre';

  @override
  String get auswahlVergleichen => 'Vergleichen';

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
  String eigenCodesUebrig(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Noch $n Codes übrig',
      one: 'Noch ein Code übrig',
      zero: 'Keine Codes mehr übrig',
    );
    return '$_temp0';
  }

  @override
  String get eigenCodesNeu => 'Neue Codes erzeugen';

  @override
  String get eigenCodesHinweis =>
      'Mit einem Code aus der Authenticator-App bestätigen. Die bisherigen Wiederherstellungscodes gelten danach nicht mehr.';

  @override
  String get eigenCodesHinweisPasswort =>
      'Mit dem Passwort und einem Code aus der Authenticator-App bestätigen. Die bisherigen Wiederherstellungscodes gelten danach nicht mehr.';

  @override
  String get eigenCodesFertig =>
      'Jeder Code gilt einmal, wenn die Authenticator-App fehlt. Bitte sicher aufbewahren, etwa im Passwortmanager – die bisherigen gelten nicht mehr.';

  @override
  String get eigenCodesKopiert => 'Kopiert';

  @override
  String get bibAufnahmedaten => 'Aufnahmedaten';

  @override
  String get datenPruefen => 'Neu prüfen';

  @override
  String get datenPrueft => 'Prüfe …';

  @override
  String get datenKeine => 'Alle Aufnahmedaten passen zu ihren Dateinamen.';

  @override
  String datenHinweis(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          'Bei $n Aufnahmen nennt der Dateiname ein anderes Datum. Übernommen wird nur das Datum in der Bibliothek; die Dateien bleiben unverändert.',
      one:
          'Bei einer Aufnahme nennt der Dateiname ein anderes Datum. Übernommen wird nur das Datum in der Bibliothek; die Datei bleibt unverändert.',
    );
    return '$_temp0';
  }

  @override
  String datenUebernehmen(int n) {
    return '$n übernehmen';
  }

  @override
  String datenFrage(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Das Datum von $n Aufnahmen übernehmen?',
      one: 'Das Datum dieser Aufnahme übernehmen?',
    );
    return '$_temp0';
  }

  @override
  String get datenLautName => 'laut Dateiname';

  @override
  String get datenLautDatei => 'laut Datei und Dateiname';

  @override
  String get datenNurTag => 'nur der Tag, bleibt geschätzt';

  @override
  String get datenGeschaetzt => 'geschätzt';

  @override
  String get datenOhneServer =>
      'Die Prüfung läuft auf dem Server – dafür braucht es eine Verbindung.';

  @override
  String get anmeldenPasskey => 'Mit Passkey anmelden';

  @override
  String get anmeldenPasskeyUnbekannt =>
      'Dieser Server kennt noch keine Passkeys.';

  @override
  String get anmeldenPasskeySeite =>
      'Angemeldet. Zurück zur App – dieses Fenster lässt sich schliessen.';

  @override
  String get anmeldenPasskeyAbgebrochen =>
      'Die Anmeldung mit Passkey wurde nicht abgeschlossen.';

  @override
  String get eigenPasskeys => 'Passkeys';

  @override
  String get eigenPasskeysText =>
      'Ein Passkey meldet ohne Passwort an – mit Gesicht, Fingerabdruck oder Gerätecode. Er gilt nur für die Adresse dieses Servers, und auf ihn folgt kein TOTP-Code.';

  @override
  String get eigenPasskeyHinzufuegen => 'Passkey hinzufügen';

  @override
  String get eigenPasskeyImBrowser => 'Der Passkey wird im Browser angelegt.';

  @override
  String get eigenPasskeyAngelegt => 'Der Passkey ist angelegt.';

  @override
  String get eigenPasskeyNieBenutzt => 'noch nie benutzt';

  @override
  String get eigenPasskeyEntfernen => 'Entfernen';

  @override
  String eigenPasskeyEntfernenFrage(String name) {
    return 'Den Passkey „$name“ entfernen? Auf dem Gerät bleibt er liegen, anmelden lässt sich damit nicht mehr.';
  }

  @override
  String get datierungTitel => 'Alte Fotos zeitlich einordnen';

  @override
  String get datierungEinleitung =>
      'Diese Fotos tragen kein echtes Aufnahmedatum – geraten beim Import oder vom Scanner gesetzt – und sehen alt aus. Die Bildsuche schätzt daraus das Jahrzehnt. Ist die Spanne zu breit, weiß das Modell es nicht, und es gibt nichts zu übernehmen. Übernommen wird die Mitte des Jahres; das Datum bleibt als geschätzt markiert.';

  @override
  String get datierungOhneModell =>
      'Für die Schätzung braucht der Server das Modell der Bildsuche (CLIP).';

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
  String get datierungUebernehmen => 'Übernehmen';

  @override
  String get datierungIstUebernommen => 'Übernommen';

  @override
  String datierungAlle(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Schätzungen übernehmen',
      one: '1 Schätzung übernehmen',
    );
    return '$_temp0';
  }

  @override
  String angabenNameNennt(String d) {
    return 'Der Dateiname nennt $d';
  }

  @override
  String angabenDateiNennt(String d) {
    return 'Datei und Dateiname nennen $d';
  }

  @override
  String get angabenUebernehmen => 'Übernehmen';

  @override
  String get jetztAus => 'Die automatische Sicherung ist ausgeschaltet.';

  @override
  String get jetztEinrichten => 'Einrichten';

  @override
  String get jetztWartetWlan => 'Kein WLAN – eingestellt ist „Nur im WLAN“.';

  @override
  String get jetztMobil => 'Mobil sichern';

  @override
  String jetztTeils(int n, int f) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen gesichert',
      one: '1 Aufnahme gesichert',
    );
    return '$_temp0, $f nicht';
  }

  @override
  String get jetztDetails => 'Details';

  @override
  String jetztGesichert(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen gesichert',
      one: '1 Aufnahme gesichert',
    );
    return '$_temp0';
  }

  @override
  String get jetztAllesSicher => 'Alles ist gesichert.';

  @override
  String get einstSicherung => 'Automatisch hochladen';

  @override
  String get einstSicherungText =>
      'Neue Fotos und Videos dieses Geräts gehen von selbst zum Server. Gilt nur für dieses Gerät.';

  @override
  String loeschenAuchTelefon(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n davon auch aus der Fotomediathek dieses Geräts löschen',
      one: 'Auch aus der Fotomediathek dieses Geräts löschen',
    );
    return '$_temp0';
  }

  @override
  String get loeschenAuchTelefonHinweis =>
      'Das Gerät fragt gleich selbst noch einmal nach. In der Galerie liegen sie danach 30 Tage im Papierkorb.';

  @override
  String get loeschenAuchTelefonHinweisIos =>
      'Das Gerät fragt gleich selbst noch einmal nach. Mit iCloud-Fotos verschwinden sie auch aus iCloud und von deinen anderen Geräten, etwa aus Fotos am Mac. In Fotos liegen sie danach 30 Tage unter „Zuletzt gelöscht“.';

  @override
  String loeschenAuchTelefonHinweisAndroid10(int n) {
    return 'Android 10 fragt bei jeder Aufnahme einzeln nach, darum gehen höchstens $n auf einmal. Einen Papierkorb gibt es dort nicht.';
  }

  @override
  String get loeschenAuchTelefonHinweisAndroidAlt =>
      'Diese Android-Version fragt nicht noch einmal nach und hat keinen Papierkorb: Vom Gerät sind sie dann endgültig weg.';

  @override
  String vomTelefonGeloescht(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen auch vom Gerät gelöscht',
      one: '1 Aufnahme auch vom Gerät gelöscht',
      zero: 'Vom Gerät nichts gelöscht',
    );
    return '$_temp0';
  }

  @override
  String get vomGeraetFehler =>
      'Vom Gerät ließ sich nichts löschen: Das System hat es abgelehnt. Die Aufnahmen liegen dort weiter.';

  @override
  String vomGeraetRest(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n weitere bleiben vorerst auf dem Gerät – Android 10 fragt bei jeder einzeln.',
      one:
          '1 weitere bleibt vorerst auf dem Gerät – Android 10 fragt bei jeder einzeln.',
    );
    return '$_temp0';
  }

  @override
  String get sicherungVomTelefon => 'Beim Löschen auch vom Gerät löschen';

  @override
  String get sicherungVomTelefonHinweis =>
      'Für Fotos, die dieses Gerät gesichert hat. Die Rückfrage beim Löschen zeigt das Häkchen so voreingestellt.';

  @override
  String get sicherungPapierkorbTelefon =>
      'Gelöschtes auch vom Gerät entfernen';

  @override
  String get sicherungPapierkorbTelefonHinweis =>
      'Was in Photo Vault im Papierkorb liegt – auch auf einem anderen Gerät gelöscht – aus der Fotomediathek dieses Geräts löschen.';

  @override
  String get sicherungPapierkorbTelefonNichts =>
      'Nichts zu entfernen: Kein Foto aus dem Papierkorb liegt noch auf dem Gerät.';

  @override
  String get sicherungPapierkorbTelefonText =>
      'Diese Aufnahmen liegen in Photo Vault im Papierkorb.';

  @override
  String get lokalVomTelefonLoeschen => 'Vom Gerät löschen';

  @override
  String get lokalLoeschenFrage =>
      'Diese Aufnahme ist noch nicht gesichert und liegt nur auf dem Gerät. Diese Android-Version fragt nicht noch einmal nach: Sie ist dann endgültig weg.';

  @override
  String get teilenOriginal => 'Original';

  @override
  String get teilenOriginalHinweis =>
      'Die Datei, wie sie aufgenommen wurde – auch RAW und Video.';

  @override
  String get teilenPrivatzone => 'Aus einer Privatzone ohne Ort.';

  @override
  String get teilenPrivatzoneVideo =>
      'Dieses Video liegt in einer Privatzone. Sein Ort lässt sich nicht entfernen, darum wird es nicht geteilt.';

  @override
  String teilenPrivatzoneAusgelassen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n Videos aus einer Privatzone bleiben aussen vor – ihr Ort lässt sich nicht entfernen.',
      one:
          '1 Video aus einer Privatzone bleibt aussen vor – sein Ort lässt sich nicht entfernen.',
    );
    return '$_temp0';
  }

  @override
  String get jpegVolleGroesse => 'JPEG – volle Grösse';

  @override
  String jpegKante(int kante) {
    return 'JPEG – $kante px';
  }

  @override
  String get teilenJpegHinweis =>
      'Mit der Bearbeitung. Datum und Kamera kommen mit, der Ort nicht.';

  @override
  String get teilenOhneVideos => 'Videos bleiben aussen vor.';

  @override
  String get teilenWandelt => 'Die Fotos werden als JPEG geholt …';

  @override
  String get teilenJpegAusOriginal =>
      'Entwickelte Fotos rechnet der Server dafür aus dem Original – bei grossen Fotos kann das eine Weile dauern.';

  @override
  String get teilenJpegGespeichert =>
      'Entwickelte Fotos kommen von diesem Server in ihrer gespeicherten Entwicklung, höchstens 4096 px.';

  @override
  String teilenEntwickelt(int prozent) {
    return 'Das Foto wird aus dem Original entwickelt … $prozent %';
  }

  @override
  String teilenEntwickeltVon(int nummer, int anzahl, int prozent) {
    return 'Foto $nummer von $anzahl wird aus dem Original entwickelt … $prozent %';
  }

  @override
  String teilenNurGespeichert(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n Fotos kamen in ihrer gespeicherten Entwicklung (höchstens 4096 px): Die Entwicklung liess sich nicht aus dem Original rechnen, etwa weil das Original, eine Maske oder die Farbtabelle fehlt.',
      one:
          '1 Foto kam in seiner gespeicherten Entwicklung (höchstens 4096 px): Die Entwicklung liess sich nicht aus dem Original rechnen, etwa weil das Original, eine Maske oder die Farbtabelle fehlt.',
    );
    return '$_temp0';
  }

  @override
  String teilenNurGespeichertWeil(String grund) {
    return 'Das Foto kam in seiner gespeicherten Entwicklung (höchstens 4096 px). $grund';
  }

  @override
  String get teilenGrundMaske => 'Eine Maske fehlt.';

  @override
  String get teilenGrundFarbtabelle => 'Die Farbtabelle fehlt.';

  @override
  String get teilenGrundOriginal => 'Das Original fehlt.';

  @override
  String get teilenGrundNichtLesbar =>
      'Der Server kann das Original nicht lesen.';

  @override
  String get teilenGrundZuGross => 'Das Original ist zu gross.';

  @override
  String get teilenGrundZeit => 'Die Rechnung dauerte zu lange.';

  @override
  String get teilenGrundFremd =>
      'Die Entwicklung stammt nicht aus den Reglern, etwa aus darktable.';

  @override
  String get abgabeTitel => 'Für eine andere App';

  @override
  String abgabeFuer(String app) {
    return 'Für $app';
  }

  @override
  String get abgabeOhneOrt => 'Ohne Ort';

  @override
  String get abgabeOhneOrtHinweis =>
      'Fotos als JPEG mit der Bearbeitung, Videos als MP4. Datum und Kamera kommen bei Fotos mit, der Ort nie.';

  @override
  String get abgabeOriginalHinweis =>
      'Wie aufgenommen, mit Ort. Aus einer Privatzone Fotos ohne Ort, Videos von dort gar nicht.';

  @override
  String get abgabeNurOhneOrt =>
      'Die App nimmt nur einzelne Formate: Fotos kommen als JPEG, Videos als MP4, beide ohne Ort.';

  @override
  String abgabeUebergeben(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n übergeben',
      one: '1 übergeben',
    );
    return '$_temp0';
  }

  @override
  String abgabeLaedt(int nr, int von) {
    return 'Lade $nr von $von …';
  }

  @override
  String get abgabeWandelt => 'Der Server wandelt das Video um …';

  @override
  String abgabeTeils(int geladen, int von) {
    return '$geladen von $von sind da, die übrigen kamen nicht vom Server. Nur diese übergeben?';
  }

  @override
  String abgabeHeikelText(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n Fotos könnten heikel sein – etwa ohne Kleidung oder Kinder in Badekleidung. Wer die Dateien bekommt, kann sie weitergeben.',
      one:
          '1 Foto könnte heikel sein – etwa ohne Kleidung oder ein Kind in Badekleidung. Wer die Datei bekommt, kann sie weitergeben.',
    );
    return '$_temp0';
  }

  @override
  String get abgabeNichtAngemeldet =>
      'Photo Vault ist auf diesem Gerät mit keinem Server verbunden. Öffne die App und melde dich an, dann stehen die Fotos aus dem Archiv hier zur Wahl.';

  @override
  String get abgabeOhneNetz =>
      'Der Server ist nicht zu erreichen. Die Fotos aus dem Archiv kommen von dort: mit dem Internet oder dem Heimnetz verbinden und erneut versuchen.';

  @override
  String get abgabeErneut => 'Erneut versuchen';

  @override
  String get abgabeNichtsPassend => 'Diese App nimmt weder Fotos noch Videos.';

  @override
  String get albumOfflineSpeichern => 'Auf diesem Gerät offline behalten';

  @override
  String get albumOfflineAufheben => 'Nicht mehr offline behalten';

  @override
  String albumOfflineFertig(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen sind offline verfügbar.',
      one: '1 Aufnahme ist offline verfügbar.',
    );
    return '$_temp0';
  }

  @override
  String get albumOfflineMobilTitel => 'Nicht im WLAN';

  @override
  String albumOfflineMobilText(String groesse) {
    return 'Für dieses Album fehlen auf dem Gerät noch etwa $groesse. Jetzt über das Mobilfunknetz laden oder warten, bis das Gerät im WLAN ist?';
  }

  @override
  String get albumOfflineMobilJetzt => 'Jetzt laden';

  @override
  String get albumOfflineMobilSpaeter => 'Im WLAN laden';

  @override
  String get albumOfflineImWlan =>
      'Das Album wird geladen, sobald das Gerät im WLAN ist.';

  @override
  String get albumOfflineEntfernt =>
      'Das Album wird nicht mehr dauerhaft auf diesem Gerät behalten.';

  @override
  String get albumOfflineFehler =>
      'Noch nicht vollständig geladen. Das Gerät setzt den Download fort, sobald der Server erreichbar ist.';

  @override
  String get eigenOidcTitel => 'Anmeldung über den Anbieter';

  @override
  String eigenOidcVerknuepft(String anbieter) {
    return 'Verknüpft mit $anbieter';
  }

  @override
  String get eigenOidcNicht =>
      'Nicht verknüpft – die Anmeldung geht dann nur mit Passwort.';

  @override
  String get eigenOidcVerknuepfen => 'Verknüpfen';

  @override
  String get eigenOidcLaeuft => 'Beim Anbieter anmelden – Photo Vault wartet …';

  @override
  String get eigenOidcFertig =>
      'Verknüpft. Künftig geht die Anmeldung auch über den Anbieter.';

  @override
  String get eigenOidcAbgelehnt =>
      'Nicht verknüpft – abgebrochen oder abgelehnt.';

  @override
  String get eigenOidcZeitUm =>
      'Nicht verknüpft – vom Anbieter kam keine Antwort.';

  @override
  String get eigenOidcVergeben =>
      'Dieses Konto beim Anbieter gehört schon zu einem anderen Konto.';

  @override
  String get eigenOidcSeite => 'Fertig – zurück zu Photo Vault.';

  @override
  String get variantenBilden => 'Als Varianten stapeln';

  @override
  String get variantenHauptWaehlen => 'Hauptversion wählen';

  @override
  String get variantenHauptText =>
      'Die Hauptversion bleibt in Übersichten sichtbar. Alle Fassungen bleiben vollständig erhalten.';

  @override
  String get variantenSchonGestapelt =>
      'Mindestens eine Aufnahme gehört bereits zu einem Stapel. Löse diesen zuerst auf.';

  @override
  String variantenGebildet(int anzahl) {
    return '$anzahl Fassungen als Varianten gestapelt';
  }

  @override
  String get variantenRueckgaengig => 'Rückgängig';

  @override
  String get variantenEinzeln => 'Varianten einzeln zeigen';

  @override
  String variantenEinzelnFrage(int anzahl) {
    return 'Die $anzahl Fassungen wieder einzeln zeigen? Keine Datei wird gelöscht.';
  }

  @override
  String albumOfflineBelegt(String groesse) {
    return 'Offline auf diesem Gerät · $groesse · Neues kommt nur im WLAN nach';
  }

  @override
  String get syncUebersicht => 'Änderungen und Konflikte';

  @override
  String get kammerTitel => 'Fotokammer';

  @override
  String kammerAusgewaehlt(int anzahl) {
    return '$anzahl ausgewählt';
  }

  @override
  String get kammerFreigeben => 'Freigeben';

  @override
  String get kammerVerwerfen => 'Verwerfen';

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
  String get kammerNichtErreichbar => 'Server nicht erreichbar';

  @override
  String kammerFehler(String fehler) {
    return 'Fotokammer: $fehler';
  }

  @override
  String get kammerServerAlt =>
      'Der Server kennt die Fotokammer noch nicht. Aktualisiere ihn auf die neue Fassung.';

  @override
  String get kammerAbschliessen => 'Sichtung abschliessen';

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
  String get kammerKeineVorschau => 'Keine Vorschau';

  @override
  String get kammerAblehnen => 'Ablehnen';

  @override
  String get kammerLeer => 'Die Fotokammer ist leer.';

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
  String syncZuEntscheiden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl Änderungen warten auf deine Entscheidung',
      one: 'Eine Änderung wartet auf deine Entscheidung',
    );
    return '$_temp0';
  }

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
  String get startfehlerTitel => 'Die Bibliothek konnte nicht geöffnet werden';

  @override
  String get startfehlerText =>
      'Die App ist beim Start auf einen Fehler gestoßen. Die technischen Einzelheiten helfen bei der Fehlersuche.';

  @override
  String get startfehlerNeuerTitel =>
      'Diese Bibliothek ist neuer als diese Fassung';

  @override
  String get startfehlerNeuerText =>
      'Eine neuere Fassung der App hat die Kopie der Bibliothek zuletzt aufgestuft. Diese Fassung öffnet sie nicht, damit nichts zurückgestuft wird. Bitte die App aktualisieren.';

  @override
  String get startfehlerErneut => 'Erneut versuchen';

  @override
  String get fotosWaehlen => 'Fotos wählen';

  @override
  String fotosHinzufuegen(int n) {
    return 'Hinzufügen ($n)';
  }

  @override
  String get fotosKeinZugriff =>
      'Ohne Zugriff auf die Fotos lässt sich nichts auswählen.';

  @override
  String get fotosEinstellungen => 'Einstellungen';

  @override
  String get sicherungSofort => 'Sofort im Hintergrund';

  @override
  String get sicherungSofortNochNie =>
      'Eingeschaltet. Wann neue Fotos ohne offene App zum Server gehen, bestimmt iOS; gestartet hat es die Sicherung noch nicht.';

  @override
  String get sicherungSofortBeimLaden =>
      'Aus, solange „Im Hintergrund nur beim Laden“ eingeschaltet ist.';

  @override
  String get sicherungSofortZugriff => 'Braucht Zugriff auf alle Fotos.';

  @override
  String get sicherungSofortSystem => 'Braucht iOS 26.5 oder neuer.';

  @override
  String get sicherungSofortServer =>
      'Der Server nimmt die Fotos so noch nicht an; er braucht ein Update.';

  @override
  String get sicherungSofortFehler =>
      'Das System hat das Einschalten abgelehnt.';

  @override
  String get sicherungSofortAndroid =>
      'Neue Fotos gehen innerhalb von Sekunden zum Server, wenn Netz und Akku passen.';

  @override
  String sicherungSofortZuletzt(String zeit, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Dateien',
      one: 'Eine Datei',
      zero: 'Noch keine Datei',
    );
    return 'Zuletzt von iOS gestartet: $zeit. $_temp0 im Hintergrund gesichert.';
  }

  @override
  String get sicherungSofortAndroidGedrosselt =>
      'Neue Fotos gehen zum Server, wenn Netz und Akku passen. Öffnest du die App selten, hält Android das bis zu rund 30 Minuten zurück.';

  @override
  String get sicherungSofortAkku => 'Nicht zurückhalten';

  @override
  String get entwMaskenHinweis =>
      'Masken vom Rechner rechnet nur der Rechner: Hier fehlen sie im Bild.';

  @override
  String get entwMaskenFrage =>
      'Die Masken dieses Fotos fehlen dann im gespeicherten Bild, auf allen Geräten. Trotzdem speichern?';

  @override
  String get sucheFilterHerkunft => 'Herkunft';

  @override
  String get sucheFilterHerkunftKamera => 'Aus einer Kamera';

  @override
  String get sucheFilterHerkunftEmpfangen => 'Empfangen';

  @override
  String get sucheFilterOhneAlbum => 'Nicht in einem Album';

  @override
  String get ortSetzen => 'Ort setzen';

  @override
  String get ortAendern => 'Ort ändern';

  @override
  String get ortEntfernen => 'Ort entfernen';

  @override
  String get ortKeiner => 'Kein Ort';

  @override
  String get ortSuchenBeispiel => 'z. B. Goslar oder Paris, Frankreich';

  @override
  String get ortKeinTreffer => 'Kein Ort gefunden.';

  @override
  String get ortKeinVerzeichnis => 'Auf dem Server liegt kein Ortsverzeichnis.';

  @override
  String get ortKeineVerbindung => 'Für die Ortssuche braucht es den Server.';

  @override
  String get auswahlOrt => 'Ort';

  @override
  String get auswahlSchlagwort => 'Schlagwort';

  @override
  String get auswahlFarbe => 'Farbe';

  @override
  String auswahlFarbeFertig(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Farbmarke von $n Aufnahmen geändert',
      one: 'Farbmarke von 1 Aufnahme geändert',
    );
    return '$_temp0';
  }

  @override
  String get auswahlKiBeschreibung => 'KI-Text';

  @override
  String auswahlKiBeschreibungFertig(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Bei $n Aufnahmen die KI-Beschreibung übernommen',
      one: 'Bei 1 Aufnahme die KI-Beschreibung übernommen',
    );
    return '$_temp0';
  }

  @override
  String get auswahlKiBeschreibungKeine =>
      'Keine der Aufnahmen ohne eigene Beschreibung hat eine KI-Beschreibung.';

  @override
  String get auswahlTitelbild => 'Titelbild';

  @override
  String auswahlTitelbildFertig(String album) {
    return 'Titelbild von „$album“ gesetzt';
  }

  @override
  String get auswahlAusAlbum => 'Aus Album';

  @override
  String auswahlAusAlbumFertig(int n, String album) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen aus „$album“ genommen',
      one: '1 Aufnahme aus „$album“ genommen',
    );
    return '$_temp0';
  }

  @override
  String ortFuerAufnahmen(int n) {
    return 'Ort für $n Aufnahmen setzen';
  }

  @override
  String get kontoDatenschutz => 'Datenschutzerklärung';

  @override
  String get kontoLizenzen => 'Lizenzen';

  @override
  String get kontoLoeschen => 'Konto löschen';

  @override
  String get kontoLoeschenHinweis =>
      'Löscht dein Konto auf dem Server; die Bibliothek folgt nach 30 Tagen.';

  @override
  String kontoLoeschenText(String name, int tage) {
    return 'Dein Konto „$name“ wird sofort gelöscht, und alle seine Geräte werden abgemeldet. Deine Fotos, Videos und Angaben auf dem Server legt Photo Vault noch $tage Tage beiseite – so lange kann der Verwalter des Servers sie sichern – und löscht sie danach endgültig. Die Aufnahmen in der Fotomediathek dieses Geräts bleiben, wo sie sind.';
  }

  @override
  String get kontoLoeschenName => 'Zur Bestätigung den Kontonamen eingeben';

  @override
  String get kontoLoeschenKnopf => 'Konto endgültig löschen';

  @override
  String get kontoLoeschenFalsch => 'Passwort oder Code stimmt nicht.';

  @override
  String get kontoLoeschenLetzterVerwalter =>
      'Das ist der letzte Verwalter dieses Servers. Lege zuerst ein anderes Verwalterkonto an.';

  @override
  String get streckeTitel => 'Strecke aufzeichnen';

  @override
  String get streckeErklaerung =>
      'Für Fotos aus einer Kamera ohne GPS: Das Handy zeichnet deinen Weg auf, auch wenn es in der Tasche steckt. Gespeichert geht die Strecke als Spur an den Server. Am Rechner ordnet „Aus GPX oder Zeitachse verorten“ → „Aufgezeichnete Spur wählen“ die Kamerafotos danach über ihre Aufnahmezeit der Strecke zu.';

  @override
  String get streckeStarten => 'Aufzeichnung starten';

  @override
  String get streckeFortsetzen => 'Fortsetzen';

  @override
  String get streckeAnhalten => 'Anhalten';

  @override
  String get streckeSpeichern => 'Beenden und speichern';

  @override
  String get streckeVerwerfen => 'Verwerfen';

  @override
  String get streckeVerwerfenFrage => 'Aufzeichnung verwerfen?';

  @override
  String get streckeVerwerfenText =>
      'Die aufgezeichneten Punkte gehen verloren.';

  @override
  String get streckeLaeuft => 'Aufzeichnung läuft';

  @override
  String get streckeAngehalten => 'Angehalten – die Punkte bleiben erhalten';

  @override
  String streckeStand(String km, int punkte, String dauer) {
    return '$km km · $punkte Punkte · $dauer';
  }

  @override
  String streckeFehler(String fehler) {
    return 'Die Ortung ist ausgefallen: $fehler';
  }

  @override
  String get streckeZuKurz =>
      'Zu kurz zum Speichern – unter zwei Punkten gibt es keine Strecke.';

  @override
  String streckeGespeichert(String km) {
    return 'Strecke gespeichert ($km km). Sie geht mit dem nächsten Abgleich an den Server.';
  }

  @override
  String streckeName(String beginn) {
    return 'Strecke vom $beginn';
  }

  @override
  String get streckeKeineErlaubnis =>
      'Ohne Zugriff auf den Standort kann die App keine Strecke aufzeichnen.';

  @override
  String get streckeErlaubnisAbgelehnt =>
      'Der Zugriff auf den Standort ist abgelehnt. Erlaube ihn in den Einstellungen des Geräts.';

  @override
  String get streckeOrtungAus => 'Die Ortungsdienste des Geräts sind aus.';

  @override
  String get streckeEinstellungen => 'Einstellungen';

  @override
  String get streckeMitteilungTitel => 'Strecke wird aufgezeichnet';

  @override
  String get streckeMitteilungText => 'Für die Fotos deiner Kamera';

  @override
  String get streckeAkku =>
      'Die Aufzeichnung braucht Akku. Beende sie, wenn du nicht mehr fotografierst.';

  @override
  String get streckeNichtGespeichert =>
      'Die Strecke ließ sich nicht speichern. Sie bleibt angehalten hier liegen – versuch es noch einmal.';

  @override
  String get streckeDateiUnvollstaendig =>
      'Die Strecke ließ sich nicht vollständig auf dem Handy ablegen (Speicher voll?). Wird die App jetzt beendet, fehlt ein Teil davon – speichere sie bald.';
}
