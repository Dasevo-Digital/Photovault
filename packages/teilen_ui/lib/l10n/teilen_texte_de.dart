// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'teilen_texte.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class TeilenTexteDe extends TeilenTexte {
  TeilenTexteDe([String locale = 'de']) : super(locale);

  @override
  String get erinnerungenLadeFehler =>
      'Rückblicke konnten nicht geladen werden. Prüfe die Erinnerungsfilter und versuche es erneut.';

  @override
  String get erinnerungsfilterDefekt =>
      'Die gespeicherten Ausschlüsse sind nicht lesbar. Automatische Rückblicke bleiben gesperrt. Mit Speichern ersetzt du die Ausschlüsse durch die hier gewählte Auswahl.';

  @override
  String get beschriftungZurueck => 'Vorherige Vorschläge';

  @override
  String get beschriftungWeiter => 'Weitere Vorschläge';

  @override
  String get geteiltMitMir => 'Geteilt mit mir';

  @override
  String geteiltVon(String name) {
    return 'von $name';
  }

  @override
  String geteiltAlbumVon(String name) {
    return 'Geteilt von $name';
  }

  @override
  String geteiltBeigetragenVon(String name) {
    return 'Beigetragen von $name';
  }

  @override
  String get geteiltHinzufuegen => 'Fotos hinzufügen';

  @override
  String get geteiltVerlassen => 'Nicht mehr anzeigen';

  @override
  String geteiltVerlassenFrage(String name, String besitzer) {
    return '„$name“ nicht mehr anzeigen? Die Fotos bleiben bei $besitzer; teilen kann nur $besitzer es wieder.';
  }

  @override
  String get geteiltNichtMehr => 'Dieses Album ist nicht mehr mit dir geteilt.';

  @override
  String geteiltLaedtHoch(int i, int n) {
    return 'Lade $i von $n hoch …';
  }

  @override
  String geteiltHinzugefuegt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen hinzugefügt',
      one: '1 Aufnahme hinzugefügt',
    );
    return '$_temp0';
  }

  @override
  String get geteiltNurAnsehen =>
      'Du darfst in dieses Album nichts mehr legen.';

  @override
  String get geteiltSpeicherVoll => 'Der Speicher des Servers ist voll.';

  @override
  String geteiltFehler(String name) {
    return '„$name“ ging nicht.';
  }

  @override
  String get geteiltOffline => 'Der Server ist gerade nicht zu erreichen.';

  @override
  String get geteiltLeer => 'Das Album ist leer.';

  @override
  String get uebernehmen => 'In meine Bibliothek übernehmen';

  @override
  String get uebernehmenAlle => 'Alle in meine Bibliothek übernehmen';

  @override
  String get uebernehmenLaeuft => 'Wird in deine Bibliothek übernommen …';

  @override
  String uebernommen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n in deine Bibliothek übernommen',
      one: 'In deine Bibliothek übernommen',
    );
    return '$_temp0';
  }

  @override
  String uebernommenSchonDa(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n lagen schon in deiner Bibliothek',
      one: 'Lag schon in deiner Bibliothek',
    );
    return '$_temp0';
  }

  @override
  String uebernehmenWartet(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Videos werden noch vorbereitet – bitte gleich noch einmal',
      one: 'Ein Video wird noch vorbereitet – bitte gleich noch einmal',
    );
    return '$_temp0';
  }

  @override
  String get uebernehmenVoll => 'Der Speicher ist voll.';

  @override
  String uebernehmenFehler(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n gingen nicht',
      one: 'Eins ging nicht',
    );
    return '$_temp0';
  }

  @override
  String get geteiltEntfernen => 'Aus dem Album entfernen';

  @override
  String geteiltEntfernenFrage(String name) {
    return 'Deinen Beitrag „$name“ aus dem Album entfernen? Liegt er in keinem anderen Album, kommt er in den Papierkorb des Besitzers.';
  }

  @override
  String get geteiltEntfernt => 'Aus dem Album entfernt';

  @override
  String get kontenTeilen => 'Mit Konten teilen';

  @override
  String kontenTeilenTitel(String titel) {
    return '„$titel“ mit Konten teilen';
  }

  @override
  String get kontenTeilenHinweis =>
      'Andere Konten dieses Servers sehen das Album unter „Geteilt mit mir“ – im Browser und auf dem Telefon.';

  @override
  String get kontenBeitragenHinweis =>
      'Wer beitragen darf, legt Fotos und Videos direkt in dieses Album. Sie kommen in deine Bibliothek.';

  @override
  String get kontenAnsehen => 'Ansehen';

  @override
  String get kontenBeitragen => 'Beitragen';

  @override
  String get kontenOhneOrt => 'Ohne Ort';

  @override
  String get kontenMitOrt => 'Mit Ort';

  @override
  String get kontenOrtHinweis =>
      '„Mit Ort“: Die Originale lassen sich unverändert herunterladen, samt Aufnahmeort. „Ohne Ort“: Alle Fotos kommen ohne Ortsangaben, Aufnahmezeit und Kamera bleiben.';

  @override
  String get kontenNiemand => 'Mit niemandem geteilt.';

  @override
  String get kontenKeineAnderen =>
      'Auf diesem Server gibt es kein weiteres Konto.';

  @override
  String get kontenTeilenKnopf => 'Teilen';

  @override
  String get familiengruppen => 'Familiengruppen';

  @override
  String get familiengruppenHinweis =>
      'Fasse Konten zu Gruppen zusammen – etwa „Familie“ oder „Großeltern“ – und teile Alben und deine Bibliothek mit der ganzen Gruppe. Wer dazukommt, sieht gleich alles, was die Gruppe sieht; wer geht, sieht es nicht mehr. Die Gruppen sieht nur, wer sie anlegt.';

  @override
  String get familiengruppenKeine => 'Noch keine Gruppen.';

  @override
  String get familiengruppenVerwalten => 'Gruppen verwalten …';

  @override
  String get familiengruppeNeu => 'Neue Gruppe, etwa „Familie“';

  @override
  String get familiengruppeAnlegen => 'Anlegen';

  @override
  String get familiengruppeName => 'Name der Gruppe';

  @override
  String get familiengruppeUmbenennen => 'Umbenennen';

  @override
  String familiengruppeNameVergeben(String name) {
    return 'Eine Gruppe „$name“ gibt es schon.';
  }

  @override
  String get familiengruppeLoeschen => 'Gruppe löschen';

  @override
  String familiengruppeLoeschenFrage(String name) {
    return 'Die Gruppe „$name“ löschen? Ihre Mitglieder sehen danach nicht mehr, was du mit der Gruppe geteilt hast.';
  }

  @override
  String get familiengruppeNiemand => 'Noch niemand in der Gruppe.';

  @override
  String get familiengruppeAufnehmen => 'Aufnehmen';

  @override
  String familiengruppeMitgliedEntfernen(String name) {
    return '$name aus der Gruppe nehmen';
  }

  @override
  String familiengruppeSieht(String was) {
    return 'Sieht: $was';
  }

  @override
  String get familiengruppeSiehtNichts =>
      'Sieht noch nichts – teile ein Album oder deine Bibliothek mit der Gruppe.';

  @override
  String familiengruppeAlbum(String name) {
    return '„$name“';
  }

  @override
  String get familiengruppeBibliothek => 'die ganze Bibliothek';

  @override
  String familiengruppeMitglieder(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Mitglieder',
      one: '1 Mitglied',
    );
    return '$_temp0';
  }

  @override
  String familiengruppeUeber(String gruppe) {
    return 'über „$gruppe“';
  }

  @override
  String familiengruppeTitel(String gruppe) {
    return 'Gruppe „$gruppe“';
  }

  @override
  String get familiengruppeTeilen => 'Mit Gruppe teilen';

  @override
  String get familiengruppeTeilenHinweis =>
      'Mit einer Familiengruppe geteilt, sieht jedes Mitglied das Album – auch wer später dazukommt.';

  @override
  String get abbrechen => 'Abbrechen';

  @override
  String get entfernen => 'Entfernen';

  @override
  String get schliessen => 'Schliessen';

  @override
  String get neueBeitraegeTitel => 'Neu in deinen geteilten Alben';

  @override
  String neueBeitraegeAlbum(String name, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '„$name“: $n neue Aufnahmen',
      one: '„$name“: 1 neue Aufnahme',
    );
    return '$_temp0';
  }

  @override
  String neueBeitraegeVon(String namen) {
    return 'von $namen';
  }

  @override
  String get neuesTitel => 'Neues von der Familie';

  @override
  String get neuesAllesGesehen => 'Alles gesehen';

  @override
  String get neuesNeuGeteilt => 'Neu mit dir geteilt';

  @override
  String get neuesNeuFreigegeben => 'Neu für dich freigegeben';

  @override
  String get neuesZeitkapsel => 'Zeitkapsel geöffnet';

  @override
  String neuesFotos(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n neue Fotos',
      one: '1 neues Foto',
    );
    return '$_temp0';
  }

  @override
  String neuesKommentare(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Kommentare',
      one: '1 Kommentar',
    );
    return '$_temp0';
  }

  @override
  String neuesGefaellt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n-mal „Gefällt mir“',
      one: '1-mal „Gefällt mir“',
    );
    return '$_temp0';
  }

  @override
  String neuesBeschriftungen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Beschriftungsvorschläge',
      one: '1 Beschriftungsvorschlag',
    );
    return '$_temp0';
  }

  @override
  String neuesVon(String namen, String tag) {
    return 'von $namen · $tag';
  }

  @override
  String neuesKommentar(String name, String text) {
    return '$name: „$text“';
  }

  @override
  String neuesMarke(int n) {
    return '$n neu';
  }

  @override
  String neuesWeitere(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n weitere zeigen',
      one: '1 weitere zeigen',
    );
    return '$_temp0';
  }

  @override
  String partnerBibliothekVon(String name) {
    return 'Bibliothek von $name';
  }

  @override
  String get partnerGanzeBibliothek => 'Ganze Bibliothek';

  @override
  String get partnerNichtMehr =>
      'Diese Bibliothek ist nicht mehr mit dir geteilt.';

  @override
  String partnerVerlassenFrage(String name) {
    return 'Die Bibliothek von $name nicht mehr anzeigen? Teilen kann nur $name sie wieder.';
  }

  @override
  String get bibliothekTeilen => 'Bibliothek teilen';

  @override
  String get bibliothekTeilenTitel => 'Bibliothek teilen';

  @override
  String get bibliothekTeilenHinweis =>
      'Wer hier steht, sieht deine Bibliothek unter „Geteilt mit mir“ – ganz oder nur ab einem Tag und mit bestimmten Personen, ohne Gesperrtes und Papierkorb, nur zum Ansehen.';

  @override
  String get kommentare => 'Kommentare';

  @override
  String get kommentarSchreiben => 'Kommentar schreiben …';

  @override
  String get kommentarSenden => 'Senden';

  @override
  String get kommentarEntfernen => 'Kommentar entfernen';

  @override
  String get kommentarEntfernenFrage => 'Diesen Kommentar entfernen?';

  @override
  String get kommentareKeine => 'Noch keine Kommentare.';

  @override
  String get kommentarZuFoto => 'zu einem Foto';

  @override
  String get kommentarFehler =>
      'Das hat nicht geklappt. Bitte später noch einmal versuchen.';

  @override
  String get fehlerAllgemein => 'Das hat nicht geklappt.';

  @override
  String get kommentareHinweis =>
      'Alle, mit denen das Album geteilt ist, sehen die Kommentare.';

  @override
  String get gefaelltMir => 'Gefällt mir';

  @override
  String gefaelltNamen(String namen) {
    return 'Gefällt $namen';
  }

  @override
  String get speichern => 'Speichern';

  @override
  String get automatischFuellen => 'Automatisch füllen';

  @override
  String automatischTitel(String name) {
    return '„$name“ automatisch füllen';
  }

  @override
  String get automatischHinweis =>
      'Fotos der gewählten Personen kommen von selbst in dieses Album – auch solche, auf denen sie erst später erkannt werden. Was du herausnimmst, bleibt draussen.';

  @override
  String get automatischAus => 'Nicht mehr automatisch füllen';

  @override
  String get automatischAusGemacht =>
      'Das Album füllt sich nicht mehr selbst. Was darin liegt, bleibt.';

  @override
  String automatischDazu(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Aufnahmen dazugelegt',
      one: 'Eine Aufnahme dazugelegt',
      zero: 'Nichts Neues dazugelegt',
    );
    return '$_temp0';
  }

  @override
  String get regelEine => 'Eine der Personen';

  @override
  String get regelAlle => 'Alle zusammen';

  @override
  String get regelMindestensEine => 'Wähle mindestens eine Person.';

  @override
  String get regelHoechstens => 'Höchstens 20 Personen.';

  @override
  String regelPersonenFehlen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n gewählte Personen gibt es nicht mehr.',
      one: 'Eine gewählte Person gibt es nicht mehr.',
    );
    return '$_temp0';
  }

  @override
  String regelMit(String namen) {
    return 'mit $namen';
  }

  @override
  String regelZusammen(String namen) {
    return '$namen zusammen';
  }

  @override
  String regelAb(String tag) {
    return 'ab $tag';
  }

  @override
  String get aufgenommenAb => 'Aufgenommen ab';

  @override
  String get jedesDatum => 'jedes Datum';

  @override
  String get personSuchen => 'Person suchen';

  @override
  String get keinePersonGefunden => 'Keine Person gefunden.';

  @override
  String get keinePersonenMitNamen => 'Noch keine Personen mit Namen.';

  @override
  String get partnerEinschraenken => 'Einschränken';

  @override
  String partnerWasSieht(String name) {
    return 'Was $name sieht';
  }

  @override
  String partnerEinschraenkenHinweis(String name) {
    return 'Ohne Auswahl sieht $name deine ganze Bibliothek. Mit Personen nur Fotos, auf denen mindestens eine davon ist – das gilt für jede Datei, nicht nur für die Liste.';
  }

  @override
  String get partnerGanz => 'Die ganze Bibliothek';

  @override
  String get partnerInZeitleiste => 'In meiner Zeitleiste zeigen';

  @override
  String get partnerInZeitleisteFern =>
      'In der Zeitleiste zeigen (Handy und Browser)';

  @override
  String get partnerEingeschraenkt => 'Nur ein Teil der Bibliothek';

  @override
  String get nachlass => 'Nachlasskontakt';

  @override
  String get nachlassHinweis =>
      'Ein Nachlasskontakt kann Zugang zu deiner Bibliothek verlangen – etwa, wenn dir etwas zustösst. Widersprichst du nicht innerhalb der Frist, sieht er danach deine ganze Bibliothek unter „Geteilt mit mir“, nur zum Ansehen und Herunterladen. Die Anfrage steht im Browser, am Handy und am Rechner.';

  @override
  String get nachlassMeine => 'Deine Nachlasskontakte';

  @override
  String get nachlassFuerMich => 'Du bist Nachlasskontakt für';

  @override
  String get nachlassKeine => 'Noch niemand benannt.';

  @override
  String get nachlassBenennen => 'Benennen';

  @override
  String get nachlassAblehnen => 'Ablehnen';

  @override
  String get nachlassVerlangen => 'Zugang verlangen';

  @override
  String get nachlassZurueckziehen => 'Anfrage zurückziehen';

  @override
  String nachlassFristTage(int n) {
    return '$n Tage Frist';
  }

  @override
  String nachlassOffen(String tag) {
    return 'verlangt Zugang – ohne Widerspruch ab $tag';
  }

  @override
  String nachlassHatZugang(String tag) {
    return 'hat Zugang seit $tag';
  }

  @override
  String nachlassDuHastZugang(String tag) {
    return 'Zugang seit $tag – unter „Geteilt mit mir“';
  }

  @override
  String nachlassVerlangenFrage(String name, int tage) {
    return 'Zugang zur Bibliothek von $name verlangen? $name sieht die Anfrage und kann $tage Tage lang widersprechen. Danach siehst du die ganze Bibliothek, nur zum Ansehen und Herunterladen.';
  }

  @override
  String nachlassAnfrage(String name, String tag) {
    return '$name verlangt Zugang zu deiner Bibliothek (Nachlasskontakt). Ohne Widerspruch bekommt $name ihn am $tag.';
  }

  @override
  String get collage => 'Collage';

  @override
  String get collageVorlage => 'Vorlage';

  @override
  String get collageFormat => 'Format';

  @override
  String get collageAbstand => 'Abstand';

  @override
  String get collageEcken => 'Ecken';

  @override
  String get collageHintergrund => 'Hintergrund';

  @override
  String get collageReihenfolge => 'Reihenfolge';

  @override
  String get collageReihenfolgeHinweis =>
      'Ein Tipp setzt ein Foto an den Anfang – bei „Gross links“ und „Gross oben“ wird es das grosse.';

  @override
  String get collageRaster => 'Raster';

  @override
  String get collageReihe => 'Nebeneinander';

  @override
  String get collageStapel => 'Untereinander';

  @override
  String get collageGrossLinks => 'Gross links';

  @override
  String get collageGrossOben => 'Gross oben';

  @override
  String get collageQuadrat => 'Quadrat';

  @override
  String get collageQuer => '3:2';

  @override
  String get collageHoch => '2:3';

  @override
  String get collageStory => '9:16';

  @override
  String get collageGespeichert =>
      'Collage gespeichert – sie steht in der Zeitleiste bei ihren Fotos.';

  @override
  String get collageZweiBisNeun => 'Eine Collage braucht 2 bis 9 Fotos.';

  @override
  String get erinnerungsfilterTitel => 'Erinnerungen filtern';

  @override
  String get erinnerungsfilterHinweis =>
      'Ausgewählte Personen, Alben und Zeiträume aus automatischen Rückblicken ausschließen. Diese Auswahl gilt auf allen verbundenen Geräten.';

  @override
  String get erinnerungPersonen => 'Personen';

  @override
  String get erinnerungAlben => 'Alben';

  @override
  String get erinnerungZeiten => 'Zeiträume';

  @override
  String get erinnerungEintragFehlt => 'Nicht mehr vorhanden';

  @override
  String get erinnerungZeitraumEntfernen => 'Zeitraum entfernen';

  @override
  String get erinnerungZeitraumHinzufuegen => 'Zeitraum hinzufügen';

  @override
  String get erinnerungsfilterFehler =>
      'Die Filter konnten nicht gespeichert werden.';

  @override
  String get erinnerungsfilterSpeichern => 'Speichern';

  @override
  String get beschriftungTitel => 'Beschriftungsvorschläge';

  @override
  String get beschriftungHinweis =>
      'Schlage Personen, Orte oder ein ungefähres Aufnahmejahr vor. Der Besitzer prüft und übernimmt die Angaben.';

  @override
  String get beschriftungFehler =>
      'Die Aktion konnte nicht abgeschlossen werden. Aktualisiere die Liste und prüfe geänderte Angaben oder mehrdeutige Personen.';

  @override
  String get beschriftungPerson => 'Person';

  @override
  String get beschriftungOrt => 'Ort';

  @override
  String get beschriftungJahr => 'Ungefähres Aufnahmejahr';

  @override
  String get beschriftungGesichtWaehlen => 'Gesicht im Foto wählen';

  @override
  String beschriftungGesicht(int anzahl) {
    return 'Gesicht $anzahl';
  }

  @override
  String get beschriftungVorschlagen => 'Vorschlag senden';

  @override
  String beschriftungAktuell(String wert) {
    return 'Aktuell $wert';
  }

  @override
  String get beschriftungAngenommen => 'Angenommen';

  @override
  String get beschriftungAbgelehnt => 'Abgelehnt';

  @override
  String get beschriftungOffen => 'Offen';

  @override
  String get beschriftungAblehnen => 'Ablehnen';

  @override
  String get beschriftungAnnehmen => 'Übernehmen';

  @override
  String get beschriftungFoto => 'Foto prüfen';

  @override
  String get beschriftungAktualisieren => 'Aktualisieren';

  @override
  String get beschriftungPersonAutomatisch => 'Passende oder neue Person';

  @override
  String get erinnerungsfilterZeitbezug =>
      'Die gespeicherten Zeiträume brauchen einen eindeutigen Zeitbezug. Speichern bestätigt sie nach der Zeitzone dieses Geräts. Bis dahin bleiben automatische Rückblicke gesperrt.';

  @override
  String get beschriftungWeiterePersonen => 'Weitere gleichnamige Personen';

  @override
  String get zeitkapselTitel => 'Zeitkapsel';

  @override
  String zeitkapselOeffnetAm(String datum) {
    return 'Diese Zeitkapsel öffnet sich am $datum.';
  }

  @override
  String zeitkapselVon(String name, String datum) {
    return 'Zeitkapsel von $name · ab $datum';
  }

  @override
  String zeitkapselBis(String datum) {
    return 'Zeitkapsel: sichtbar ab $datum';
  }

  @override
  String get zeitkapselSofort => 'Sofort sichtbar';

  @override
  String get zeitkapselTagWaehlen => 'Erst ab einem Tag …';

  @override
  String get zeitkapselWann => 'Ab wann sichtbar?';

  @override
  String get zeitkapselHinweis =>
      'Zeitkapsel: Bis zum gewählten Tag sieht das Konto nur, dass es das Album gibt und wann es aufgeht – etwa zum 18. Geburtstag.';
}
